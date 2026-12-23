import 'dart:convert';

import 'azkar_share_set.dart';

/// Where a library entry's words come from.
enum DuaSource {
  /// The bundled Hisn al-Muslim (`assets/data/azkar.json`).
  hisn,

  /// The Quran: only surah:ayah ranges are stored, the text is read from the
  /// bundled Mushaf, never retyped.
  quran,

  /// An authentic prophetic dua that the bundled Hisn does not carry.
  sunnah,

  /// The built-in morning / evening cards (not listed, only resolvable).
  builtIn,
}

/// One shelf of the library («رزق», «الدين», «أذكار الصباح»…).
class DuaCategory {
  const DuaCategory({
    required this.id,
    required this.nameAr,
    required this.nameEn,
    this.descAr = '',
    this.descEn = '',
    String? titleAr,
  }) : titleAr = titleAr ?? nameAr;

  final String id;
  final String nameAr;
  final String nameEn;
  final String descAr;
  final String descEn;

  /// What a card made from this shelf is titled by default («دعاء للرزق»).
  /// Cards are always Arabic, whatever language the app is in.
  final String titleAr;

  /// The two shelves that are the Hisn chapters themselves.
  bool get isPeriod => id == 'morning' || id == 'evening';
}

/// A dua or dhikr, resolved and ready to read or share.
class DuaEntry {
  const DuaEntry({
    required this.id,
    required this.text,
    required this.count,
    required this.reference,
    required this.source,
    required this.categoryIds,
    this.grade = '',
    this.referenceIsPointer = false,
  });

  final String id;
  final String text;
  final int count;
  final String reference;
  final DuaSource source;
  final List<String> categoryIds;

  /// `sahih`, `hasan`, or empty for Quran and for chapters not individually graded.
  final String grade;

  /// True when the reference is only «حصن المسلم — اسم الباب» because the
  /// dataset carries none for this item.
  final bool referenceIsPointer;

  ShareableZikr toShareable() =>
      ShareableZikr(id: id, text: text, count: count, reference: reference);
}

/// Everything the library offers, indexed by id and by shelf.
class DuaCatalog {
  DuaCatalog._(this.categories, this._entries)
    : _byId = {for (final entry in _entries) entry.id: entry};

  final List<DuaCategory> categories;
  final List<DuaEntry> _entries;
  final Map<String, DuaEntry> _byId;

  /// Every entry that is on a shelf, in library order.
  List<DuaEntry> get entries => [
    for (final entry in _entries)
      if (entry.categoryIds.isNotEmpty) entry,
  ];

  /// Every entry including the built-in cards, for id lookups.
  List<DuaEntry> get allEntries => _entries;

  DuaEntry? entry(String id) => _byId[id];

  DuaCategory? category(String id) {
    for (final category in categories) {
      if (category.id == id) {
        return category;
      }
    }
    return null;
  }

  List<DuaEntry> inCategory(String categoryId) => [
    for (final entry in _entries)
      if (entry.categoryIds.contains(categoryId)) entry,
  ];

  /// The entries behind a list of ids, in that order; ids that no longer
  /// exist are skipped.
  List<DuaEntry> resolve(Iterable<String> ids) => [
    for (final id in ids)
      if (_byId[id] case final entry?) entry,
  ];

  /// Entries whose text, reference or shelf name contains every word of
  /// [query] (vowel marks and alef forms ignored).
  List<DuaEntry> search(String query, {Iterable<DuaEntry>? within}) {
    final words = [
      for (final word in normalizeArabic(query).split(RegExp(r'\s+')))
        if (word.isNotEmpty) word,
    ];
    final pool = within ?? entries;
    if (words.isEmpty) {
      return pool.toList();
    }
    final result = <DuaEntry>[];
    for (final entry in pool) {
      final haystack = _haystack(entry);
      if (words.every(haystack.contains)) {
        result.add(entry);
      }
    }
    return result;
  }

  String _haystack(DuaEntry entry) {
    final shelves = [
      for (final id in entry.categoryIds)
        if (category(id) case final shelf?) '${shelf.nameAr} ${shelf.nameEn}',
    ];
    return normalizeArabic(
      '${entry.text} ${entry.reference} ${shelves.join(' ')}',
    );
  }

