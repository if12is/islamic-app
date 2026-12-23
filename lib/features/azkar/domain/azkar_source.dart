import 'dart:convert';

import 'package:crypto/crypto.dart';

/// Where a dhikr is narrated, how it is graded and what it means, copied
/// verbatim from HadeethEnc.com by `tool/sync_azkar_sources.py`.
class AzkarSource {
  const AzkarSource({
    required this.hadithId,
    required this.textHash,
    required this.wordingOnly,
    required this.grade,
    required this.attribution,
    required this.explanation,
    this.gradeEn = '',
    this.attributionEn = '',
    this.explanationEn = '',
  });

  factory AzkarSource.fromJson(Map<String, dynamic> json) {
    final en = json['en'] as Map<String, dynamic>? ?? const {};
    return AzkarSource(
      hadithId: (json['hadithId'] as num).toInt(),
      textHash: json['textHash'] as String,
      wordingOnly: json['relation'] == 'wording only',
      grade: json['grade'] as String,
      attribution: json['attribution'] as String,
      explanation: json['explanation'] as String? ?? '',
      gradeEn: en['grade'] as String? ?? '',
      attributionEn: en['attribution'] as String? ?? '',
      explanationEn: en['explanation'] as String? ?? '',
    );
  }

  final int hadithId;
  final String textHash;

  /// Whether this already says what a dhikr's own short [reference] says —
  /// «مسلم» under «رواه مسلم · صحيح» — so the card need not say it twice. A
  /// reference this one does not name stays on the card.
  bool covers(String reference) {
    String plain(String text) => text.replaceAll('ة', 'ه').trim();
    return !wordingOnly &&
        reference.isNotEmpty &&
        plain(attribution).contains(plain(reference));
  }

  /// The hadith carries these words but not in this chapter's occasion, and
  /// the app must say so.
  final bool wordingOnly;

  final String grade;
  final String attribution;
  final String explanation;
  final String gradeEn;
  final String attributionEn;
  final String explanationEn;

  String gradeIn({required bool arabic}) =>
      arabic || gradeEn.isEmpty ? grade : gradeEn;

  String attributionIn({required bool arabic}) =>
      arabic || attributionEn.isEmpty ? attribution : attributionEn;

  String explanationIn({required bool arabic}) =>
      arabic || explanationEn.isEmpty ? explanation : explanationEn;

  /// «رواه مسلم · صحيح»
  String line({required bool arabic}) =>
      '${attributionIn(arabic: arabic).trim()} · '
      '${gradeIn(arabic: arabic).trim()}';
}

/// Short fingerprint of a dhikr's letters and repeat count; the same rule as
/// `text_hash` in the sync script.
String azkarTextHash(String text, int count) {
  final letters = text
      .replaceAll(
        RegExp('[\u0610-\u061a\u064b-\u065f\u0670\u06d6-\u06ed\u0640]'),
        '',
      )
      .replaceAll(RegExp('[^\u0621-\u064a]'), '');
  return sha1
      .convert(utf8.encode('$letters|$count'))
      .toString()
      .substring(0, 12);
}

/// The sources of the bundled azkar, by chapter id and item id.
class AzkarSources {
  const AzkarSources(this._items);

  static const AzkarSources empty = AzkarSources({});

  factory AzkarSources.parse(String json) {
    final decoded = jsonDecode(json) as Map<String, dynamic>;
    final items = decoded['items'] as Map<String, dynamic>;
    return AzkarSources({
      for (final entry in items.entries)
        entry.key: AzkarSource.fromJson(entry.value as Map<String, dynamic>),
    });
  }

  final Map<String, AzkarSource> _items;

  Iterable<String> get keys => _items.keys;

  /// Null when there is none, or when the dhikr is no longer the one that was
  /// reviewed.
  AzkarSource? of(String categoryId, int itemId, String text, int count) {
    final source = _items['$categoryId:$itemId'];
    if (source == null || source.textHash != azkarTextHash(text, count)) {
      return null;
    }
    return source;
  }
}
