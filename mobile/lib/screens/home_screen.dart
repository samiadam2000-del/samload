import 'dart:ui';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/app_strings.dart';
import '../models/models.dart';
import '../state/app_controller.dart';
import '../theme/liquid_glass_theme.dart';
import '../widgets/format_utils.dart';

/// Home screen: Brand header, Smart Clipboard banner, URL input + Analyze,
/// Batch URLs sheet, full Analyzed Video/Playlist preview card with Video/Audio
/// toggle, quality/format chips, expandable Advanced Options (Clip, Subtitles,
/// Embed Thumbnail/Metadata), and Playlist multi-select.
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.controller,
    this.onNavigateToQueue,
    this.onNavigateToHistory,
    this.externalUrlNotifier,
  });

  final AppController controller;
  final VoidCallback? onNavigateToQueue;
  final VoidCallback? onNavigateToHistory;
  final ValueNotifier<String?>? externalUrlNotifier;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final TextEditingController _urlController = TextEditingController();
  final TextEditingController _clipStartController = TextEditingController();
  final TextEditingController _clipEndController = TextEditingController();

  VideoInfo? _videoInfo;
  bool _isAnalyzing = false;
  bool _isStartingDownload = false;
  String? _analyzeError;

  late DownloadMode _mode;
  late String _quality;
  late String _format;
  late bool _embedThumbnail;
  late bool _embedMetadata;

  bool _showAdvanced = false;
  bool _clipEnabled = false;
  String? _subtitleLang; // null = none, 'all' = all, or track.lang
  bool _embedSubtitles = false;

  Set<int> _selectedPlaylistIndices = {};

  @override
  void initState() {
    super.initState();
    _syncDefaultsFromSettings();
    widget.externalUrlNotifier?.addListener(_onExternalUrl);
  }

  @override
  void dispose() {
    widget.externalUrlNotifier?.removeListener(_onExternalUrl);
    _urlController.dispose();
    _clipStartController.dispose();
    _clipEndController.dispose();
    super.dispose();
  }

  void _syncDefaultsFromSettings() {
    final s = widget.controller.settings;
    _mode = s.defaultMode;
    _quality = s.defaultQuality;
    _format = _mode == DownloadMode.video
        ? s.defaultVideoFormat.value
        : s.defaultAudioFormat.value;
    _embedThumbnail = s.embedThumbnail;
    _embedMetadata = s.embedMetadata;
  }

  void _onExternalUrl() {
    final url = widget.externalUrlNotifier?.value;
    if (url != null && url.trim().isNotEmpty) {
      widget.externalUrlNotifier!.value = null;
      _urlController.text = url.trim();
      _analyzeUrl(url.trim());
    }
  }

  bool _isValidHttpUrl(String value) {
    final uri = Uri.tryParse(value.trim());
    return uri != null &&
        (uri.scheme == 'http' || uri.scheme == 'https') &&
        uri.host.isNotEmpty;
  }

  Future<void> _pasteFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim() ?? '';
    if (text.isEmpty) {
      if (mounted) {
        FormatUtils.showLiquidSnackBar(
          context,
          widget.controller.strings.errorClipboardEmpty,
          isError: true,
        );
      }
      return;
    }
    setState(() {
      _urlController.text = text;
      _analyzeError = null;
    });
  }

  Future<void> _analyzeUrl([String? overrideUrl]) async {
    final raw = (overrideUrl ?? _urlController.text).trim();
    if (!_isValidHttpUrl(raw)) {
      setState(() => _analyzeError = widget.controller.strings.errorInvalidUrl);
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _isAnalyzing = true;
      _analyzeError = null;
    });

    try {
      final info = await widget.controller.analyzeUrl(raw);
      if (!mounted) return;
      _syncDefaultsFromSettings();
      setState(() {
        _videoInfo = info;
        _isAnalyzing = false;
        _subtitleLang = null;
        _embedSubtitles = false;
        _clipEnabled = false;
        _clipStartController.clear();
        _clipEndController.clear();
        if (info.isPlaylist && info.entries.isNotEmpty) {
          _selectedPlaylistIndices =
              info.entries.map((e) => e.index).toSet();
        } else {
          _selectedPlaylistIndices = {};
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isAnalyzing = false;
        _analyzeError = widget.controller.strings.errorAnalyzeFailed;
      });
    }
  }

  void _setMode(DownloadMode mode) {
    if (_mode == mode) return;
    final s = widget.controller.settings;
    setState(() {
      _mode = mode;
      _format = mode == DownloadMode.video
          ? s.defaultVideoFormat.value
          : s.defaultAudioFormat.value;
    });
  }

  List<String> get _qualityOptions {
    final heights = _videoInfo?.availableHeights ?? const [];
    if (heights.isEmpty) {
      return const ['best', '2160p', '1080p', '720p', '480p', '360p'];
    }
    final sorted = List<int>.from(heights)..sort((a, b) => b.compareTo(a));
    return ['best', ...sorted.map((h) => '${h}p')];
  }

  List<String> get _formatOptions {
    if (_mode == DownloadMode.audio) {
      return AudioFormat.values.map((e) => e.value).toList();
    }
    return VideoFormat.values.map((e) => e.value).toList();
  }

  Future<void> _startDownload() async {
    final info = _videoInfo;
    if (info == null || _isStartingDownload) return;
    final strings = widget.controller.strings;

    String? clipStart;
    String? clipEnd;
    if (_clipEnabled) {
      final startRaw = _clipStartController.text.trim();
      final endRaw = _clipEndController.text.trim();
      final startSec = FormatUtils.parseTimeToSeconds(startRaw);
      final endSec = FormatUtils.parseTimeToSeconds(endRaw);
      if (startSec == null || endSec == null || endSec <= startSec) {
        FormatUtils.showLiquidSnackBar(
          context,
          strings.clipInvalidRange,
          isError: true,
        );
        return;
      }
      clipStart = startRaw;
      clipEnd = endRaw;
    }

    setState(() => _isStartingDownload = true);
    try {
      if (info.isPlaylist && info.entries.isNotEmpty) {
        final selectedEntries = info.entries
            .where((e) => _selectedPlaylistIndices.contains(e.index))
            .toList();
        if (selectedEntries.isEmpty) {
          setState(() => _isStartingDownload = false);
          FormatUtils.showLiquidSnackBar(
            context,
            strings.noItemsSelected,
            isError: true,
          );
          return;
        }
        final requests = selectedEntries
            .map(
              (entry) => DownloadRequest(
                url: entry.url,
                mode: _mode,
                quality: _mode == DownloadMode.audio ? 'best' : _quality,
                format: _format,
                embedThumbnail: _embedThumbnail,
                embedMetadata: _embedMetadata,
                subtitleLang: _subtitleLang,
                embedSubtitles: _subtitleLang != null && _embedSubtitles,
                title: entry.title,
                thumbnail: entry.thumbnail ?? info.thumbnail,
                uploader: entry.uploader ?? info.uploader ?? info.channel,
                duration: entry.duration,
                extractor: info.extractorKey ?? info.extractor,
              ),
            )
            .toList();
        await widget.controller.startBatchDownload(requests);
      } else {
        await widget.controller.startDownload(
          DownloadRequest(
            url: info.webpageUrl ?? info.url,
            mode: _mode,
            quality: _mode == DownloadMode.audio ? 'best' : _quality,
            format: _format,
            embedThumbnail: _embedThumbnail,
            embedMetadata: _embedMetadata,
            subtitleLang: _subtitleLang,
            embedSubtitles: _subtitleLang != null && _embedSubtitles,
            clipStart: clipStart,
            clipEnd: clipEnd,
            title: info.title,
            thumbnail: info.thumbnail,
            uploader: info.uploader ?? info.channel,
            duration: info.duration,
            extractor: info.extractorKey ?? info.extractor,
          ),
        );
      }

      if (!mounted) return;
      setState(() => _isStartingDownload = false);
      FormatUtils.showLiquidSnackBar(
        context,
        strings.addToQueue,
        isSuccess: true,
      );
      widget.onNavigateToQueue?.call();
    } catch (e) {
      if (!mounted) return;
      setState(() => _isStartingDownload = false);
      FormatUtils.showLiquidSnackBar(
        context,
        strings.errorDownloadFailed,
        isError: true,
      );
    }
  }

  Future<void> _quickDownloadUrl(String url) async {
    final s = widget.controller.settings;
    try {
      await widget.controller.startDownload(
        DownloadRequest(
          url: url,
          mode: s.defaultMode,
          quality: s.defaultQuality,
          format: s.defaultMode == DownloadMode.video
              ? s.defaultVideoFormat.value
              : s.defaultAudioFormat.value,
          embedThumbnail: s.embedThumbnail,
          embedMetadata: s.embedMetadata,
        ),
      );
      if (!mounted) return;
      FormatUtils.showLiquidSnackBar(
        context,
        widget.controller.strings.addToQueue,
        isSuccess: true,
      );
      widget.onNavigateToQueue?.call();
    } catch (_) {
      if (!mounted) return;
      FormatUtils.showLiquidSnackBar(
        context,
        widget.controller.strings.errorDownloadFailed,
        isError: true,
      );
    }
  }

  void _openBatchDialog() {
    final batchTextController = TextEditingController();
    var batchMode = widget.controller.settings.defaultMode;
    var batchFormat = batchMode == DownloadMode.video
        ? widget.controller.settings.defaultVideoFormat.value
        : widget.controller.settings.defaultAudioFormat.value;
    var batchQuality = widget.controller.settings.defaultQuality;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final palette = SamPalette.of(ctx);
        final strings = widget.controller.strings;
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.viewInsetsOf(ctx).bottom,
              ),
              child: ClipRRect(
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(28)),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
                    decoration: BoxDecoration(
                      color: palette.surfaceElevated.withValues(alpha: 0.94),
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(28),
                      ),
                      border: Border(
                        top: BorderSide(color: palette.borderGlassStrong),
                      ),
                    ),
                    child: SafeArea(
                      top: false,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Center(
                            child: Container(
                              width: 40,
                              height: 4,
                              decoration: BoxDecoration(
                                color:
                                    palette.inkSecondary.withValues(alpha: 0.35),
                                borderRadius: BorderRadius.circular(9999),
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            strings.batchTitle,
                            style: Theme.of(ctx)
                                .textTheme
                                .titleMedium
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 10),
                          LiquidInputField(
                            controller: batchTextController,
                            hintText: strings.batchUrlsPlaceholder,
                            maxLines: 5,
                            textDirection: TextDirection.ltr,
                            keyboardType: TextInputType.multiline,
                          ),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              Expanded(
                                child: LiquidPill(
                                  selected: batchMode == DownloadMode.video,
                                  onTap: () => setModalState(() {
                                    batchMode = DownloadMode.video;
                                    batchFormat = widget.controller.settings
                                        .defaultVideoFormat.value;
                                  }),
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 10),
                                  child: Center(
                                    child: Text(
                                      strings.videoMode,
                                      style: TextStyle(
                                        color: batchMode == DownloadMode.video
                                            ? Colors.white
                                            : palette.inkPrimary,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: LiquidPill(
                                  selected: batchMode == DownloadMode.audio,
                                  onTap: () => setModalState(() {
                                    batchMode = DownloadMode.audio;
                                    batchFormat = widget.controller.settings
                                        .defaultAudioFormat.value;
                                  }),
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 10),
                                  child: Center(
                                    child: Text(
                                      strings.audioMode,
                                      style: TextStyle(
                                        color: batchMode == DownloadMode.audio
                                            ? Colors.white
                                            : palette.inkPrimary,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          LiquidPrimaryButton(
                            label: strings.startBatch,
                            icon: Icons.playlist_add_check_rounded,
                            expanded: true,
                            onPressed: () async {
                              final urls = batchTextController.text
                                  .split('\n')
                                  .map((line) => line.trim())
                                  .where(_isValidHttpUrl)
                                  .toList();
                              if (urls.isEmpty) {
                                FormatUtils.showLiquidSnackBar(
                                  context,
                                  strings.noUrlsEntered,
                                  isError: true,
                                );
                                return;
                              }
                              final s = widget.controller.settings;
                              final reqs = urls
                                  .map(
                                    (u) => DownloadRequest(
                                      url: u,
                                      mode: batchMode,
                                      quality: batchMode == DownloadMode.audio
                                          ? 'best'
                                          : batchQuality,
                                      format: batchFormat,
                                      embedThumbnail: s.embedThumbnail,
                                      embedMetadata: s.embedMetadata,
                                    ),
                                  )
                                  .toList();
                              Navigator.of(ctx).pop();
                              await widget.controller.startBatchDownload(reqs);
                              if (!mounted) return;
                              FormatUtils.showLiquidSnackBar(
                                context,
                                strings.addToQueue,
                                isSuccess: true,
                              );
                              widget.onNavigateToQueue?.call();
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _toggleTheme() {
    final current = widget.controller.settings.theme;
    final next = current == AppTheme.dark ? AppTheme.light : AppTheme.dark;
    widget.controller.updateSettings(
      widget.controller.settings.copyWith(theme: next),
    );
  }

  void _toggleLanguage() {
    final current = widget.controller.settings.language;
    final next =
        current == AppLanguage.ar ? AppLanguage.en : AppLanguage.ar;
    widget.controller.updateSettings(
      widget.controller.settings.copyWith(language: next),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = SamPalette.of(context);
    final strings = widget.controller.strings;
    final clipboardUrl = widget.controller.detectedClipboardUrl;

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 112),
        children: [
          _buildBrandHeader(context, palette, strings),
          const SizedBox(height: 16),

          // Smart Clipboard banner
          if (clipboardUrl != null && clipboardUrl.isNotEmpty) ...[
            _buildClipboardBanner(context, palette, strings, clipboardUrl),
            const SizedBox(height: 14),
          ],

          // URL Input & Analyze Card
          _buildUrlInputCard(context, palette, strings),

          // Analyzed Video / Playlist Card
          if (_videoInfo != null) ...[
            const SizedBox(height: 16),
            _buildAnalyzedCard(context, palette, strings, _videoInfo!),
          ] else ...[
            const SizedBox(height: 16),
            _buildSupportedSitesHint(context, palette, strings),
            if (widget.controller.history.isNotEmpty) ...[
              const SizedBox(height: 16),
              _buildRecentPreview(context, palette, strings),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildBrandHeader(
    BuildContext context,
    SamPalette palette,
    AppStrings strings,
  ) {
    final isDark = palette.isDark;
    final lang = widget.controller.settings.language;

    return Row(
      children: [
        const LiquidDropOrb(
          size: 46,
          child: Icon(
            Icons.arrow_downward_rounded,
            color: Colors.white,
            size: 24,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                strings.appName,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.4,
                    ),
              ),
              Text(
                strings.appTagline,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: palette.inkSecondary,
                    ),
              ),
            ],
          ),
        ),
        LiquidPill(
          onTap: _toggleLanguage,
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
          child: Text(
            lang == AppLanguage.ar ? 'EN' : 'AR',
            style: TextStyle(
              color: palette.inkPrimary,
              fontWeight: FontWeight.w700,
              fontSize: 12,
            ),
          ),
        ),
        const SizedBox(width: 8),
        LiquidPill(
          onTap: _toggleTheme,
          padding: const EdgeInsets.all(8),
          child: Icon(
            isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
            size: 18,
            color: palette.inkPrimary,
          ),
        ),
      ],
    );
  }

  Widget _buildClipboardBanner(
    BuildContext context,
    SamPalette palette,
    AppStrings strings,
    String clipboardUrl,
  ) {
    return LiquidGlassCard(
      padding: const EdgeInsets.all(14),
      borderRadius: 22,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: SamColors.accent.withValues(alpha: 0.16),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.content_paste_go_rounded,
                  size: 18,
                  color: SamColors.accent,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      strings.clipboardDetectedTitle,
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    Text(
                      clipboardUrl,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textDirection: TextDirection.ltr,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: palette.inkSecondary,
                          ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: widget.controller.dismissClipboardUrl,
                icon: Icon(
                  Icons.close_rounded,
                  size: 18,
                  color: palette.inkSecondary,
                ),
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: LiquidPrimaryButton(
                  label: strings.clipboardAnalyze,
                  icon: Icons.search_rounded,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  onPressed: () {
                    _urlController.text = clipboardUrl;
                    widget.controller.dismissClipboardUrl();
                    _analyzeUrl(clipboardUrl);
                  },
                ),
              ),
              const SizedBox(width: 8),
              LiquidSecondaryButton(
                label: strings.clipboardDownload,
                icon: Icons.bolt_rounded,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                onPressed: () {
                  widget.controller.dismissClipboardUrl();
                  _quickDownloadUrl(clipboardUrl);
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildUrlInputCard(
    BuildContext context,
    SamPalette palette,
    AppStrings strings,
  ) {
    return LiquidGlassCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            strings.homeTitle,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: 4),
          Text(
            strings.homeSubtitle,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: palette.inkSecondary,
                  height: 1.4,
                ),
          ),
          const SizedBox(height: 14),
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: _urlController,
            builder: (_, value, _) {
              final hasText = value.text.trim().isNotEmpty;
              return LiquidInputField(
                controller: _urlController,
                hintText: strings.urlPlaceholder,
                textDirection: TextDirection.ltr,
                keyboardType: TextInputType.url,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => _analyzeUrl(),
                onChanged: (_) {
                  if (_analyzeError != null) {
                    setState(() => _analyzeError = null);
                  }
                },
                prefixIcon: Icon(
                  Icons.link_rounded,
                  color: palette.inkSecondary,
                  size: 20,
                ),
                suffix: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (hasText)
                      IconButton(
                        tooltip: strings.clearUrl,
                        onPressed: () {
                          _urlController.clear();
                          setState(() => _analyzeError = null);
                        },
                        icon: Icon(
                          Icons.cancel_rounded,
                          size: 19,
                          color: palette.inkSecondary,
                        ),
                      )
                    else
                      TextButton.icon(
                        onPressed: _pasteFromClipboard,
                        icon: const Icon(Icons.content_paste_rounded, size: 16),
                        label: Text(strings.paste),
                        style: TextButton.styleFrom(
                          foregroundColor: SamColors.accent,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
          if (_analyzeError != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: SamColors.danger.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(14),
                border:
                    Border.all(color: SamColors.danger.withValues(alpha: 0.3)),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.error_outline_rounded,
                    color: SamColors.danger,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _analyzeError!,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: SamColors.danger,
                            fontWeight: FontWeight.w500,
                          ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: LiquidPrimaryButton(
                  label: _isAnalyzing ? strings.analyzing : strings.analyze,
                  icon: Icons.auto_awesome_rounded,
                  isLoading: _isAnalyzing,
                  expanded: true,
                  onPressed: () => _analyzeUrl(),
                ),
              ),
              const SizedBox(width: 10),
              LiquidSecondaryButton(
                label: strings.batchButton,
                icon: Icons.playlist_add_rounded,
                onPressed: _openBatchDialog,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAnalyzedCard(
    BuildContext context,
    SamPalette palette,
    AppStrings strings,
    VideoInfo info,
  ) {
    final siteLabel = info.extractorKey ?? info.extractor;
    final channelLabel = info.uploader ?? info.channel;
    final isPlaylist = info.isPlaylist && info.entries.isNotEmpty;

    return LiquidGlassCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Thumbnail & badges
          Stack(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: AspectRatio(
                  aspectRatio: 16 / 9,
                  child: info.thumbnail != null && info.thumbnail!.isNotEmpty
                      ? CachedNetworkImage(
                          imageUrl: info.thumbnail!,
                          fit: BoxFit.cover,
                          placeholder: (_, _) => Container(
                            color: palette.surfacePill,
                            child: const Center(
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: SamColors.accent,
                              ),
                            ),
                          ),
                          errorWidget: (_, _, _) => Container(
                            color: palette.surfacePill,
                            child: const Center(
                              child: Icon(Icons.movie_outlined, size: 42),
                            ),
                          ),
                        )
                      : Container(
                          color: palette.surfacePill,
                          child: const Center(
                            child: Icon(
                              Icons.play_circle_outline_rounded,
                              size: 46,
                            ),
                          ),
                        ),
                ),
              ),
              // Close preview button
              PositionedDirectional(
                top: 10,
                end: 10,
                child: GestureDetector(
                  onTap: () => setState(() => _videoInfo = null),
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.58),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.close_rounded,
                      color: Colors.white,
                      size: 18,
                    ),
                  ),
                ),
              ),
              // Site / Live / Playlist pills
              PositionedDirectional(
                top: 10,
                start: 10,
                child: Wrap(
                  spacing: 6,
                  children: [
                    if (siteLabel != null && siteLabel.isNotEmpty)
                      _mediaOverlayBadge(siteLabel, SamColors.accent),
                    if (info.isLive)
                      _mediaOverlayBadge(strings.liveBadge, SamColors.danger),
                    if (isPlaylist)
                      _mediaOverlayBadge(
                        '${strings.playlistBadge} (${info.entries.length})',
                        SamColors.warning,
                      ),
                  ],
                ),
              ),
              // Duration badge
              if (info.duration != null && info.duration! > 0)
                PositionedDirectional(
                  bottom: 10,
                  end: 10,
                  child: _mediaOverlayBadge(
                    FormatUtils.formatDuration(info.duration),
                    Colors.black.withValues(alpha: 0.72),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),

          // Title & metadata
          Text(
            info.title.isNotEmpty ? info.title : info.url,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: [
              if (channelLabel != null && channelLabel.isNotEmpty)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.person_outline_rounded,
                      size: 15,
                      color: palette.inkSecondary,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      channelLabel,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: palette.inkSecondary,
                          ),
                    ),
                  ],
                ),
              if (info.viewCount != null && info.viewCount! > 0)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.visibility_outlined,
                      size: 15,
                      color: palette.inkSecondary,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      FormatUtils.formatCompactNumber(info.viewCount),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: palette.inkSecondary,
                          ),
                    ),
                  ],
                ),
            ],
          ),

          const SizedBox(height: 16),

          // Video / Audio segmented LiquidPill
          Row(
            children: [
              Expanded(
                child: LiquidPill(
                  selected: _mode == DownloadMode.video,
                  onTap: () => _setMode(DownloadMode.video),
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.videocam_rounded,
                        size: 18,
                        color: _mode == DownloadMode.video
                            ? Colors.white
                            : palette.inkPrimary,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        strings.videoMode,
                        style: TextStyle(
                          color: _mode == DownloadMode.video
                              ? Colors.white
                              : palette.inkPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: LiquidPill(
                  selected: _mode == DownloadMode.audio,
                  onTap: () => _setMode(DownloadMode.audio),
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.audiotrack_rounded,
                        size: 18,
                        color: _mode == DownloadMode.audio
                            ? Colors.white
                            : palette.inkPrimary,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        strings.audioMode,
                        style: TextStyle(
                          color: _mode == DownloadMode.audio
                              ? Colors.white
                              : palette.inkPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),

          // Quality chips
          if (_mode == DownloadMode.video) ...[
            const SizedBox(height: 14),
            Text(
              strings.quality,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: palette.inkSecondary,
                    fontWeight: FontWeight.w600,
                  ),
            ),
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: _qualityOptions.map((q) {
                  final selected = _quality == q;
                  return Padding(
                    padding: const EdgeInsetsDirectional.only(end: 8),
                    child: LiquidPill(
                      selected: selected,
                      onTap: () => setState(() => _quality = q),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      child: Text(
                        q == 'best' ? strings.bestQuality : q,
                        style: TextStyle(
                          color: selected ? Colors.white : palette.inkPrimary,
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
          ],

          // Format chips
          const SizedBox(height: 14),
          Text(
            strings.format,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: palette.inkSecondary,
                  fontWeight: FontWeight.w600,
                ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _formatOptions.map((f) {
              final selected = _format == f;
              return LiquidPill(
                selected: selected,
                onTap: () => setState(() => _format = f),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: Text(
                  f.toUpperCase(),
                  style: TextStyle(
                    color: selected ? Colors.white : palette.inkPrimary,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
              );
            }).toList(),
          ),

          const SizedBox(height: 14),

          // Expandable Advanced Options
          _buildAdvancedOptions(context, palette, strings, info),

          // Playlist items multi-select
          if (isPlaylist) ...[
            const SizedBox(height: 14),
            _buildPlaylistSelector(context, palette, strings, info),
          ],

          const SizedBox(height: 18),

          // Primary Download CTA
          LiquidPrimaryButton(
            label: isPlaylist
                ? '${strings.startDownload} (${_selectedPlaylistIndices.length})'
                : strings.startDownload,
            icon: Icons.download_rounded,
            expanded: true,
            isLoading: _isStartingDownload,
            onPressed: _startDownload,
          ),
        ],
      ),
    );
  }

  Widget _buildAdvancedOptions(
    BuildContext context,
    SamPalette palette,
    AppStrings strings,
    VideoInfo info,
  ) {
    return Container(
      decoration: BoxDecoration(
        color: palette.surfaceGlass,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: palette.borderGlass),
      ),
      child: Column(
        children: [
          InkWell(
            onTap: () => setState(() => _showAdvanced = !_showAdvanced),
            borderRadius: BorderRadius.circular(20),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  const Icon(
                    Icons.tune_rounded,
                    size: 18,
                    color: SamColors.accent,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      strings.advancedOptions,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                  ),
                  AnimatedRotation(
                    turns: _showAdvanced ? 0.5 : 0.0,
                    duration: const Duration(milliseconds: 200),
                    child: Icon(
                      Icons.keyboard_arrow_down_rounded,
                      color: palette.inkSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
          AnimatedCrossFade(
            duration: const Duration(milliseconds: 220),
            crossFadeState: _showAdvanced
                ? CrossFadeState.showSecond
                : CrossFadeState.showFirst,
            firstChild: const SizedBox.shrink(),
            secondChild: Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Divider(color: palette.borderGlass, height: 1),
                  const SizedBox(height: 12),

                  // Clip / Trim
                  if (!info.isPlaylist) ...[
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            strings.clipEnable,
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ),
                        Switch.adaptive(
                          value: _clipEnabled,
                          activeTrackColor: SamColors.accent,
                          onChanged: (v) => setState(() => _clipEnabled = v),
                        ),
                      ],
                    ),
                    if (_clipEnabled) ...[
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: LiquidInputField(
                              controller: _clipStartController,
                              hintText: strings.clipPlaceholderStart,
                              textDirection: TextDirection.ltr,
                              borderRadius: 16,
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            child: Text(
                              '→',
                              style: TextStyle(color: palette.inkSecondary),
                            ),
                          ),
                          Expanded(
                            child: LiquidInputField(
                              controller: _clipEndController,
                              hintText: strings.clipPlaceholderEnd,
                              textDirection: TextDirection.ltr,
                              borderRadius: 16,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        strings.clipFormatHint,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: palette.inkSecondary,
                              fontSize: 11.5,
                            ),
                      ),
                    ],
                    const SizedBox(height: 10),
                  ],

                  // Subtitles dropdown
                  Text(
                    strings.subtitlesLanguage,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          color: palette.inkSecondary,
                        ),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: palette.surfacePill,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: palette.borderGlass),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String?>(
                        value: _subtitleLang,
                        isExpanded: true,
                        dropdownColor: palette.surfaceElevated,
                        items: [
                          DropdownMenuItem<String?>(
                            value: null,
                            child: Text(strings.subtitlesNone),
                          ),
                          if (info.subtitles.isNotEmpty)
                            DropdownMenuItem<String?>(
                              value: 'all',
                              child: Text(strings.subtitlesAllLanguages),
                            ),
                          ...info.subtitles.map(
                            (t) => DropdownMenuItem<String?>(
                              value: t.lang,
                              child: Text(
                                t.isAuto
                                    ? '${t.name} (${strings.subtitlesAutoGenerated})'
                                    : t.name,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                        ],
                        onChanged: (v) => setState(() => _subtitleLang = v),
                      ),
                    ),
                  ),
                  if (_subtitleLang != null) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            strings.subtitlesEmbedInVideo,
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ),
                        Switch.adaptive(
                          value: _embedSubtitles,
                          activeTrackColor: SamColors.accent,
                          onChanged: (v) => setState(() => _embedSubtitles = v),
                        ),
                      ],
                    ),
                  ],

                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          strings.embedThumbnail,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ),
                      Switch.adaptive(
                        value: _embedThumbnail,
                        activeTrackColor: SamColors.accent,
                        onChanged: (v) => setState(() => _embedThumbnail = v),
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          strings.embedMetadata,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ),
                      Switch.adaptive(
                        value: _embedMetadata,
                        activeTrackColor: SamColors.accent,
                        onChanged: (v) => setState(() => _embedMetadata = v),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPlaylistSelector(
    BuildContext context,
    SamPalette palette,
    AppStrings strings,
    VideoInfo info,
  ) {
    final allSelected = _selectedPlaylistIndices.length == info.entries.length;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: palette.surfaceGlass,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: palette.borderGlass),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${strings.selectPlaylistItems} (${_selectedPlaylistIndices.length}/${info.entries.length})',
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ),
              TextButton(
                onPressed: () {
                  setState(() {
                    if (allSelected) {
                      _selectedPlaylistIndices.clear();
                    } else {
                      _selectedPlaylistIndices =
                          info.entries.map((e) => e.index).toSet();
                    }
                  });
                },
                child: Text(
                  allSelected ? strings.deselectAll : strings.selectAll,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 240),
            child: ListView.separated(
              shrinkWrap: true,
              itemCount: info.entries.length,
              separatorBuilder: (_, _) =>
                  Divider(color: palette.borderGlass, height: 1),
              itemBuilder: (_, idx) {
                final entry = info.entries[idx];
                final checked =
                    _selectedPlaylistIndices.contains(entry.index);
                return CheckboxListTile(
                  value: checked,
                  dense: true,
                  activeColor: SamColors.accent,
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    entry.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                  subtitle: entry.duration != null
                      ? Text(
                          FormatUtils.formatDuration(entry.duration),
                          style:
                              Theme.of(context).textTheme.labelSmall?.copyWith(
                                    color: palette.inkSecondary,
                                  ),
                        )
                      : null,
                  onChanged: (v) {
                    setState(() {
                      if (v == true) {
                        _selectedPlaylistIndices.add(entry.index);
                      } else {
                        _selectedPlaylistIndices.remove(entry.index);
                      }
                    });
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSupportedSitesHint(
    BuildContext context,
    SamPalette palette,
    AppStrings strings,
  ) {
    return LiquidGlassCard(
      elevated: false,
      padding: const EdgeInsets.all(16),
      borderRadius: 22,
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: SamColors.accent.withValues(alpha: 0.14),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.public_rounded,
              color: SamColors.accent,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              strings.supportedSites,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: palette.inkSecondary,
                    height: 1.4,
                  ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRecentPreview(
    BuildContext context,
    SamPalette palette,
    AppStrings strings,
  ) {
    final recent = widget.controller.history.take(3).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                strings.recentDownloads,
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
            ),
            TextButton(
              onPressed: widget.onNavigateToHistory,
              child: Text(strings.viewAll),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ...recent.map(
          (item) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: LiquidGlassCard(
              elevated: false,
              padding: const EdgeInsets.all(12),
              borderRadius: 20,
              onTap: widget.onNavigateToHistory,
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: SizedBox(
                      width: 64,
                      height: 44,
                      child: item.thumbnail != null &&
                              item.thumbnail!.isNotEmpty
                          ? CachedNetworkImage(
                              imageUrl: item.thumbnail!,
                              fit: BoxFit.cover,
                              errorWidget: (_, _, _) => Container(
                                color: palette.surfacePill,
                                child: const Icon(Icons.movie_outlined, size: 18),
                              ),
                            )
                          : Container(
                              color: palette.surfacePill,
                              child: Icon(
                                item.mode == DownloadMode.audio
                                    ? Icons.audiotrack_rounded
                                    : Icons.videocam_rounded,
                                size: 20,
                                color: SamColors.accent,
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style:
                              Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${item.format.toUpperCase()} • ${item.quality}',
                          style:
                              Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: palette.inkSecondary,
                                  ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _mediaOverlayBadge(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(9999),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
