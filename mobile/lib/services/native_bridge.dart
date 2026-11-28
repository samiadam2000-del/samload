import 'package:flutter/services.dart';

import '../models/models.dart';

/// Exception thrown when a native Android platform channel call fails.
class NativeBridgeException implements Exception {
  const NativeBridgeException({
    required this.code,
    required this.message,
    this.details,
  });

  final String code;
  final String message;
  final dynamic details;

  @override
  String toString() => 'NativeBridgeException($code): $message';
}

/// Real-time download progress & status payload emitted over
/// EventChannel `com.samload.app/progress`.
class DownloadProgressEvent {
  const DownloadProgressEvent({
    required this.taskId,
    required this.status,
    required this.progress,
    this.speed,
    this.eta,
    this.downloadedBytes,
    this.totalBytes,
    this.filePath,
    this.error,
  });

  final String taskId;
  final DownloadStatus status;
  final double progress;
  final String? speed;
  final String? eta;
  final int? downloadedBytes;
  final int? totalBytes;
  final String? filePath;
  final String? error;

  factory DownloadProgressEvent.fromMap(Map<dynamic, dynamic> map) {
    final rawProgress = map['progress'];
    final double parsedProgress = rawProgress is num
        ? rawProgress.toDouble().clamp(0.0, 100.0)
        : (double.tryParse(rawProgress?.toString() ?? '') ?? 0.0)
            .clamp(0.0, 100.0);

    int? parseInt(dynamic v) {
      if (v == null) return null;
      if (v is int) return v;
      if (v is num) return v.toInt();
      return int.tryParse(v.toString());
    }

    return DownloadProgressEvent(
      taskId: (map['taskId'] ?? '').toString(),
      status: DownloadStatus.fromString(map['status']?.toString()),
      progress: parsedProgress,
      speed: map['speed']?.toString(),
      eta: map['eta']?.toString(),
      downloadedBytes: parseInt(map['downloadedBytes']),
      totalBytes: parseInt(map['totalBytes']),
      filePath: map['filePath']?.toString(),
      error: map['error']?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'taskId': taskId,
        'status': status.value,
        'progress': progress,
        if (speed != null) 'speed': speed,
        if (eta != null) 'eta': eta,
        if (downloadedBytes != null) 'downloadedBytes': downloadedBytes,
        if (totalBytes != null) 'totalBytes': totalBytes,
        if (filePath != null) 'filePath': filePath,
        if (error != null) 'error': error,
      };
}

/// Installed Android app version metadata returned by `getAppVersion`.
class AppVersionInfo {
  const AppVersionInfo({
    required this.versionName,
    required this.versionCode,
    required this.abi,
  });

  final String versionName;
  final int versionCode;
  final String abi;

  factory AppVersionInfo.fromMap(Map<dynamic, dynamic> map) {
    final rawCode = map['versionCode'];
    final int parsedCode = rawCode is int
        ? rawCode
        : (rawCode is num
            ? rawCode.toInt()
            : int.tryParse(rawCode?.toString() ?? '') ?? 1);
    return AppVersionInfo(
      versionName: (map['versionName'] ?? '1.0.0').toString(),
      versionCode: parsedCode,
      abi: (map['abi'] ?? 'arm64-v8a').toString(),
    );
  }
}

/// Result returned by native `installApk`.
class InstallApkResult {
  const InstallApkResult({
    required this.started,
    required this.needsPermission,
  });

  final bool started;
  final bool needsPermission;

  factory InstallApkResult.fromMap(Map<dynamic, dynamic> map) {
    return InstallApkResult(
      started: map['started'] == true,
      needsPermission: map['needsPermission'] == true,
    );
  }
}

/// Platform Channel contract between Flutter UI/state and native Android Kotlin
/// (`youtubedl-android`, FFmpeg, aria2c, Foreground Service, Share Intent, Cookies).
class NativeBridge {
  NativeBridge({
    MethodChannel? methodChannel,
    EventChannel? progressChannel,
    EventChannel? shareIntentChannel,
  })  : _methodChannel = methodChannel ?? const MethodChannel(methodChannelName),
        _progressChannel =
            progressChannel ?? const EventChannel(progressChannelName),
        _shareIntentChannel =
            shareIntentChannel ?? const EventChannel(shareIntentChannelName);

