import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'native_bridge.dart';

/// A single downloadable asset attached to a GitHub release.
class ReleaseAsset {
  const ReleaseAsset({
    required this.name,
    required this.downloadUrl,
    required this.size,
  });

  final String name;
  final String downloadUrl;
  final int size;

  factory ReleaseAsset.fromJson(Map<String, dynamic> json) {
    final rawSize = json['size'];
    final parsedSize = rawSize is int
        ? rawSize
        : (rawSize is num
            ? rawSize.toInt()
            : int.tryParse(rawSize?.toString() ?? '') ?? 0);
    return ReleaseAsset(
      name: (json['name'] ?? '').toString(),
      downloadUrl: (json['browser_download_url'] ?? '').toString(),
      size: parsedSize,
    );
  }
}

/// Result of checking GitHub Releases for a newer Android APK.
class AppUpdateInfo {
  const AppUpdateInfo({
    required this.tagName,
    required this.name,
    required this.body,
    required this.publishedAt,
    required this.installedVersion,
    required this.hasUpdate,
    this.asset,
  });

  final String tagName;
  final String name;
  final String body;
  final String publishedAt;
  final AppVersionInfo installedVersion;
  final bool hasUpdate;
  final ReleaseAsset? asset;
}

/// Exception thrown by [AppUpdaterService] for HTTP or release errors.
class AppUpdateException implements Exception {
  const AppUpdateException(this.message, {this.isNoRelease = false});

  final String message;
  final bool isNoRelease;

  @override
  String toString() => 'AppUpdateException: $message';
}

/// Checks GitHub Releases for newer SamLoad Android APKs, streams the best
/// ABI-matching APK to app cache, and hands it to the native Android installer.
class AppUpdaterService {
  AppUpdaterService({
    NativeBridge? bridge,
    HttpClient Function()? httpClientFactory,
  })  : _bridge = bridge ?? NativeBridge.instance,
        _httpClientFactory = httpClientFactory ?? HttpClient.new;

  static const String latestReleaseUrl =
      'https://api.github.com/repos/samiadam2000-del/samload/releases/latest';
  static const String userAgent = 'SamLoad-Android';
  static const String updateFileName = 'samload_update.apk';

  final NativeBridge _bridge;
  final HttpClient Function() _httpClientFactory;

  Future<AppVersionInfo> getInstalledVersion() {
    return _bridge.getAppVersion();
  }

  /// Queries GitHub Releases `/latest` and compares against installed version.
  Future<AppUpdateInfo> checkForUpdate() async {
    final installed = await _bridge.getAppVersion();

    final client = _httpClientFactory();
    client.connectionTimeout = const Duration(seconds: 15);
    try {
      final request = await client.getUrl(Uri.parse(latestReleaseUrl));
      request.headers.set(HttpHeaders.userAgentHeader, userAgent);
      request.headers.set(
        HttpHeaders.acceptHeader,
        'application/vnd.github+json',
      );
      final response = await request.close();
      final rawBody = await response.transform(utf8.decoder).join();

      if (response.statusCode == HttpStatus.notFound) {
        throw const AppUpdateException(
          'No releases published yet.',
          isNoRelease: true,
        );
      }
      if (response.statusCode != HttpStatus.ok) {
        throw AppUpdateException(
          'GitHub API returned HTTP ${response.statusCode}.',
        );
      }

      final decoded = jsonDecode(rawBody);
      if (decoded is! Map<String, dynamic>) {
        throw const AppUpdateException('Unexpected GitHub release payload.');
      }

      final tagName = (decoded['tag_name'] ?? '').toString().trim();
      final name = (decoded['name'] ?? tagName).toString().trim();
      final body = (decoded['body'] ?? '').toString().trim();
      final publishedAt = (decoded['published_at'] ?? '').toString().trim();

      final rawAssets = decoded['assets'];
      final assets = <ReleaseAsset>[];
      if (rawAssets is List) {
        for (final item in rawAssets) {
          if (item is Map) {
            assets.add(
              ReleaseAsset.fromJson(
                item.map((k, v) => MapEntry(k.toString(), v)),
              ),
            );
          }
        }
      }

      final bestAsset = selectBestApkAsset(assets, installed.abi);
      final hasUpdate = isNewerVersion(
        tagName,
        installed.versionName,
        installed.versionCode,
      );

      return AppUpdateInfo(
        tagName: tagName,
        name: name,
        body: body,
        publishedAt: publishedAt,
        installedVersion: installed,
        hasUpdate: hasUpdate,
        asset: bestAsset,
      );
    } finally {
      client.close(force: true);
    }
  }

