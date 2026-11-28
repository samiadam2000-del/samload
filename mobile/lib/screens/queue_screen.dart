import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:open_filex/open_filex.dart';
import 'package:share_plus/share_plus.dart';

import '../l10n/app_strings.dart';
import '../models/models.dart';
import '../state/app_controller.dart';
import '../theme/liquid_glass_theme.dart';
import '../widgets/format_utils.dart';

/// Queue screen showing active, queued, paused, failed, and completed downloads
/// with live animated progress bars, Wi-Fi-only banner, and task controls.
class QueueScreen extends StatelessWidget {
  const QueueScreen({
    super.key,
    required this.controller,
    this.onGoToHome,
  });

  final AppController controller;
  final VoidCallback? onGoToHome;

  @override
  Widget build(BuildContext context) {
    final palette = SamPalette.of(context);
    final strings = controller.strings;
    final tasks = controller.queue;
    final activeCount = controller.activeDownloadCount;
    final hasTerminal = tasks.any((t) => t.status.isTerminal);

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
                      Row(
                        children: [
                          Text(
                            strings.queueTitle,
                            style: Theme.of(context)
                                .textTheme
                                .titleLarge
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                          if (activeCount > 0) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: SamColors.accent.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(9999),
                              ),
                              child: Text(
                                '$activeCount ${strings.activeCount}',
                                style: const TextStyle(
                                  color: SamColors.accent,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        strings.queueSubtitle,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: palette.inkSecondary,
                            ),
                      ),
                    ],
                  ),
                ),
                if (hasTerminal)
                  LiquidSecondaryButton(
                    label: strings.clearCompleted,
                    icon: Icons.cleaning_services_rounded,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 13,
                      vertical: 9,
                    ),
                    onPressed: controller.clearCompleted,
                  ),
              ],
            ),
          ),

          // Wi-Fi-only paused banner
          if (controller.isWaitingForWifi)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                decoration: BoxDecoration(
                  color: SamColors.warning.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: SamColors.warning.withValues(alpha: 0.4),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.wifi_off_rounded,
                      color: SamColors.warning,
                      size: 20,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        strings.waitingForWifi,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: palette.inkPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

          // Task list or empty state
          Expanded(
            child: tasks.isEmpty
                ? _buildEmptyState(context, palette, strings)
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 112),
                    itemCount: tasks.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (_, index) => _DownloadTaskCard(
                      task: tasks[index],
                      controller: controller,
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(
    BuildContext context,
    SamPalette palette,
    AppStrings strings,
  ) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(32, 0, 32, 90),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const LiquidDropOrb(
              size: 72,
              child: Icon(
                Icons.layers_rounded,
                color: Colors.white,
                size: 32,
              ),
            ),
            const SizedBox(height: 18),
            Text(
              strings.queueEmptyTitle,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 6),
            Text(
              strings.queueEmptyDescription,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: palette.inkSecondary,
                  ),
            ),
            if (onGoToHome != null) ...[
              const SizedBox(height: 20),
              LiquidPrimaryButton(
                label: strings.goToHome,
                icon: Icons.add_rounded,
                onPressed: onGoToHome,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _DownloadTaskCard extends StatelessWidget {
  const _DownloadTaskCard({
    required this.task,
    required this.controller,
  });

  final DownloadTask task;
  final AppController controller;

  Color _statusColor(DownloadStatus status) {
    switch (status) {
      case DownloadStatus.completed:
        return SamColors.success;
      case DownloadStatus.failed:
      case DownloadStatus.cancelled:
        return SamColors.danger;
      case DownloadStatus.paused:
        return SamColors.warning;
      case DownloadStatus.queued:
      case DownloadStatus.fetching:
      case DownloadStatus.downloading:
      case DownloadStatus.merging:
        return SamColors.accent;
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = SamPalette.of(context);
    final strings = controller.strings;
    final statusColor = _statusColor(task.status);
    final title = task.request.title?.isNotEmpty == true
        ? task.request.title!
        : task.request.url;
    final normalizedProgress = (task.progress / 100.0).clamp(0.0, 1.0);

    return LiquidGlassCard(
      padding: const EdgeInsets.all(14),
      borderRadius: 24,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Thumbnail
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: SizedBox(
                  width: 82,
                  height: 54,
                  child: task.request.thumbnail != null &&
                          task.request.thumbnail!.isNotEmpty
                      ? CachedNetworkImage(
                          imageUrl: task.request.thumbnail!,
                          fit: BoxFit.cover,
                          errorWidget: (_, _, _) => _fallbackThumb(palette),
                        )
                      : _fallbackThumb(palette),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        _pillTag(
                          strings.statusLabel(task.status),
                          statusColor,
                        ),
                        _pillTag(
                          task.request.format.toUpperCase(),
                          palette.inkSecondary,
                          subtle: true,
                        ),
                        if (task.request.mode == DownloadMode.video)
                          _pillTag(
                            task.request.quality,
                            palette.inkSecondary,
                            subtle: true,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          // Animated progress bar
          ClipRRect(
            borderRadius: BorderRadius.circular(9999),
            child: Container(
              height: 7,
              color: palette.borderGlassStrong,
              child: TweenAnimationBuilder<double>(
                tween: Tween<double>(end: normalizedProgress),
                duration: const Duration(milliseconds: 280),
                curve: Curves.easeOutCubic,
                builder: (_, value, _) {
                  return FractionallySizedBox(
                    alignment: AlignmentDirectional.centerStart,
                    widthFactor: value,
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(9999),
                        gradient: LinearGradient(
                          colors: [
                            statusColor.withValues(alpha: 0.85),
                            statusColor,
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),

          const SizedBox(height: 8),

          // Metrics row: percentage, bytes, speed, ETA
          Row(
            children: [
              Text(
                '${task.progress.toStringAsFixed(0)}%',
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: statusColor,
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(width: 10),
              if (task.downloadedBytes != null || task.totalBytes != null)
                Text(
                  '${FormatUtils.formatBytes(task.downloadedBytes)} / ${FormatUtils.formatBytes(task.totalBytes)}',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: palette.inkSecondary,
                      ),
                ),
              const Spacer(),
              if (task.speed != null &&
                  task.speed!.isNotEmpty &&
                  task.status == DownloadStatus.downloading)
                Text(
                  task.speed!,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: palette.inkPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                ),
              if (task.eta != null &&
                  task.eta!.isNotEmpty &&
                  task.status == DownloadStatus.downloading) ...[
                const SizedBox(width: 8),
                Text(
                  '${strings.eta}: ${task.eta}',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: palette.inkSecondary,
                      ),
                ),
              ],
            ],
          ),

          // Error message
          if (task.status == DownloadStatus.failed &&
              task.error != null &&
              task.error!.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              task.error!,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: SamColors.danger,
                  ),
            ),
          ],

          const SizedBox(height: 10),

          // Action buttons
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              if (task.status == DownloadStatus.downloading ||
                  task.status == DownloadStatus.queued ||
                  task.status == DownloadStatus.fetching) ...[
                _taskActionButton(
                  context,
                  icon: Icons.pause_rounded,
                  label: strings.pause,
                  onTap: () => controller.pauseDownload(task.id),
                ),
                const SizedBox(width: 8),
                _taskActionButton(
                  context,
                  icon: Icons.close_rounded,
                  label: strings.cancel,
                  destructive: true,
                  onTap: () => controller.cancelDownload(task.id),
                ),
              ] else if (task.status == DownloadStatus.paused) ...[
                _taskActionButton(
                  context,
                  icon: Icons.play_arrow_rounded,
                  label: strings.resume,
                  accent: true,
                  onTap: () => controller.resumeDownload(task.id),
                ),
                const SizedBox(width: 8),
                _taskActionButton(
                  context,
                  icon: Icons.close_rounded,
                  label: strings.cancel,
                  destructive: true,
                  onTap: () => controller.cancelDownload(task.id),
                ),
              ] else if (task.status == DownloadStatus.failed ||
                  task.status == DownloadStatus.cancelled) ...[
                _taskActionButton(
                  context,
                  icon: Icons.refresh_rounded,
                  label: strings.retry,
                  accent: true,
                  onTap: () => controller.retryDownload(task.id),
                ),
              ] else if (task.status == DownloadStatus.completed &&
                  task.filePath != null &&
                  task.filePath!.isNotEmpty) ...[
                _taskActionButton(
                  context,
                  icon: Icons.play_circle_outline_rounded,
                  label: strings.openFile,
                  accent: true,
                  onTap: () => OpenFilex.open(task.filePath!),
                ),
                const SizedBox(width: 8),
                _taskActionButton(
                  context,
                  icon: Icons.share_rounded,
                  label: strings.shareFile,
                  onTap: () => SharePlus.instance.share(
                    ShareParams(files: [XFile(task.filePath!)]),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _fallbackThumb(SamPalette palette) {
    return Container(
      color: palette.surfacePill,
      child: Center(
        child: Icon(
          task.request.mode == DownloadMode.audio
              ? Icons.audiotrack_rounded
              : Icons.videocam_rounded,
          color: SamColors.accent,
          size: 24,
        ),
      ),
    );
  }

  Widget _pillTag(String text, Color color, {bool subtle = false}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
      decoration: BoxDecoration(
        color: subtle
            ? color.withValues(alpha: 0.12)
            : color.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(9999),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _taskActionButton(
    BuildContext context, {
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    bool accent = false,
    bool destructive = false,
  }) {
    final palette = SamPalette.of(context);
    final color = destructive
        ? SamColors.danger
        : accent
            ? SamColors.accent
            : palette.inkPrimary;
    return LiquidPill(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
