import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:permission_handler/permission_handler.dart';

import 'models/models.dart';
import 'screens/history_screen.dart';
import 'screens/home_screen.dart';
import 'screens/queue_screen.dart';
import 'screens/settings_screen.dart';
import 'state/app_controller.dart';
import 'theme/liquid_glass_theme.dart';
import 'widgets/floating_nav_bar.dart';
import 'widgets/share_bottom_sheet.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: Colors.transparent,
    ),
  );
  runApp(const SamLoadApp());
}

/// InheritedNotifier scope exposing [AppController] across the widget tree.
class AppControllerScope extends InheritedNotifier<AppController> {
  const AppControllerScope({
    super.key,
    required AppController controller,
    required super.child,
  }) : super(notifier: controller);

  static AppController of(BuildContext context) {
    final scope =
        context.dependOnInheritedWidgetOfExactType<AppControllerScope>();
    assert(scope != null, 'No AppControllerScope found in context');
    return scope!.notifier!;
  }
}

class SamLoadApp extends StatefulWidget {
  const SamLoadApp({
    super.key,
    this.controller,
    this.autoInitialize = true,
  });

  final AppController? controller;
  final bool autoInitialize;

  @override
  State<SamLoadApp> createState() => _SamLoadAppState();
}

class _SamLoadAppState extends State<SamLoadApp> {
  late final AppController _controller;
  late final bool _ownsController;
  late final AppLifecycleListener _lifecycleListener;

  @override
  void initState() {
    super.initState();
    _ownsController = widget.controller == null;
    _controller = widget.controller ?? AppController();
    _lifecycleListener = AppLifecycleListener(
      onResume: _controller.checkClipboardOnResume,
    );
    if (widget.autoInitialize) {
      _controller.initialize();
      _requestNotificationPermission();
    }
  }

  Future<void> _requestNotificationPermission() async {
    if (!Platform.isAndroid) return;
    try {
      final status = await Permission.notification.status;
      if (status.isDenied) {
        await Permission.notification.request();
      }
    } catch (_) {
      // Non-fatal if permission channel is unavailable (e.g. in tests).
    }
  }

  @override
  void dispose() {
    _lifecycleListener.dispose();
    if (_ownsController) {
      _controller.dispose();
    }
    super.dispose();
  }

  ThemeMode _resolveThemeMode(AppTheme theme) {
    switch (theme) {
      case AppTheme.light:
        return ThemeMode.light;
      case AppTheme.dark:
        return ThemeMode.dark;
      case AppTheme.system:
        return ThemeMode.system;
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppControllerScope(
      controller: _controller,
      child: ListenableBuilder(
        listenable: _controller,
        builder: (context, _) {
          final settings = _controller.settings;
          return MaterialApp(
            title: 'SamLoad',
            debugShowCheckedModeBanner: false,
            theme: SamTheme.light(),
            darkTheme: SamTheme.dark(),
            themeMode: _resolveThemeMode(settings.theme),
            locale: Locale(settings.language.value),
            supportedLocales: const [
              Locale('ar'),
              Locale('en'),
            ],
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: _MainShell(controller: _controller),
          );
        },
      ),
    );
  }
}

class _MainShell extends StatefulWidget {
  const _MainShell({required this.controller});

  final AppController controller;

  @override
  State<_MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<_MainShell> {
  int _currentIndex = 0;
  bool _isShareSheetOpen = false;
  final ValueNotifier<String?> _externalUrlNotifier = ValueNotifier(null);

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_handleControllerUpdate);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _handleControllerUpdate();
    });
  }

  @override
  void dispose() {
    widget.controller.removeListener(_handleControllerUpdate);
    _externalUrlNotifier.dispose();
    super.dispose();
  }

  void _handleControllerUpdate() {
    final pendingUrl = widget.controller.pendingSharedUrl;
    if (pendingUrl != null &&
        pendingUrl.isNotEmpty &&
        !_isShareSheetOpen &&
        mounted) {
      _isShareSheetOpen = true;
      widget.controller.clearPendingSharedUrl();
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) {
          _isShareSheetOpen = false;
          return;
        }
        await ShareBottomSheet.show(
          context,
          controller: widget.controller,
          sharedUrl: pendingUrl,
          onOpenFullOptions: (url) {
            if (!mounted) return;
            setState(() => _currentIndex = 0);
            _externalUrlNotifier.value = url;
          },
        );
        _isShareSheetOpen = false;
        // Re-check in case another share arrived while the sheet was open.
        _handleControllerUpdate();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    return Scaffold(
      extendBody: true,
      body: AmbientBackdrop(
        child: Stack(
          children: [
            IndexedStack(
              index: _currentIndex,
              children: [
                HomeScreen(
                  controller: controller,
                  externalUrlNotifier: _externalUrlNotifier,
                  onNavigateToQueue: () => setState(() => _currentIndex = 1),
                  onNavigateToHistory: () => setState(() => _currentIndex = 2),
                ),
                QueueScreen(
                  controller: controller,
                  onGoToHome: () => setState(() => _currentIndex = 0),
                ),
                HistoryScreen(controller: controller),
                SettingsScreen(controller: controller),
              ],
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: FloatingNavBar(
                currentIndex: _currentIndex,
                onTap: (index) => setState(() => _currentIndex = index),
                strings: controller.strings,
                activeDownloadCount: controller.activeDownloadCount,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
