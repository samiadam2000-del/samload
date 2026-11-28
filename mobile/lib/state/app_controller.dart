import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:uuid/uuid.dart';

import '../data/database_service.dart';
import '../data/settings_service.dart';
import '../l10n/app_strings.dart';
import '../models/models.dart';
import '../services/native_bridge.dart';

/// Central application state & download queue scheduler for SamLoad Mobile.
class AppController extends ChangeNotifier {
  AppController({
    DatabaseService? database,
    SettingsService? settingsService,
    NativeBridge? bridge,
    Connectivity? connectivity,
    Uuid? uuid,
  })  : _database = database ?? DatabaseService(),
        _settingsService = settingsService ?? SettingsService(),
        _bridge = bridge ?? NativeBridge.instance,
        _connectivity = connectivity ?? Connectivity(),
        _uuid = uuid ?? const Uuid();

  final DatabaseService _database;
  final SettingsService _settingsService;
  final NativeBridge _bridge;
  final Connectivity _connectivity;
  final Uuid _uuid;

  bool _isInitialized = false;
  AppSettings _settings = SettingsService.defaultSettings();
  final List<DownloadTask> _queue = <DownloadTask>[];
  final List<HistoryItem> _history = <HistoryItem>[];
  ToolStatus? _toolStatus;
  bool _isUpdatingYtDlp = false;
  bool _hasCookies = false;
  bool _isOnWifi = true;
  String? _detectedClipboardUrl;
  String? _lastDismissedClipboardUrl;
  String? _pendingSharedUrl;

  StreamSubscription<DownloadProgressEvent>? _progressSub;
  StreamSubscription<String>? _shareIntentSub;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;

  bool _isScheduling = false;
  bool _isDisposed = false;
  final Set<String> _pausedInSession = <String>{};
  final Map<String, double> _lastPersistedProgress = <String, double>{};

  // ---------------------------------------------------------------------------
  // State getters
  // ---------------------------------------------------------------------------

  bool get isInitialized => _isInitialized;

  AppSettings get settings => _settings;

  AppStrings get strings => AppStrings.of(_settings.language);

  List<DownloadTask> get queue => List<DownloadTask>.unmodifiable(_queue);

  List<HistoryItem> get history => List<HistoryItem>.unmodifiable(_history);

  ToolStatus? get toolStatus => _toolStatus;

  bool get isUpdatingYtDlp => _isUpdatingYtDlp;

  bool get hasCookies => _hasCookies;

  bool get isOnWifi => _isOnWifi;

  bool get isWaitingForWifi =>
      _settings.wifiOnly &&
      !_isOnWifi &&
      _queue.any((task) => task.status == DownloadStatus.queued);

  String? get detectedClipboardUrl => _detectedClipboardUrl;

  String? get pendingSharedUrl => _pendingSharedUrl;

  int get activeDownloadCount =>
      _queue.where((task) => task.status.isActive).length;

  // ---------------------------------------------------------------------------
  // Lifecycle & Init
  // ---------------------------------------------------------------------------

  Future<void> initialize() async {
    if (_isInitialized) return;

    await _database.init();
    _settings = await _settingsService.load();

    final persistedQueue = await _database.getQueue();
    _queue
      ..clear()
      ..addAll(persistedQueue.map(_normalizeRestoredTask));

    final persistedHistory = await _database.getHistory();
    _history
      ..clear()
      ..addAll(persistedHistory);

    await _initConnectivity();
    await _initNativeBridge();

    _isInitialized = true;
    _safeNotifyListeners();

    unawaited(_scheduleQueue());

    if (_settings.autoUpdateYtDlp) {
      unawaited(_runAutoUpdateYtDlp());
    }
  }

  DownloadTask _normalizeRestoredTask(DownloadTask task) {
    // Tasks that were mid-flight when the previous process ended are reset to
    // paused so they do not permanently occupy concurrency slots; if a
    // ForegroundService is still running, progressStream will update them back.
    if (task.status == DownloadStatus.fetching ||
        task.status == DownloadStatus.downloading ||
        task.status == DownloadStatus.merging) {
      return task.copyWith(status: DownloadStatus.paused);
    }
    return task;
  }

  Future<void> _initConnectivity() async {
    try {
      final results = await _connectivity.checkConnectivity();
      _isOnWifi = _hasUnmeteredConnection(results);
    } catch (_) {
      _isOnWifi = true;
    }

    _connectivitySub?.cancel();
    try {
      _connectivitySub = _connectivity.onConnectivityChanged.listen(
        (List<ConnectivityResult> results) {
          final nextWifi = _hasUnmeteredConnection(results);
          final wifiRestored = nextWifi && !_isOnWifi;
          _isOnWifi = nextWifi;
          _safeNotifyListeners();

          if (wifiRestored && _settings.wifiOnly) {
            unawaited(_scheduleQueue());
          }
        },
        onError: (_) {},
      );
    } catch (_) {
      // Ignore on unsupported platforms/tests.
    }
  }

