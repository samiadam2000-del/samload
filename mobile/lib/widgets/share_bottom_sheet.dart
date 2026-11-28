import 'dart:ui';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../models/models.dart';
import '../state/app_controller.dart';
import '../theme/liquid_glass_theme.dart';
import 'format_utils.dart';

/// Instant Apple Liquid Glass ModalBottomSheet for Android Share Sheet URLs.
/// Auto-analyzes the shared URL, displays thumbnail/title/channel, Video/Audio
/// toggle, quality & format chips, and a 1-tap Download button.
class ShareBottomSheet extends StatefulWidget {
  const ShareBottomSheet({
    super.key,
    required this.controller,
    required this.sharedUrl,
    this.onOpenFullOptions,
  });

  final AppController controller;
  final String sharedUrl;
  final ValueChanged<String>? onOpenFullOptions;

  static Future<void> show(
    BuildContext context, {
    required AppController controller,
    required String sharedUrl,
    ValueChanged<String>? onOpenFullOptions,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.55),
      builder: (_) => ShareBottomSheet(
        controller: controller,
        sharedUrl: sharedUrl,
        onOpenFullOptions: onOpenFullOptions,
      ),
    );
  }

  @override
  State<ShareBottomSheet> createState() => _ShareBottomSheetState();
}

class _ShareBottomSheetState extends State<ShareBottomSheet> {
  VideoInfo? _videoInfo;
  bool _analyzing = true;
  bool _starting = false;
  String? _error;

  late DownloadMode _mode;
  late String _quality;
  late String _format;

  @override
  void initState() {
    super.initState();
    final settings = widget.controller.settings;
    _mode = settings.defaultMode;
    _quality = settings.defaultQuality;
    _format = _mode == DownloadMode.video
        ? settings.defaultVideoFormat.value
        : settings.defaultAudioFormat.value;
    _analyze();
  }

