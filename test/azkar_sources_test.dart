import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:islamic_app/core/theme/app_theme.dart';
import 'package:islamic_app/core/theme/design_tokens.dart';
import 'package:islamic_app/core/widgets/app_glass_scope.dart';
import 'package:islamic_app/features/azkar/data/models/azkar_models.dart';
import 'package:islamic_app/features/azkar/domain/azkar_source.dart';
import 'package:islamic_app/features/azkar/presentation/widgets/zekr_card.dart';

const _grades = {'صحيح', 'حسن', 'صحيح لغيره', 'حسن لغيره', 'حسن صحيح'};

Map<String, dynamic> _read(String path) =>
    jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;

void main() {
  final map =
      _read('tool/data/azkar_hadith_map.json')['items'] as Map<String, dynamic>;
  final out =
      _read('assets/data/azkar_sources.json')['items'] as Map<String, dynamic>;
  final rows = _read('test/fixtures/azkar_sources_rows.json');
  final items = <String, Map<String, dynamic>>{
    for (final chapter in _read('assets/data/azkar.json')['categories'] as List)
      for (final item in chapter['azkar'] as List)
        '${chapter['id']}:${item['id']}': item as Map<String, dynamic>,
  };

  test('every mapped dhikr resolves and is unchanged since review', () {
    expect(out.keys, unorderedEquals(map.keys));
    final sources = AzkarSources.parse(
      File('assets/data/azkar_sources.json').readAsStringSync(),
    );
    for (final key in map.keys) {
      final item = items[key];
      expect(item, isNotNull, reason: key);
      final colon = key.lastIndexOf(':');
      final found = sources.of(
        key.substring(0, colon),
        int.parse(key.substring(colon + 1)),
        item!['textAr'] as String,
        (item['count'] as num?)?.toInt() ?? 1,
      );
      expect(found, isNotNull, reason: '$key: hash differs from azkar.json');
      expect(found!.hadithId, map[key]['hadithId'], reason: key);
      expect(out[key]['textHash'], map[key]['textHash'], reason: key);
      expect(out[key]['relation'], map[key]['relation'], reason: key);
    }
  });

  test('every grade is sahih or hasan', () {
    for (final entry in out.entries) {
      expect(_grades, contains((entry.value['grade'] as String).trim()));
    }
  });

  test('every shown field is the database row, verbatim', () {
    for (final entry in out.entries) {
      final id = '${entry.value['hadithId']}';
      final ar = rows['ar'][id] as Map<String, dynamic>;
      for (final field in ['version', 'grade', 'attribution', 'explanation']) {
        expect(entry.value[field], ar[field], reason: '${entry.key} $field');
      }
      final en = rows['en'][id] as Map<String, dynamic>?;
      for (final MapEntry(:key, :value)
          in (entry.value['en'] as Map<String, dynamic>? ?? {}).entries) {
        expect(value, en![key], reason: '${entry.key} en $key');
      }
    }
  });

  test('a changed dhikr loses its source', () {
    final sources = AzkarSources.parse(
      File('assets/data/azkar_sources.json').readAsStringSync(),
    );
    expect(sources.of('morning', 12, 'نص آخر', 1), isNull);
  });

  testWidgets('the line opens the sheet without counting', (tester) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var taps = 0;
    const source = AzkarSource(
      hadithId: 1,
      textHash: '',
      wordingOnly: false,
      grade: 'صحيح',
      attribution: 'رواه مسلم',
      explanation: 'شرح تجريبي',
    );
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.from(AppTokens.light),
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          builder:
              (context, child) => AppGlassScope(
                lightTokens: AppTokens.light,
                darkTokens: AppTokens.dark,
                child: child!,
              ),
          home: Scaffold(
            body: SingleChildScrollView(
              child: ZekrCard(
                index: 1,
                zekr: const ZekrItem(
                  id: 1,
                  textAr: 'ذكر',
                  textEn: '',
                  targetCount: 3,
                ),
                count: 0,
                onTap: () => taps++,
                onReset: () {},
                source: source,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.text('رواه مسلم · صحيح'));
    await tester.pumpAndSettle();

    expect(taps, 0);
    expect(find.text('مصدر الذكر وشرحه'), findsOneWidget);
    expect(find.text('شرح تجريبي'), findsOneWidget);
    expect(find.text('المصدر: HadeethEnc.com'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('a source names what the short reference named, or both are shown', () {
    AzkarSource source({bool wordingOnly = false}) => AzkarSource.fromJson({
      'hadithId': 1,
      'textHash': '',
      'relation': wordingOnly ? 'wording only' : 'same context',
      'grade': 'صحيح',
      'attribution': 'رواه مسلم وابن ماجه',
      'explanation': '',
      'version': 1,
    });
    expect(source().covers('مسلم'), isTrue);
    expect(source().covers('ابن ماجة'), isTrue);
    expect(source().covers('الترمذي'), isFalse);
    expect(source().covers(''), isFalse);
    expect(source(wordingOnly: true).covers('مسلم'), isFalse);
  });
}
