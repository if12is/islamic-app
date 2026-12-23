/// One work published by QuranEnc.com that can be kept on the phone.
class QuranEncWork {
  const QuranEncWork({
    required this.key,
    required this.nameAr,
    required this.nameEn,
    required this.publisherAr,
    required this.publisherEn,
    required this.megabytes,
  });

  /// The site's own name for it, used in every address.
  final String key;
  final String nameAr;
  final String nameEn;
  final String publisherAr;
  final String publisherEn;

  /// What the download costs, measured from the published file.
  final double megabytes;

  static const mokhtasar = QuranEncWork(
    key: 'arabic_mokhtasar',
    nameAr: 'المختصر في التفسير',
    nameEn: 'Al-Mukhtasar',
    publisherAr: 'مركز تفسير',
    publisherEn: 'Tafsir Center',
    megabytes: 2.0,
  );
  static const moyassar = QuranEncWork(
    key: 'arabic_moyassar',
    nameAr: 'التفسير الميسّر',
    nameEn: 'Al-Muyassar',
    publisherAr: 'مجمع الملك فهد',
    publisherEn: 'King Fahd Quran Complex',
    megabytes: 2.6,
  );
  static const bayan = QuranEncWork(
    key: 'arabic_yaseer',
    nameAr: 'بيان معاني القرآن الكريم',
    nameEn: 'Bayan Maani al-Quran',
    publisherAr: 'QuranEnc.com',
    publisherEn: 'QuranEnc.com',
    megabytes: 3.0,
  );
  static const saheeh = QuranEncWork(
    key: 'english_saheeh',
    nameAr: 'الترجمة الإنجليزية',
    nameEn: 'English, with notes',
    publisherAr: 'صحيح إنترناشيونال',
    publisherEn: 'Saheeh International',
    megabytes: 1.1,
  );

  static const List<QuranEncWork> all = [mokhtasar, moyassar, bayan, saheeh];

  static QuranEncWork? byKey(String? key) {
    for (final work in all) {
      if (work.key == key) {
        return work;
      }
    }
    return null;
  }
}

/// What a work says about one verse, exactly as published.
class QuranEncVerse {
  const QuranEncVerse(this.text, [this.footnotes = '']);

  final String text;
  final String footnotes;

  static final RegExp _mark = RegExp(r'\[\d+\]');

  /// The text without its footnote marks, for a page with no room for notes.
  String get withoutMarks => text.replaceAll(_mark, '');
}

/// Reads the CSV files QuranEnc.com publishes.
class QuranEncCsv {
  QuranEncCsv._();

  static const int verseCount = 6236;

  /// Surah → ayah → text. Throws a [FormatException] unless the whole Quran is
  /// there, so a cut-off download is never kept.
  static Map<int, Map<int, QuranEncVerse>> parse(String source) {
    final header = source.indexOf('id,sura,aya,');
    if (header < 0) {
      throw const FormatException('Not a QuranEnc file');
    }
    final surahs = <int, Map<int, QuranEncVerse>>{};
    var count = 0;
    for (final row in _rows(source, header).skip(1)) {
      if (row.length < 4) {
        continue;
      }
      final surah = int.parse(row[1]);
      final ayah = int.parse(row[2]);
      final text = stripNumber(row[3], ayah);
      if (text.isEmpty) {
        throw FormatException('Empty verse $surah:$ayah');
      }
      surahs.putIfAbsent(surah, () => {})[ayah] = QuranEncVerse(
        text,
        row.length > 4 ? row[4].trim() : '',
      );
      count++;
    }
    if (count != verseCount || surahs.length != 114) {
      throw FormatException('Incomplete file: $count verses');
    }
    return surahs;
  }

  /// Some files open each verse with its number — `255- ` or `(255) ` — which
  /// the screen already shows. Only the verse's own number is taken off.
  static String stripNumber(String text, int ayah) =>
      text.trim().replaceFirst(RegExp('^(?:\\($ayah\\)|$ayah\\s?-)\\s*'), '');

  /// Whole fields at a time rather than letter by letter: the files run to
  /// three megabytes.
  static Iterable<List<String>> _rows(String source, int start) sync* {
    const quote = 0x22, comma = 0x2C, newline = 0x0A;
    var row = <String>[];
    var at = start;
    while (at < source.length) {
      final String field;
      if (source.codeUnitAt(at) == quote) {
        var end = at + 1;
        var escaped = false;
        while (true) {
          end = source.indexOf('"', end);
          if (end < 0) {
            throw const FormatException('Unclosed quote');
          }
          if (end + 1 < source.length && source.codeUnitAt(end + 1) == quote) {
            escaped = true;
            end += 2;
            continue;
          }
          break;
        }
        final raw = source.substring(at + 1, end);
        field = escaped ? raw.replaceAll('""', '"') : raw;
        at = end + 1;
      } else {
        var end = at;
        while (end < source.length) {
          final unit = source.codeUnitAt(end);
          if (unit == comma || unit == newline) {
            break;
          }
          end++;
        }
        field = source.substring(at, end).trimRight();
        at = end;
      }
      row.add(field);
      if (at < source.length && source.codeUnitAt(at) == 0x0D) {
        at++;
      }
      if (at >= source.length || source.codeUnitAt(at) == newline) {
        yield row;
        row = <String>[];
      }
      at++;
    }
  }
}
