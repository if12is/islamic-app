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

  test('the privacy policy says what is sent, in both languages', () {
    final page = File('docs/privacy.html').readAsStringSync();
    for (final words in [
      'Firebase Crashlytics',
      'Shorebird',
      'تقارير الأعطال',
      'فحص التحديثات',
      'Send crash reports',
    ]) {
      expect(page, contains(words));
    }
    expect(page, isNot(contains('no analytics or tracking SDKs')));
    expect(page, isNot(contains('collects no personal data')));
  });

  test('nothing is collected before the app has read the choice', () {
    final manifest =
        File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
    expect(
      manifest,
      matches(
        RegExp(
          r'firebase_crashlytics_collection_enabled"\s+android:value="false"',
        ),
      ),
    );
  });

  test('Firebase is applied only when its config file is there', () {
    final gradle = File('android/app/build.gradle.kts').readAsStringSync();
    expect(gradle, contains('if (file("google-services.json").exists()) {'));
    expect(
      File('android/.gitignore').readAsStringSync(),
      contains('app/google-services.json'),
    );
  });

  test('code push is for the Play edition only, and only when set up', () {
    final play = File('.github/workflows/play-store.yml').readAsStringSync();
    expect(play, contains("if: steps.codepush.outputs.enabled != 'true'"));
    expect(play, contains('flutter build appbundle --release'));
    expect(play, contains('shorebird release android'));
    final apk = File('.github/workflows/android-apk.yml').readAsStringSync();
    expect(apk, isNot(contains('shorebird')));
    // Listed as an asset only by CI, so no other build needs the file.
    expect(
      File('pubspec.yaml').readAsStringSync(),
      isNot(contains('shorebird.yaml')),
    );
  });

  test('a patch is manual, and built like its release', () {
    final patch =
        File('.github/workflows/shorebird-patch.yml').readAsStringSync();
    expect(patch, contains('workflow_dispatch:'));
    expect(patch, isNot(contains('push:')));
    expect(patch, isNot(contains('--allow-native-diffs')));
    for (final same in [
      'FAJR_STORE: play',
      '--dart-define=STORE=play',
      r'--dart-define=MAPS_EMBED_KEY="${MAPS_EMBED_KEY:-}"',
      './scripts/shorebird_config.sh',
    ]) {
      expect(patch, contains(same));
    }
  });
}
