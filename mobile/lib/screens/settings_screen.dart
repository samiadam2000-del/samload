import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/app_strings.dart';
import '../models/models.dart';
import '../services/app_updater_service.dart';
import '../services/native_bridge.dart';
import '../state/app_controller.dart';
import '../theme/liquid_glass_theme.dart';
import '../widgets/format_utils.dart';
import 'cookie_webview_screen.dart';

/// Settings screen with grouped Apple Liquid Glass cards for:
/// 1. Appearance & Language
/// 2. Engine & Updates (yt-dlp, FFmpeg, aria2c)
/// 3. Android Features (Wi-Fi Only, Aria2c, SponsorBlock, Gallery, Clipboard,
///    Max Concurrent Downloads, Speed Limit)
/// 4. Authentication (WebView Cookies Login & Clear)
/// 5. Defaults (Mode, Video/Audio formats, Quality, Embed Thumbnail & Metadata)
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    required this.controller,
  });

  final AppController controller;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  static const List<String> _sponsorCategories = [
    'sponsor',
    'intro',
    'outro',
    'selfpromo',
    'interaction',
    'music_offtopic',
  ];

  static const List<String> _qualityPresets = [
    'best',
    '2160p',
    '1080p',
    '720p',
    '480p',
    '360p',
  ];

  late final TextEditingController _speedLimitController;
  final AppUpdaterService _updaterService = AppUpdaterService();

  AppVersionInfo? _installedVersion;
  AppUpdateInfo? _updateInfo;
  bool _isCheckingAppUpdate = false;
  bool _isDownloadingUpdate = false;
  bool _checkedUpToDate = false;
  double _downloadProgress = 0.0;
  int _downloadedBytes = 0;
  int _totalBytes = 0;
  String? _downloadedApkPath;
  String? _downloadedTag;

  @override
  void initState() {
    super.initState();
    _speedLimitController = TextEditingController(
      text: widget.controller.settings.speedLimitKbps > 0
          ? widget.controller.settings.speedLimitKbps.toString()
          : '',
    );
    _loadInstalledVersion();
  }

  Future<void> _loadInstalledVersion() async {
    try {
      final info = await _updaterService.getInstalledVersion();
      if (!mounted) return;
      setState(() => _installedVersion = info);
    } on MissingPluginException {
      if (!mounted) return;
      setState(
        () => _installedVersion = const AppVersionInfo(
          versionName: '1.0.0',
          versionCode: 1,
          abi: 'arm64-v8a',
        ),
      );
    } catch (_) {
      // Leave fallback display if native version cannot be queried.
    }
  }

  Future<void> _handleCheckAppUpdate() async {
    if (_isCheckingAppUpdate || _isDownloadingUpdate) return;
    setState(() {
      _isCheckingAppUpdate = true;
      _checkedUpToDate = false;
    });
    try {
      final info = await _updaterService.checkForUpdate();
      if (!mounted) return;
      setState(() {
        _installedVersion = info.installedVersion;
        _updateInfo = info;
        _checkedUpToDate = !info.hasUpdate;
        _isCheckingAppUpdate = false;
      });
      if (!info.hasUpdate) {
        FormatUtils.showLiquidSnackBar(
          context,
          widget.controller.strings.appUpToDate,
          isSuccess: true,
        );
      }
    } on AppUpdateException catch (e) {
      if (!mounted) return;
      setState(() => _isCheckingAppUpdate = false);
      final strings = widget.controller.strings;
      FormatUtils.showLiquidSnackBar(
        context,
        e.isNoRelease ? strings.noReleasesYet : '${strings.appUpdateFailed}: ${e.message}',
        isError: !e.isNoRelease,
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _isCheckingAppUpdate = false);
      FormatUtils.showLiquidSnackBar(
        context,
        widget.controller.strings.appUpdateFailed,
        isError: true,
      );
    }
  }

  Future<void> _handleDownloadAndInstall() async {
    final update = _updateInfo;
    if (update == null || _isDownloadingUpdate) return;
    final strings = widget.controller.strings;
    final asset = update.asset;
    if (asset == null) {
      FormatUtils.showLiquidSnackBar(
        context,
        strings.noApkAssetFound,
        isError: true,
      );
      return;
    }

    // If this exact release was already downloaded (e.g. user just granted
    // "Install unknown apps" permission), launch the installer immediately.
    if (_downloadedApkPath != null &&
        _downloadedTag == update.tagName &&
        File(_downloadedApkPath!).existsSync()) {
      await _launchApkInstaller(_downloadedApkPath!);
      return;
    }

    setState(() {
      _isDownloadingUpdate = true;
      _downloadProgress = 0.0;
      _downloadedBytes = 0;
      _totalBytes = asset.size;
    });

    try {
      final localPath = await _updaterService.downloadApk(
        asset.downloadUrl,
        onProgress: (progress, received, total) {
          if (!mounted) return;
          setState(() {
            _downloadProgress = progress;
            _downloadedBytes = received;
            if (total > 0) _totalBytes = total;
          });
        },
      );
      if (!mounted) return;
      setState(() {
        _isDownloadingUpdate = false;
        _downloadProgress = 1.0;
        _downloadedApkPath = localPath;
        _downloadedTag = update.tagName;
      });
      await _launchApkInstaller(localPath);
    } catch (_) {
      if (!mounted) return;
      setState(() => _isDownloadingUpdate = false);
      FormatUtils.showLiquidSnackBar(
        context,
        strings.downloadUpdateFailed,
        isError: true,
      );
    }
  }

  Future<void> _launchApkInstaller(String filePath) async {
    final strings = widget.controller.strings;
    try {
      final result = await _updaterService.installApk(filePath);
      if (!mounted) return;
      if (result.needsPermission) {
        FormatUtils.showLiquidSnackBar(
          context,
          strings.installPermissionRequired,
        );
      }
    } catch (_) {
      if (!mounted) return;
      FormatUtils.showLiquidSnackBar(
        context,
        strings.downloadUpdateFailed,
        isError: true,
      );
    }
  }

  @override
  void dispose() {
    _speedLimitController.dispose();
    super.dispose();
  }

  Future<void> _updateSettings(AppSettings updated) async {
    await widget.controller.updateSettings(updated);
  }

  Future<void> _handleUpdateYtDlp() async {
    final result = await widget.controller.updateYtDlp();
    if (!mounted) return;
    final strings = widget.controller.strings;
    FormatUtils.showLiquidSnackBar(
      context,
      result.message.isNotEmpty
          ? result.message
          : (result.success
              ? strings.ytDlpUpdatedSuccess
              : strings.errorUpdateFailed),
      isSuccess: result.success,
      isError: !result.success,
    );
  }

  Future<void> _openCookieWebView() async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => CookieWebViewScreen(controller: widget.controller),
      ),
    );
  }

  Future<void> _handleClearCookies() async {
    await widget.controller.clearCookies();
    if (!mounted) return;
    FormatUtils.showLiquidSnackBar(
      context,
      widget.controller.strings.cookiesClearedNotice,
      isSuccess: true,
    );
  }

  void _toggleSponsorCategory(String category) {
    final s = widget.controller.settings;
    final current = List<String>.from(s.sponsorBlockCategories);
    if (current.contains(category)) {
      current.remove(category);
    } else {
      current.add(category);
    }
    _updateSettings(s.copyWith(sponsorBlockCategories: current));
  }

  @override
  Widget build(BuildContext context) {
    final palette = SamPalette.of(context);
    final strings = widget.controller.strings;
    final settings = widget.controller.settings;
    final tools = widget.controller.toolStatus ?? const ToolStatus();

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 112),
        children: [
          // Header
          Text(
            strings.settingsTitle,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
          ),
          const SizedBox(height: 2),
          Text(
            strings.settingsSubtitle,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: palette.inkSecondary,
                ),
          ),
          const SizedBox(height: 16),

          // 1. Appearance & Language
          _sectionTitle(context, strings.generalSection, Icons.palette_outlined),
          const SizedBox(height: 8),
          LiquidGlassCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  strings.theme,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    _segmentedOption(
                      label: strings.themeDark,
                      icon: Icons.dark_mode_rounded,
                      selected: settings.theme == AppTheme.dark,
                      onTap: () => _updateSettings(
                        settings.copyWith(theme: AppTheme.dark),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _segmentedOption(
                      label: strings.themeLight,
                      icon: Icons.light_mode_rounded,
                      selected: settings.theme == AppTheme.light,
                      onTap: () => _updateSettings(
                        settings.copyWith(theme: AppTheme.light),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _segmentedOption(
                      label: strings.themeSystem,
                      icon: Icons.brightness_auto_rounded,
                      selected: settings.theme == AppTheme.system,
                      onTap: () => _updateSettings(
                        settings.copyWith(theme: AppTheme.system),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Divider(color: palette.borderGlass, height: 1),
                const SizedBox(height: 14),
                Text(
                  strings.language,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    _segmentedOption(
                      label: strings.languageAr,
                      selected: settings.language == AppLanguage.ar,
                      onTap: () => _updateSettings(
                        settings.copyWith(language: AppLanguage.ar),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _segmentedOption(
                      label: strings.languageEn,
                      selected: settings.language == AppLanguage.en,
                      onTap: () => _updateSettings(
                        settings.copyWith(language: AppLanguage.en),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 18),

          // 2. Engine & Updates
          _sectionTitle(context, strings.toolsSection, Icons.memory_rounded),
          const SizedBox(height: 8),
          LiquidGlassCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _toolStatusRow(
                  context,
                  palette,
                  name: strings.ytDlpLabel,
                  found: tools.ytDlpFound,
                  version: tools.ytDlpVersion,
                  strings: strings,
                ),
                const SizedBox(height: 10),
                _toolStatusRow(
                  context,
                  palette,
                  name: strings.ffmpegLabel,
                  found: tools.ffmpegFound,
                  version: tools.ffmpegVersion,
                  strings: strings,
                ),
                const SizedBox(height: 10),
                _toolStatusRow(
                  context,
                  palette,
                  name: strings.aria2cLabel,
                  found: tools.aria2cFound,
                  version: null,
                  strings: strings,
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: LiquidPrimaryButton(
                        label: widget.controller.isUpdatingYtDlp
                            ? strings.updatingYtDlp
                            : strings.updateYtDlp,
                        icon: Icons.system_update_rounded,
                        isLoading: widget.controller.isUpdatingYtDlp,
                        expanded: true,
                        onPressed: _handleUpdateYtDlp,
                      ),
                    ),
                    const SizedBox(width: 10),
                    LiquidSecondaryButton(
                      label: strings.refreshTools,
                      icon: Icons.refresh_rounded,
                      onPressed: widget.controller.refreshToolStatus,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Divider(color: palette.borderGlass, height: 1),
                const SizedBox(height: 8),
                _switchRow(
                  context,
                  palette,
                  title: strings.autoUpdateYtDlp,
                  subtitle: strings.autoUpdateYtDlpHint,
                  value: settings.autoUpdateYtDlp,
                  onChanged: (v) =>
                      _updateSettings(settings.copyWith(autoUpdateYtDlp: v)),
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          // App Update (GitHub Releases)
          _buildAppUpdateCard(context, palette, strings),

          const SizedBox(height: 18),

          // 3. Android Features & Performance
          _sectionTitle(
            context,
            strings.downloadsSection,
            Icons.android_rounded,
          ),
          const SizedBox(height: 8),
          LiquidGlassCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _switchRow(
                  context,
                  palette,
                  title: strings.wifiOnly,
                  subtitle: strings.wifiOnlyHint,
                  value: settings.wifiOnly,
                  onChanged: (v) =>
                      _updateSettings(settings.copyWith(wifiOnly: v)),
                ),
                _divider(palette),
                _switchRow(
                  context,
                  palette,
                  title: strings.useAria2c,
                  subtitle: strings.useAria2cHint,
                  value: settings.useAria2c,
                  onChanged: (v) =>
                      _updateSettings(settings.copyWith(useAria2c: v)),
                ),
                _divider(palette),
                _switchRow(
                  context,
                  palette,
                  title: strings.sponsorBlock,
                  subtitle: strings.sponsorBlockHint,
                  value: settings.sponsorBlock,
                  onChanged: (v) =>
                      _updateSettings(settings.copyWith(sponsorBlock: v)),
                ),
                if (settings.sponsorBlock) ...[
                  const SizedBox(height: 10),
                  Text(
                    strings.sponsorBlockCategoriesLabel,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          color: palette.inkSecondary,
                        ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _sponsorCategories.map((cat) {
                      final selected =
                          settings.sponsorBlockCategories.contains(cat);
                      return LiquidPill(
                        selected: selected,
                        onTap: () => _toggleSponsorCategory(cat),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 7,
                        ),
                        child: Text(
                          strings.sponsorBlockCategoryLabel(cat),
                          style: TextStyle(
                            color: selected ? Colors.white : palette.inkPrimary,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ],
                _divider(palette),
                _switchRow(
                  context,
                  palette,
                  title: strings.saveToGallery,
                  subtitle: strings.saveToGalleryHint,
                  value: settings.saveToGallery,
                  onChanged: (v) =>
                      _updateSettings(settings.copyWith(saveToGallery: v)),
                ),
                _divider(palette),
                _switchRow(
                  context,
                  palette,
                  title: strings.clipboardMonitor,
                  subtitle: strings.clipboardMonitorHint,
                  value: settings.clipboardMonitor,
                  onChanged: (v) =>
                      _updateSettings(settings.copyWith(clipboardMonitor: v)),
                ),
                _divider(palette),

                // Max Concurrent Downloads Stepper (1-5)
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        strings.maxConcurrent,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        LiquidPill(
                          onTap: settings.maxConcurrentDownloads > 1
                              ? () => _updateSettings(
                                    settings.copyWith(
                                      maxConcurrentDownloads:
                                          settings.maxConcurrentDownloads - 1,
                                    ),
                                  )
                              : null,
                          padding: const EdgeInsets.all(6),
                          child: Icon(
                            Icons.remove_rounded,
                            size: 18,
                            color: palette.inkPrimary,
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          child: Text(
                            '${settings.maxConcurrentDownloads}',
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: SamColors.accent,
                                ),
                          ),
                        ),
                        LiquidPill(
                          onTap: settings.maxConcurrentDownloads < 5
                              ? () => _updateSettings(
                                    settings.copyWith(
                                      maxConcurrentDownloads:
                                          settings.maxConcurrentDownloads + 1,
                                    ),
                                  )
                              : null,
                          padding: const EdgeInsets.all(6),
                          child: Icon(
                            Icons.add_rounded,
                            size: 18,
                            color: palette.inkPrimary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                _divider(palette),

                // Speed limit (KB/s)
                Text(
                  strings.speedLimit,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                ),
                const SizedBox(height: 4),
                Text(
                  strings.speedLimitHint,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: palette.inkSecondary,
                      ),
                ),
                const SizedBox(height: 8),
                LiquidInputField(
                  controller: _speedLimitController,
                  hintText: '0 (${strings.unlimited})',
                  keyboardType: TextInputType.number,
                  textDirection: TextDirection.ltr,
                  borderRadius: 16,
                  onChanged: (value) {
                    final parsed = int.tryParse(value.trim()) ?? 0;
                    _updateSettings(
                      settings.copyWith(
                        speedLimitKbps: parsed.clamp(0, 1000000),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),

          const SizedBox(height: 18),

          // 4. Authentication (WebView Cookies)
          _sectionTitle(
            context,
            strings.cookiesSection,
            Icons.cookie_outlined,
          ),
          const SizedBox(height: 8),
          LiquidGlassCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            strings.cookiesLoginTitle,
                            style: Theme.of(context)
                                .textTheme
                                .bodyMedium
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            strings.cookiesLoginSubtitle,
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(color: palette.inkSecondary),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: (widget.controller.hasCookies
                                ? SamColors.success
                                : palette.inkSecondary)
                            .withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(9999),
                      ),
                      child: Text(
                        widget.controller.hasCookies
                            ? strings.cookiesLoggedIn
                            : strings.cookiesNotLoggedIn,
                        style: TextStyle(
                          color: widget.controller.hasCookies
                              ? SamColors.success
                              : palette.inkSecondary,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: LiquidPrimaryButton(
                        label: strings.cookiesLoginButton,
                        icon: Icons.login_rounded,
                        expanded: true,
                        onPressed: _openCookieWebView,
                      ),
                    ),
                    if (widget.controller.hasCookies) ...[
                      const SizedBox(width: 10),
                      LiquidSecondaryButton(
                        label: strings.cookiesClear,
                        icon: Icons.delete_outline_rounded,
                        destructive: true,
                        onPressed: _handleClearCookies,
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 18),

          // 5. Defaults
          _sectionTitle(
            context,
            strings.commonSettings,
            Icons.tune_rounded,
          ),
          const SizedBox(height: 8),
          LiquidGlassCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  strings.defaultMode,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    _segmentedOption(
                      label: strings.videoMode,
                      icon: Icons.videocam_rounded,
                      selected: settings.defaultMode == DownloadMode.video,
                      onTap: () => _updateSettings(
                        settings.copyWith(defaultMode: DownloadMode.video),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _segmentedOption(
                      label: strings.audioMode,
                      icon: Icons.audiotrack_rounded,
                      selected: settings.defaultMode == DownloadMode.audio,
                      onTap: () => _updateSettings(
                        settings.copyWith(defaultMode: DownloadMode.audio),
                      ),
                    ),
                  ],
                ),
                _divider(palette),
                Text(
                  strings.defaultVideoFormat,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: VideoFormat.values.map((vf) {
                    final selected = settings.defaultVideoFormat == vf;
                    return LiquidPill(
                      selected: selected,
                      onTap: () => _updateSettings(
                        settings.copyWith(defaultVideoFormat: vf),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 15,
                        vertical: 8,
                      ),
                      child: Text(
                        vf.value.toUpperCase(),
                        style: TextStyle(
                          color: selected ? Colors.white : palette.inkPrimary,
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                    );
                  }).toList(),
                ),
                _divider(palette),
                Text(
                  strings.defaultAudioFormat,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: AudioFormat.values.map((af) {
                    final selected = settings.defaultAudioFormat == af;
                    return LiquidPill(
                      selected: selected,
                      onTap: () => _updateSettings(
                        settings.copyWith(defaultAudioFormat: af),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 15,
                        vertical: 8,
                      ),
                      child: Text(
                        af.value.toUpperCase(),
                        style: TextStyle(
                          color: selected ? Colors.white : palette.inkPrimary,
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                    );
                  }).toList(),
                ),
                _divider(palette),
                Text(
                  strings.defaultQuality,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _qualityPresets.map((q) {
                    final selected = settings.defaultQuality == q;
                    return LiquidPill(
                      selected: selected,
                      onTap: () => _updateSettings(
                        settings.copyWith(defaultQuality: q),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 13,
                        vertical: 7,
                      ),
                      child: Text(
                        q == 'best' ? strings.bestQuality : q,
                        style: TextStyle(
                          color: selected ? Colors.white : palette.inkPrimary,
                          fontWeight: FontWeight.w600,
                          fontSize: 12.5,
                        ),
                      ),
                    );
                  }).toList(),
                ),
                _divider(palette),
                _switchRow(
                  context,
                  palette,
                  title: strings.embedThumbnailDefault,
                  value: settings.embedThumbnail,
                  onChanged: (v) =>
                      _updateSettings(settings.copyWith(embedThumbnail: v)),
                ),
                _divider(palette),
                _switchRow(
                  context,
                  palette,
                  title: strings.embedMetadataDefault,
                  value: settings.embedMetadata,
                  onChanged: (v) =>
                      _updateSettings(settings.copyWith(embedMetadata: v)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(BuildContext context, String title, IconData icon) {
    return Row(
      children: [
        Icon(icon, size: 18, color: SamColors.accent),
        const SizedBox(width: 8),
        Text(
          title,
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
        ),
      ],
    );
  }

  Widget _segmentedOption({
    required String label,
    IconData? icon,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final palette = SamPalette.of(context);
    return Expanded(
      child: LiquidPill(
        selected: selected,
        onTap: onTap,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[
              Icon(
                icon,
                size: 16,
                color: selected ? Colors.white : palette.inkPrimary,
              ),
              const SizedBox(width: 5),
            ],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: selected ? Colors.white : palette.inkPrimary,
                  fontWeight: FontWeight.w600,
                  fontSize: 12.5,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _toolStatusRow(
    BuildContext context,
    SamPalette palette, {
    required String name,
    required bool found,
    required String? version,
    required AppStrings strings,
  }) {
    final statusColor = found ? SamColors.success : SamColors.danger;
    return Row(
      children: [
        Icon(
          found ? Icons.check_circle_rounded : Icons.cancel_rounded,
          color: statusColor,
          size: 18,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            name,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
          ),
        ),
        if (version != null && version.isNotEmpty)
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 8),
            child: Text(
              version,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: palette.inkSecondary,
                  ),
            ),
          ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
          decoration: BoxDecoration(
            color: statusColor.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(9999),
          ),
          child: Text(
            found ? strings.toolFound : strings.toolMissing,
            style: TextStyle(
              color: statusColor,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }

  Widget _switchRow(
    BuildContext context,
    SamPalette palette, {
    required String title,
    String? subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
              ),
              if (subtitle != null && subtitle.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: palette.inkSecondary,
                        height: 1.35,
                      ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(width: 8),
        Switch.adaptive(
          value: value,
          activeTrackColor: SamColors.accent,
          onChanged: onChanged,
        ),
      ],
    );
  }

  Widget _buildAppUpdateCard(
    BuildContext context,
    SamPalette palette,
    AppStrings strings,
  ) {
    final installed = _installedVersion;
    final versionLabel = installed != null
        ? 'v${installed.versionName} (${strings.buildLabel} ${installed.versionCode})'
        : 'v1.0.0 (${strings.buildLabel} 1)';
    final update = _updateInfo;
    final hasUpdate = update != null && update.hasUpdate;
    final alreadyDownloaded = hasUpdate &&
        _downloadedApkPath != null &&
        _downloadedTag == update.tagName &&
        File(_downloadedApkPath!).existsSync();

    return LiquidGlassCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                Icons.system_update_alt_rounded,
                size: 19,
                color: SamColors.accent,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      strings.appUpdateTitle,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${strings.installedVersion}: $versionLabel',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: palette.inkSecondary,
                          ),
                    ),
                  ],
                ),
              ),
              if (_checkedUpToDate)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: SamColors.success.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(9999),
                  ),
                  child: Text(
                    strings.toolFound,
                    style: const TextStyle(
                      color: SamColors.success,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
          if (_checkedUpToDate) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                const Icon(
                  Icons.check_circle_outline_rounded,
                  size: 16,
                  color: SamColors.success,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    strings.appUpToDate,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: SamColors.success,
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                ),
              ],
            ),
          ],
          if (hasUpdate) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: SamColors.accent.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: SamColors.accent.withValues(alpha: 0.25),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${strings.appUpdateAvailable}: ${update.tagName}',
                          style: Theme.of(context)
                              .textTheme
                              .labelLarge
                              ?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: SamColors.accent,
                              ),
                        ),
                      ),
                      if (update.asset != null && update.asset!.size > 0)
                        Text(
                          FormatUtils.formatBytes(update.asset!.size),
                          style: Theme.of(context)
                              .textTheme
                              .labelSmall
                              ?.copyWith(color: palette.inkSecondary),
                        ),
                    ],
                  ),
                  if (update.body.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      update.body,
                      maxLines: 5,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: palette.inkPrimary,
                            height: 1.4,
                          ),
                    ),
                  ],
                ],
              ),
            ),
          ],
          if (_isDownloadingUpdate) ...[
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(9999),
              child: LinearProgressIndicator(
                value: _totalBytes > 0 ? _downloadProgress : null,
                minHeight: 7,
                backgroundColor: palette.borderGlass,
                valueColor: const AlwaysStoppedAnimation<Color>(
                  SamColors.accent,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _totalBytes > 0
                      ? '${(_downloadProgress * 100).toStringAsFixed(0)}%'
                      : strings.downloadingUpdate,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: SamColors.accent,
                        fontWeight: FontWeight.w700,
                      ),
                ),
                Text(
                  _totalBytes > 0
                      ? '${FormatUtils.formatBytes(_downloadedBytes)} / ${FormatUtils.formatBytes(_totalBytes)}'
                      : FormatUtils.formatBytes(_downloadedBytes),
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: palette.inkSecondary,
                      ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 14),
          if (hasUpdate)
            Row(
              children: [
                Expanded(
                  child: LiquidPrimaryButton(
                    label: _isDownloadingUpdate
                        ? strings.downloadingUpdate
                        : (alreadyDownloaded
                            ? strings.installNow
                            : strings.downloadAndInstall),
                    icon: Icons.download_for_offline_rounded,
                    isLoading: _isDownloadingUpdate,
                    expanded: true,
                    onPressed: _isDownloadingUpdate
                        ? null
                        : _handleDownloadAndInstall,
                  ),
                ),
                const SizedBox(width: 10),
                LiquidSecondaryButton(
                  label: strings.refreshTools,
                  icon: Icons.refresh_rounded,
                  onPressed: (_isCheckingAppUpdate || _isDownloadingUpdate)
                      ? null
                      : _handleCheckAppUpdate,
                ),
              ],
            )
          else
            LiquidPrimaryButton(
              label: _isCheckingAppUpdate
                  ? strings.checkingForAppUpdate
                  : strings.checkForAppUpdate,
              icon: Icons.cloud_download_outlined,
              isLoading: _isCheckingAppUpdate,
              expanded: true,
              onPressed: _isCheckingAppUpdate ? null : _handleCheckAppUpdate,
            ),
        ],
      ),
    );
  }

  Widget _divider(SamPalette palette) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Divider(color: palette.borderGlass, height: 1),
    );
  }
}
