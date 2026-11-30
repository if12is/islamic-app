import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:islamic_app/core/theme/app_theme.dart';
import 'package:islamic_app/core/theme/design_tokens.dart';
import 'package:islamic_app/core/widgets/app_glass_scope.dart';
import 'package:islamic_app/features/quran/data/hifz_store.dart';
import 'package:islamic_app/features/quran/domain/entities/hifz_item.dart';
import 'package:islamic_app/features/quran/presentation/pages/hifz_page.dart';
import 'package:islamic_app/features/quran/presentation/pages/hifz_quiz_page.dart';
import 'package:islamic_app/features/quran/presentation/pages/hifz_review_page.dart';
import 'package:islamic_app/features/quran/presentation/providers/hifz_provider.dart';
import 'package:islamic_app/shared/providers/app_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MemoryStore extends HifzStore {
  _MemoryStore(Iterable<HifzItem> items)
    : _items = {for (final i in items) i.key: i};

  final Map<String, HifzItem> _items;

  @override
  Future<List<HifzItem>> all() async => _items.values.toList();

  @override
  Future<void> save(HifzItem item) async => _items[item.key] = item;

  @override
  Future<void> remove(String key) async => _items.remove(key);

  @override
  Future<bool> contains(String key) async => _items.containsKey(key);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await initializeThemeProvider();
  });

  final due = HifzItem.fresh(surahNumber: 114, fromAyah: 1, toAyah: 6);
  final due2 = HifzItem.fresh(surahNumber: 112, fromAyah: 1, toAyah: 4);
  final later = HifzItem.fresh(surahNumber: 78, fromAyah: 1, toAyah: 5)
      .copyWith(
        box: 3,
        reviews: 4,
        dueDate: DateTime.now().add(const Duration(days: 6)),
      );

  Widget host(
    Widget home, {
    List<HifzItem> items = const [],
    String lang = 'en',
    bool dark = false,
  }) {
    final light = AppTokens.light;
    final night = AppTokens.dark;
    return ProviderScope(
      overrides: [hifzStoreProvider.overrideWithValue(_MemoryStore(items))],
      child: MaterialApp(
        theme: AppTheme.from(light),
        darkTheme: AppTheme.from(night),
        themeMode: dark ? ThemeMode.dark : ThemeMode.light,
        locale: Locale(lang),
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
        home: home,
      ),
    );
  }

  void viewport(WidgetTester tester, [Size size = const Size(390, 844)]) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(seconds: 1));
  }

  group('memorisation desk', () {
    testWidgets('shows what is due and every passage', (tester) async {
      viewport(tester);
      await tester.pumpWidget(
        host(const HifzPage(), items: [due, due2, later]),
      );
      await settle(tester);

      expect(find.text('Due today'), findsOneWidget);
      expect(find.text('Start reviewing'), findsOneWidget);
      expect(find.text('2 of 3 up to date'), findsNothing);
      expect(find.text('1 of 3 up to date'), findsOneWidget);
      expect(find.text('3 passages'), findsOneWidget);
      expect(find.textContaining('Surah'), findsWidgets);
    });

    testWidgets('an empty list invites the first passage', (tester) async {
      viewport(tester);
      await tester.pumpWidget(host(const HifzPage()));
      await settle(tester);
      expect(find.text('Add a passage'), findsOneWidget);
      expect(find.byType(Dismissible), findsNothing);
    });

    testWidgets('adding a passage opens the sheet and saves it', (
      tester,
    ) async {
      viewport(tester, const Size(390, 1000));
      await tester.pumpWidget(host(const HifzPage()));
      await settle(tester);

      await tester.tap(find.text('Add a passage'));
      await settle(tester);
      expect(find.text('Save'), findsOneWidget);
      expect(find.text('From 1'), findsOneWidget);

      await tester.tap(find.text('Save'));
      await settle(tester);
      expect(find.byType(Dismissible), findsOneWidget);
    });

    testWidgets('swiping a passage away removes it', (tester) async {
      viewport(tester);
      await tester.pumpWidget(host(const HifzPage(), items: [due, later]));
      await settle(tester);
      expect(find.byType(Dismissible), findsNWidgets(2));
      await tester.drag(find.byType(Dismissible).first, const Offset(-600, 0));
      await settle(tester);
      expect(find.byType(Dismissible), findsOneWidget);
    });
  });

  group('review', () {
    testWidgets('starts first-letters, reveals on demand, grades through', (
      tester,
    ) async {
      viewport(tester, const Size(390, 1000));
      await tester.pumpWidget(host(HifzReviewPage(items: [due, due2])));
      await settle(tester);

      expect(find.text('Review 1/2'), findsOneWidget);
      expect(find.text('Show the answer'), findsOneWidget);
      // The grade tiles say when the passage will be back.
      expect(find.text('Tomorrow'), findsWidgets);

      await tester.tap(find.text('Show the answer'));
      await settle(tester);
      expect(find.text('Show the answer'), findsNothing);

      await tester.tap(find.text('Good'));
      await settle(tester);
      expect(find.text('Review 2/2'), findsOneWidget);

      await tester.tap(find.text('Easy'));
      await settle(tester);
      expect(find.text('Review complete'), findsOneWidget);
      expect(find.text('2 passages reviewed today. See you tomorrow.'),
          findsOneWidget);
      expect(find.text('Done'), findsOneWidget);
    });
  });

  group('quiz', () {
    testWidgets('a round ends on a result and plays again', (tester) async {
      viewport(tester, const Size(390, 1000));
      await tester.pumpWidget(host(const HifzQuizPage()));
      await settle(tester);

      for (var i = 0; i < 10; i++) {
        expect(find.text('${i + 1}/10'), findsOneWidget);
        // Tap the first option (the letter badge's row).
        await tester.tap(find.byType(InkWell).first);
        await settle(tester);
        await tester.tap(
          find.text(i == 9 ? 'See the result' : 'Next'),
        );
        await settle(tester);
      }
      expect(find.text('Round complete'), findsOneWidget);
      await tester.tap(find.text('Play again'));
      await settle(tester);
      expect(find.text('1/10'), findsOneWidget);
    });
  });

  group('no overflow', () {
    for (final (name, size) in [
      ('320', const Size(320, 640)),
      ('390', const Size(390, 844)),
      ('768', const Size(768, 1024)),
    ]) {
      for (final lang in ['ar', 'en']) {
        for (final dark in [false, true]) {
          testWidgets('$name $lang ${dark ? 'dark' : 'light'} 1.3x', (
            tester,
          ) async {
            viewport(tester, size);
            tester.platformDispatcher.textScaleFactorTestValue = 1.3;
            addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

            for (final page in [
              const HifzPage(),
              HifzReviewPage(items: [due, due2]),
              const HifzQuizPage(),
            ]) {
              await tester.pumpWidget(
                host(
                  page,
                  items: [due, due2, later],
                  lang: lang,
                  dark: dark,
                ),
              );
              await settle(tester);
              expect(tester.takeException(), isNull, reason: '$page');
            }
          });
        }
      }
    }
  });
}