  bool _hasUnmeteredConnection(List<ConnectivityResult> results) {
    return results.contains(ConnectivityResult.wifi) ||
        results.contains(ConnectivityResult.ethernet);
  }

  Future<void> _initNativeBridge() async {
    try {
      await _bridge.initialize();
    } catch (_) {
      // Allow UI to initialize even if native runtime reports an error.
    }

    _progressSub?.cancel();
    _progressSub = _bridge.progressStream.listen(
      _handleProgressEvent,
      onError: (_) {},
    );

    _shareIntentSub?.cancel();
    _shareIntentSub = _bridge.shareIntentStream.listen(
      (String sharedUrl) {
        final extracted = _extractHttpUrl(sharedUrl);
        if (extracted != null) {
          _pendingSharedUrl = extracted;
          _safeNotifyListeners();
        }
      },
      onError: (_) {},
    );

    try {
      final initialShared = await _bridge.getInitialSharedUrl();
      if (initialShared != null) {
        final extracted = _extractHttpUrl(initialShared);
        if (extracted != null) {
          _pendingSharedUrl = extracted;
        }
      }
    } catch (_) {}

    await Future.wait(<Future<void>>[
      _loadToolStatusSilently(),
      _loadCookiesStatusSilently(),
    ]);
  }

  Future<void> _loadToolStatusSilently() async {
    try {
      _toolStatus = await _bridge.getToolStatus();
    } catch (_) {}
  }

  Future<void> _loadCookiesStatusSilently() async {
    try {
      _hasCookies = await _bridge.hasCookiesFile();
    } catch (_) {
      _hasCookies = _settings.cookiesFilePath != null &&
          _settings.cookiesFilePath!.isNotEmpty;
    }
  }

  Future<void> _runAutoUpdateYtDlp() async {
    if (_isUpdatingYtDlp) return;
    try {
      await updateYtDlp();
    } catch (_) {
      // Non-blocking background update check; ignore errors silently.
    }
  }

  void clearPendingSharedUrl() {
    if (_pendingSharedUrl == null) return;
    _pendingSharedUrl = null;
    _safeNotifyListeners();
  }

  void dismissClipboardUrl() {
    if (_detectedClipboardUrl == null) return;
    _lastDismissedClipboardUrl = _detectedClipboardUrl;
    _detectedClipboardUrl = null;
    _safeNotifyListeners();
  }

  Future<void> checkClipboardOnResume() async {
    if (!_settings.clipboardMonitor) return;
    try {
      final data = await Clipboard.getData(Clipboard.kTextPlain);
      final rawText = data?.text;
      if (rawText == null || rawText.trim().isEmpty) return;

      final url = _extractHttpUrl(rawText);
      if (url == null) return;
      if (url == _lastDismissedClipboardUrl || url == _detectedClipboardUrl) {
        return;
      }

      _detectedClipboardUrl = url;
      _safeNotifyListeners();
    } catch (_) {
      // Clipboard read may fail if app is not focused.
    }
  }

