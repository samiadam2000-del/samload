import 'package:flutter_test/flutter_test.dart';
import 'package:samload_mobile/services/app_updater_service.dart';
import 'package:samload_mobile/services/native_bridge.dart';

void main() {
  group('AppUpdaterService.isNewerVersion', () {
    test('detects newer semver tags', () {
      expect(AppUpdaterService.isNewerVersion('v1.0.5', '1.0.0', 1), isTrue);
      expect(AppUpdaterService.isNewerVersion('v1.1.0', '1.0.9', 9), isTrue);
      expect(AppUpdaterService.isNewerVersion('2.0.0', '1.9.9', 50), isTrue);
      expect(AppUpdaterService.isNewerVersion('v1.0.0', '1.0.0', 1), isFalse);
      expect(AppUpdaterService.isNewerVersion('v0.9.9', '1.0.0', 1), isFalse);
    });

    test('compares build numbers on matching semver tags', () {
      expect(AppUpdaterService.isNewerVersion('v1.0.0+5', '1.0.0', 1), isTrue);
      expect(AppUpdaterService.isNewerVersion('v1.0.0+5', '1.0.0', 5), isFalse);
      expect(AppUpdaterService.isNewerVersion('v1.0.0+4', '1.0.0', 5), isFalse);
    });

    test('supports build-only tags such as android-b5', () {
      expect(
        AppUpdaterService.isNewerVersion('android-b5', '1.0.0', 1),
        isTrue,
      );
      expect(
        AppUpdaterService.isNewerVersion('android-b5', '1.0.0', 5),
        isFalse,
      );
      expect(
        AppUpdaterService.isNewerVersion('android-b3', '1.0.0', 5),
        isFalse,
      );
    });

    test('handles Flutter --split-per-abi versionCode ABI offsets (1000/2000/4000)', () {
      // arm64-v8a build 4 has versionCode 2004; remote v1.0.0-b5 has build 5.
      expect(AppUpdaterService.isNewerVersion('v1.0.0-b5', '1.0.0', 2004), isTrue);
      expect(AppUpdaterService.isNewerVersion('v1.0.0-b5', '1.0.0', 2005), isFalse);
      expect(AppUpdaterService.isNewerVersion('v1.0.0-b4', '1.0.0', 2005), isFalse);
      // armeabi-v7a (1000+) and x86_64 (4000+)
      expect(AppUpdaterService.isNewerVersion('v1.0.0-b6', '1.0.0', 1005), isTrue);
      expect(AppUpdaterService.isNewerVersion('v1.0.0-b6', '1.0.0', 4005), isTrue);
      expect(AppUpdaterService.isNewerVersion('v1.0.0-b6', '1.0.0', 4006), isFalse);
    });
  });

  group('AppUpdaterService.selectBestApkAsset', () {
    const assets = [
      ReleaseAsset(
        name: 'samload-x86_64.apk',
        downloadUrl: 'https://example.com/x86_64.apk',
        size: 100,
      ),
      ReleaseAsset(
        name: 'samload-armeabi-v7a.apk',
        downloadUrl: 'https://example.com/v7a.apk',
        size: 100,
      ),
      ReleaseAsset(
        name: 'samload-arm64-v8a.apk',
        downloadUrl: 'https://example.com/arm64.apk',
        size: 100,
      ),
      ReleaseAsset(
        name: 'checksums.txt',
        downloadUrl: 'https://example.com/checksums.txt',
        size: 10,
      ),
    ];

    test('picks device ABI match first', () {
      expect(
        AppUpdaterService.selectBestApkAsset(assets, 'arm64-v8a')?.name,
        'samload-arm64-v8a.apk',
      );
      expect(
        AppUpdaterService.selectBestApkAsset(assets, 'armeabi-v7a')?.name,
        'samload-armeabi-v7a.apk',
      );
      expect(
        AppUpdaterService.selectBestApkAsset(assets, 'x86_64')?.name,
        'samload-x86_64.apk',
      );
    });

    test('falls back to arm64-v8a -> armeabi-v7a -> x86_64 -> any apk', () {
      expect(
        AppUpdaterService.selectBestApkAsset(assets, 'unknown-abi')?.name,
        'samload-arm64-v8a.apk',
      );
      const universalOnly = [
        ReleaseAsset(
          name: 'samload-release.apk',
          downloadUrl: 'https://example.com/universal.apk',
          size: 100,
        ),
      ];
      expect(
        AppUpdaterService.selectBestApkAsset(universalOnly, 'arm64-v8a')?.name,
        'samload-release.apk',
      );
    });
  });

  group('NativeBridge updater models', () {
    test('parses AppVersionInfo and InstallApkResult maps', () {
      final version = AppVersionInfo.fromMap({
        'versionName': '1.2.3',
        'versionCode': 7,
        'abi': 'arm64-v8a',
      });
      expect(version.versionName, '1.2.3');
      expect(version.versionCode, 7);
      expect(version.abi, 'arm64-v8a');

      final install = InstallApkResult.fromMap({
        'started': false,
        'needsPermission': true,
      });
      expect(install.started, isFalse);
      expect(install.needsPermission, isTrue);
    });
  });
}
