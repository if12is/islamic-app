import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:islamic_app/core/localization/app_localizations.dart';
import 'package:islamic_app/core/theme/app_theme.dart';
import 'package:islamic_app/core/theme/design_tokens.dart';
import 'package:islamic_app/core/widgets/fajr_mark.dart';
import 'package:islamic_app/features/onboarding/presentation/widgets/splash_reveal.dart';

/// The app is «فجر المسلم»; the dawn prayer is still «الفجر».
void main() {
  test('the app carries its new name', () {
    expect(AppLocalizations.translate('ar', 'app_title'), 'فجر المسلم');
    expect(AppLocalizations.translate('en', 'app_title'), 'Fajr Al-Muslim');
    expect(
      File('android/app/src/main/AndroidManifest.xml').readAsStringSync(),
      contains('android:label="فجر المسلم"'),
    );
  });

  test('the prayer keeps its own name', () {
    expect(AppLocalizations.translate('ar', 'fajr'), 'الفجر');
    expect(AppLocalizations.translate('en', 'fajr'), 'Fajr');
  });

  testWidgets('the longer name fits a 320 dp screen with large text', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.reset);

    for (final widget in [
      const SplashCover(progress: AlwaysStoppedAnimation(0)),
      const Center(child: FajrLockup(markSize: 96)),
    ]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.from(AppTokens.light),
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 640),
              textScaler: TextScaler.linear(2),
            ),
            child: Scaffold(body: widget),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      for (final name in ['فجر المسلم', 'FAJR AL-MUSLIM']) {
        final box = tester.getRect(find.text(name));
        expect(box.left, greaterThanOrEqualTo(0), reason: name);
        expect(box.right, lessThanOrEqualTo(320), reason: name);
        final paragraph = tester.renderObject<RenderBox>(find.text(name));
        expect(
          paragraph.size.height,
          lessThan(name == 'FAJR AL-MUSLIM' ? 60 : 160),
          reason: '$name stays on one line',
        );
      }
    }
  });
}