  /// Builds the catalog from the two bundled JSON files.
  ///
  /// [verseText] and [surahNameAr] are the Mushaf's, injected so this class
  /// stays free of Flutter and of the Quran package; [builtIn] are the
  /// default morning / evening lines so a saved set can name them by id.
  static DuaCatalog build({
    required String duasJson,
    required String azkarJson,
    required String Function(int surah, int ayah) verseText,
    required String Function(int surah) surahNameAr,
    List<ShareableZikr> builtIn = const [],
    String? Function(String chapter, int item, String text, int count)?
    sourceLine,
  }) {
    final duas = jsonDecode(duasJson) as Map<String, dynamic>;
    final hisn = _HisnBook.parse(azkarJson, sourceLine);

    final categories = <DuaCategory>[
      for (final raw
          in (duas['categories'] as List).cast<Map<String, dynamic>>())
        DuaCategory(
          id: raw['id'] as String,
          nameAr: raw['ar'] as String,
          nameEn: raw['en'] as String,
          descAr: raw['descAr'] as String? ?? '',
          descEn: raw['descEn'] as String? ?? '',
          titleAr: raw['titleAr'] as String?,
        ),
    ];
    for (final period in const ['morning', 'evening']) {
      final chapter = hisn.chapters[period];
      if (chapter == null) {
        continue;
      }
      categories.add(
        DuaCategory(
          id: period,
          nameAr: chapter.nameAr,
          nameEn: chapter.nameEn,
          descAr:
              period == 'morning'
                  ? 'كل أذكار الصباح من حصن المسلم'
                  : 'كل أذكار المساء من حصن المسلم',
          descEn:
              period == 'morning'
                  ? 'Every morning dhikr from Hisn al-Muslim'
                  : 'Every evening dhikr from Hisn al-Muslim',
        ),
      );
    }

    final byId = <String, DuaEntry>{};
    final order = <String>[];
    void put(DuaEntry entry) {
      final existing = byId[entry.id];
      if (existing == null) {
        order.add(entry.id);
        byId[entry.id] = entry;
        return;
      }
      byId[entry.id] = DuaEntry(
        id: existing.id,
        text: existing.text,
        count: existing.count,
        reference: existing.reference,
        source: existing.source,
        grade: existing.grade,
        referenceIsPointer: existing.referenceIsPointer,
        categoryIds: {...existing.categoryIds, ...entry.categoryIds}.toList(),
      );
    }

    for (final raw in (duas['items'] as List).cast<Map<String, dynamic>>()) {
      final id = raw['id'] as String;
      final shelves = (raw['categories'] as List).cast<String>();
      if (id.startsWith('hisn:')) {
        final entry = hisn.entry(
          id,
          shelves,
          referenceOverride: raw['reference'] as String?,
          grade: raw['grade'] as String? ?? '',
        );
        if (entry != null) {
          put(entry);
        }
      } else if (id.startsWith('quran:')) {
        put(_quranEntry(raw, shelves, verseText, surahNameAr));
      } else {
        put(
          DuaEntry(
            id: id,
            text: raw['textAr'] as String,
            count: (raw['count'] as num?)?.toInt() ?? 1,
            reference: raw['reference'] as String,
            source: DuaSource.sunnah,
            grade: raw['grade'] as String? ?? '',
            categoryIds: shelves,
          ),
        );
      }
    }

    for (final period in const ['morning', 'evening']) {
      final chapter = hisn.chapters[period];
      if (chapter == null) {
        continue;
      }
      for (final itemId in chapter.items.keys) {
        final entry = hisn.entry('hisn:$period:$itemId', [period]);
        if (entry != null) {
          put(entry);
        }
      }
    }

    for (final zikr in builtIn) {
      put(
        DuaEntry(
          id: zikr.id,
          text: zikr.text,
          count: zikr.count,
          reference: zikr.reference,
          source: DuaSource.builtIn,
          categoryIds: const [],
        ),
      );
    }

    return DuaCatalog._(categories, [for (final id in order) byId[id]!]);
  }

  static DuaEntry _quranEntry(
    Map<String, dynamic> raw,
    List<String> shelves,
    String Function(int, int) verseText,
    String Function(int) surahNameAr,
  ) {
    final surah = (raw['surah'] as num).toInt();
    final from = (raw['from'] as num).toInt();
    final to = (raw['to'] as num).toInt();
    final startWord = (raw['startWord'] as num?)?.toInt() ?? 0;
    final endWord = (raw['endWord'] as num?)?.toInt();

    final verses = [
      for (var ayah = from; ayah <= to; ayah++)
        verseText(surah, ayah).trim().split(' '),
    ];
    var first = verses.first;
    if (startWord > 0 && startWord < first.length) {
      first = first.sublist(startWord);
    }
    verses[0] = first;
    if (endWord != null) {
      final last = verses.last;
      // Offsets count the *untrimmed* verse, so shift by what was cut.
      final shift = to == from ? startWord : 0;
      final cut = endWord - shift;
      if (cut > 0 && cut < last.length) {
        verses[verses.length - 1] = last.sublist(0, cut);
      }
    }

    final range =
        from == to
            ? arabicIndic('$from')
            : '${arabicIndic('$from')}–${arabicIndic('$to')}';
    return DuaEntry(
      id: raw['id'] as String,
      text: verses.map((words) => words.join(' ')).join(' '),
      count: 1,
      reference: '${surahNameAr(surah)} $range',
      source: DuaSource.quran,
      categoryIds: shelves,
    );
  }
}

