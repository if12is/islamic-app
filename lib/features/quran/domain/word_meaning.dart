/// The meaning of one unusual word (or short phrase) of a verse.
class WordMeaning {
  const WordMeaning({
    required this.surah,
    required this.ayah,
    required this.start,
    required this.count,
    required this.word,
    required this.meaning,
  });

  final int surah;

  /// Hafs numbering, like every other corpus in the app.
  final int ayah;

  /// Where the phrase starts and how many words it covers, counted in
  /// `verseText.split(' ')`. [start] is -1 when it could not be placed: it is
  /// listed with the verse but not marked on the page.
  final int start;
  final int count;

  final String word;
  final String meaning;

  bool get isPlaced => start >= 0;

  /// Unique on a page.
  String get id => '$surah:$ayah:$start';

  /// The phrase's first and last character in [verseText], or null when it is
  /// not placed or the text is not the one it was placed in.
  (int, int)? rangeIn(String verseText) {
    if (!isPlaced) {
      return null;
    }
    final words = verseText.split(' ');
    if (start + count > words.length) {
      return null;
    }
    var from = 0;
    for (var i = 0; i < start; i++) {
      from += words[i].length + 1;
    }
    var to = from;
    for (var i = start; i < start + count; i++) {
      to += words[i].length + 1;
    }
    return (from, to - 1);
  }
}

/// All the meanings of the Quran, by verse.
class WordMeanings {
  const WordMeanings({required this.version, required this.byVerse});

  static const WordMeanings empty = WordMeanings(version: '', byVerse: {});

  /// The book, as QuranEnc.com publishes it.
  static const String sourceAr = 'السراج في بيان غريب القرآن';
  static const String sourceEn = 'Al-Siraj fi Bayan Gharib al-Quran';

  final String version;

  /// `surah:ayah` → its meanings, in reading order.
  final Map<String, List<WordMeaning>> byVerse;

  List<WordMeaning> of(int surah, int ayah) =>
      byVerse['$surah:$ayah'] ?? const [];

  /// Every verse of [surah] that has meanings, in order.
  List<(int, List<WordMeaning>)> ofSurah(int surah, int verseCount) => [
    for (var ayah = 1; ayah <= verseCount; ayah++)
      if (of(surah, ayah) case final found when found.isNotEmpty) (ayah, found),
  ];

  static WordMeanings fromJson(Map<String, dynamic> json) {
    final verses = json['verses'] as Map<String, dynamic>;
    return WordMeanings(
      version: json['version'] as String,
      byVerse: {
        for (final MapEntry(:key, :value) in verses.entries)
          key: [
            for (final entry in value as List)
              WordMeaning(
                surah: int.parse(key.split(':').first),
                ayah: int.parse(key.split(':').last),
                start: (entry as List)[0] as int,
                count: entry[1] as int,
                word: entry[2] as String,
                meaning: entry[3] as String,
              ),
          ],
      },
    );
  }
}
