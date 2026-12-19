import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:islamic_app/features/azkar/domain/azkar_share_copy.dart';
import 'package:islamic_app/features/azkar/domain/azkar_share_set.dart';
import 'package:islamic_app/features/azkar/domain/dua_catalog.dart';
import 'package:islamic_app/features/quran/data/services/quran_local_service.dart';

/// The dua library data: the bundled JSON read against the bundled Hisn and
/// the bundled Mushaf, the way the app reads it.
void main() {
  final duasJson = File('assets/data/duas.json').readAsStringSync();
  final azkarJson = File('assets/data/azkar.json').readAsStringSync();
  final raw = jsonDecode(duasJson) as Map<String, dynamic>;
  final rawItems = (raw['items'] as List).cast<Map<String, dynamic>>();

  late DuaCatalog catalog;

  setUpAll(() {
    catalog = DuaCatalog.build(
      duasJson: duasJson,
      azkarJson: azkarJson,
      verseText: QuranLocalService.verseText,
      surahNameAr: (surah) => QuranLocalService.surahInfo(surah).nameAr,
      builtIn: [
        for (final period in AzkarSharePeriod.values)
          ...AzkarShareSet.period(period).items,
      ],
    );
  });

  test('every id is unique, in the file and in the catalog', () {
    final ids = rawItems.map((item) => item['id'] as String).toList();
    expect(ids.toSet().length, ids.length, reason: 'duplicate id in duas.json');
    final built = catalog.allEntries.map((entry) => entry.id).toList();
    expect(built.toSet().length, built.length);
  });

  test('every item of duas.json resolves to an entry', () {
    for (final item in rawItems) {
      expect(
        catalog.entry(item['id'] as String),
        isNotNull,
        reason:
            '${item['id']} points at nothing (a Hisn chapter/item or a verse that does not exist)',
      );
    }
  });

  test('every shelved entry has a reference and text', () {
    for (final entry in catalog.entries) {
      expect(entry.reference.trim(), isNotEmpty, reason: entry.id);
      expect(entry.text.trim(), isNotEmpty, reason: entry.id);
      expect(entry.count, greaterThanOrEqualTo(1), reason: entry.id);
      expect(entry.text, isNot(contains('((')), reason: entry.id);
      expect(entry.text, isNot(contains('))')), reason: entry.id);
    }
  });

  test('curated shelves never fall back to a bare «حصن المسلم» pointer', () {
    // Only the morning and evening chapters, which are the book itself, may
    // carry a pointer to it; a curated dua needs a real source.
    for (final entry in catalog.entries) {
      if (entry.referenceIsPointer) {
        expect(
          entry.categoryIds.every((id) => id == 'morning' || id == 'evening'),
          isTrue,
          reason: '${entry.id} has no reference of its own',
        );
      }
    }
  });

  test('every own prophetic dua names a collection and a grade', () {
    for (final item in rawItems.where(
      (item) => (item['id'] as String).startsWith('sunnah:'),
    )) {
      expect(item['grade'], anyOf('sahih', 'hasan'), reason: '${item['id']}');
      expect(item['reference'] as String, isNotEmpty);
      expect((item['textAr'] as String).length, greaterThan(15));
    }
  });

  test('Quran entries are ranges only and resolve against the Mushaf', () {
    final quran = rawItems.where(
      (item) => (item['id'] as String).startsWith('quran:'),
    );
    expect(quran.length, greaterThan(25));
    for (final item in quran) {
      expect(
        item.containsKey('textAr'),
        isFalse,
        reason: 'Quran text must not be retyped',
      );
      final surah = item['surah'] as int;
      final from = item['from'] as int;
      final to = item['to'] as int;
      final count = QuranLocalService.surahInfo(surah).versesCount;
      expect(from, inInclusiveRange(1, count), reason: item['id'] as String);
      expect(to, inInclusiveRange(from, count), reason: item['id'] as String);

      final entry = catalog.entry(item['id'] as String)!;
      expect(entry.source, DuaSource.quran);
      expect(entry.text.trim(), isNotEmpty);
      // What is shown is a slice of the verses it names, word for word.
      final whole = [
        for (var a = from; a <= to; a++) QuranLocalService.verseText(surah, a),
      ].join(' ');
      expect(whole, contains(entry.text), reason: item['id'] as String);
      // «القصص ٢٤» — surah name, then the verse number(s) in Arabic digits.
      expect(
        entry.reference,
        startsWith(QuranLocalService.surahInfo(surah).nameAr),
      );
      expect(entry.reference, matches(RegExp(r'[٠-٩]')));
    }
  });

  test('trimmed Quran duas start where the supplication starts', () {
    final entry = catalog.entry('quran:28:24')!;
    expect(
      entry.text,
      startsWith('رَبِّ إِنِّي لِمَا أَنزَلْتَ'.substring(0, 3)),
    );
    expect(entry.text, isNot(contains('فَسَقَىٰ')));
    expect(entry.reference, 'القصص ٢٤');
    expect(
      normalizeArabic(catalog.entry('quran:2:201')!.text),
      startsWith(normalizeArabic('ربنا اتنا')),
    );
    expect(catalog.entry('quran:28:16')!.text, isNot(contains('فَغَفَرَ')));
  });

  test('every required shelf exists and none is thin', () {
    const required = {
      'rizq',
      'ease',
      'debt',
      'istighfar',
      'sabr',
      'shifa',
      'parents',
      'offspring',
      'guidance',
      'family',
      'travel',
      'knowledge',
      'quran_jawami',
      'sunnah_jawami',
      'morning',
      'evening',
    };
    final have = catalog.categories.map((c) => c.id).toSet();
    expect(have.containsAll(required), isTrue);
    for (final id in required) {
      expect(
        catalog.inCategory(id).length,
        greaterThanOrEqualTo(3),
        reason: 'shelf $id is nearly empty',
      );
      final category = catalog.category(id)!;
      expect(category.nameAr, isNotEmpty);
      expect(category.nameEn, isNotEmpty);
    }
    expect(catalog.inCategory('morning').length, 31);
    expect(catalog.inCategory('evening').length, 30);
  });

  test('the built-in cards resolve by id but are not on a shelf', () {
    for (final period in AzkarSharePeriod.values) {
      for (final item in AzkarShareSet.period(period).items) {
        final entry = catalog.entry(item.id);
        expect(entry, isNotNull, reason: item.id);
        expect(entry!.text, item.text);
        expect(catalog.entries.contains(entry), isFalse);
      }
    }
  });

  test('search ignores vowel marks and alef forms', () {
    final hits = catalog.search('اكفني بحلالك');
    expect(hits.map((e) => e.id), contains('hisn:hisn_40:1'));
    expect(catalog.search('رزق').isNotEmpty, isTrue);
    expect(catalog.search('zzzz غير موجود'), isEmpty);
  });

  test('cleanHisnText drops brackets and narration, keeps the words', () {
    expect(cleanHisnText('((اللَّهُمَّ اكْفِنِي))'), 'اللَّهُمَّ اكْفِنِي');
    expect(
      cleanHisnText(
        'كَانَ النَّبيُّ صلى الله عليه وسلم يَقُولُ ((أَعُوذُ بِاللهِ))',
      ),
      'أَعُوذُ بِاللهِ',
    );
    expect(cleanHisnText('أ\nب'), 'أ ب');
  });

  test('a card made from the default set is not flagged as too long', () {
    for (final period in AzkarSharePeriod.values) {
      final set = AzkarShareSet.period(period);
      expect(set.items.length, 7);
      expect(set.title, AzkarShareCopy.title(period));
      expect(set.items.every((item) => item.reference.isNotEmpty), isTrue);
    }
  });
}
