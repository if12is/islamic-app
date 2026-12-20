import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// `flutter build apk --split-per-abi` adds 1000 x the ABI to each APK's
/// versionCode (2000 on arm64-v8a), so the installed package's build number
/// is not the release's. A phone on 3664905 read 3666905 and was told the
/// newer 3665563 was nothing new. The APK build must stamp the plain number
/// into the app, and the update check must prefer it.
void main() {
  test('the APK build stamps the plain build number into the app', () {
    final workflow =
        File('.github/workflows/android-apk.yml').readAsStringSync();
    final start = workflow.indexOf('flutter build apk');
    expect(start, isNot(-1));
    final command = workflow.substring(start, workflow.indexOf('\n\n', start));
    expect(command, contains('--split-per-abi'));
    expect(
      command,
      contains(r'--dart-define=BUILD_CODE="${ANDROID_VERSION_CODE}"'),
    );
  });

  test('the update check prefers the stamped number to the package one', () {
    final source =
        File('lib/core/services/update_service.dart').readAsStringSync();
    final start = source.indexOf('static Future<int> currentBuildNumber()');
    expect(start, isNot(-1));
    final body = source.substring(start, source.indexOf('\n  }\n', start));
    expect(
      body.indexOf('stampedBuild'),
      lessThan(body.indexOf('PackageInfo.fromPlatform')),
    );
    expect(source, contains("int.fromEnvironment('BUILD_CODE')"));
  });
}
