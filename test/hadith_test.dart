import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:islamic_app/core/localization/app_localizations.dart';
import 'package:islamic_app/core/services/backup_service.dart';
import 'package:islamic_app/core/services/seasonal_theme.dart';
import 'package:islamic_app/core/theme/app_theme.dart';
import 'package:islamic_app/core/theme/design_tokens.dart';
import 'package:islamic_app/features/hadith/data/hadith_asset_repository.dart';
import 'package:islamic_app/features/hadith/data/hadith_favourites_store.dart';
import 'package:islamic_app/features/hadith/domain/daily_hadith.dart';
import 'package:islamic_app/features/hadith/domain/hadith.dart';
import 'package:islamic_app/features/hadith/presentation/pages/hadith_library_page.dart';
import 'package:islamic_app/features/hadith/presentation/pages/hadith_page.dart';
import 'package:islamic_app/features/hadith/presentation/providers/hadith_providers.dart';
import 'package:islamic_app/features/hadith/presentation/widgets/hadith_of_day_card.dart';
import 'package:islamic_app/features/hadith/presentation/widgets/hadith_row.dart';
import 'package:islamic_app/shared/providers/app_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The real files, answered at once so a widget test's fake clock never waits.
class _FileBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) =>
      SynchronousFuture(ByteData.sublistView(File(key).readAsBytesSync()));
}

const _folder = 'assets/data/hadith';
const _excluded = [
  3334, 3412, 10618, 10877, 58069, 58084, 58153, 65065, 65164, //
];

