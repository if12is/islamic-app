import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:islamic_app/core/theme/app_theme.dart';
import 'package:islamic_app/core/theme/design_tokens.dart';
import 'package:islamic_app/core/widgets/app_glass_scope.dart';
import 'package:islamic_app/core/widgets/shortcut_grid.dart';
import 'package:islamic_app/features/home/domain/custom_wird.dart';
import 'package:islamic_app/features/home/presentation/pages/wird_page.dart';
import 'package:islamic_app/features/home/presentation/providers/ayah_provider.dart';
import 'package:islamic_app/features/home/presentation/providers/daily_wird_provider.dart';
import 'package:islamic_app/features/home/presentation/widgets/ayah_of_day_card.dart';
import 'package:islamic_app/features/home/presentation/widgets/daily_wird_card.dart';
import 'package:islamic_app/features/home/presentation/widgets/last_read_card.dart';
import 'package:islamic_app/features/home/presentation/widgets/prayer_hero.dart';
import 'package:islamic_app/features/onboarding/presentation/pages/onboarding_page.dart';
import 'package:islamic_app/features/prayer_times/domain/entities/prayer_times_entity.dart';
import 'package:islamic_app/shared/providers/app_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The dashboard's pieces, the wird tab and the onboarding, mounted the way the
/// app mounts them at the sizes, languages, themes and text scales it runs in.
/// A RenderFlex overflow is an exception in a debug test and invisible in the
/// release web build, which is why this exists next to the screenshots.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> boot({Map<String, Object> prefs = const {}}) async {
    SharedPreferences.setMockInitialValues(prefs);
    await initializeThemeProvider();
  }

  const prayers = [
    PrayerEntity(name: 'Fajr', time: '04:12'),
    PrayerEntity(name: 'Sunrise', time: '05:40'),
    PrayerEntity(name: 'Dhuhr', time: '11:48'),
    PrayerEntity(name: 'Asr', time: '14:36'),
    PrayerEntity(name: 'Maghrib', time: '17:02'),
    PrayerEntity(name: 'Isha', time: '18:30'),
  ];

  const wird = DailyWird(
    tasks: [
      WirdTask(id: 'quran', titleKey: 'wird_quran', done: 2, target: 4),
      WirdTask(
        id: 'morning',
        titleKey: 'wird_morning_azkar',
        done: 31,
        target: 31,
      ),
      WirdTask(
        id: 'evening',
        titleKey: 'wird_evening_azkar',
        done: 0,
        target: 30,
        dueNow: false,
      ),
      WirdTask(id: 'tasbeeh', titleKey: 'wird_tasbeeh', done: 3, target: 7),
    ],
  );

  final ayah = <String, dynamic>{
    'number': 1,
    'text': 'إِنَّ مَعَ الْعُسْرِ يُسْرًا',
    'numberInSurah': 6,
    'surah': {'name': 'سُورَةُ الشرح', 'englishName': 'Ash-Sharh'},
  };

  Widget app(
    Widget home, {
    required String language,
    required bool dark,
    bool wirdFails = false,
    bool ayahFails = false,
  }) {
    final light = AppTokens.light;
    final night = AppTokens.dark;
    return ProviderScope(
      overrides: [
        dailyWirdProvider.overrideWith(
          (ref) async => wirdFails ? throw Exception('x') : wird,
        ),
        dailyAyahProvider.overrideWith(
          (ref) async => ayahFails ? throw Exception('offline') : ayah,
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.from(light),
        darkTheme: AppTheme.from(night),
        themeMode: dark ? ThemeMode.dark : ThemeMode.light,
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
              darkTokens: night,
              child: child!,
            ),
        home: Directionality(
          textDirection:
              language == 'ar' ? TextDirection.rtl : TextDirection.ltr,
          child: home,
        ),
      ),
    );
  }

  Future<void> pump(
    WidgetTester tester,
    Widget widget, {
    required Size size,
    double textScale = 1.0,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(widget);
    // The hero ticks every second, so the tree never "settles": pump by hand.
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  Widget dashboardPieces() {
    return Scaffold(
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          PrayerHero(
            prayers: prayers,
            dateLabel: '٢٠ جمادى الآخرة ١٤٤٨',
            locationLabel: 'دمنهور، البحيرة، مصر',
            onOpenPrayers: () {},
          ),
          const SizedBox(height: 16),
          LastReadCard(
            label: 'آخر قراءة',
            title: 'الكهف',
            position: 'الآية ٤٥ من ١١٠ · صفحة ٢٩٨',
            progress: 0.41,
            progressLabel: '٤١٪ من السورة',
            actionLabel: 'استمر في التلاوة',
            onTap: () {},
            secondaryLabel: 'السجل',
            onSecondaryTap: () {},
          ),
          const SizedBox(height: 16),
          ShortcutGrid(
            animate: true,
            items: [
              for (var i = 0; i < 9; i++)
                ShortcutItem(
                  icon: Icons.star_rounded,
                  label: 'اتجاه القبلة الطويل جداً $i',
                  badge: i == 1 ? '٤' : null,
                  highlighted: i < 2,
                  onTap: () {},
                ),
            ],
          ),
          const SizedBox(height: 16),
          const DailyWirdCard(),
          const SizedBox(height: 16),
          const AyahOfDayCard(),
        ],
      ),
    );
  }

  group('The dashboard lays out', () {
    for (final size in const [
      Size(320, 640),
      Size(390, 844),
      Size(768, 1024),
    ]) {
      for (final language in ['ar', 'en']) {
        for (final dark in [false, true]) {
          testWidgets(
            '${size.width.toInt()}×${size.height.toInt()} · $language · '
            '${dark ? 'dark' : 'light'}',
            (tester) async {
              await boot();
              await pump(
                tester,
                app(dashboardPieces(), language: language, dark: dark),
                size: size,
              );
              expect(tester.takeException(), isNull);
              expect(find.byType(PrayerArc), findsOneWidget);
              expect(find.byType(LastReadCard), findsOneWidget);
            },
          );
        }
      }
    }

    testWidgets('at 1.3× text on the tightest phone', (tester) async {
      await boot();
      await pump(
        tester,
        app(dashboardPieces(), language: 'ar', dark: false),
        size: const Size(320, 640),
        textScale: 1.3,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('in solid (reduce-transparency) mode', (tester) async {
      await boot(prefs: {'glass_reduce_transparency': true});
      await pump(
        tester,
        app(dashboardPieces(), language: 'en', dark: true),
        size: const Size(390, 844),
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('The prayer hero', () {
    testWidgets('names all five prayers and the countdown target', (
      tester,
    ) async {
      await boot();
      await pump(
        tester,
        app(
          Scaffold(
            body: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                PrayerHero(
                  prayers: prayers,
                  dateLabel: 'Mon, 30 Nov 2026',
                  locationLabel: 'Damanhur',
                  onOpenPrayers: () {},
                ),
              ],
            ),
          ),
          language: 'en',
          dark: false,
        ),
        size: const Size(390, 844),
      );

      // Sunrise is not one of the five, so it is not on the strip.
      for (final name in ['Fajr', 'Dhuhr', 'Asr', 'Maghrib', 'Isha']) {
        expect(find.text(name), findsOneWidget, reason: name);
      }
      expect(find.text('Sunrise'), findsNothing);
      expect(find.text('Damanhur'), findsOneWidget);
      expect(find.text('Mon, 30 Nov 2026'), findsOneWidget);
      expect(find.textContaining('until'), findsOneWidget);
    });

    testWidgets(
      'the place is the prayer tab\'s 44px chip and opens its sheet',
      (tester) async {
        await boot();
        var taps = 0;
        await pump(
          tester,
          app(
            Scaffold(
              body: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  PrayerHero(
                    prayers: prayers,
                    dateLabel: 'today',
                    locationLabel: 'Damanhur',
                    onLocationTap: () => taps++,
                    onOpenPrayers: () {},
                  ),
                ],
              ),
            ),
            language: 'en',
            dark: false,
          ),
          size: const Size(390, 844),
        );

        final chip = find.ancestor(
          of: find.text('Damanhur'),
          matching: find.byType(InkWell),
        );
        expect(tester.getSize(chip.first).height, greaterThanOrEqualTo(44));
        await tester.tap(find.text('Damanhur'));
        await tester.pump();
        expect(taps, 1);
        expect(find.byIcon(Icons.expand_more_rounded), findsOneWidget);
      },
    );

    testWidgets('tapping the timeline opens the prayer tab', (tester) async {
      await boot();
      var opened = 0;
      await pump(
        tester,
        app(
          Scaffold(
            body: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                PrayerHero(
                  prayers: prayers,
                  dateLabel: 'today',
                  onOpenPrayers: () => opened++,
                ),
              ],
            ),
          ),
          language: 'en',
          dark: false,
        ),
        size: const Size(390, 844),
      );

      await tester.tap(find.text('Asr'));
      await tester.pump();
      expect(opened, 1);
    });
  });

  group('The daily wird card', () {
    testWidgets('shows the ring, every task and what is not yet due', (
      tester,
    ) async {
      await boot();
      await pump(
        tester,
        app(
          const Scaffold(body: SingleChildScrollView(child: DailyWirdCard())),
          language: 'en',
          dark: false,
        ),
        size: const Size(390, 844),
      );

      expect(find.text('Daily wird'), findsOneWidget);
      expect(find.text('Quran portion'), findsOneWidget);
      expect(find.text('Morning azkar'), findsOneWidget);
      expect(find.text('Evening azkar'), findsOneWidget);
      expect(find.text('Later today'), findsOneWidget);
      // Two due tasks are not finished: the Quran portion and the tasbeeh.
      expect(find.textContaining('left today'), findsOneWidget);
    });

    testWidgets('says so, and offers a retry, when it cannot load', (
      tester,
    ) async {
      await boot();
      await pump(
        tester,
        app(
          const Scaffold(body: SingleChildScrollView(child: DailyWirdCard())),
          language: 'en',
          dark: false,
          wirdFails: true,
        ),
        size: const Size(390, 844),
      );
      expect(find.text('Retry'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('The verse of the day', () {
    testWidgets('offers copy and shuffle', (tester) async {
      await boot();
      await pump(
        tester,
        app(
          const Scaffold(body: SingleChildScrollView(child: AyahOfDayCard())),
          language: 'en',
          dark: false,
        ),
        size: const Size(390, 844),
      );
      expect(find.byTooltip('Copy'), findsOneWidget);
      expect(find.byTooltip('Random verse'), findsOneWidget);
      expect(find.text('Ash-Sharh · 6'), findsOneWidget);
    });

    testWidgets('offline it says so and offers a retry and a shuffle', (
      tester,
    ) async {
      await boot();
      await pump(
        tester,
        app(
          const Scaffold(body: SingleChildScrollView(child: AyahOfDayCard())),
          language: 'en',
          dark: true,
          ayahFails: true,
        ),
        size: const Size(390, 844),
      );
      expect(find.text('Retry'), findsOneWidget);
      expect(find.text('Random verse'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('The shortcut grid', () {
    testWidgets('taps through and shows its badge', (tester) async {
      await boot();
      var taps = 0;
      await pump(
        tester,
        app(
          Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(20),
              child: ShortcutGrid(
                animate: true,
                items: [
                  ShortcutItem(
                    icon: Icons.star_rounded,
                    label: 'One',
                    badge: '3',
                    onTap: () => taps++,
                  ),
                ],
              ),
            ),
          ),
          language: 'en',
          dark: false,
        ),
        size: const Size(390, 844),
      );
      expect(find.text('3'), findsOneWidget);
      await tester.tap(find.text('One'));
      expect(taps, 1);
    });
  });

  group('The wird tab', () {
    final items = jsonEncode([
      CustomWirdItem(
        id: 'surah:18',
        kind: WirdKind.surah,
        title: 'الكهف',
        target: 1,
        reference: '18',
      ).toJson(),
      CustomWirdItem(
        id: 'tasbih:x',
        kind: WirdKind.tasbih,
        title: 'سبحان الله',
        target: 33,
      ).toJson(),
    ]);

    for (final size in const [Size(320, 640), Size(390, 844)]) {
      for (final language in ['ar', 'en']) {
        for (final dark in [false, true]) {
          testWidgets('with lines · ${size.width.toInt()} · $language · '
              '${dark ? 'dark' : 'light'}', (tester) async {
            await boot(prefs: {'custom_wird_items': items});
            await pump(
              tester,
              app(const WirdPage(), language: language, dark: dark),
              size: size,
              textScale: size.width < 330 ? 1.3 : 1.0,
            );
            await tester.scrollUntilVisible(
              find.text('الكهف'),
              300,
              scrollable: find.byType(Scrollable).first,
            );
            expect(find.text('الكهف'), findsOneWidget);
            expect(tester.takeException(), isNull);
          });
        }
      }
    }

    testWidgets('empty: offers where to add, in both languages', (
      tester,
    ) async {
      await boot();
      await pump(
        tester,
        app(const WirdPage(), language: 'en', dark: false),
        size: const Size(390, 844),
      );
      // Scroll the empty card into view.
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -500));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Build your own wird'), findsOneWidget);
      expect(find.text('Choose from the Quran'), findsOneWidget);
      expect(find.text('Choose from the Azkar'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('tapping a counted line counts it', (tester) async {
      await boot(prefs: {'custom_wird_items': items});
      await pump(
        tester,
        app(const WirdPage(), language: 'en', dark: false),
        size: const Size(390, 844),
      );
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -400));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('0 / 33'), findsOneWidget);
      await tester.tap(find.text('سبحان الله'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('1 / 33'), findsOneWidget);
    });
  });

  group('Onboarding', () {
    Future<void> swipeThrough(WidgetTester tester, bool rtl) async {
      for (var page = 0; page < 3; page++) {
        // The next page is to the left in English and to the right in Arabic.
        await tester.fling(
          find.byType(PageView),
          Offset(rtl ? 500 : -500, 0),
          2000,
        );
        for (var i = 0; i < 4; i++) {
          await tester.pump(const Duration(milliseconds: 250));
        }
        expect(tester.takeException(), isNull, reason: 'page ${page + 2}');
      }
    }

    for (final size in const [
      Size(320, 640),
      Size(390, 844),
      Size(768, 1024),
    ]) {
      for (final language in ['ar', 'en']) {
        for (final dark in [false, true]) {
          testWidgets(
            'every step · ${size.width.toInt()}×${size.height.toInt()} · '
            '$language · ${dark ? 'dark' : 'light'}',
            (tester) async {
              await boot();
              await pump(
                tester,
                app(const OnboardingPage(), language: language, dark: dark),
                size: size,
              );
              expect(tester.takeException(), isNull);
              await swipeThrough(tester, language == 'ar');
            },
          );
        }
      }
    }

    testWidgets('at 1.3× text on the tightest phone', (tester) async {
      await boot();
      await pump(
        tester,
        app(const OnboardingPage(), language: 'ar', dark: false),
        size: const Size(320, 640),
        textScale: 1.3,
      );
      await swipeThrough(tester, true);
    });

    testWidgets('the first step names the app; the last asks for alerts', (
      tester,
    ) async {
      await boot();
      await pump(
        tester,
        app(const OnboardingPage(), language: 'en', dark: false),
        size: const Size(390, 844),
      );
      expect(find.text('Welcome to Fajr Al-Muslim'), findsOneWidget);
      expect(find.text('Next'), findsOneWidget);
      expect(find.text('Skip'), findsOneWidget);
      await swipeThrough(tester, false);
      expect(find.text('Enable Notifications'), findsWidgets);
    });
  });
}
