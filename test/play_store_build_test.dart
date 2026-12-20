import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:islamic_app/core/constants/distribution.dart';
import 'package:islamic_app/core/services/play_update_service.dart';

/// The Google Play edition must not carry what Play's policies forbid, and
/// the GitHub edition must keep working as before.
void main() {
  test('a normal build is the GitHub edition', () {
    expect(AppDistribution.isPlayStore, isFalse);
    expect(PlayUpdateService.isSupported, isFalse);
  });

  test('the Play manifest removes the forbidden permissions', () {
    final overlay =
        File(
          'android/app/src/playStore/AndroidManifest.xml',
        ).readAsStringSync();
    for (final permission in [
      'REQUEST_INSTALL_PACKAGES',
      'USE_EXACT_ALARM',
      'REQUEST_IGNORE_BATTERY_OPTIMIZATIONS',
    ]) {
      expect(
        RegExp(
          'android.permission.$permission"\\s+tools:node="remove"',
        ).hasMatch(overlay),
        isTrue,
        reason: '$permission must be removed in the Play build',
      );
    }
    expect(overlay, contains('OtaUpdateFileProvider'));
  });

  test('Gradle applies the overlay only for FAJR_STORE=play', () {
    final gradle = File('android/app/build.gradle.kts').readAsStringSync();
    expect(gradle, contains('System.getenv("FAJR_STORE") == "play"'));
    expect(gradle, contains('src/playStore/AndroidManifest.xml'));
  });

  test('the Play edition has its own id, the GitHub one keeps its own', () {
    final gradle = File('android/app/build.gradle.kts').readAsStringSync();
    // com.if12is.fajr was already taken on Google Play.
    expect(gradle, contains('applicationId = "com.if12is.fajr"'));
    final play = gradle.indexOf('if (playStoreBuild) {');
    expect(play, isNot(-1));
    expect(
      gradle.indexOf('defaultConfig.applicationId = "com.if12is.alfajr"'),
      greaterThan(play),
    );
    expect(AppDistribution.packageName, 'com.if12is.fajr');
    expect(AppDistribution.playStoreUrl, endsWith('id=com.if12is.alfajr'));
  });

  test('the Play workflow builds the Play edition', () {
    final workflow =
        File('.github/workflows/play-store.yml').readAsStringSync();
    expect(workflow, contains('FAJR_STORE: play'));
    expect(workflow, contains('--dart-define=STORE=play'));
    expect(workflow, contains('packageName: com.if12is.alfajr'));
  });

  test('the privacy policy is published with the site', () {
    final page = File('docs/privacy.html').readAsStringSync();
    expect(page, contains('com.if12is.alfajr'));
    expect(page, contains('Privacy Policy'));
  });
}