  static const String methodChannelName = 'com.samload.app/ytdlp';
  static const String progressChannelName = 'com.samload.app/progress';
  static const String shareIntentChannelName = 'com.samload.app/share_intent';

  static final NativeBridge instance = NativeBridge();

  final MethodChannel _methodChannel;
  final EventChannel _progressChannel;
  final EventChannel _shareIntentChannel;

  Stream<DownloadProgressEvent>? _cachedProgressStream;
  Stream<String>? _cachedShareIntentStream;

  /// Initialize embedded yt-dlp, FFmpeg, and aria2c runtimes on Android.
  Future<bool> initialize() async {
    try {
      final result = await _methodChannel.invokeMethod<bool>('initialize');
      return result ?? false;
    } on PlatformException catch (e) {
      throw _wrapError(e);
    }
  }

  /// Extract video/playlist metadata, formats, and subtitles for [url].
  Future<VideoInfo> analyzeUrl(
    String url, {
    String? cookiesPath,
  }) async {
    try {
      final result = await _methodChannel.invokeMethod<dynamic>(
        'analyzeUrl',
        <String, dynamic>{
          'url': url,
          if (cookiesPath != null && cookiesPath.isNotEmpty)
            'cookiesPath': cookiesPath,
        },
      );
      if (result is Map) {
        return VideoInfo.fromJson(_deepCastMap(result));
      }
      throw const NativeBridgeException(
        code: 'INVALID_RESPONSE',
        message: 'Native analyzeUrl returned an unexpected payload.',
      );
    } on PlatformException catch (e) {
      throw _wrapError(e);
    }
  }

  /// Start a native background download for [taskId] with [request] and options.
  Future<bool> startDownload({
    required String taskId,
    required DownloadRequest request,
    bool useAria2c = true,
    bool sponsorBlock = false,
    List<String> sponsorBlockCategories = const [],
    String? cookiesPath,
    int speedLimitKbps = 0,
    bool saveToGallery = true,
  }) async {
    try {
      final args = <String, dynamic>{
        'taskId': taskId,
        ...request.toJson(),
        'useAria2c': useAria2c,
        'sponsorBlock': sponsorBlock,
        'sponsorBlockCategories': sponsorBlockCategories,
        if (cookiesPath != null && cookiesPath.isNotEmpty)
          'cookiesPath': cookiesPath,
        'speedLimitKbps': speedLimitKbps,
        'saveToGallery': saveToGallery,
      };
      final result = await _methodChannel.invokeMethod<bool>(
        'startDownload',
        args,
      );
      return result ?? false;
    } on PlatformException catch (e) {
      throw _wrapError(e);
    }
  }

  /// Pause an active download by [taskId].
  Future<bool> pauseDownload(String taskId) async {
    try {
      final result = await _methodChannel.invokeMethod<bool>(
        'pauseDownload',
        <String, dynamic>{'taskId': taskId},
      );
      return result ?? false;
    } on PlatformException catch (e) {
      throw _wrapError(e);
    }
  }

  /// Resume a paused download by [taskId].
  Future<bool> resumeDownload(String taskId) async {
    try {
      final result = await _methodChannel.invokeMethod<bool>(
        'resumeDownload',
        <String, dynamic>{'taskId': taskId},
      );
      return result ?? false;
    } on PlatformException catch (e) {
      throw _wrapError(e);
    }
  }

  /// Cancel an active or queued download by [taskId].
  Future<bool> cancelDownload(String taskId) async {
    try {
      final result = await _methodChannel.invokeMethod<bool>(
        'cancelDownload',
        <String, dynamic>{'taskId': taskId},
      );
      return result ?? false;
    } on PlatformException catch (e) {
      throw _wrapError(e);
    }
  }

  /// Inspect embedded yt-dlp, FFmpeg, and aria2c availability & versions.
  Future<ToolStatus> getToolStatus() async {
    try {
      final result = await _methodChannel.invokeMethod<dynamic>('getToolStatus');
      if (result is Map) {
        return ToolStatus.fromJson(_deepCastMap(result));
      }
      return const ToolStatus();
    } on PlatformException catch (e) {
      throw _wrapError(e);
    }
  }

