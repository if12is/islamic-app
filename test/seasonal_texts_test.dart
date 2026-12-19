import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:islamic_app/core/services/seasonal_content.dart';

/// The duas, hadith and rulings the seasons print must be exactly the verified
/// list's — and nothing the list excluded. `tool/sync_seasonal_content.py`
/// rewrites `seasonal_content.dart` from the fixture; this fails if the two
/// ever disagree.
void main() {
  final items =
      (jsonDecode(
                File(
                  'test/fixtures/seasonal_texts_verified.json',
                ).readAsStringSync(),
              )['items']
              as List)
          .cast<Map<String, dynamic>>();

  final used = items.where((i) => i['verdict'] != 'exclude').toList();
  final excluded = items.where((i) => i['verdict'] == 'exclude').toList();

  test('every included text is in the app, word for word', () {
    for (final item in used.where((i) => i['kind'] != 'quran-ref')) {
      final id = item['id'] as String;
      final text = SeasonalTexts.all[id];
      expect(text, isNotNull, reason: 'missing $id');
      expect(text!.ar, item['ar'], reason: '$id Arabic');
      expect(text.en, item['en'], reason: '$id English');
      expect(text.source, item['source'], reason: '$id source');
      expect(text.grading, (item['grading'] as List).cast<String>());
      expect(
        text.attributed,
        item['verdict'] == 'include',
        reason: '$id: only "include" items are attributed',
      );
    }
  });

  test('every verse is a reference, resolved from the Qur\'an data', () {
    for (final item in used.where((i) => i['kind'] == 'quran-ref')) {
      final id = item['id'] as String;
      final ref = SeasonalTexts.quranRefs[id];
      expect(ref, isNotNull, reason: 'missing $id');
      final match = RegExp(r'(\d+):(\d+)(?:-(\d+))?').firstMatch(item['ar']);
      expect(ref!.surah, int.parse(match!.group(1)!));
      expect(ref.from, int.parse(match.group(2)!));
      expect(ref.to, int.parse(match.group(3) ?? match.group(2)!));
      expect(ref.text.trim(), isNotEmpty, reason: '$id resolves to text');
    }
  });

  test('nothing the list excluded reaches the app', () {
    for (final item in excluded) {
      final id = item['id'] as String;
      expect(SeasonalTexts.all.containsKey(id), isFalse, reason: id);
      expect(SeasonalTexts.quranRefs.containsKey(id), isFalse, reason: id);
      expect(
        SeasonalTexts.all.values.any((t) => t.ar == item['ar']),
        isFalse,
        reason: 'the wording of excluded $id is in the app',
      );
    }
    expect(SeasonalTexts.all.length + SeasonalTexts.quranRefs.length,
        used.length);
  });

  test('every id a card or banner asks for resolves', () {
    final idPattern = RegExp(
      r"'((?:ram|lt|zf|ef|dh|ea|opt)_[a-z0-9_]+)'",
    );
    final known = {...SeasonalTexts.all.keys, ...SeasonalTexts.quranRefs.keys};
    // And each of them is in the verified list with an allowed verdict.
    final allowed = {
      for (final item in items)
        if (item['verdict'] == 'include' ||
            item['verdict'] == 'include-without-attribution')
          item['id'] as String,
    };
    final files = [
      'lib/features/home/presentation/widgets/seasonal_cards.dart',
      'lib/core/widgets/seasonal_banner.dart',
      'lib/core/services/seasonal_content.dart',
    ];
    var asked = 0;
    for (final path in files) {
      for (final match in idPattern.allMatches(File(path).readAsStringSync())) {
        asked++;
        expect(
          allowed,
          contains(match.group(1)),
          reason: '$path uses ${match.group(1)}, which the verified list does not allow',
        );
        expect(
          known,
          contains(match.group(1)),
          reason: '$path asks for an unknown text id',
        );
      }
    }
    expect(asked, greaterThan(40));
  });

  test('items that are not the Prophet\'s words never claim to be', () {
    for (final text in SeasonalTexts.all.values) {
      if (text.attributed) {
        continue;
      }
      expect(text.plainLabel('ar'), isNotNull, reason: '${text.id} label');
      expect(text.gradeLabel('ar'), isNull);
      expect(text.attribution, isNull);
      expect(text.ar.contains('قال النبي'), isFalse, reason: text.id);
      expect(text.ar.contains('قال رسول الله'), isFalse, reason: text.id);
    }
  });

  test('the iftar du\'a carries its grading label', () {
    final dua = SeasonalTexts.get('ram_iftar_dua');
    expect(dua.gradeLabel('ar'), 'حسّنه الألباني');
    expect(dua.ar, contains('ذَهَبَ الظَّمَأُ'));
    // Not the weak «اللهم لك صمت».
    expect(
      SeasonalTexts.all.values.any((t) => t.ar.contains('لَكَ صُمْتُ')),
      isFalse,
    );
  });

  test('the Laylat al-Qadr du\'a is exactly the verified wording', () {
    final dua = SeasonalTexts.get('lt_qadr_dua');
    expect(dua.ar, '«اللَّهُمَّ إِنَّكَ عَفُوٌّ تُحِبُّ الْعَفْوَ فَاعْفُ عَنِّي»');
    expect(dua.ar.contains('كَرِيمٌ'), isFalse);
  });
}
