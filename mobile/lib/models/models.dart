// Shared data models for SamLoad Mobile, matching desktop src/shared/types.ts
// plus Android-specific settings.

enum DownloadMode {
  video('video'),
  audio('audio');

  const DownloadMode(this.value);
  final String value;

  static DownloadMode fromString(String? value) {
    return DownloadMode.values.firstWhere(
      (e) => e.value == value,
      orElse: () => DownloadMode.video,
    );
  }
}

enum VideoFormat {
  mp4('mp4'),
  mkv('mkv'),
  webm('webm');

  const VideoFormat(this.value);
  final String value;

  static VideoFormat fromString(String? value) {
    return VideoFormat.values.firstWhere(
      (e) => e.value == value,
      orElse: () => VideoFormat.mp4,
    );
  }
}

enum AudioFormat {
  mp3('mp3'),
  m4a('m4a'),
  wav('wav');

  const AudioFormat(this.value);
  final String value;

  static AudioFormat fromString(String? value) {
    return AudioFormat.values.firstWhere(
      (e) => e.value == value,
      orElse: () => AudioFormat.mp3,
    );
  }
}

enum AppLanguage {
  ar('ar'),
  en('en');

  const AppLanguage(this.value);
  final String value;

  bool get isRtl => this == AppLanguage.ar;

  static AppLanguage fromString(String? value) {
    return AppLanguage.values.firstWhere(
      (e) => e.value == value,
      orElse: () => AppLanguage.ar,
    );
  }
}

enum AppTheme {
  light('light'),
  dark('dark'),
  system('system');

  const AppTheme(this.value);
  final String value;

  static AppTheme fromString(String? value) {
    return AppTheme.values.firstWhere(
      (e) => e.value == value,
      orElse: () => AppTheme.dark,
    );
  }
}

enum DownloadStatus {
  queued('queued'),
  fetching('fetching'),
  downloading('downloading'),
  merging('merging'),
  paused('paused'),
  completed('completed'),
  failed('failed'),
  cancelled('cancelled');

  const DownloadStatus(this.value);
  final String value;

  bool get isActive =>
      this == DownloadStatus.queued ||
      this == DownloadStatus.fetching ||
      this == DownloadStatus.downloading ||
      this == DownloadStatus.merging;

  bool get isTerminal =>
      this == DownloadStatus.completed ||
      this == DownloadStatus.failed ||
      this == DownloadStatus.cancelled;

  static DownloadStatus fromString(String? value) {
    return DownloadStatus.values.firstWhere(
      (e) => e.value == value,
      orElse: () => DownloadStatus.queued,
    );
  }
}

int? _asInt(dynamic value) {
  if (value == null) return null;
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value);
  return null;
}

double? _asDouble(dynamic value) {
  if (value == null) return null;
  if (value is double) return value;
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value);
  return null;
}

bool _asBool(dynamic value, {bool fallback = false}) {
  if (value == null) return fallback;
  if (value is bool) return value;
  if (value is num) return value != 0;
  if (value is String) {
    final lower = value.toLowerCase();
    if (lower == 'true' || lower == '1') return true;
    if (lower == 'false' || lower == '0') return false;
  }
  return fallback;
}

class FormatOption {
  const FormatOption({
    required this.formatId,
    required this.ext,
    required this.resolution,
    this.height,
    this.width,
    this.fps,
    this.vcodec,
    this.acodec,
    this.abr,
    this.tbr,
    this.filesize,
    this.filesizeApprox,
    this.formatNote,
    required this.hasVideo,
    required this.hasAudio,
  });

  final String formatId;
  final String ext;
  final String resolution;
  final int? height;
  final int? width;
  final double? fps;
  final String? vcodec;
  final String? acodec;
  final double? abr;
  final double? tbr;
  final int? filesize;
  final int? filesizeApprox;
  final String? formatNote;
  final bool hasVideo;
  final bool hasAudio;

  int? get estimatedSize => filesize ?? filesizeApprox;

