import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:islamic_app/core/theme/app_theme.dart';
import 'package:islamic_app/core/theme/design_tokens.dart';
import 'package:islamic_app/core/widgets/app_glass_scope.dart';
import 'package:islamic_app/features/azkar/data/share_set_store.dart';
import 'package:islamic_app/features/azkar/domain/azkar_share_copy.dart';
import 'package:islamic_app/features/azkar/domain/azkar_share_set.dart';
import 'package:islamic_app/features/azkar/domain/dua_catalog.dart';
import 'package:islamic_app/features/azkar/domain/share_selection.dart';
import 'package:islamic_app/features/azkar/presentation/widgets/dua_entry_tile.dart';
import 'package:islamic_app/features/azkar/presentation/pages/azkar_share_compose_page.dart';
import 'package:islamic_app/features/azkar/presentation/pages/dua_share_library_page.dart';
import 'package:islamic_app/features/azkar/presentation/providers/dua_share_providers.dart';
import 'package:islamic_app/features/quran/data/services/quran_local_service.dart';
import 'package:islamic_app/shared/providers/app_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The dua library and the card editor, mounted the way the app mounts them.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late DuaCatalog catalog;

  setUpAll(() {
    catalog = DuaCatalog.build(
      duasJson: File('assets/data/duas.json').readAsStringSync(),
      azkarJson: File('assets/data/azkar.json').readAsStringSync(),
      verseText: QuranLocalService.verseText,
      surahNameAr: (surah) => QuranLocalService.surahInfo(surah).nameAr,
      builtIn: [
        for (final period in AzkarSharePeriod.values)
          ...AzkarShareSet.period(period).items,
      ],
    );
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await initializeThemeProvider();
  });

  Widget app(
    Widget home, {
    String language = 'ar',
    bool dark = false,
    double scale = 1,
  }) {
    final light = AppTokens.light;
    final night = AppTokens.dark;
    return ProviderScope(
      overrides: [duaCatalogProvider.overrideWith((ref) async => catalog)],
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

  void viewport(WidgetTester tester, Size size) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
  }

  group(
    'nothing overflows, in either language and theme, at 320 px and 1.3x',
    () {
      final pages = <String, Widget Function()>{
        'library': () => const DuaShareLibraryPage(),
        'picker': () => DuaShareLibraryPage(pickFrom: ShareSelection(_someIds)),
        'morning card':
            () => const AzkarShareComposePage(period: AzkarSharePeriod.morning),
        'custom card':
            () => const AzkarShareComposePage(
              initialTitle: 'دعاء للرزق',
              initialIds: _someIds,
            ),
      };
      for (final entry in pages.entries) {
        for (final language in ['ar', 'en']) {
          for (final dark in [false, true]) {
            testWidgets('${entry.key} $language ${dark ? 'dark' : 'light'}', (
              tester,
            ) async {
              viewport(tester, const Size(320, 640));
              await tester.pumpWidget(
                app(entry.value(), language: language, dark: dark, scale: 1.3),
              );
              await settle(tester);
              expect(tester.takeException(), isNull);
            });
          }
        }
      }
    },
  );

  testWidgets(
    'a shelf lists its duas; ticking some and tapping "make a card" opens the editor',
    (tester) async {
      viewport(tester, const Size(390, 844));
      await tester.pumpWidget(app(const DuaShareLibraryPage()));
      await settle(tester);

      expect(find.text('مكتبة الأدعية'), findsWidgets);
      expect(find.text('بطاقة أذكار الصباح'), findsOneWidget);
      for (final name in ['رزق', 'تيسير الأمور وتفريج الهم والكرب']) {
        expect(find.text(name), findsWidgets, reason: name);
      }

      await tester.tap(find.text('رزق').first);
      await settle(tester);
      expect(find.byType(DuaEntryTile), findsWidgets);
      expect(
        find.text('اصنع بطاقة'),
        findsNothing,
        reason: 'nothing ticked yet',
      );

      await tester.tap(find.byType(DuaEntryTile).first);
      await settle(tester);
      expect(find.textContaining('المحدد'), findsOneWidget);

      await tester.tap(find.text('اصنع بطاقة'));
      await settle(tester);
      expect(find.byType(AzkarShareComposePage), findsOneWidget);
      // Titled after the shelf the first dua sits on.
      expect(find.text('دعاء للرزق'), findsWidgets);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'the morning card opens on the default set; removing a line saves, reset restores',
    (tester) async {
      viewport(tester, const Size(390, 844));
      await tester.pumpWidget(
        app(const AzkarShareComposePage(period: AzkarSharePeriod.morning)),
      );
      await settle(tester);

      expect(find.text('أذكار الصباح'), findsWidgets);
      expect(
        find.byIcon(Icons.close_rounded),
        findsNWidgets(_visibleRows(tester)),
      );
      final before = _visibleRows(tester);
      expect(before, greaterThanOrEqualTo(3));
      expect(find.byIcon(Icons.restart_alt_rounded), findsNothing);

      await tester.tap(find.byIcon(Icons.close_rounded).first);
      await settle(tester);
      final prefs = await SharedPreferences.getInstance();
      final saved = ShareSetStore.read(prefs, AzkarSharePeriod.morning)!;
      expect(saved.length, 6);
      expect(
        saved,
        isNot(contains(AzkarShareSet.defaultId(AzkarSharePeriod.morning, 1))),
      );
      expect(find.byIcon(Icons.restart_alt_rounded), findsOneWidget);

      await tester.tap(find.byIcon(Icons.restart_alt_rounded));
      await settle(tester);
      await tester.tap(find.text('العودة إلى الافتراضي').last);
      await settle(tester);
      expect(ShareSetStore.read(prefs, AzkarSharePeriod.morning), isNull);
      expect(find.byIcon(Icons.restart_alt_rounded), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'a long selection gets the soft warning but can still be shared',
    (tester) async {
      viewport(tester, const Size(390, 844));
      final ids = [
        for (final e in catalog.inCategory('morning').take(12)) e.id,
      ];
      await tester.pumpWidget(
        app(AzkarShareComposePage(initialTitle: 'أذكار', initialIds: ids)),
      );
      await settle(tester);
      expect(find.textContaining('تقسيمها إلى بطاقتين'), findsOneWidget);
      expect(find.text('مشاركة'), findsOneWidget);
    },
  );

  testWidgets('an empty card says so and cannot be shared', (tester) async {
    viewport(tester, const Size(390, 844));
    await tester.pumpWidget(
      app(const AzkarShareComposePage(initialTitle: 'x', initialIds: [])),
    );
    await settle(tester);
    expect(find.text('البطاقة فارغة'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

int _visibleRows(WidgetTester tester) =>
    find.byIcon(Icons.close_rounded).evaluate().length;

const _someIds = ['hisn:hisn_40:1', 'sunnah:muslim-2721', 'quran:28:24'];
