import 'dart:convert';
import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:islamic_app/features/quran/data/services/quran_local_service.dart';
import 'package:islamic_app/features/quran/domain/word_meaning.dart';
import 'package:islamic_app/features/quran/presentation/widgets/word_marks.dart';

void main() {
  final meanings = WordMeanings.fromJson(
    jsonDecode(File('assets/data/word_meanings.json').readAsStringSync())
        as Map<String, dynamic>,
  );
  final all = [for (final list in meanings.byVerse.values) ...list];

  // Letters only, the way two spellings of one word are compared.
  String letters(String text) => QuranLocalService.normalizeArabic(text)
      .replaceAll(RegExp('[^\u0621-\u064a]'), '')
      .replaceAll(RegExp('[اءئؤويةته]'), '');

  test('the whole book is there, with its version', () {
    expect(all, hasLength(greaterThan(6000)));
    expect(meanings.version, isNotEmpty);
    expect(all.every((m) => m.word.isNotEmpty && m.meaning.isNotEmpty), isTrue);
  });

  test('every marked word is that word in the text the reader shows', () {
    final wrong = <String>[];
    for (final meaning in all.where((m) => m.isPlaced)) {
      final text = QuranLocalService.verseText(meaning.surah, meaning.ayah);
      final range = meaning.rangeIn(text);
      final marked = range == null ? '' : text.substring(range.$1, range.$2);
      if (marked.isEmpty || letters(marked) != letters(meaning.word)) {
        wrong.add('${meaning.id} «$marked» for «${meaning.word}»');
      }
    }
    expect(wrong, isEmpty);
    // The few that could not be placed are listed, never marked.
    expect(all.where((m) => !m.isPlaced).length, lessThan(15));
  });

  test('marking a verse changes no letter and splits only at words', () {
    const verse = 'فَأَصْبَحَ هَشِيمًا تَذْرُوهُ الرِّيَاحُ';
    const word = WordMeaning(
      surah: 18,
      ayah: 45,
      start: 1,
      count: 1,
      word: 'هَشِيمًا',
      meaning: 'يَابِسًا',
    );
    final verseTap = TapGestureRecognizer();
    final wordTap = TapGestureRecognizer();
    addTearDown(verseTap.dispose);
    addTearDown(wordTap.dispose);
    // Two runs, as tajweed colouring makes them, meeting inside the word.
    final spans =
        WordMarks.apply(
          spans: [
            TextSpan(text: verse.substring(0, 16), recognizer: verseTap),
            TextSpan(text: '${verse.substring(16)} ', recognizer: verseTap),
          ],
          verseText: verse,
          meanings: const [word],
          gold: const Color(0xFFAF7B21),
          recognizerFor: (_) => wordTap,
        ).cast<TextSpan>();

    expect(spans.map((s) => s.text).join(), '$verse ');
    final marked = spans.where((s) => s.style?.decoration != null);
    expect(marked.map((s) => s.text).join(), 'هَشِيمًا');
    expect(marked.every((s) => s.recognizer == wordTap), isTrue);
    expect(
      spans
          .where((s) => s.style?.decoration == null)
          .every((s) => s.recognizer == verseTap),
      isTrue,
    );
  });

  test('a word is not marked in a text it was not placed in', () {
    const word = WordMeaning(
      surah: 1,
      ayah: 1,
      start: 9,
      count: 1,
      word: 'x',
      meaning: 'y',
    );
    expect(word.rangeIn('كلمة واحدة'), isNull);
  });
}