  factory FormatOption.fromJson(Map<String, dynamic> json) {
    return FormatOption(
      formatId: (json['formatId'] ?? json['format_id'] ?? '').toString(),
      ext: (json['ext'] ?? '').toString(),
      resolution: (json['resolution'] ?? '').toString(),
      height: _asInt(json['height']),
      width: _asInt(json['width']),
      fps: _asDouble(json['fps']),
      vcodec: json['vcodec']?.toString(),
      acodec: json['acodec']?.toString(),
      abr: _asDouble(json['abr']),
      tbr: _asDouble(json['tbr']),
      filesize: _asInt(json['filesize']),
      filesizeApprox: _asInt(json['filesizeApprox'] ?? json['filesize_approx']),
      formatNote: (json['formatNote'] ?? json['format_note'])?.toString(),
      hasVideo: _asBool(json['hasVideo']),
      hasAudio: _asBool(json['hasAudio']),
    );
  }

  Map<String, dynamic> toJson() => {
        'formatId': formatId,
        'ext': ext,
        'resolution': resolution,
        if (height != null) 'height': height,
        if (width != null) 'width': width,
        if (fps != null) 'fps': fps,
        if (vcodec != null) 'vcodec': vcodec,
        if (acodec != null) 'acodec': acodec,
        if (abr != null) 'abr': abr,
        if (tbr != null) 'tbr': tbr,
        if (filesize != null) 'filesize': filesize,
        if (filesizeApprox != null) 'filesizeApprox': filesizeApprox,
        if (formatNote != null) 'formatNote': formatNote,
        'hasVideo': hasVideo,
        'hasAudio': hasAudio,
      };

  FormatOption copyWith({
    String? formatId,
    String? ext,
    String? resolution,
    int? height,
    int? width,
    double? fps,
    String? vcodec,
    String? acodec,
    double? abr,
    double? tbr,
    int? filesize,
    int? filesizeApprox,
    String? formatNote,
    bool? hasVideo,
    bool? hasAudio,
  }) {
    return FormatOption(
      formatId: formatId ?? this.formatId,
      ext: ext ?? this.ext,
      resolution: resolution ?? this.resolution,
      height: height ?? this.height,
      width: width ?? this.width,
      fps: fps ?? this.fps,
      vcodec: vcodec ?? this.vcodec,
      acodec: acodec ?? this.acodec,
      abr: abr ?? this.abr,
      tbr: tbr ?? this.tbr,
      filesize: filesize ?? this.filesize,
      filesizeApprox: filesizeApprox ?? this.filesizeApprox,
      formatNote: formatNote ?? this.formatNote,
      hasVideo: hasVideo ?? this.hasVideo,
      hasAudio: hasAudio ?? this.hasAudio,
    );
  }
}

class SubtitleTrack {
  const SubtitleTrack({
    required this.lang,
    required this.name,
    this.ext,
    required this.isAuto,
  });

  final String lang;
  final String name;
  final String? ext;
  final bool isAuto;

  factory SubtitleTrack.fromJson(Map<String, dynamic> json) {
    return SubtitleTrack(
      lang: (json['lang'] ?? '').toString(),
      name: (json['name'] ?? json['lang'] ?? '').toString(),
      ext: json['ext']?.toString(),
      isAuto: _asBool(json['isAuto']),
    );
  }

  Map<String, dynamic> toJson() => {
        'lang': lang,
        'name': name,
        if (ext != null) 'ext': ext,
        'isAuto': isAuto,
      };

  SubtitleTrack copyWith({
    String? lang,
    String? name,
    String? ext,
    bool? isAuto,
  }) {
    return SubtitleTrack(
      lang: lang ?? this.lang,
      name: name ?? this.name,
      ext: ext ?? this.ext,
      isAuto: isAuto ?? this.isAuto,
    );
  }
}

class PlaylistEntry {
  const PlaylistEntry({
    required this.index,
    required this.id,
    required this.title,
    required this.url,
    this.duration,
    this.thumbnail,
    this.uploader,
  });

  final int index;
  final String id;
  final String title;
  final String url;
  final int? duration;
  final String? thumbnail;
  final String? uploader;