  /// Streams [url] into `getTemporaryDirectory()/samload_update.apk` and
  /// returns the local file path.
  Future<String> downloadApk(
    String url, {
    void Function(double progress, int received, int total)? onProgress,
  }) async {
    final tempDir = await getTemporaryDirectory();
    final targetFile = File('${tempDir.path}${Platform.pathSeparator}$updateFileName');
    if (await targetFile.exists()) {
      await targetFile.delete();
    }

    final client = _httpClientFactory();
    client.connectionTimeout = const Duration(seconds: 20);
    IOSink? sink;
    try {
      final request = await client.getUrl(Uri.parse(url));
      request.headers.set(HttpHeaders.userAgentHeader, userAgent);
      final response = await request.close();

      if (response.statusCode != HttpStatus.ok) {
        throw AppUpdateException(
          'Failed to download APK (HTTP ${response.statusCode}).',
        );
      }

      final total = response.contentLength;
      var received = 0;
      sink = targetFile.openWrite();

      await for (final chunk in response) {
        sink.add(chunk);
        received += chunk.length;
        if (onProgress != null) {
          final progress =
              total > 0 ? (received / total).clamp(0.0, 1.0) : 0.0;
          onProgress(progress, received, total > 0 ? total : 0);
        }
      }

      await sink.flush();
      await sink.close();
      sink = null;

      return targetFile.path;
    } catch (_) {
      if (sink != null) {
        await sink.close();
      }
      if (await targetFile.exists()) {
        await targetFile.delete();
      }
      rethrow;
    } finally {
      client.close(force: true);
    }
  }

  /// Launches Android's package installer for [filePath].
  Future<InstallApkResult> installApk(String filePath) {
    return _bridge.installApk(filePath);
  }

  /// Picks the best APK asset for [deviceAbi], falling back through
  /// `arm64-v8a` -> `armeabi-v7a` -> `x86_64` -> any `.apk`.
  static ReleaseAsset? selectBestApkAsset(
    List<ReleaseAsset> assets,
    String deviceAbi,
  ) {
    final apkAssets = assets
        .where(
          (a) =>
              a.name.toLowerCase().endsWith('.apk') &&
              a.downloadUrl.isNotEmpty,
        )
        .toList();
    if (apkAssets.isEmpty) return null;

    final normalizedDeviceAbi = deviceAbi.trim().toLowerCase();
    final priorityAbis = <String>[
      if (normalizedDeviceAbi.isNotEmpty) normalizedDeviceAbi,
      'arm64-v8a',
      'armeabi-v7a',
      'x86_64',
    ];

    final seen = <String>{};
    for (final abi in priorityAbis) {
      if (!seen.add(abi)) continue;
      for (final asset in apkAssets) {
        if (asset.name.toLowerCase().contains(abi)) {
          return asset;
        }
      }
    }

    return apkAssets.first;
  }

  /// Compares a GitHub release tag (e.g. `v1.0.0+5`, `v1.0.5`, `android-b5`)
  /// against the installed [installedVersionName] and [installedVersionCode].
  static bool isNewerVersion(
    String tagName,
    String installedVersionName,
    int installedVersionCode,
  ) {
    final normalizedTag = tagName.trim();
    if (normalizedTag.isEmpty) return false;

    final remoteSemver = _extractSemver(normalizedTag);
    final remoteBuild = _extractBuildNumber(normalizedTag);

    if (remoteSemver != null) {
      final installedSemver = _extractSemver(installedVersionName) ?? const [0, 0, 0];
      for (var i = 0; i < 3; i++) {
        if (remoteSemver[i] > installedSemver[i]) return true;
        if (remoteSemver[i] < installedSemver[i]) return false;
      }
      if (remoteBuild != null) {
        final effectiveInstalledBuild = normalizeInstalledBuildNumber(
          installedVersionCode,
          remoteBuild,
        );
        return remoteBuild > effectiveInstalledBuild;
      }
      return false;
    }

    if (remoteBuild != null) {
      final effectiveInstalledBuild = normalizeInstalledBuildNumber(
        installedVersionCode,
        remoteBuild,
      );
      return remoteBuild > effectiveInstalledBuild;
    }

    return false;
  }

  /// Flutter's `--split-per-abi` prefixes Android `versionCode` with an ABI
  /// multiplier (`1000` for armeabi-v7a, `2000` for arm64-v8a, `3000` for x86,
  /// `4000` for x86_64). Strip that prefix when comparing against a plain
  /// CI build number (e.g. `v1.0.0-b5` -> `5` vs installed `2004` -> `4`).
  static int normalizeInstalledBuildNumber(
    int installedVersionCode,
    int remoteBuild,
  ) {
    if (remoteBuild < 1000 &&
        installedVersionCode >= 1000 &&
        installedVersionCode < 10000) {
      return installedVersionCode % 1000;
    }
    return installedVersionCode;
  }

  static List<int>? _extractSemver(String input) {
    final match = RegExp(r'(\d+)\.(\d+)(?:\.(\d+))?').firstMatch(input);
    if (match == null) return null;
    return [
      int.parse(match.group(1)!),
      int.parse(match.group(2)!),
      int.tryParse(match.group(3) ?? '0') ?? 0,
    ];
  }

  static int? _extractBuildNumber(String input) {
    final plusMatch = RegExp(r'\+(\d+)').firstMatch(input);
    if (plusMatch != null) {
      return int.tryParse(plusMatch.group(1)!);
    }
    final buildTagMatch =
        RegExp(r'(?:^|[-_.])b(\d+)(?:$|\D)', caseSensitive: false)
            .firstMatch(input);
    if (buildTagMatch != null) {
      return int.tryParse(buildTagMatch.group(1)!);
    }
    return null;
  }
}