  Future<void> _analyze() async {
    setState(() {
      _analyzing = true;
      _error = null;
    });
    try {
      final info = await widget.controller.analyzeUrl(widget.sharedUrl);
      if (!mounted) return;
      setState(() {
        _videoInfo = info;
        _analyzing = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _analyzing = false;
        _error = e.toString();
      });
    }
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
      return AudioFormat.values.map((f) => f.value).toList();
    }
    return VideoFormat.values.map((f) => f.value).toList();
  }

  void _setMode(DownloadMode mode) {
    if (_mode == mode) return;
    final settings = widget.controller.settings;
    setState(() {
      _mode = mode;
      _format = mode == DownloadMode.video
          ? settings.defaultVideoFormat.value
          : settings.defaultAudioFormat.value;
    });
  }

  Future<void> _startDownload() async {
    if (_starting) return;
    setState(() => _starting = true);
    final settings = widget.controller.settings;
    final info = _videoInfo;
    try {
      await widget.controller.startDownload(
        DownloadRequest(
          url: info?.webpageUrl ?? info?.url ?? widget.sharedUrl,
          mode: _mode,
          quality: _mode == DownloadMode.audio ? 'best' : _quality,
          format: _format,
          embedThumbnail: settings.embedThumbnail,
          embedMetadata: settings.embedMetadata,
          title: info?.title,
          thumbnail: info?.thumbnail,
          uploader: info?.uploader ?? info?.channel,
          duration: info?.duration,
          extractor: info?.extractorKey ?? info?.extractor,
        ),
      );
      if (!mounted) return;
      Navigator.of(context).pop();
      FormatUtils.showLiquidSnackBar(
        context,
        widget.controller.strings.addToQueue,
        isSuccess: true,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _starting = false);
      FormatUtils.showLiquidSnackBar(
        context,
        widget.controller.strings.errorDownloadFailed,
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = SamPalette.of(context);
    final strings = widget.controller.strings;
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 30, sigmaY: 30),
        child: Container(
          decoration: BoxDecoration(
            color: palette.surfaceElevated.withValues(
              alpha: palette.isDark ? 0.92 : 0.95,
            ),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
            border: Border(
              top: BorderSide(color: palette.borderGlassStrong, width: 1),
            ),
          ),
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(20, 12, 20, bottomInset > 0 ? 12 : 22),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Drag handle
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: palette.inkSecondary.withValues(alpha: 0.35),
                        borderRadius: BorderRadius.circular(9999),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  // Header
                  Row(
                    children: [
                      const LiquidDropOrb(
                        size: 38,
                        child: Icon(
                          Icons.bolt_rounded,
                          color: Colors.white,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              strings.shareSheetTitle,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            Text(
                              widget.sharedUrl,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textDirection: TextDirection.ltr,
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(color: palette.inkSecondary),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        icon: Icon(
                          Icons.close_rounded,
                          color: palette.inkSecondary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Preview / Loading / Error state
                  if (_analyzing)
                    _buildLoadingState(context, palette, strings)
                  else if (_error != null && _videoInfo == null)
                    _buildErrorState(context, palette, strings)
                  else if (_videoInfo != null)
                    _buildVideoPreview(context, palette, _videoInfo!),

                  const SizedBox(height: 16),

                  // Mode toggle: Video / Audio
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

                  // Quality chips (for video)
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
                                  color: selected
                                      ? Colors.white
                                      : palette.inkPrimary,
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

                  const SizedBox(height: 20),

                  // 1-tap Download CTA
                  LiquidPrimaryButton(
                    label: strings.startDownload,
                    icon: Icons.download_rounded,
                    expanded: true,
                    isLoading: _starting,
                    onPressed: _startDownload,
                  ),

                  if (widget.onOpenFullOptions != null) ...[
                    const SizedBox(height: 10),
                    LiquidSecondaryButton(
                      label: strings.shareSheetOpenFull,
                      icon: Icons.open_in_full_rounded,
                      expanded: true,
                      onPressed: () {
                        Navigator.of(context).pop();
                        widget.onOpenFullOptions!(widget.sharedUrl);
                      },
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLoadingState(
    BuildContext context,
    SamPalette palette,
    dynamic strings,
  ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: palette.surfaceGlass,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: palette.borderGlass),
      ),
      child: Row(
        children: [
          const SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(
              strokeWidth: 2.5,
              color: SamColors.accent,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              strings.analyzing as String,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: palette.inkSecondary,
                  ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState(
    BuildContext context,
    SamPalette palette,
    dynamic strings,
  ) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: SamColors.danger.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: SamColors.danger.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          const Icon(Icons.warning_amber_rounded, color: SamColors.danger),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              strings.errorAnalyzeFailed as String,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: palette.inkPrimary,
                  ),
            ),
          ),
          TextButton(
            onPressed: _analyze,
            child: Text(strings.retry as String),
          ),
        ],
      ),
    );
  }

  Widget _buildVideoPreview(
    BuildContext context,
    SamPalette palette,
    VideoInfo info,
  ) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: palette.surfaceGlass,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: palette.borderGlass),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: SizedBox(
              width: 108,
              height: 66,
              child: info.thumbnail != null && info.thumbnail!.isNotEmpty
                  ? CachedNetworkImage(
                      imageUrl: info.thumbnail!,
                      fit: BoxFit.cover,
                      placeholder: (_, _) => Container(
                        color: palette.surfacePill,
                        child: const Center(
                          child: Icon(Icons.movie_outlined, size: 24),
                        ),
                      ),
                      errorWidget: (_, _, _) => Container(
                        color: palette.surfacePill,
                        child: const Center(
                          child: Icon(Icons.broken_image_outlined, size: 22),
                        ),
                      ),
                    )
                  : Container(
                      color: palette.surfacePill,
                      child: const Center(
                        child: Icon(Icons.play_circle_outline_rounded, size: 26),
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
                  info.title.isNotEmpty ? info.title : widget.sharedUrl,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    if ((info.uploader ?? info.channel) != null)
                      Flexible(
                        child: Text(
                          info.uploader ?? info.channel ?? '',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style:
                              Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: palette.inkSecondary,
                                  ),
                        ),
                      ),
                    if (info.duration != null && info.duration! > 0) ...[
                      const SizedBox(width: 8),
                      Text(
                        FormatUtils.formatDuration(info.duration),
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: SamColors.accent,
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
