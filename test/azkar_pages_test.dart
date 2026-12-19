import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:islamic_app/core/theme/app_theme.dart';
import 'package:islamic_app/core/theme/design_tokens.dart';
import 'package:islamic_app/core/widgets/app_glass_scope.dart';
import 'package:islamic_app/features/azkar/data/models/azkar_models.dart';
import 'package:islamic_app/features/home/presentation/providers/ayah_provider.dart';
import 'package:islamic_app/shared/providers/app_providers.dart';
import 'package:islamic_app/features/azkar/domain/azkar_share_copy.dart';
import 'package:islamic_app/features/azkar/domain/azkar_share_set.dart';
import 'package:islamic_app/features/azkar/presentation/pages/all_azkar_categories_page.dart';
import 'package:islamic_app/features/azkar/presentation/pages/azkar_details_page.dart';
import 'package:islamic_app/features/azkar/presentation/pages/azkar_page.dart';
import 'package:islamic_app/features/azkar/presentation/pages/azkar_share_page.dart';
import 'package:islamic_app/features/azkar/presentation/pages/divine_names_page.dart';
import 'package:islamic_app/features/azkar/presentation/pages/dua_library_page.dart';
import 'package:islamic_app/features/azkar/presentation/pages/rizq_duas_page.dart';
import 'package:islamic_app/features/azkar/presentation/pages/salawat_page.dart';
import 'package:islamic_app/features/azkar/presentation/widgets/azkar_motion.dart';
import 'package:islamic_app/features/azkar/presentation/widgets/ring_counter.dart';
import 'package:islamic_app/features/azkar/presentation/widgets/zekr_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The Azkar pages, mounted the way the app mounts them, at the sizes and
/// directions it really runs in. Nothing may overflow, and the counting
/// experience must still count.
const _category = AzkarCategory(
  id: 'morning',
  nameAr: 'أذكار الصباح',
  nameEn: 'Morning adhkar',
  azkar: [
    ZekrItem(
      id: 1,
      textAr: 'سُبْحَانَ اللَّهِ وَبِحَمْدِهِ',
      textEn: 'Glory be to Allah',
      targetCount: 3,
      virtue: 'من قالها حين يصبح غفرت ذنوبه',
      reference: 'رواه مسلم',
    ),
    ZekrItem(
      id: 2,
      textAr: 'أَصْبَحْنَا وَأَصْبَحَ الْمُلْكُ لِلَّهِ',
      textEn: '',
      targetCount: 1,
    ),
  ],
);

Widget _app(
  Widget home, {
  bool dark = false,
  String language = 'ar',
  double scale = 1,
}) {
  final light = AppTokens.light;
  final night = AppTokens.dark;
  return ProviderScope(
    overrides: [
      // The verse of the day comes off the network; the page must not.
      dailyAyahProvider.overrideWith(
        (ref) async => {'text': 'بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ'},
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
          (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(scale)),
            child: AppGlassScope(
              lightTokens: light,
              darkTokens: night,
              child: child!,
            ),
          ),
      home: home,
    ),
  );
}

void _viewport(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    Hive.init(Directory.systemTemp.createTempSync('azkar_hive').path);
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await initializeThemeProvider();
  });

  group('Every Azkar page fits, in both languages and themes', () {
    final pages = <String, Widget Function()>{
      'details': () => const AzkarDetailsPage(category: _category),
      'all chapters':
          () => const AllAzkarCategoriesPage(categories: [_category]),
      'dua library': () => const DuaLibraryPage(categories: [_category]),
      'divine names': () => const DivineNamesPage(),
      'rizq duas': () => const RizqDuasPage(),
      'salawat': () => const SalawatPage(),
      'share':
          () => AzkarSharePage(
            set: AzkarShareSet.period(AzkarSharePeriod.evening),
          ),
      'tab': () => const AzkarPage(),
    };

    for (final entry in pages.entries) {
      for (final size in const [Size(320, 640), Size(390, 844)]) {
        for (final language in ['ar', 'en']) {
          for (final dark in [false, true]) {
            testWidgets('${entry.key} ${size.width.toInt()}px $language '
                '${dark ? 'dark' : 'light'} at 1.3x', (tester) async {
              _viewport(tester, size);
              await tester.pumpWidget(
                _app(entry.value(), dark: dark, language: language, scale: 1.3),
              );
              await tester.pump(const Duration(milliseconds: 600));
              expect(tester.takeException(), isNull);
            });
          }
        }
      }
    }
  });

  group('The counting experience', () {
    testWidgets('tapping a dhikr counts it and finishing it says so', (
      tester,
    ) async {
      _viewport(tester, const Size(390, 844));
      await tester.pumpWidget(
        _app(const AzkarDetailsPage(category: _category)),
      );
      await tester.pump(const Duration(milliseconds: 600));

      expect(find.byType(ZekrCard), findsNWidgets(2));
      // The second dhikr asks for one count: one tap finishes it.
      await tester.tap(find.byType(ZekrCard).last);
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.byIcon(Icons.check_rounded), findsWidgets);

      final prefs = await SharedPreferences.getInstance();
      expect(
        prefs.getKeys().any((key) => key.contains('morning')),
        isTrue,
        reason: 'the count is written down, not just drawn',
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('a finished card ignores further taps', (tester) async {
      var taps = 0;
      _viewport(tester, const Size(390, 844));
      await tester.pumpWidget(
        _app(
          Scaffold(
            body: SingleChildScrollView(
              child: ZekrCard(
                index: 1,
                zekr: _category.azkar.first,
                count: 3,
                onTap: () => taps++,
                onReset: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.tap(find.byType(ZekrCard));
      expect(taps, 0);
    });

    testWidgets('the ring redraws when the count climbs, without errors', (
      tester,
    ) async {
      final value = ValueNotifier<int>(0);
      await tester.pumpWidget(
        _app(
          Scaffold(
            body: Center(
              child: ValueListenableBuilder<int>(
                valueListenable: value,
                builder:
                    (context, count, _) => RingCounter(
                      size: 120,
                      value: count,
                      progress: count / 3,
                      milestone: (previous, current) => current >= 3,
                      center: Text('$count'),
                    ),
              ),
            ),
          ),
        ),
      );
      for (var i = 1; i <= 3; i++) {
        value.value = i;
        await tester.pump(const Duration(milliseconds: 300));
      }
      expect(find.text('3'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'with motion on, the details page springs, bursts and settles',
      (tester) async {
        debugAzkarMotion = true;
        addTearDown(() => debugAzkarMotion = null);
        _viewport(tester, const Size(390, 844));
        await tester.pumpWidget(
          _app(const AzkarDetailsPage(category: _category)),
        );
        await tester.pump(const Duration(milliseconds: 900));
        await tester.tap(find.byType(ZekrCard).first);
        await tester.pump(const Duration(milliseconds: 200));
        await tester.tap(find.byType(ZekrCard).first);
        await tester.pump(const Duration(milliseconds: 200));
        await tester.tap(find.byType(ZekrCard).first);
        // Past the ripple, the burst and the scroll to the next card.
        await tester.pump(const Duration(milliseconds: 1500));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );
  });
}
