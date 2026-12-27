import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:islamic_app/core/constants/app_constants.dart';
import 'package:islamic_app/core/services/app_audio.dart';
import 'package:islamic_app/core/theme/app_theme.dart';
import 'package:islamic_app/core/theme/design_tokens.dart';
import 'package:islamic_app/core/widgets/app_glass_scope.dart';
import 'package:islamic_app/core/widgets/app_shell_scope.dart';
import 'package:islamic_app/core/widgets/now_playing_strip.dart';
import 'package:islamic_app/features/home/presentation/pages/home_page.dart';
import 'package:islamic_app/features/home/presentation/widgets/shell_tab_bar.dart';
import 'package:islamic_app/features/quran/presentation/providers/surah_audio_provider.dart';
import 'package:islamic_app/shared/providers/app_providers.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart'
    show GlassScaffold;
import 'package:shared_preferences/shared_preferences.dart';

/// The real home shell — glass tab bar, search button, tabs — mounted the way
/// the app mounts it, at the sizes and directions it runs in. A debug-mode
/// RenderFlex overflow shows up here as an exception; in the release web build
/// it would be invisible, which is why this exists next to the screenshots.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory hiveDir;

  setUp(() async {
    // A place on file, as on any phone that has been opened before: the
    // dashboard no longer invents a city while the first fix is awaited.
    SharedPreferences.setMockInitialValues({
      AppConstants.userLatitudeKey: 30.0444,
      AppConstants.userLongitudeKey: 31.2357,
    });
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

  Widget shell({String language = 'ar', List<Override> overrides = const []}) {
    final light = AppTokens.light;
    final dark = AppTokens.dark;
    return ProviderScope(
      overrides: overrides,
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
    List<Override> overrides = const [],
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await tester.pumpWidget(shell(language: language, overrides: overrides));
    // Let providers settle; the shell has no perpetual animation under test.
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 600));
  }

  testWidgets('a hidden tab does not animate, and the glass does not sample', (
    tester,
  ) async {
    await pumpShell(tester, size: const Size(390, 844));

    bool ticking(int tab) =>
        (tester
                    .widget<IndexedStack>(find.byType(IndexedStack).first)
                    .children[tab]
                as TickerMode)
            .enabled;

    expect(ticking(0), isTrue);
    expect(
      tester
          .widget<GlassScaffold>(find.byType(GlassScaffold))
          .enableBackgroundSampling,
      isFalse,
    );

    await tester.tap(find.text('القرآن').first);
    await tester.pump(const Duration(milliseconds: 600));
    expect(ticking(0), isFalse);
    expect(ticking(1), isTrue);
  });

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

  group('the bar gets out of the way while scrolling', () {
    bool minimized(WidgetTester tester) =>
        tester
            .widget<ShellTabBar>(find.byType(ShellTabBar))
            .minimizeController
            .minimized;

    /// A finger drag in small steps, like a real one: the controller measures
    /// distance travelled across *updates*, so a single teleporting move would
    /// register as nothing.
    Future<void> drag(WidgetTester tester, double dy) async {
      final target =
          find
              .byWidgetPredicate(
                (w) => w is Scrollable && w.axis == Axis.vertical,
              )
              .first;
      final gesture = await tester.startGesture(tester.getCenter(target));
      final steps = (dy.abs() / 20).ceil();
      for (var i = 0; i < steps; i++) {
        await gesture.moveBy(Offset(0, dy.sign * 20));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await gesture.up();
      for (var i = 0; i < 3; i++) {
        await tester.pump(const Duration(milliseconds: 250));
      }
    }

    for (final size in const [
      Size(320, 640),
      Size(390, 844),
      Size(768, 1024),
    ]) {
      for (final language in ['ar', 'en']) {
        testWidgets(
          'down condenses, up restores · ${size.width.toInt()} · $language',
          (tester) async {
            await pumpShell(tester, size: size, language: language);
            expect(minimized(tester), isFalse);

            await drag(tester, -300);
            expect(minimized(tester), isTrue, reason: 'scrolling down');
            expect(tester.takeException(), isNull);

            await drag(tester, 200);
            expect(minimized(tester), isFalse, reason: 'scrolling up');
            expect(tester.takeException(), isNull);
          },
        );
      }
    }

    testWidgets(
      'the condensed circle shows the icon alone, not a squeezed label',
      (tester) async {
        await pumpShell(tester, size: const Size(320, 640));
        expect(find.text('الرئيسية'), findsWidgets);

        await drag(tester, -300);
        expect(minimized(tester), isTrue);
        expect(find.text('الرئيسية'), findsNothing);
        expect(find.byIcon(Icons.home_rounded), findsWidgets);

        await drag(tester, 200);
        expect(find.text('الرئيسية'), findsWidgets);
      },
    );

    testWidgets('a tab change brings the bar back', (tester) async {
      await pumpShell(tester, size: const Size(390, 844));
      await drag(tester, -300);
      expect(minimized(tester), isTrue);

      // The condensed bar shows only the open tab; tapping it expands, then
      // another tab can be chosen.
      await tester.tap(find.byIcon(Icons.home_rounded).first);
      await tester.pump(const Duration(milliseconds: 500));
      expect(minimized(tester), isFalse);
      await tester.tap(find.text('القرآن').first);
      await tester.pump(const Duration(milliseconds: 500));
      expect(minimized(tester), isFalse);
    });

    testWidgets('the mini-player condenses and returns with the bar', (
      tester,
    ) async {
      AppAudio.claim(AudioOwner.surah);
      addTearDown(() => AppAudio.release(AudioOwner.surah));
      await pumpShell(
        tester,
        size: const Size(390, 844),
        overrides: [surahAudioProvider.overrideWith(_PlayingSurah.new)],
      );

      expect(find.byType(MiniPlayer), findsOneWidget);
      final expandedWidth = tester.getSize(find.byType(MiniPlayer)).width;
      final expandedTop = tester.getTopLeft(find.byType(MiniPlayer)).dy;

      await drag(tester, -300);
      expect(minimized(tester), isTrue);
      expect(find.byType(MiniPlayer), findsOneWidget);
      expect(
        tester.getSize(find.byType(MiniPlayer)).width,
        lessThan(expandedWidth),
        reason: 'the player shrinks into the gap beside the condensed pill',
      );
      expect(
        tester.getTopLeft(find.byType(MiniPlayer)).dy,
        greaterThan(expandedTop),
        reason: 'and moves down with the bar',
      );

      await drag(tester, 200);
      expect(minimized(tester), isFalse);
      expect(tester.getSize(find.byType(MiniPlayer)).width, expandedWidth);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the content clearance does not change when it condenses', (
      tester,
    ) async {
      await pumpShell(tester, size: const Size(390, 844));
      // Padding is read from AppShellScope, which depends only on whether a
      // track is loaded — never on the scroll state — so nothing jumps.
      final before =
          AppShellScope.maybeOf(
            tester.element(find.byType(IndexedStack)),
          )!.extraBottomInset;
      await drag(tester, -300);
      final after =
          AppShellScope.maybeOf(
            tester.element(find.byType(IndexedStack)),
          )!.extraBottomInset;
      expect(after, before);
    });
  });
}

class _PlayingSurah extends SurahAudioController {
  @override
  SurahPlaybackState build() =>
      const SurahPlaybackState(surahNumber: 18, playing: true);
}
