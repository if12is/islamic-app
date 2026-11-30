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


  testWidgets('dbg', (tester) async {
    await boot(prefs: {'custom_wird_items': jsonEncode([CustomWirdItem(id: 'surah:18', kind: WirdKind.surah, title: 'الكهف', target: 1, reference: '18').toJson()])});
    await pump(tester, app(const WirdPage(), language: 'en', dark: false), size: const Size(320, 640), textScale: 1.3);
    debugPrint('PRE ' + find.byType(Text).evaluate().map((e) => (e.widget as Text).data).toList().toString());
    await tester.pump(const Duration(milliseconds: 400));
    debugPrint('DBG ${find.byType(Text).evaluate().map((e) => (e.widget as Text).data).toList()}');
    debugPrint('DBGEXC ${tester.takeException()}');
  });
}
