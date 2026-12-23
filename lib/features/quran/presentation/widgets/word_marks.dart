import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../domain/word_meaning.dart';

/// Marks the words of a verse that have a meaning to show.
///
/// The mark is a dotted gold line, never a colour on the letters: the tajweed
/// rules own those, and the two are often on at once.
class WordMarks {
  WordMarks._();

  /// Where each verse's words are, kept: the page rebuilds with every verse
  /// a reciter moves on to, and a long surah has hundreds of marks.
  static final Expando<(String, List<(int, int, WordMeaning)>)> _ranges =
      Expando();

  static List<(int, int, WordMeaning)> _rangesOf(
    String verseText,
    List<WordMeaning> meanings,
  ) {
    if (meanings.isEmpty) {
      return const [];
    }
    final known = _ranges[meanings];
    if (known != null && known.$1 == verseText) {
      return known.$2;
    }
    final found = <(int, int, WordMeaning)>[
      for (final meaning in meanings)
        if (meaning.rangeIn(verseText) case (final from, final to))
          (from, to, meaning),
    ]..sort((a, b) => a.$1.compareTo(b.$1));
    _ranges[meanings] = (verseText, found);
    return found;
  }

  static TextStyle decorate(TextStyle style, Color gold) => style.copyWith(
    decoration: TextDecoration.underline,
    decorationStyle: TextDecorationStyle.dotted,
    decorationColor: gold,
    decorationThickness: 1.4,
  );

  /// [spans] — the runs of one verse, in order, whose text joined is
  /// [verseText] and perhaps a trailing space — with every placed word of
  /// [meanings] underlined.
  ///
  /// Runs are only ever split where a word begins or ends, so no letter loses
  /// the shape its neighbour gives it.
  static List<InlineSpan> apply({
    required List<InlineSpan> spans,
    required String verseText,
    required List<WordMeaning> meanings,
    required Color gold,
    GestureRecognizer? Function(WordMeaning meaning)? recognizerFor,
    String? openId,
  }) {
    final ranges = _rangesOf(verseText, meanings);
    if (ranges.isEmpty) {
      return spans;
    }

    final result = <InlineSpan>[];
    var offset = 0;
    var next = 0;
    for (final span in spans) {
      final text = span is TextSpan ? span.text : null;
      if (text == null) {
        result.add(span);
        continue;
      }
      final run = span as TextSpan;
      var cursor = 0;
      while (cursor < text.length) {
        while (next < ranges.length && ranges[next].$2 <= offset + cursor) {
          next++;
        }
        final range = next < ranges.length ? ranges[next] : null;
        final inside = range != null && range.$1 <= offset + cursor;
        final stop =
            range == null
                ? text.length
                : ((inside ? range.$2 : range.$1) - offset).clamp(
                  cursor + 1,
                  text.length,
                );
        final style = run.style ?? const TextStyle();
        result.add(
          TextSpan(
            text: text.substring(cursor, stop),
            style:
                !inside
                    ? style
                    : decorate(style, gold).copyWith(
                      backgroundColor:
                          range.$3.id == openId
                              ? gold.withValues(alpha: 0.28)
                              : null,
                    ),
            recognizer:
                (inside ? recognizerFor?.call(range.$3) : null) ??
                run.recognizer,
          ),
        );
        cursor = stop;
      }
      offset += text.length;
    }
    return result;
  }
}