  String? _extractHttpUrl(String input) {
    final trimmed = input.trim();
    if (trimmed.isEmpty) return null;

    final match = RegExp(r'https?://[^\s<>"]+').firstMatch(trimmed);
    if (match == null) return null;

    var candidate = match.group(0) ?? '';
    candidate = candidate.replaceAll(RegExp(r'[),.;!?]+$'), '');

    final uri = Uri.tryParse(candidate);
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) return null;
    if (uri.scheme != 'http' && uri.scheme != 'https') return null;
    return uri.toString();
  }

  String? get _effectiveCookiesPath =>
      _hasCookies ? _settings.cookiesFilePath : null;

  // ---------------------------------------------------------------------------
  // Analysis & Downloads
  // ---------------------------------------------------------------------------

  Future<VideoInfo> analyzeUrl(String url) async {
    return _bridge.analyzeUrl(
      url.trim(),
      cookiesPath: _effectiveCookiesPath,
    );
  }

  Future<DownloadTask> startDownload(DownloadRequest request) async {
    final normalizedRequest = _applyRequestDefaults(request);
    final task = DownloadTask(
      id: _uuid.v4(),
      request: normalizedRequest,
      status: DownloadStatus.queued,
      progress: 0.0,
      createdAt: DateTime.now().millisecondsSinceEpoch,
    );

    _queue.insert(0, task);
    await _database.upsertTask(task);
    _safeNotifyListeners();

    unawaited(_scheduleQueue());
    return task;
  }

  Future<List<DownloadTask>> startBatchDownload(
    List<DownloadRequest> requests,
  ) async {
    if (requests.isEmpty) return const <DownloadTask>[];

    final baseTimestamp = DateTime.now().millisecondsSinceEpoch;
    final createdTasks = <DownloadTask>[];

    for (var i = 0; i < requests.length; i++) {
      final task = DownloadTask(
        id: _uuid.v4(),
        request: _applyRequestDefaults(requests[i]),
        status: DownloadStatus.queued,
        progress: 0.0,
        createdAt: baseTimestamp + i,
      );
      createdTasks.add(task);
      _queue.insert(0, task);
      await _database.upsertTask(task);
    }

    _safeNotifyListeners();
    unawaited(_scheduleQueue());
    return createdTasks;
  }

  DownloadRequest _applyRequestDefaults(DownloadRequest request) {
    final outputDir = (request.outputDir == null || request.outputDir!.isEmpty)
        ? (_settings.defaultOutputDir.isEmpty
            ? null
            : _settings.defaultOutputDir)
        : request.outputDir;

    return request.copyWith(
      url: request.url.trim(),
      outputDir: outputDir,
    );
  }

  Future<void> pauseDownload(String taskId) async {
    final index = _queue.indexWhere((t) => t.id == taskId);
    if (index == -1) return;

    final existing = _queue[index];
    final wasRunning = _isRunningStatus(existing.status);

    if (wasRunning) {
      try {
        await _bridge.pauseDownload(taskId);
      } catch (_) {}
      _pausedInSession.add(taskId);
    }

    final updated = existing.copyWith(
      status: DownloadStatus.paused,
    );
    _queue[index] = updated;
    await _database.upsertTask(updated);
    _safeNotifyListeners();

    if (wasRunning) {
      unawaited(_scheduleQueue());
    }
  }

  Future<void> resumeDownload(String taskId) async {
    final index = _queue.indexWhere((t) => t.id == taskId);
    if (index == -1) return;

    final existing = _queue[index];
    if (existing.status != DownloadStatus.paused &&
        existing.status != DownloadStatus.failed &&
        existing.status != DownloadStatus.cancelled) {
      return;
    }

    final updated = existing.copyWith(
      status: DownloadStatus.queued,
      clearError: true,
    );
    _queue[index] = updated;
    await _database.upsertTask(updated);
    _safeNotifyListeners();

    unawaited(_scheduleQueue());
  }

  Future<void> cancelDownload(String taskId) async {
    final index = _queue.indexWhere((t) => t.id == taskId);
    if (index == -1) return;

    final existing = _queue[index];
    final wasRunning = _isRunningStatus(existing.status);
    _pausedInSession.remove(taskId);
    _lastPersistedProgress.remove(taskId);

    if (wasRunning || existing.status == DownloadStatus.paused) {
      try {
        await _bridge.cancelDownload(taskId);
      } catch (_) {}
    }

    final updated = existing.copyWith(
      status: DownloadStatus.cancelled,
    );
    _queue[index] = updated;
    await _database.upsertTask(updated);
    _safeNotifyListeners();

    if (wasRunning) {
      unawaited(_scheduleQueue());
    }
  }

  Future<void> retryDownload(String taskId) async {
    final index = _queue.indexWhere((t) => t.id == taskId);
    if (index == -1) return;

    _pausedInSession.remove(taskId);
    _lastPersistedProgress.remove(taskId);

    final existing = _queue[index];
    final updated = DownloadTask(
      id: existing.id,
      request: existing.request,
      status: DownloadStatus.queued,
      progress: 0.0,
      createdAt: existing.createdAt,
    );

    _queue[index] = updated;
    await _database.upsertTask(updated);
    _safeNotifyListeners();

    unawaited(_scheduleQueue());
  }

  Future<void> clearCompleted() async {
    final completedIds = _queue
        .where((t) => t.status == DownloadStatus.completed)
        .map((t) => t.id)
        .toSet();
    if (completedIds.isEmpty) return;

    _queue.removeWhere((t) => completedIds.contains(t.id));
    for (final id in completedIds) {
      _pausedInSession.remove(id);
      _lastPersistedProgress.remove(id);
    }

    await _database.clearCompletedTasks();
    _safeNotifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Queue Scheduler & Progress Handling
  // ---------------------------------------------------------------------------

  bool _isRunningStatus(DownloadStatus status) {
    return status == DownloadStatus.fetching ||
        status == DownloadStatus.downloading ||
        status == DownloadStatus.merging;
  }

  Future<void> _scheduleQueue() async {
    if (_isScheduling || _isDisposed) return;
    _isScheduling = true;

    try {
      if (_settings.wifiOnly && !_isOnWifi) {
        return;
      }

      var runningCount =
          _queue.where((task) => _isRunningStatus(task.status)).length;
      final limit = _settings.maxConcurrentDownloads.clamp(1, 5);

      while (runningCount < limit) {
        final nextTask = _pickNextQueuedTask();
        if (nextTask == null) break;

        final idx = _queue.indexWhere((t) => t.id == nextTask.id);
        if (idx == -1) break;

        final starting = nextTask.copyWith(
          status: DownloadStatus.fetching,
          clearError: true,
        );
        _queue[idx] = starting;
        await _database.upsertTask(starting);
        _safeNotifyListeners();

        runningCount++;
        unawaited(_launchNativeTask(starting));
      }
    } finally {
      _isScheduling = false;
    }
  }

  DownloadTask? _pickNextQueuedTask() {
    DownloadTask? oldest;
    for (final task in _queue) {
      if (task.status != DownloadStatus.queued) continue;
      if (oldest == null || task.createdAt < oldest.createdAt) {
        oldest = task;
      }
    }
    return oldest;
  }

  Future<void> _launchNativeTask(DownloadTask task) async {
    try {
      var started = false;

      if (_pausedInSession.remove(task.id)) {
        try {
          started = await _bridge.resumeDownload(task.id);
        } catch (_) {
          started = false;
        }
      }

      if (!started) {
        started = await _bridge.startDownload(
          taskId: task.id,
          request: task.request,
          useAria2c: _settings.useAria2c,
          sponsorBlock: _settings.sponsorBlock,
          sponsorBlockCategories: _settings.sponsorBlock
              ? _settings.sponsorBlockCategories
              : const <String>[],
          cookiesPath: _effectiveCookiesPath,
          speedLimitKbps: _settings.speedLimitKbps,
          saveToGallery: _settings.saveToGallery,
        );
      }

      if (!started) {
        await _markTaskFailed(task.id, strings.errorDownloadFailed);
      }
    } on NativeBridgeException catch (e) {
      await _markTaskFailed(task.id, e.message);
    } catch (e) {
      await _markTaskFailed(task.id, e.toString());
    }
  }

  Future<void> _markTaskFailed(String taskId, String message) async {
    final idx = _queue.indexWhere((t) => t.id == taskId);
    if (idx == -1) return;

    final existing = _queue[idx];
    if (existing.status == DownloadStatus.cancelled ||
        existing.status == DownloadStatus.completed) {
      return;
    }

    final failed = existing.copyWith(
      status: DownloadStatus.failed,
      error: message,
    );
    _queue[idx] = failed;
    await _database.upsertTask(failed);
    _safeNotifyListeners();

    unawaited(_scheduleQueue());
  }

  void _handleProgressEvent(DownloadProgressEvent event) {
    if (_isDisposed) return;

    final idx = _queue.indexWhere((t) => t.id == event.taskId);
    if (idx == -1) return;

    final existing = _queue[idx];
    final wasCompleted = existing.status == DownloadStatus.completed;
    final statusChanged = existing.status != event.status;
    final isNowCompleted = event.status == DownloadStatus.completed;

    final updated = existing.copyWith(
      status: event.status,
      progress: isNowCompleted ? 100.0 : event.progress,
      speed: event.speed ?? existing.speed,
      eta: event.eta ?? existing.eta,
      downloadedBytes: event.downloadedBytes ?? existing.downloadedBytes,
      totalBytes: event.totalBytes ?? existing.totalBytes,
      filePath: event.filePath ?? existing.filePath,
      error: event.error,
      clearError: event.error == null && event.status != DownloadStatus.failed,
      completedAt: isNowCompleted
          ? (existing.completedAt ?? DateTime.now().millisecondsSinceEpoch)
          : existing.completedAt,
    );

    _queue[idx] = updated;
    _safeNotifyListeners();

    final lastSaved = _lastPersistedProgress[updated.id] ?? -100.0;
    final shouldPersist = statusChanged ||
        event.status.isTerminal ||
        (updated.progress - lastSaved).abs() >= 5.0;

    if (shouldPersist) {
      _lastPersistedProgress[updated.id] = updated.progress;
      unawaited(_database.upsertTask(updated));
    }

    if (isNowCompleted && !wasCompleted) {
      _pausedInSession.remove(updated.id);
      _lastPersistedProgress.remove(updated.id);
      unawaited(_recordCompletedHistory(updated));
    }

    if (event.status.isTerminal || event.status == DownloadStatus.paused) {
      unawaited(_scheduleQueue());
    }
  }

  Future<void> _recordCompletedHistory(DownloadTask task) async {
    final completedAt =
        task.completedAt ?? DateTime.now().millisecondsSinceEpoch;
    final item = HistoryItem(
      id: task.id,
      url: task.request.url,
      title: (task.request.title != null && task.request.title!.isNotEmpty)
          ? task.request.title!
          : task.request.url,
      thumbnail: task.request.thumbnail,
      uploader: task.request.uploader,
      extractor: task.request.extractor,
      mode: task.request.mode,
      format: task.request.format,
      quality: task.request.quality,
      filePath: task.filePath ?? '',
      fileSize: task.totalBytes ?? task.downloadedBytes,
      duration: task.request.duration,
      completedAt: completedAt,
    );

    _history.removeWhere((h) => h.id == item.id);
    _history.insert(0, item);
    await _database.insertHistory(item);
    _safeNotifyListeners();
  }

  // ---------------------------------------------------------------------------
  // History
  // ---------------------------------------------------------------------------

  Future<void> deleteHistoryItem(String id) async {
    _history.removeWhere((item) => item.id == id);
    await _database.deleteHistory(id);
    _safeNotifyListeners();
  }

  Future<void> clearHistory() async {
    _history.clear();
    await _database.clearHistory();
    _safeNotifyListeners();
  }

  List<HistoryItem> filterHistory({
    String query = '',
    DownloadMode? mode,
  }) {
    final normalizedQuery = query.trim().toLowerCase();
    return _history.where((item) {
      if (mode != null && item.mode != mode) {
        return false;
      }
      if (normalizedQuery.isEmpty) {
        return true;
      }
      final titleMatch = item.title.toLowerCase().contains(normalizedQuery);
      final uploaderMatch =
          (item.uploader ?? '').toLowerCase().contains(normalizedQuery);
      final urlMatch = item.url.toLowerCase().contains(normalizedQuery);
      final extractorMatch =
          (item.extractor ?? '').toLowerCase().contains(normalizedQuery);
      return titleMatch || uploaderMatch || urlMatch || extractorMatch;
    }).toList();
  }

  // ---------------------------------------------------------------------------
  // Settings, Engine & Cookies
  // ---------------------------------------------------------------------------

  Future<void> updateSettings(AppSettings updated) async {
    _settings = updated;
    await _settingsService.save(updated);
    _safeNotifyListeners();

    unawaited(_scheduleQueue());
  }

  Future<void> refreshToolStatus() async {
    try {
      _toolStatus = await _bridge.getToolStatus();
    } catch (_) {}
    _safeNotifyListeners();
  }

  Future<UpdateYtDlpResult> updateYtDlp() async {
    if (_isUpdatingYtDlp) {
      return UpdateYtDlpResult(
        success: false,
        message: strings.updatingYtDlp,
      );
    }

    _isUpdatingYtDlp = true;
    _safeNotifyListeners();

    try {
      final result = await _bridge.updateYtDlp();
      if (result.success) {
        await _loadToolStatusSilently();
      }
      return result;
    } on NativeBridgeException catch (e) {
      return UpdateYtDlpResult(
        success: false,
        message: e.message,
      );
    } catch (e) {
      return UpdateYtDlpResult(
        success: false,
        message: e.toString(),
      );
    } finally {
      _isUpdatingYtDlp = false;
      _safeNotifyListeners();
    }
  }

  Future<bool> saveCookies(String netscapeCookiesContent) async {
    try {
      final path = await _bridge.saveCookiesFile(netscapeCookiesContent);
      if (path != null && path.isNotEmpty) {
        _hasCookies = true;
        _settings = _settings.copyWith(cookiesFilePath: path);
        await _settingsService.save(_settings);
        _safeNotifyListeners();
        return true;
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  Future<void> clearCookies() async {
    try {
      await _bridge.clearCookiesFile();
    } catch (_) {}

    _hasCookies = false;
    _settings = _settings.copyWith(clearCookiesFilePath: true);
    await _settingsService.save(_settings);
    _safeNotifyListeners();
  }

  void _safeNotifyListeners() {
    if (!_isDisposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    _progressSub?.cancel();
    _shareIntentSub?.cancel();
    _connectivitySub?.cancel();
    super.dispose();
  }
}
