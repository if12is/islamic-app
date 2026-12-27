import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:islamic_app/core/constants/app_constants.dart';
import 'package:islamic_app/core/theme/app_theme.dart';
import 'package:islamic_app/core/theme/design_tokens.dart';
import 'package:islamic_app/core/widgets/app_glass_scope.dart';
import 'package:islamic_app/features/home/presentation/pages/home_page.dart';
import 'package:islamic_app/features/home/presentation/widgets/shell_search_sheet.dart';
import 'package:islamic_app/features/onboarding/presentation/pages/onboarding_page.dart';
import 'package:islamic_app/features/onboarding/presentation/pages/splash_screen.dart';
import 'package:islamic_app/features/onboarding/presentation/widgets/splash_reveal.dart';
import 'package:islamic_app/shared/providers/app_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The system back button and gesture, on the shell and on the welcome steps.
///
/// A tester pressed back on the Quran tab and was thrown out of the app.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory hiveDir;

  /// How many times the app asked the system to close it.
  var exits = 0;

  Future<void> boot({bool firstLaunch = false}) async {
    SharedPreferences.setMockInitialValues({
      if (!firstLaunch) AppConstants.isFirstLaunchKey: false,
      AppConstants.userLatitudeKey: 30.0444,
      AppConstants.userLongitudeKey: 31.2357,
    });
    await initializeThemeProvider();
    hiveDir = await Directory.systemTemp.createTemp('back_button_test');
    Hive.init(hiveDir.path);
  }

  setUp(() => exits = 0);

  tearDown(() async {
    await Hive.close();
    if (await hiveDir.exists()) {
      await hiveDir.delete(recursive: true);
    }
  });

  void watchExits(WidgetTester tester) {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'SystemNavigator.pop') {
          exits++;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
  }

  Widget app(Widget home, {String language = 'ar'}) {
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
        home: home,
      ),
    );
  }

  /// The dashboard ticks every second, so nothing here ever "settles".
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
  }

  Future<void> start(
    WidgetTester tester,
    Widget home, {
    String language = 'ar',
  }) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    watchExits(tester);
    await tester.pumpWidget(app(home, language: language));
    await settle(tester);
  }

  Future<void> back(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await settle(tester);
  }

  int tab(WidgetTester tester) =>
      tester.widget<IndexedStack>(find.byType(IndexedStack).first).index!;

  const question = 'تخرج من التطبيق؟';

  group('the shell', () {
    setUp(boot);

    testWidgets('back from any other tab goes home, not out', (tester) async {
      await start(tester, const HomePage());

      for (final label in ['القرآن', 'الأذكار', 'الورد', 'الصلاة']) {
        await tester.tap(find.text(label).first);
        await settle(tester);
        expect(tab(tester), isNot(0), reason: label);

        await back(tester);
        expect(tab(tester), 0, reason: label);
        expect(find.text(question), findsNothing, reason: label);
        expect(exits, 0, reason: label);
      }
    });

    testWidgets('back on home asks first, and yes leaves', (tester) async {
      await start(tester, const HomePage());

      await back(tester);
      expect(find.text(question), findsOneWidget);
      expect(exits, 0);

      await tester.tap(find.text('خروج'));
      await settle(tester);
      expect(exits, 1);
    });

    testWidgets('staying, tapping outside and back again all stay', (
      tester,
    ) async {
      await start(tester, const HomePage());

      await back(tester);
      await tester.tap(find.text('البقاء'));
      await settle(tester);
      expect(find.text(question), findsNothing);

      await back(tester);
      expect(find.text(question), findsOneWidget);
      await tester.tapAt(const Offset(8, 8));
      await settle(tester);
      expect(find.text(question), findsNothing);

      await back(tester);
      expect(find.text(question), findsOneWidget);
      await back(tester);
      expect(find.text(question), findsNothing);

      expect(find.byType(HomePage), findsOneWidget);
      expect(exits, 0);
    });

    testWidgets('two quick presses never stack two questions', (tester) async {
      await start(tester, const HomePage());

      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(find.text(question), findsOneWidget);
      await back(tester);
      expect(find.text(question), findsNothing);
      expect(exits, 0);
    });

    testWidgets('the question is asked in English too', (tester) async {
      await start(tester, const HomePage(), language: 'en');
      await back(tester);
      expect(find.text('Leave the app?'), findsOneWidget);
      expect(find.text('Exit'), findsOneWidget);
      expect(find.text('Stay'), findsOneWidget);
    });

    testWidgets('a page above the shell just closes', (tester) async {
      await start(tester, const HomePage());
      unawaited(
        tester
            .state<NavigatorState>(find.byType(Navigator).first)
            .push(
              MaterialPageRoute<void>(
                builder: (_) => const Scaffold(body: Text('pushed')),
              ),
            ),
      );
      await settle(tester);

      await back(tester);
      expect(find.text('pushed'), findsNothing);
      expect(find.text(question), findsNothing);
      expect(exits, 0);
    });

    testWidgets('a sheet above the shell just closes', (tester) async {
      await start(tester, const HomePage());
      await tester.tap(find.bySemanticsLabel('بحث').first);
      await settle(tester);
      expect(find.byType(ShellSearchSheet), findsOneWidget);

      await back(tester);
      expect(find.byType(ShellSearchSheet), findsNothing);
      expect(find.text(question), findsNothing);
      expect(exits, 0);
    });

    testWidgets('nothing is asked while the shell is still covered', (
      tester,
    ) async {
      final gate = Completer<void>();
      await start(tester, HomePage(startupGate: gate.future));

      await back(tester);
      expect(find.text(question), findsNothing);
      expect(exits, 0);
    });
  });

  group('behind the splash', () {
    setUp(boot);

    testWidgets('the revealed shell answers back', (tester) async {
      await start(tester, const SplashScreen());
      for (var i = 0; i < 3; i++) {
        await settle(tester);
      }
      expect(find.byType(SplashCover), findsNothing);

      await tester.tap(find.text('القرآن').first);
      await settle(tester);
      await back(tester);
      expect(tab(tester), 0);

      await back(tester);
      expect(find.text(question), findsOneWidget);
      expect(exits, 0);
    });

    testWidgets('back during the logo neither asks nor leaves', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      watchExits(tester);
      await tester.pumpWidget(app(const SplashScreen()));
      await tester.pump(const Duration(milliseconds: 100));

      await tester.binding.handlePopRoute();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(SplashCover), findsOneWidget);
      expect(find.text(question), findsNothing);
      expect(exits, 0);

      for (var i = 0; i < 4; i++) {
        await settle(tester);
      }
    });
  });

  group('the welcome steps', () {
    setUp(() => boot(firstLaunch: true));

    testWidgets('back goes to the step before', (tester) async {
      await start(tester, const OnboardingPage());
      await tester.tap(find.text('التالي'));
      await settle(tester);
      await tester.tap(find.text('التالي'));
      await settle(tester);
      expect(find.text('الخطوة 3 من 4'), findsOneWidget);

      await back(tester);
      expect(find.text('الخطوة 2 من 4'), findsOneWidget);
      await back(tester);
      expect(find.text('الخطوة 1 من 4'), findsOneWidget);
      expect(exits, 0);
    });

    testWidgets('back on the first step leaves, as before', (tester) async {
      await start(tester, const OnboardingPage());
      await back(tester);
      expect(exits, 1);
    });

    testWidgets('the shell that replaces the welcome answers back', (
      tester,
    ) async {
      await start(tester, const OnboardingPage());
      await tester.tap(find.text('تخطي'));
      for (var i = 0; i < 8; i++) {
        await settle(tester);
      }
      expect(find.byType(HomePage), findsOneWidget);
      expect(find.byType(OnboardingPage), findsNothing);

      await back(tester);
      expect(find.text(question), findsOneWidget);
      expect(exits, 0);
    });
  });
}
