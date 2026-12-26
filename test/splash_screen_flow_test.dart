import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:islamic_app/core/constants/app_constants.dart';
import 'package:islamic_app/core/theme/app_theme.dart';
import 'package:islamic_app/core/theme/design_tokens.dart';
import 'package:islamic_app/core/widgets/app_glass_scope.dart';
import 'package:islamic_app/features/home/presentation/pages/home_page.dart';
import 'package:islamic_app/features/onboarding/presentation/pages/splash_screen.dart';
import 'package:islamic_app/features/onboarding/presentation/widgets/splash_reveal.dart';
import 'package:islamic_app/shared/providers/app_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The splash's job — decide onboarding vs home, and for a returning user
/// reveal the shell that is already built underneath — not just its numbers.
///
/// Real I/O (temp dir, Hive, preferences) is done in `setUp`, not in the test
/// body: the body runs in FakeAsync, where a real future never completes.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory hiveDir;

  Future<void> boot({required bool firstLaunch}) async {
    SharedPreferences.setMockInitialValues({
      if (!firstLaunch) AppConstants.isFirstLaunchKey: false,
    });
    await initializeThemeProvider();
    hiveDir = await Directory.systemTemp.createTemp('splash_flow_test');
    Hive.init(hiveDir.path);
  }

  tearDown(() async {
    await Hive.close();
    if (await hiveDir.exists()) {
      await hiveDir.delete(recursive: true);
    }
  });

  Widget app({bool reduceMotion = false}) {
    final light = AppTokens.light;
    final dark = AppTokens.dark;
    return ProviderScope(
      child: MaterialApp(
        theme: AppTheme.from(light),
        darkTheme: AppTheme.from(dark),
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        builder:
            (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(disableAnimations: reduceMotion),
              child: AppGlassScope(
                lightTokens: light,
                darkTokens: dark,
                child: child!,
              ),
            ),
        home: const SplashScreen(),
      ),
    );
  }

  void phone(WidgetTester tester) {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  group('a returning user', () {
    setUp(() => boot(firstLaunch: false));

    testWidgets('the shell is built under the logo, then uncovered', (
      tester,
    ) async {
      phone(tester);
      await tester.pumpWidget(app());
      await tester.pump(const Duration(milliseconds: 100));

      // Both exist at once: that is what makes it a reveal, not a replace.
      expect(find.byType(HomePage), findsOneWidget);
      expect(find.byType(SplashCover), findsOneWidget);
      expect(find.text('FAJR AL-MUSLIM'), findsOneWidget);

      // The 600 ms hold, then the pop.
      await tester.pump(const Duration(milliseconds: 700));
      expect(find.byType(SplashCover), findsOneWidget);

      // Past the reveal, the cover is gone and the shell stayed mounted.
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 250));
      }
      expect(find.byType(SplashCover), findsNothing);
      expect(find.byType(HomePage), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('reduce motion reveals with a short fade', (tester) async {
      phone(tester);
      await tester.pumpWidget(app(reduceMotion: true));
      // 600 ms hold + 240 ms fade, with margin — far less than the full reveal.
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 150));
      }
      expect(find.byType(SplashCover), findsNothing);
      expect(find.byType(HomePage), findsOneWidget);
    });
  });

  group('a first launch', () {
    setUp(() => boot(firstLaunch: true));

    testWidgets('does not build the shell under the logo', (tester) async {
      phone(tester);
      await tester.pumpWidget(app());
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.byType(HomePage), findsNothing);
      expect(find.byType(SplashCover), findsOneWidget);

      // Tear down before the 600 ms hold ends (it would go on to onboarding),
      // then let that timer run out against an unmounted splash.
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 700));
    });
  });
}
