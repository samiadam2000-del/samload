import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/models.dart';

/// Persists and restores [AppSettings] using [SharedPreferences].
class SettingsService {
  SettingsService({this._preferences});

  static const String _settingsKey = 'samload_app_settings_v1';

  SharedPreferences? _preferences;

  Future<SharedPreferences> _ensurePrefs() async {
    return _preferences ??= await SharedPreferences.getInstance();
  }

  /// Default settings tailored for SamLoad Mobile (Arabic RTL + dark theme).
  static AppSettings defaultSettings() {
    return const AppSettings(
      language: AppLanguage.ar,
      theme: AppTheme.dark,
      maxConcurrentDownloads: 2,
      wifiOnly: false,
      useAria2c: true,
      sponsorBlock: false,
      sponsorBlockCategories: <String>[
        'sponsor',
        'selfpromo',
        'interaction',
      ],
      saveToGallery: true,
      clipboardMonitor: true,
      autoUpdateYtDlp: true,
    );
  }

  /// Loads persisted settings or returns [defaultSettings] when absent/invalid.
  Future<AppSettings> load() async {
    try {
      final prefs = await _ensurePrefs();
      final raw = prefs.getString(_settingsKey);
      if (raw == null || raw.isEmpty) {
        return defaultSettings();
      }
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return AppSettings.fromJson(decoded);
      }
      if (decoded is Map) {
        return AppSettings.fromJson(Map<String, dynamic>.from(decoded));
      }
      return defaultSettings();
    } catch (_) {
      return defaultSettings();
    }
  }

  /// Saves [settings] to [SharedPreferences].
  Future<void> save(AppSettings settings) async {
    final prefs = await _ensurePrefs();
    await prefs.setString(_settingsKey, jsonEncode(settings.toJson()));
  }

  /// Resets persisted settings back to [defaultSettings].
  Future<AppSettings> reset() async {
    final defaults = defaultSettings();
    await save(defaults);
    return defaults;
  }
}
