import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:open_filex/open_filex.dart';
import 'package:share_plus/share_plus.dart';

import '../l10n/app_strings.dart';
import '../models/models.dart';
import '../state/app_controller.dart';
import '../theme/liquid_glass_theme.dart';
import '../widgets/format_utils.dart';

/// History screen with search bar, All / Video / Audio filter pills, Clear All
/// confirmation dialog, and Open / Share / Copy URL / Re-download / Delete actions.
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({
    super.key,
    required this.controller,
  });

  final AppController controller;

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';
  DownloadMode? _modeFilter;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _confirmClearAll() async {
    final strings = widget.controller.strings;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(strings.confirmClearTitle),
        content: Text(strings.confirmClearMessage),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(strings.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: TextButton.styleFrom(foregroundColor: SamColors.danger),
            child: Text(strings.confirm),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await widget.controller.clearHistory();
    }
  }

  Future<void> _openFile(HistoryItem item) async {
    final result = await OpenFilex.open(item.filePath);
    if (result.type != ResultType.done && mounted) {
      FormatUtils.showLiquidSnackBar(
        context,
        widget.controller.strings.errorFileNotFound,
        isError: true,
      );
    }
  }

  Future<void> _shareFile(HistoryItem item) async {
    try {
      await SharePlus.instance.share(
        ShareParams(files: [XFile(item.filePath)]),
      );
    } catch (_) {
      if (mounted) {
        FormatUtils.showLiquidSnackBar(
          context,
          widget.controller.strings.errorFileNotFound,
          isError: true,
        );
      }
    }
  }

  Future<void> _copyUrl(HistoryItem item) async {
    await Clipboard.setData(ClipboardData(text: item.url));
    if (mounted) {
      FormatUtils.showLiquidSnackBar(
        context,
        widget.controller.strings.copiedUrl,
        isSuccess: true,
      );
    }
  }

  Future<void> _redownload(HistoryItem item) async {
    final s = widget.controller.settings;
    await widget.controller.startDownload(
      DownloadRequest(
        url: item.url,
        mode: item.mode,
        quality: item.quality,
        format: item.format,
        embedThumbnail: s.embedThumbnail,
        embedMetadata: s.embedMetadata,
        title: item.title,
        thumbnail: item.thumbnail,
        uploader: item.uploader,
        duration: item.duration,
        extractor: item.extractor,
      ),
    );
    if (mounted) {
      FormatUtils.showLiquidSnackBar(
        context,
        widget.controller.strings.addToQueue,
        isSuccess: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = SamPalette.of(context);
    final strings = widget.controller.strings;
    final allHistory = widget.controller.history;
    final filtered = widget.controller.filterHistory(
      query: _query,
      mode: _modeFilter,
    );

    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          // Header
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        strings.historyTitle,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        strings.historySubtitle,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: palette.inkSecondary,
                            ),
                      ),
                    ],
                  ),
                ),
                if (allHistory.isNotEmpty)
                  LiquidSecondaryButton(
                    label: strings.clearAll,
                    icon: Icons.delete_sweep_rounded,
                    destructive: true,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 13,
                      vertical: 9,
                    ),
                    onPressed: _confirmClearAll,
                  ),
              ],
            ),
          ),

          // Search + filter pills
          if (allHistory.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: LiquidInputField(
                controller: _searchController,
                hintText: strings.searchPlaceholder,
                prefixIcon: Icon(
                  Icons.search_rounded,
                  size: 20,
                  color: palette.inkSecondary,
                ),
                suffix: _query.isNotEmpty
                    ? IconButton(
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _query = '');
                        },
                        icon: Icon(
                          Icons.cancel_rounded,
                          size: 18,
                          color: palette.inkSecondary,
                        ),
                      )
                    : null,
                onChanged: (v) => setState(() => _query = v),
              ),
            ),
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  _filterPill(
                    label: strings.filterAll,
                    selected: _modeFilter == null,
                    onTap: () => setState(() => _modeFilter = null),
                  ),
                  const SizedBox(width: 8),
                  _filterPill(
                    label: strings.filterVideo,
                    selected: _modeFilter == DownloadMode.video,
                    onTap: () =>
                        setState(() => _modeFilter = DownloadMode.video),
                  ),
                  const SizedBox(width: 8),
                  _filterPill(
                    label: strings.filterAudio,
                    selected: _modeFilter == DownloadMode.audio,
                    onTap: () =>
                        setState(() => _modeFilter = DownloadMode.audio),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],

          // List or empty state
          Expanded(
            child: allHistory.isEmpty
                ? _buildEmptyState(context, palette, strings, isSearch: false)
                : filtered.isEmpty
                    ? _buildEmptyState(
                        context,
                        palette,
                        strings,
                        isSearch: true,
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 112),
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 12),
                        itemBuilder: (_, idx) =>
                            _buildHistoryCard(context, palette, strings, filtered[idx]),
                      ),
          ),
        ],
      ),
    );
  }

  Widget _filterPill({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final palette = SamPalette.of(context);
    return LiquidPill(
      selected: selected,
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 8),
      child: Text(
        label,
        style: TextStyle(
          color: selected ? Colors.white : palette.inkPrimary,
          fontWeight: FontWeight.w600,
          fontSize: 13,
        ),
      ),
    );
  }

  Widget _buildHistoryCard(
    BuildContext context,
    SamPalette palette,
    AppStrings strings,
    HistoryItem item,
  ) {
    return LiquidGlassCard(
      padding: const EdgeInsets.all(14),
      borderRadius: 24,
      onTap: () => _openFile(item),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: SizedBox(
                  width: 88,
                  height: 58,
                  child: item.thumbnail != null && item.thumbnail!.isNotEmpty
                      ? CachedNetworkImage(
                          imageUrl: item.thumbnail!,
                          fit: BoxFit.cover,
                          errorWidget: (_, _, _) => _fallbackThumb(palette, item),
                        )
                      : _fallbackThumb(palette, item),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                    if (item.uploader != null && item.uploader!.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        item.uploader!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: palette.inkSecondary,
                            ),
                      ),
                    ],
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        _badge(item.format.toUpperCase(), SamColors.accent),
                        _badge(item.quality, palette.inkSecondary),
                        if (item.fileSize != null && item.fileSize! > 0)
                          _badge(
                            FormatUtils.formatBytes(item.fileSize),
                            palette.inkSecondary,
                          ),
                        if (item.duration != null && item.duration! > 0)
                          _badge(
                            FormatUtils.formatDuration(item.duration),
                            palette.inkSecondary,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Divider(color: palette.borderGlass, height: 1),
          const SizedBox(height: 8),
          Row(
            children: [
              Text(
                FormatUtils.formatTimestamp(item.completedAt),
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: palette.inkSecondary,
                    ),
              ),
              const Spacer(),
              _iconAction(
                tooltip: strings.openFile,
                icon: Icons.play_arrow_rounded,
                color: SamColors.accent,
                onTap: () => _openFile(item),
              ),
              _iconAction(
                tooltip: strings.shareFile,
                icon: Icons.share_rounded,
                color: palette.inkPrimary,
                onTap: () => _shareFile(item),
              ),
              _iconAction(
                tooltip: strings.copyUrl,
                icon: Icons.link_rounded,
                color: palette.inkSecondary,
                onTap: () => _copyUrl(item),
              ),
              _iconAction(
                tooltip: strings.redownload,
                icon: Icons.refresh_rounded,
                color: palette.inkSecondary,
                onTap: () => _redownload(item),
              ),
              _iconAction(
                tooltip: strings.deleteItem,
                icon: Icons.delete_outline_rounded,
                color: SamColors.danger,
                onTap: () => widget.controller.deleteHistoryItem(item.id),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _fallbackThumb(SamPalette palette, HistoryItem item) {
    return Container(
      color: palette.surfacePill,
      child: Center(
        child: Icon(
          item.mode == DownloadMode.audio
              ? Icons.audiotrack_rounded
              : Icons.videocam_rounded,
          color: SamColors.accent,
          size: 24,
        ),
      ),
    );
  }

  Widget _badge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(9999),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _iconAction({
    required String tooltip,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onTap,
      visualDensity: VisualDensity.compact,
      icon: Icon(icon, size: 20, color: color),
    );
  }

  Widget _buildEmptyState(
    BuildContext context,
    SamPalette palette,
    AppStrings strings, {
    required bool isSearch,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(32, 0, 32, 90),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            LiquidDropOrb(
              size: 68,
              child: Icon(
                isSearch ? Icons.search_off_rounded : Icons.history_rounded,
                color: Colors.white,
                size: 30,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              isSearch ? strings.noSearchResults : strings.historyEmptyTitle,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            if (!isSearch) ...[
              const SizedBox(height: 6),
              Text(
                strings.historyEmptyDescription,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: palette.inkSecondary,
                    ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
