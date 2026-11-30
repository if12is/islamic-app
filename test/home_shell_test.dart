import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:islamic_app/core/theme/app_theme.dart';
import 'package:islamic_app/core/theme/design_tokens.dart';
import 'package:islamic_app/core/widgets/app_glass_scope.dart';
import 'package:islamic_app/core/widgets/now_playing_strip.dart';
import 'package:islamic_app/features/home/presentation/pages/home_page.dart';
import 'package:islamic_app/shared/providers/app_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The real home shell — glass tab bar, search button, tabs — mounted the way
/// the app mounts it, at the sizes and directions it runs in. A debug-mode
/// RenderFlex overflow shows up here as an exception; in the release web build
/// it would be invisible, which is why this exists next to the screenshots.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory hiveDir;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await initializeThemeProvider();
    // The dashboard reads Hive boxes (prayer cache, reading progress).
    hiveDir = await Directory.systemTemp.createTemp('home_shell_test');
    Hive.init(hiveDir.path);
  });

  tearDown(() async {
    await Hive.close();
    if (await hiveDir.exists()) {
      await hiveDir.delete(recursive: true);
    }
  });

  Widget shell({String language = 'ar'}) {
    final light = AppTokens.light;
    final dark = AppTokens.dark;
    return ProviderScope(
      child: MaterialApp(
        theme: AppTheme.from(light),
        darkTheme: AppTheme.from(dark),
        locale: Locale(language),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        builder:
            (context, child) => AppGlassScope(
              lightTokens: light,
              darkTokens: dark,
              child: child!,
            ),
        // A gate that never opens keeps the notification router and the
        // update prompt (network) out of the test.
        home: HomePage(startupGate: Completer<void>().future),
      ),
    );
  }

  Future<void> pumpShell(
    WidgetTester tester, {
    required Size size,
    String language = 'ar',
    double textScale = 1.0,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await tester.pumpWidget(shell(language: language));
    // Let providers settle; the shell has no perpetual animation under test.
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 600));
  }

  for (final size in const [Size(320, 640), Size(390, 844), Size(768, 1024)]) {
    for (final language in ['ar', 'en']) {
      testWidgets(
        'the shell lays out at ${size.width.toInt()}×${size.height.toInt()} in $language',
        (tester) async {
          await pumpShell(tester, size: size, language: language);

          // The five destinations and the round search button are all there.
          final labels =
              language == 'ar'
                  ? ['الرئيسية', 'القرآن', 'الأذكار', 'الورد', 'الصلاة']
                  : ['Home', 'Quran', 'Azkar', 'Wird', 'Prayer'];
          for (final label in labels) {
            expect(find.text(label), findsWidgets, reason: label);
          }
          expect(
            find.bySemanticsLabel(language == 'ar' ? 'بحث' : 'Search'),
            findsWidgets,
          );

          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  testWidgets('the shell survives 1.3× text on the tightest phone', (
    tester,
  ) async {
    await pumpShell(tester, size: const Size(320, 640), textScale: 1.3);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the mini-player stays out of the way when nothing plays', (
    tester,
  ) async {
    await pumpShell(tester, size: const Size(390, 844));
    expect(find.byType(MiniPlayer), findsNothing);
  });

  testWidgets('every tab opens without an exception, in both languages', (
    tester,
  ) async {
    for (final language in ['ar', 'en']) {
      await pumpShell(tester, size: const Size(390, 844), language: language);
      final labels =
          language == 'ar'
              ? ['القرآن', 'الأذكار', 'الورد', 'الصلاة', 'الرئيسية']
              : ['Quran', 'Azkar', 'Wird', 'Prayer', 'Home'];
      for (final label in labels) {
        await tester.tap(find.text(label).first);
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pump(const Duration(milliseconds: 500));
        expect(tester.takeException(), isNull, reason: '$language · $label');
      }
    }
  });

  testWidgets('the search button opens the search sheet', (tester) async {
    await pumpShell(tester, size: const Size(390, 844));
    await tester.tap(find.bySemanticsLabel('بحث').first);
    // The dashboard ticks every second, so it never "settles": pump by hand.
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 400));
    }
    expect(find.text('أي آية هذه؟'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