/// A short, a long (no picture) and an unusual-grade hadith.
const _short = 4196;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // One per test: a repository keeps its futures, and a future started on one
  // test's fake clock never completes for the next.
  late HadithAssetRepository repository;
  late HadithIndex index;
  setUp(() => repository = HadithAssetRepository(_FileBundle()));

  setUpAll(() async {
    final loaded = await HadithAssetRepository(_FileBundle()).index();
    index = loaded.getOrElse(() => throw 'no index');
  });

  group('Data', () {
    test('every id resolves to its text, and every chunk is used', () {
      final raw =
          jsonDecode(File('$_folder/index.json').readAsStringSync())
              as Map<String, dynamic>;
      final chunk = raw['chunk'] as int;
      final files = <int, (Map<String, dynamic>, Map<String, dynamic>)>{};
      for (var i = 0; i < index.items.length; i++) {
        final item = index.items[i];
        final (ar, en) = files[i ~/ chunk] ??= () {
          final n = (i ~/ chunk).toString().padLeft(2, '0');
          Map<String, dynamic> read(String lang) =>
              jsonDecode(File('$_folder/${lang}_$n.json').readAsStringSync())
                  as Map<String, dynamic>;
          return (read('ar'), read('en'));
        }();
        final text = (ar['${item.id}'] as Map?)?['t'] as String?;
        expect(text, isNotEmpty, reason: '${item.id}');
        expect(text, isNot(matches('[\r\u200b-\u200f\ufeff]')));
        expect(en.containsKey('${item.id}'), item.titleEn.isNotEmpty);
        expect(item.attributionAr, isNotEmpty, reason: '${item.id}');
      }
      final onDisk =
          Directory(_folder)
              .listSync()
              .where((f) => f.path.contains('/ar_'))
              .length;
      expect(onDisk, files.length);
    });

    test('only sahih and hasan are shipped', () {
      for (final id in _excluded) {
        expect(index.byId, isNot(contains(id)));
      }
      for (final item in index.items) {
        expect(item.gradeAr, matches('صح|حسن'), reason: '${item.id}');
        expect(item.gradeAr, isNot(contains('ضعيف')), reason: '${item.id}');
      }
    });

    test('daily pools resolve, are plainly graded and short', () async {
      final pools = index.dailyPools;
      expect(pools.keys, {
        DailyHadith.general,
        DailyHadith.ramadan,
        DailyHadith.lastTen,
        DailyHadith.dhulHijjah,
        DailyHadith.friday,
      });
      expect(pools[DailyHadith.general]!.length, inInclusiveRange(200, 400));
      expect(pools[DailyHadith.ramadan]!.length, greaterThanOrEqualTo(20));
      expect(pools[DailyHadith.lastTen]!.length, greaterThanOrEqualTo(10));
      expect(pools[DailyHadith.dhulHijjah]!.length, greaterThanOrEqualTo(9));
      for (final entry in pools.entries) {
        final limit = entry.key == DailyHadith.general ? 220 : 300;
        for (final id in entry.value) {
          final hadith =
              (await repository.hadith(id)).getOrElse(() => throw '$id');
          expect(hadith.textAr.length, lessThanOrEqualTo(limit), reason: '$id');
        }
      }
    });
  });

  group('Daily hadith', () {
    test('is fixed by the date and repeats nothing until the pool ends', () {
      final pools = {DailyHadith.general: index.dailyPools['general']!};
      final size = pools['general']!.length;
      int at(DateTime date) => DailyHadith.pick(pools: pools, date: date)!;

      expect(at(DateTime(2026, 3, 5, 0, 1)), at(DateTime(2026, 3, 5, 23, 59)));

      final epoch = DateTime.utc(2024);
      final start = epoch.add(Duration(days: size * 3));
      final round = {
        for (var i = 0; i < size; i++) at(start.add(Duration(days: i))),
      };
      expect(round, hasLength(size));
    });

    test('follows Ramadan, the last ten, Dhul-Hijjah and Friday', () {
      final pools = index.dailyPools;
      int pick(SeasonalEvent season, int day, DateTime date) =>
          DailyHadith.pick(
            pools: pools,
            date: date,
            season: season,
            hijriDay: day,
            hijriYear: 1447,
          )!;
      // A Friday and a Saturday.
      final friday = DateTime(2026, 1, 2);
      final saturday = DateTime(2026, 1, 3);

      for (final (season, name, first, days) in [
        (SeasonalEvent.ramadan, DailyHadith.ramadan, 1, 20),
        (SeasonalEvent.lastTenNights, DailyHadith.lastTen, 21, 10),
        (SeasonalEvent.dhulHijjah, DailyHadith.dhulHijjah, 1, 9),
      ]) {
        final seen = {
          for (var d = 0; d < days; d++) pick(season, first + d, friday),
        };
        expect(seen, hasLength(days), reason: name);
        expect(pools[name], containsAll(seen), reason: name);
      }
      expect(pools['friday'], contains(pick(SeasonalEvent.none, 1, friday)));
      expect(pools['general'], contains(pick(SeasonalEvent.none, 1, saturday)));
      expect(
        pick(SeasonalEvent.none, 1, friday),
        isNot(pick(SeasonalEvent.none, 1, DateTime(2026, 1, 9))),
      );
    });
  });

  group('Search', () {
    Future<List<int>> search(String q) async =>
        (await repository.search(q)).getOrElse(() => throw q);

    testWidgets('finds Arabic without tashkeel and English without case', (
      tester,
    ) async {
      await tester.runAsync(() async {
        expect(await search('من صام رمضان ايمانا'), contains(_short));
        expect(await search('مَنْ صَامَ رَمَضَانَ'), contains(_short));
        expect(await search('FASTS RAMADAN'), isNotEmpty);
        expect(await search('ظ'), isEmpty);
        expect(await search('qqqqzzz'), isEmpty);
      });
    });
  });

  group('Favourites', () {
    test('toggle, newest first, and are carried by the backup', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      await HadithFavouritesStore.toggle(prefs, 1);
      await HadithFavouritesStore.toggle(prefs, 2);
      expect(HadithFavouritesStore.read(prefs), [2, 1]);
      await HadithFavouritesStore.toggle(prefs, 1);
      expect(HadithFavouritesStore.read(prefs), [2]);

      final source =
          File('lib/core/services/backup_service.dart').readAsStringSync();
      expect(source, contains('HadithFavouritesStore.key'));
      expect(BackupService.formatVersion, 2);
    });
  });

  group('Screens', () {
    Future<void> show(
      WidgetTester tester,
      Widget home, {
      required String language,
      double scale = 1,
      bool dark = false,
    }) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({});
      await initializeThemeProvider();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [hadithRepositoryProvider.overrideWithValue(repository)],
          child: MaterialApp(
            theme: AppTheme.from(dark ? AppTokens.dark : AppTokens.light),
            locale: Locale(language),
            supportedLocales: const [Locale('ar'), Locale('en')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            builder:
                (context, child) => MediaQuery(
                  data: MediaQuery.of(
                    context,
                  ).copyWith(textScaler: TextScaler.linear(scale)),
                  child: child!,
                ),
            home: home,
          ),
        ),
      );
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
      expect(tester.takeException(), isNull);
    }

    for (final language in ['ar', 'en']) {
      for (final scale in [1.0, 2.0]) {
        final where = '$language at $scale×';

        testWidgets('card, $where', (tester) async {
          await show(
            tester,
            const Scaffold(
              body: SingleChildScrollView(child: HadithOfDayCard()),
            ),
            language: language,
            scale: scale,
          );
          expect(
            find.textContaining(kHadithSource, findRichText: true),
            findsOneWidget,
          );
        });

        testWidgets('hadith page, $where', (tester) async {
          await show(
            tester,
            const HadithPage(id: _short),
            language: language,
            scale: scale,
            dark: scale > 1,
          );
          final hadith =
              (await repository.hadith(_short)).getOrElse(() => throw 'x');
          expect(find.text(hadith.text(language)), findsOneWidget);
          expect(find.text(kHadithSource), findsOneWidget);
          await tester.scrollUntilVisible(
            find.textContaining(
              AppLocalizations.translate(language, 'hadith_source'),
            ),
            300,
            scrollable: find.byType(Scrollable).first,
          );
          expect(tester.takeException(), isNull);
        });

        testWidgets('library and search, $where', (tester) async {
          await show(
            tester,
            const HadithLibraryPage(),
            language: language,
            scale: scale,
          );
          final root = index.childrenOf(0).first;
          expect(find.text(root.title(language)), findsOneWidget);

          await tester.enterText(
            find.byType(EditableText),
            language == 'ar' ? 'رمضان' : 'ramadan',
          );
          for (var i = 0; i < 40; i++) {
            await tester.pump(const Duration(milliseconds: 100));
          }
          expect(find.byType(HadithRow), findsWidgets);
          expect(tester.takeException(), isNull);
        });

        testWidgets('topic page, $where', (tester) async {
          await show(
            tester,
            HadithTopicPage(topic: index.childrenOf(0).last),
            language: language,
            scale: scale,
          );
        });
      }
    }

    testWidgets('a long hadith offers no picture', (tester) async {
      final long =
          await tester.runAsync(() async {
            for (final item in index.items) {
              final h =
                  (await repository.hadith(item.id)).getOrElse(() => throw 'x');
              if (h.textAr.length > 1200) return h;
            }
            return null;
          });
      await show(tester, HadithPage(id: long!.summary.id), language: 'en');
      expect(find.text('Share picture'), findsNothing);
    });
  });
}