/// Western digits as Arabic-Indic ones (the cards are always Arabic).
String arabicIndic(String input) {
  const digits = '٠١٢٣٤٥٦٧٨٩';
  final buffer = StringBuffer();
  for (final unit in input.codeUnits) {
    final value = unit - 0x30;
    buffer.write(
      value >= 0 && value <= 9 ? digits[value] : String.fromCharCode(unit),
    );
  }
  return buffer.toString();
}

/// Strips vowel marks, tatweel and alef variants so search is forgiving.
String normalizeArabic(String input) {
  return input
      .replaceAll(RegExp('[\u064B-\u065F\u0670\u06D6-\u06ED\u0640]'), '')
      .replaceAll(RegExp('[أإآٱ]'), 'ا')
      .replaceAll('ى', 'ي')
      .replaceAll('ة', 'ه')
      .toLowerCase();
}

/// Reads the Hisn dataset and turns one of its items into a [DuaEntry].
class _HisnBook {
  _HisnBook(this.chapters, this.sourceLine);

  final Map<String, _Chapter> chapters;

  /// A reviewed attribution and grade for items the dataset leaves without one.
  final String? Function(String chapter, int item, String text, int count)?
  sourceLine;

  static _HisnBook parse(
    String azkarJson,
    String? Function(String, int, String, int)? sourceLine,
  ) {
    final decoded = jsonDecode(azkarJson) as Map<String, dynamic>;
    final chapters = <String, _Chapter>{};
    for (final raw
        in (decoded['categories'] as List).cast<Map<String, dynamic>>()) {
      final items = <int, Map<String, dynamic>>{};
      for (final item in (raw['azkar'] as List).cast<Map<String, dynamic>>()) {
        items[(item['id'] as num).toInt()] = item;
      }
      chapters[raw['id'] as String] = _Chapter(
        nameAr: raw['nameAr'] as String,
        nameEn: raw['nameEn'] as String? ?? '',
        items: items,
      );
    }
    return _HisnBook(chapters, sourceLine);
  }

  DuaEntry? entry(
    String id,
    List<String> shelves, {
    String? referenceOverride,
    String grade = '',
  }) {
    final parts = id.split(':');
    if (parts.length != 3) {
      return null;
    }
    final chapter = chapters[parts[1]];
    final item = chapter?.items[int.tryParse(parts[2])];
    if (chapter == null || item == null) {
      return null;
    }
    final own = (item['reference'] as String? ?? '').trim();
    final String reference;
    var pointer = false;
    if (referenceOverride != null && referenceOverride.isNotEmpty) {
      reference = referenceOverride;
    } else if (own.isNotEmpty) {
      reference = _tidyReference(own);
    } else {
      final sourced = sourceLine?.call(
        parts[1],
        int.parse(parts[2]),
        item['textAr'] as String,
        (item['count'] as num?)?.toInt() ?? 1,
      );
      reference = sourced ?? 'حصن المسلم — ${chapter.nameAr}';
      pointer = sourced == null;
    }
    return DuaEntry(
      id: id,
      text: cleanHisnText(item['textAr'] as String),
      count: ((item['count'] as num?)?.toInt() ?? 1).clamp(1, 1000),
      reference: reference,
      source: DuaSource.hisn,
      grade: grade,
      referenceIsPointer: pointer,
      categoryIds: shelves,
    );
  }

  static const Set<String> _collections = {
    'البخاري',
    'مسلم',
    'أبو داود',
    'الترمذي',
    'أحمد',
    'ابن ماجة',
    'النسائي',
    'الطبراني',
    'أبن السني',
  };

  static String _tidyReference(String raw) {
    final text = arabicIndic(raw);
    return _collections.contains(text) ? 'رواه $text' : text;
  }
}

class _Chapter {
  const _Chapter({
    required this.nameAr,
    required this.nameEn,
    required this.items,
  });

  final String nameAr;
  final String nameEn;
  final Map<int, Map<String, dynamic>> items;
}

/// Hisn al-Muslim item text without its scaffolding.
///
/// The dataset wraps the wording in `((…))`, and sometimes puts the narration
/// in front of it («كان النبي ﷺ يعوّذ الحسن والحسين: ((…))»). A card wants the
/// words only: the narration prefix is dropped when it is clearly narration
/// (ends in a colon or names the Prophet), the brackets are removed, and line
/// breaks become spaces.
String cleanHisnText(String raw) {
  var text = raw.trim();
  final open = text.indexOf('((');
  if (open > 0) {
    final prefix = text.substring(0, open);
    final narration =
        prefix.trimRight().endsWith(':') ||
        prefix.contains('صلى الله عليه') ||
        prefix.contains('رضي الله');
    if (narration) {
      text = text.substring(open);
    }
  }
  text =
      text
          .replaceAll('((', '')
          .replaceAll('))', '')
          .replaceAll('[', '')
          .replaceAll(']', '')
          .replaceAll(RegExp(r'\s*\n\s*'), ' ')
          .replaceAll(RegExp(r'[ \t]{2,}'), ' ')
          .trim();
  if (text.startsWith('(') && text.endsWith(')')) {
    text = text.substring(1, text.length - 1).trim();
  }
  return text;
}