  factory PlaylistEntry.fromJson(Map<String, dynamic> json) {
    return PlaylistEntry(
      index: _asInt(json['index']) ?? 0,
      id: (json['id'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      url: (json['url'] ?? '').toString(),
      duration: _asInt(json['duration']),
      thumbnail: json['thumbnail']?.toString(),
      uploader: json['uploader']?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'index': index,
        'id': id,
        'title': title,
        'url': url,
        if (duration != null) 'duration': duration,
        if (thumbnail != null) 'thumbnail': thumbnail,
        if (uploader != null) 'uploader': uploader,
      };

  PlaylistEntry copyWith({
    int? index,
    String? id,
    String? title,
    String? url,
    int? duration,
    String? thumbnail,
    String? uploader,
  }) {
    return PlaylistEntry(
      index: index ?? this.index,
      id: id ?? this.id,
      title: title ?? this.title,
      url: url ?? this.url,
      duration: duration ?? this.duration,
      thumbnail: thumbnail ?? this.thumbnail,
      uploader: uploader ?? this.uploader,
    );
  }
}

class VideoInfo {
  const VideoInfo({
    required this.id,
    required this.url,
    this.webpageUrl,
    required this.title,
    this.uploader,
    this.channel,
    this.duration,
    this.thumbnail,
    this.extractor,
    this.extractorKey,
    this.uploadDate,
    this.viewCount,
    this.description,
    this.isLive = false,
    this.isPlaylist = false,
    this.playlistCount,
    this.playlistTitle,
    this.entries = const [],
    this.formats = const [],
    this.subtitles = const [],
    this.availableHeights = const [],
  });

  final String id;
  final String url;
  final String? webpageUrl;
  final String title;
  final String? uploader;
  final String? channel;
  final int? duration;
  final String? thumbnail;
  final String? extractor;
  final String? extractorKey;
  final String? uploadDate;
  final int? viewCount;
  final String? description;
  final bool isLive;
  final bool isPlaylist;
  final int? playlistCount;
  final String? playlistTitle;
  final List<PlaylistEntry> entries;
  final List<FormatOption> formats;
  final List<SubtitleTrack> subtitles;
  final List<int> availableHeights;

  factory VideoInfo.fromJson(Map<String, dynamic> json) {
    final rawEntries = json['entries'];
    final rawFormats = json['formats'];
    final rawSubtitles = json['subtitles'];
    final rawHeights = json['availableHeights'];

    return VideoInfo(
      id: (json['id'] ?? '').toString(),
      url: (json['url'] ?? json['webpageUrl'] ?? json['webpage_url'] ?? '')
          .toString(),
      webpageUrl: (json['webpageUrl'] ?? json['webpage_url'])?.toString(),
      title: (json['title'] ?? '').toString(),
      uploader: json['uploader']?.toString(),
      channel: json['channel']?.toString(),
      duration: _asInt(json['duration']),
      thumbnail: json['thumbnail']?.toString(),
      extractor: json['extractor']?.toString(),
      extractorKey: (json['extractorKey'] ?? json['extractor_key'])?.toString(),
      uploadDate: (json['uploadDate'] ?? json['upload_date'])?.toString(),
      viewCount: _asInt(json['viewCount'] ?? json['view_count']),
      description: json['description']?.toString(),
      isLive: _asBool(json['isLive'] ?? json['is_live']),
      isPlaylist: _asBool(json['isPlaylist']),
      playlistCount: _asInt(json['playlistCount'] ?? json['playlist_count']),
      playlistTitle:
          (json['playlistTitle'] ?? json['playlist_title'])?.toString(),
      entries: rawEntries is List
          ? rawEntries
              .whereType<Map>()
              .map((e) => PlaylistEntry.fromJson(Map<String, dynamic>.from(e)))
              .toList()
          : const [],
      formats: rawFormats is List
          ? rawFormats
              .whereType<Map>()
              .map((e) => FormatOption.fromJson(Map<String, dynamic>.from(e)))
              .toList()
          : const [],
      subtitles: rawSubtitles is List
          ? rawSubtitles
              .whereType<Map>()
              .map((e) => SubtitleTrack.fromJson(Map<String, dynamic>.from(e)))
              .toList()
          : const [],
      availableHeights: rawHeights is List
          ? rawHeights.map(_asInt).whereType<int>().toList()
          : const [],
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'url': url,
        if (webpageUrl != null) 'webpageUrl': webpageUrl,
        'title': title,
        if (uploader != null) 'uploader': uploader,
        if (channel != null) 'channel': channel,
        if (duration != null) 'duration': duration,
        if (thumbnail != null) 'thumbnail': thumbnail,
        if (extractor != null) 'extractor': extractor,
        if (extractorKey != null) 'extractorKey': extractorKey,
        if (uploadDate != null) 'uploadDate': uploadDate,
        if (viewCount != null) 'viewCount': viewCount,
        if (description != null) 'description': description,
        'isLive': isLive,
        'isPlaylist': isPlaylist,
        if (playlistCount != null) 'playlistCount': playlistCount,
        if (playlistTitle != null) 'playlistTitle': playlistTitle,
        'entries': entries.map((e) => e.toJson()).toList(),
        'formats': formats.map((e) => e.toJson()).toList(),
        'subtitles': subtitles.map((e) => e.toJson()).toList(),
        'availableHeights': availableHeights,
      };

  VideoInfo copyWith({
    String? id,
    String? url,
    String? webpageUrl,
    String? title,
    String? uploader,
    String? channel,
    int? duration,
    String? thumbnail,
    String? extractor,
    String? extractorKey,
    String? uploadDate,
    int? viewCount,
    String? description,
    bool? isLive,
    bool? isPlaylist,
    int? playlistCount,
    String? playlistTitle,
    List<PlaylistEntry>? entries,
    List<FormatOption>? formats,
    List<SubtitleTrack>? subtitles,
    List<int>? availableHeights,
  }) {
    return VideoInfo(
      id: id ?? this.id,
      url: url ?? this.url,
      webpageUrl: webpageUrl ?? this.webpageUrl,
      title: title ?? this.title,
      uploader: uploader ?? this.uploader,
      channel: channel ?? this.channel,
      duration: duration ?? this.duration,
      thumbnail: thumbnail ?? this.thumbnail,
      extractor: extractor ?? this.extractor,
      extractorKey: extractorKey ?? this.extractorKey,
      uploadDate: uploadDate ?? this.uploadDate,
      viewCount: viewCount ?? this.viewCount,
      description: description ?? this.description,
      isLive: isLive ?? this.isLive,
      isPlaylist: isPlaylist ?? this.isPlaylist,
      playlistCount: playlistCount ?? this.playlistCount,
      playlistTitle: playlistTitle ?? this.playlistTitle,
      entries: entries ?? this.entries,
      formats: formats ?? this.formats,
      subtitles: subtitles ?? this.subtitles,
      availableHeights: availableHeights ?? this.availableHeights,
    );
  }
}

class DownloadRequest {
  const DownloadRequest({
    required this.url,
    required this.mode,
    required this.quality,
    required this.format,
    this.outputDir,
    this.embedThumbnail = true,
    this.embedMetadata = true,
    this.subtitleLang,
    this.embedSubtitles = false,
    this.clipStart,
    this.clipEnd,
    this.playlistItems,
    this.title,
    this.thumbnail,
    this.uploader,
    this.duration,
    this.extractor,
  });

  final String url;
  final DownloadMode mode;
  final String quality;
  final String format;
  final String? outputDir;
  final bool embedThumbnail;
  final bool embedMetadata;
  final String? subtitleLang;
  final bool embedSubtitles;
  final String? clipStart;
  final String? clipEnd;
  final String? playlistItems;
  final String? title;
  final String? thumbnail;
  final String? uploader;
  final int? duration;
  final String? extractor;

  factory DownloadRequest.fromJson(Map<String, dynamic> json) {
    return DownloadRequest(
      url: (json['url'] ?? '').toString(),
      mode: DownloadMode.fromString(json['mode']?.toString()),
      quality: (json['quality'] ?? 'best').toString(),
      format: (json['format'] ?? 'mp4').toString(),
      outputDir: json['outputDir']?.toString(),
      embedThumbnail: _asBool(json['embedThumbnail'], fallback: true),
      embedMetadata: _asBool(json['embedMetadata'], fallback: true),
      subtitleLang: json['subtitleLang']?.toString(),
      embedSubtitles: _asBool(json['embedSubtitles']),
      clipStart: json['clipStart']?.toString(),
      clipEnd: json['clipEnd']?.toString(),
      playlistItems: json['playlistItems']?.toString(),
      title: json['title']?.toString(),
      thumbnail: json['thumbnail']?.toString(),
      uploader: json['uploader']?.toString(),
      duration: _asInt(json['duration']),
      extractor: json['extractor']?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'url': url,
        'mode': mode.value,
        'quality': quality,
        'format': format,
        if (outputDir != null) 'outputDir': outputDir,
        'embedThumbnail': embedThumbnail,
        'embedMetadata': embedMetadata,
        if (subtitleLang != null) 'subtitleLang': subtitleLang,
        'embedSubtitles': embedSubtitles,
        if (clipStart != null) 'clipStart': clipStart,
        if (clipEnd != null) 'clipEnd': clipEnd,
        if (playlistItems != null) 'playlistItems': playlistItems,
        if (title != null) 'title': title,
        if (thumbnail != null) 'thumbnail': thumbnail,
        if (uploader != null) 'uploader': uploader,
        if (duration != null) 'duration': duration,
        if (extractor != null) 'extractor': extractor,
      };

  DownloadRequest copyWith({
    String? url,
    DownloadMode? mode,
    String? quality,
    String? format,
    String? outputDir,
    bool? embedThumbnail,
    bool? embedMetadata,
    String? subtitleLang,
    bool? embedSubtitles,
    String? clipStart,
    String? clipEnd,
    String? playlistItems,
    String? title,
    String? thumbnail,
    String? uploader,
    int? duration,
    String? extractor,
  }) {
    return DownloadRequest(
      url: url ?? this.url,
      mode: mode ?? this.mode,
      quality: quality ?? this.quality,
      format: format ?? this.format,
      outputDir: outputDir ?? this.outputDir,
      embedThumbnail: embedThumbnail ?? this.embedThumbnail,
      embedMetadata: embedMetadata ?? this.embedMetadata,
      subtitleLang: subtitleLang ?? this.subtitleLang,
      embedSubtitles: embedSubtitles ?? this.embedSubtitles,
      clipStart: clipStart ?? this.clipStart,
      clipEnd: clipEnd ?? this.clipEnd,
      playlistItems: playlistItems ?? this.playlistItems,
      title: title ?? this.title,
      thumbnail: thumbnail ?? this.thumbnail,
      uploader: uploader ?? this.uploader,
      duration: duration ?? this.duration,
      extractor: extractor ?? this.extractor,
    );
  }
}

class DownloadTask {
  const DownloadTask({
    required this.id,
    required this.request,
    required this.status,
    this.progress = 0.0,
    this.speed,
    this.downloadedBytes,
    this.totalBytes,
    this.eta,
    this.filePath,
    this.error,
    required this.createdAt,
    this.completedAt,
  });

  final String id;
  final DownloadRequest request;
  final DownloadStatus status;
  final double progress;
  final String? speed;
  final int? downloadedBytes;
  final int? totalBytes;
  final String? eta;
  final String? filePath;
  final String? error;
  final int createdAt;
  final int? completedAt;

  factory DownloadTask.fromJson(Map<String, dynamic> json) {
    final reqMap = json['request'] is Map
        ? Map<String, dynamic>.from(json['request'] as Map)
        : <String, dynamic>{};

    return DownloadTask(
      id: (json['id'] ?? '').toString(),
      request: DownloadRequest.fromJson(reqMap),
      status: DownloadStatus.fromString(json['status']?.toString()),
      progress: (_asDouble(json['progress']) ?? 0.0).clamp(0.0, 100.0),
      speed: json['speed']?.toString(),
      downloadedBytes: _asInt(json['downloadedBytes']),
      totalBytes: _asInt(json['totalBytes']),
      eta: json['eta']?.toString(),
      filePath: json['filePath']?.toString(),
      error: json['error']?.toString(),
      createdAt:
          _asInt(json['createdAt']) ?? DateTime.now().millisecondsSinceEpoch,
      completedAt: _asInt(json['completedAt']),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'request': request.toJson(),
        'status': status.value,
        'progress': progress,
        if (speed != null) 'speed': speed,
        if (downloadedBytes != null) 'downloadedBytes': downloadedBytes,
        if (totalBytes != null) 'totalBytes': totalBytes,
        if (eta != null) 'eta': eta,
        if (filePath != null) 'filePath': filePath,
        if (error != null) 'error': error,
        'createdAt': createdAt,
        if (completedAt != null) 'completedAt': completedAt,
      };

  DownloadTask copyWith({
    String? id,
    DownloadRequest? request,
    DownloadStatus? status,
    double? progress,
    String? speed,
    int? downloadedBytes,
    int? totalBytes,
    String? eta,
    String? filePath,
    String? error,
    bool clearError = false,
    int? createdAt,
    int? completedAt,
  }) {
    return DownloadTask(
      id: id ?? this.id,
      request: request ?? this.request,
      status: status ?? this.status,
      progress: progress ?? this.progress,
      speed: speed ?? this.speed,
      downloadedBytes: downloadedBytes ?? this.downloadedBytes,
      totalBytes: totalBytes ?? this.totalBytes,
      eta: eta ?? this.eta,
      filePath: filePath ?? this.filePath,
      error: clearError ? null : (error ?? this.error),
      createdAt: createdAt ?? this.createdAt,
      completedAt: completedAt ?? this.completedAt,
    );
  }
}

class HistoryItem {
  const HistoryItem({
    required this.id,
    required this.url,
    required this.title,
    this.thumbnail,
    this.uploader,
    this.extractor,
    required this.mode,
    required this.format,
    required this.quality,
    required this.filePath,
    this.fileSize,
    this.duration,
    required this.completedAt,
  });

  final String id;
  final String url;
  final String title;
  final String? thumbnail;
  final String? uploader;
  final String? extractor;
  final DownloadMode mode;
  final String format;
  final String quality;
  final String filePath;
  final int? fileSize;
  final int? duration;
  final int completedAt;

  factory HistoryItem.fromJson(Map<String, dynamic> json) {
    return HistoryItem(
      id: (json['id'] ?? '').toString(),
      url: (json['url'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      thumbnail: json['thumbnail']?.toString(),
      uploader: json['uploader']?.toString(),
      extractor: json['extractor']?.toString(),
      mode: DownloadMode.fromString(json['mode']?.toString()),
      format: (json['format'] ?? 'mp4').toString(),
      quality: (json['quality'] ?? 'best').toString(),
      filePath: (json['filePath'] ?? '').toString(),
      fileSize: _asInt(json['fileSize']),
      duration: _asInt(json['duration']),
      completedAt:
          _asInt(json['completedAt']) ?? DateTime.now().millisecondsSinceEpoch,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'url': url,
        'title': title,
        if (thumbnail != null) 'thumbnail': thumbnail,
        if (uploader != null) 'uploader': uploader,
        if (extractor != null) 'extractor': extractor,
        'mode': mode.value,
        'format': format,
        'quality': quality,
        'filePath': filePath,
        if (fileSize != null) 'fileSize': fileSize,
        if (duration != null) 'duration': duration,
        'completedAt': completedAt,
      };

  HistoryItem copyWith({
    String? id,
    String? url,
    String? title,
    String? thumbnail,
    String? uploader,
    String? extractor,
    DownloadMode? mode,
    String? format,
    String? quality,
    String? filePath,
    int? fileSize,
    int? duration,
    int? completedAt,
  }) {
    return HistoryItem(
      id: id ?? this.id,
      url: url ?? this.url,
      title: title ?? this.title,
      thumbnail: thumbnail ?? this.thumbnail,
      uploader: uploader ?? this.uploader,
      extractor: extractor ?? this.extractor,
      mode: mode ?? this.mode,
      format: format ?? this.format,
      quality: quality ?? this.quality,
      filePath: filePath ?? this.filePath,
      fileSize: fileSize ?? this.fileSize,
      duration: duration ?? this.duration,
      completedAt: completedAt ?? this.completedAt,
    );
  }
}

class AppSettings {
  const AppSettings({
    this.defaultOutputDir = '',
    this.language = AppLanguage.ar,
    this.theme = AppTheme.dark,
    this.maxConcurrentDownloads = 2,
    this.speedLimitKbps = 0,
    this.clipboardMonitor = true,
    this.defaultMode = DownloadMode.video,
    this.defaultVideoFormat = VideoFormat.mp4,
    this.defaultAudioFormat = AudioFormat.mp3,
    this.defaultQuality = 'best',
    this.embedThumbnail = true,
    this.embedMetadata = true,
    // Android-specific settings
    this.wifiOnly = false,
    this.useAria2c = true,
    this.sponsorBlock = false,
    this.sponsorBlockCategories = defaultSponsorBlockCategories,
    this.cookiesFilePath,
    this.autoUpdateYtDlp = true,
    this.saveToGallery = true,
  });

  static const List<String> defaultSponsorBlockCategories = [
    'sponsor',
    'selfpromo',
    'interaction',
  ];

  final String defaultOutputDir;
  final AppLanguage language;
  final AppTheme theme;
  final int maxConcurrentDownloads;
  final int speedLimitKbps;
  final bool clipboardMonitor;
  final DownloadMode defaultMode;
  final VideoFormat defaultVideoFormat;
  final AudioFormat defaultAudioFormat;
  final String defaultQuality;
  final bool embedThumbnail;
  final bool embedMetadata;

  // Android-specific
  final bool wifiOnly;
  final bool useAria2c;
  final bool sponsorBlock;
  final List<String> sponsorBlockCategories;
  final String? cookiesFilePath;
  final bool autoUpdateYtDlp;
  final bool saveToGallery;

  factory AppSettings.defaults() => const AppSettings();

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    final rawCategories = json['sponsorBlockCategories'];
    return AppSettings(
      defaultOutputDir: (json['defaultOutputDir'] ?? '').toString(),
      language: AppLanguage.fromString(json['language']?.toString()),
      theme: AppTheme.fromString(json['theme']?.toString()),
      maxConcurrentDownloads:
          (_asInt(json['maxConcurrentDownloads']) ?? 2).clamp(1, 5),
      speedLimitKbps: (_asInt(json['speedLimitKbps']) ?? 0).clamp(0, 1000000),
      clipboardMonitor: _asBool(json['clipboardMonitor'], fallback: true),
      defaultMode: DownloadMode.fromString(json['defaultMode']?.toString()),
      defaultVideoFormat:
          VideoFormat.fromString(json['defaultVideoFormat']?.toString()),
      defaultAudioFormat:
          AudioFormat.fromString(json['defaultAudioFormat']?.toString()),
      defaultQuality: (json['defaultQuality'] ?? 'best').toString(),
      embedThumbnail: _asBool(json['embedThumbnail'], fallback: true),
      embedMetadata: _asBool(json['embedMetadata'], fallback: true),
      wifiOnly: _asBool(json['wifiOnly']),
      useAria2c: _asBool(json['useAria2c'], fallback: true),
      sponsorBlock: _asBool(json['sponsorBlock']),
      sponsorBlockCategories: rawCategories is List
          ? rawCategories.map((e) => e.toString()).toList()
          : defaultSponsorBlockCategories,
      cookiesFilePath: json['cookiesFilePath']?.toString(),
      autoUpdateYtDlp: _asBool(json['autoUpdateYtDlp'], fallback: true),
      saveToGallery: _asBool(json['saveToGallery'], fallback: true),
    );
  }

  Map<String, dynamic> toJson() => {
        'defaultOutputDir': defaultOutputDir,
        'language': language.value,
        'theme': theme.value,
        'maxConcurrentDownloads': maxConcurrentDownloads,
        'speedLimitKbps': speedLimitKbps,
        'clipboardMonitor': clipboardMonitor,
        'defaultMode': defaultMode.value,
        'defaultVideoFormat': defaultVideoFormat.value,
        'defaultAudioFormat': defaultAudioFormat.value,
        'defaultQuality': defaultQuality,
        'embedThumbnail': embedThumbnail,
        'embedMetadata': embedMetadata,
        'wifiOnly': wifiOnly,
        'useAria2c': useAria2c,
        'sponsorBlock': sponsorBlock,
        'sponsorBlockCategories': sponsorBlockCategories,
        if (cookiesFilePath != null) 'cookiesFilePath': cookiesFilePath,
        'autoUpdateYtDlp': autoUpdateYtDlp,
        'saveToGallery': saveToGallery,
      };

  AppSettings copyWith({
    String? defaultOutputDir,
    AppLanguage? language,
    AppTheme? theme,
    int? maxConcurrentDownloads,
    int? speedLimitKbps,
    bool? clipboardMonitor,
    DownloadMode? defaultMode,
    VideoFormat? defaultVideoFormat,
    AudioFormat? defaultAudioFormat,
    String? defaultQuality,
    bool? embedThumbnail,
    bool? embedMetadata,
    bool? wifiOnly,
    bool? useAria2c,
    bool? sponsorBlock,
    List<String>? sponsorBlockCategories,
    String? cookiesFilePath,
    bool clearCookiesFilePath = false,
    bool? autoUpdateYtDlp,
    bool? saveToGallery,
  }) {
    return AppSettings(
      defaultOutputDir: defaultOutputDir ?? this.defaultOutputDir,
      language: language ?? this.language,
      theme: theme ?? this.theme,
      maxConcurrentDownloads:
          maxConcurrentDownloads ?? this.maxConcurrentDownloads,
      speedLimitKbps: speedLimitKbps ?? this.speedLimitKbps,
      clipboardMonitor: clipboardMonitor ?? this.clipboardMonitor,
      defaultMode: defaultMode ?? this.defaultMode,
      defaultVideoFormat: defaultVideoFormat ?? this.defaultVideoFormat,
      defaultAudioFormat: defaultAudioFormat ?? this.defaultAudioFormat,
      defaultQuality: defaultQuality ?? this.defaultQuality,
      embedThumbnail: embedThumbnail ?? this.embedThumbnail,
      embedMetadata: embedMetadata ?? this.embedMetadata,
      wifiOnly: wifiOnly ?? this.wifiOnly,
      useAria2c: useAria2c ?? this.useAria2c,
      sponsorBlock: sponsorBlock ?? this.sponsorBlock,
      sponsorBlockCategories:
          sponsorBlockCategories ?? this.sponsorBlockCategories,
      cookiesFilePath: clearCookiesFilePath
          ? null
          : (cookiesFilePath ?? this.cookiesFilePath),
      autoUpdateYtDlp: autoUpdateYtDlp ?? this.autoUpdateYtDlp,
      saveToGallery: saveToGallery ?? this.saveToGallery,
    );
  }
}

class ToolStatus {
  const ToolStatus({
    this.ytDlpVersion,
    this.ffmpegVersion,
    this.ytDlpFound = false,
    this.ffmpegFound = false,
    this.aria2cFound = false,
    this.ytDlpPath,
    this.ffmpegPath,
  });

  final String? ytDlpVersion;
  final String? ffmpegVersion;
  final bool ytDlpFound;
  final bool ffmpegFound;
  final bool aria2cFound;
  final String? ytDlpPath;
  final String? ffmpegPath;

  factory ToolStatus.fromJson(Map<String, dynamic> json) {
    return ToolStatus(
      ytDlpVersion: json['ytDlpVersion']?.toString(),
      ffmpegVersion: json['ffmpegVersion']?.toString(),
      ytDlpFound: _asBool(json['ytDlpFound']),
      ffmpegFound: _asBool(json['ffmpegFound']),
      aria2cFound: _asBool(json['aria2cFound']),
      ytDlpPath: json['ytDlpPath']?.toString(),
      ffmpegPath: json['ffmpegPath']?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        if (ytDlpVersion != null) 'ytDlpVersion': ytDlpVersion,
        if (ffmpegVersion != null) 'ffmpegVersion': ffmpegVersion,
        'ytDlpFound': ytDlpFound,
        'ffmpegFound': ffmpegFound,
        'aria2cFound': aria2cFound,
        if (ytDlpPath != null) 'ytDlpPath': ytDlpPath,
        if (ffmpegPath != null) 'ffmpegPath': ffmpegPath,
      };

  ToolStatus copyWith({
    String? ytDlpVersion,
    String? ffmpegVersion,
    bool? ytDlpFound,
    bool? ffmpegFound,
    bool? aria2cFound,
    String? ytDlpPath,
    String? ffmpegPath,
  }) {
    return ToolStatus(
      ytDlpVersion: ytDlpVersion ?? this.ytDlpVersion,
      ffmpegVersion: ffmpegVersion ?? this.ffmpegVersion,
      ytDlpFound: ytDlpFound ?? this.ytDlpFound,
      ffmpegFound: ffmpegFound ?? this.ffmpegFound,
      aria2cFound: aria2cFound ?? this.aria2cFound,
      ytDlpPath: ytDlpPath ?? this.ytDlpPath,
      ffmpegPath: ffmpegPath ?? this.ffmpegPath,
    );
  }
}

class UpdateYtDlpResult {
  const UpdateYtDlpResult({
    required this.success,
    required this.message,
    this.version,
  });

  final bool success;
  final String message;
  final String? version;

  factory UpdateYtDlpResult.fromJson(Map<String, dynamic> json) {
    return UpdateYtDlpResult(
      success: _asBool(json['success']),
      message: (json['message'] ?? '').toString(),
      version: json['version']?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'success': success,
        'message': message,
        if (version != null) 'version': version,
      };

  UpdateYtDlpResult copyWith({
    bool? success,
    String? message,
    String? version,
  }) {
    return UpdateYtDlpResult(
      success: success ?? this.success,
      message: message ?? this.message,
      version: version ?? this.version,
    );
  }
}