  /// Update embedded yt-dlp binary in-app.
  Future<UpdateYtDlpResult> updateYtDlp() async {
    try {
      final result = await _methodChannel.invokeMethod<dynamic>('updateYtDlp');
      if (result is Map) {
        return UpdateYtDlpResult.fromJson(_deepCastMap(result));
      }
      return const UpdateYtDlpResult(
        success: false,
        message: 'Unexpected response from native updateYtDlp.',
      );
    } on PlatformException catch (e) {
      throw _wrapError(e);
    }
  }

  /// Retrieve the URL that cold-launched the app via Android Share Sheet, if any.
  Future<String?> getInitialSharedUrl() async {
    try {
      final result =
          await _methodChannel.invokeMethod<String>('getInitialSharedUrl');
      if (result == null || result.trim().isEmpty) return null;
      return result.trim();
    } on PlatformException catch (e) {
      throw _wrapError(e);
    }
  }

  /// Persist Netscape-format cookies text to app-private storage and return path.
  Future<String?> saveCookiesFile(String content) async {
    try {
      return await _methodChannel.invokeMethod<String>(
        'saveCookiesFile',
        <String, dynamic>{'content': content},
      );
    } on PlatformException catch (e) {
      throw _wrapError(e);
    }
  }

  /// Delete the saved cookies file from app-private storage.
  Future<bool> clearCookiesFile() async {
    try {
      final result =
          await _methodChannel.invokeMethod<bool>('clearCookiesFile');
      return result ?? false;
    } on PlatformException catch (e) {
      throw _wrapError(e);
    }
  }

  /// Check whether a non-empty cookies file currently exists.
  Future<bool> hasCookiesFile() async {
    try {
      final result = await _methodChannel.invokeMethod<bool>('hasCookiesFile');
      return result ?? false;
    } on PlatformException catch (e) {
      throw _wrapError(e);
    }
  }

  /// Read installed Android app versionName, versionCode, and primary ABI.
  Future<AppVersionInfo> getAppVersion() async {
    try {
      final result = await _methodChannel.invokeMethod<dynamic>('getAppVersion');
      if (result is Map) {
        return AppVersionInfo.fromMap(result);
      }
      return const AppVersionInfo(
        versionName: '1.0.0',
        versionCode: 1,
        abi: 'arm64-v8a',
      );
    } on PlatformException catch (e) {
      throw _wrapError(e);
    }
  }

  /// Launch Android's package installer for the APK at [filePath], or open the
  /// "Install unknown apps" permission screen when required on Android 8+.
  Future<InstallApkResult> installApk(String filePath) async {
    try {
      final result = await _methodChannel.invokeMethod<dynamic>(
        'installApk',
        <String, dynamic>{'filePath': filePath},
      );
      if (result is Map) {
        return InstallApkResult.fromMap(result);
      }
      return const InstallApkResult(started: false, needsPermission: false);
    } on PlatformException catch (e) {
      throw _wrapError(e);
    }
  }

  /// Broadcast stream of real-time download progress/status events.
  Stream<DownloadProgressEvent> get progressStream {
    return _cachedProgressStream ??= _progressChannel
        .receiveBroadcastStream()
        .where((event) => event is Map)
        .map((event) => DownloadProgressEvent.fromMap(event as Map))
        .asBroadcastStream();
  }

  /// Broadcast stream of incoming URLs shared to SamLoad while running.
  Stream<String> get shareIntentStream {
    return _cachedShareIntentStream ??= _shareIntentChannel
        .receiveBroadcastStream()
        .where((event) => event is String && event.trim().isNotEmpty)
        .map((event) => (event as String).trim())
        .asBroadcastStream();
  }

  NativeBridgeException _wrapError(PlatformException e) {
    return NativeBridgeException(
      code: e.code,
      message: e.message ?? 'Native platform error',
      details: e.details,
    );
  }

  static Map<String, dynamic> _deepCastMap(Map<dynamic, dynamic> input) {
    return input.map((key, value) {
      final k = key.toString();
      if (value is Map) {
        return MapEntry(k, _deepCastMap(value));
      }
      if (value is List) {
        return MapEntry(
          k,
          value
              .map((item) => item is Map ? _deepCastMap(item) : item)
              .toList(),
        );
      }
      return MapEntry(k, value);
    });
  }
}
