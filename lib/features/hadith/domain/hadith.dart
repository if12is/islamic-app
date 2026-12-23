/// The hadith library's entities. The texts are HadeethEnc.com's and are
/// shown as published; every place that shows one also shows its grade, its
/// attribution and the source's name.
library;

/// Shown beside every hadith, as the source's terms ask.
const String kHadithSource = 'HadeethEnc.com';

/// Longest Arabic text that still makes a readable picture card.
const int kHadithImageLimit = 450;

/// Whether a language reads the Arabic, or has an English rendering to read.
String _pick(String languageCode, String ar, String en) =>
    languageCode == 'ar' || en.isEmpty ? ar : en;

/// What lists, search and the daily pick need, without the full text.
class HadithSummary {
  const HadithSummary({
    required this.id,
    required this.titleAr,
    required this.titleEn,
    required this.topicIds,
    required this.gradeAr,
    required this.gradeEn,
    required this.attributionAr,
    required this.attributionEn,
    required this.version,
  });

  final int id;
  final String titleAr;
  final String titleEn;
  final List<int> topicIds;
  final String gradeAr;
  final String gradeEn;
  final String attributionAr;
  final String attributionEn;

  /// The source's version of this hadith.
  final int version;

  String title(String lang) => _pick(lang, titleAr, titleEn);
  String grade(String lang) => _pick(lang, gradeAr, gradeEn);
  String attribution(String lang) => _pick(lang, attributionAr, attributionEn);
}

class HadithTopic {
  const HadithTopic({
    required this.id,
    required this.parentId,
    required this.titleAr,
    required this.titleEn,
  });

  final int id;

  /// 0 for a root.
  final int parentId;
  final String titleAr;
  final String titleEn;

  String title(String lang) => _pick(lang, titleAr, titleEn);
}

class HadithWord {
  const HadithWord(this.word, this.meaning);

  final String word;
  final String meaning;
}

/// A hadith with its full text in the reader's language.
class Hadith {
  const Hadith({
    required this.summary,
    required this.textAr,
    required this.textEn,
    required this.explanationAr,
    required this.explanationEn,
    required this.hints,
    required this.words,
  });

  final HadithSummary summary;
  final String textAr;

  /// Empty when the source has no English for this one.
  final String textEn;
  final String explanationAr;
  final String explanationEn;

  /// فوائد, in Arabic.
  final List<String> hints;

  /// معاني الكلمات, in Arabic.
  final List<HadithWord> words;

  /// True when [lang] is served by the English text.
  bool inEnglish(String lang) => lang != 'ar' && textEn.isNotEmpty;

  String text(String lang) => inEnglish(lang) ? textEn : textAr;

  String explanation(String lang) =>
      inEnglish(lang) ? explanationEn : explanationAr;

  bool get fitsPicture => textAr.length <= kHadithImageLimit;

  /// The hadith as it is copied or sent as text.
  String shareText(String lang) =>
      '${text(lang)}\n\n'
      '${summary.attribution(lang)} · ${summary.grade(lang)}\n'
      '$kHadithSource';
}

/// Everything but the full texts.
class HadithIndex {
  HadithIndex({
    required this.items,
    required this.topics,
    required this.dailyPools,
  }) : byId = {for (final item in items) item.id: item};

  final List<HadithSummary> items;
  final List<HadithTopic> topics;
  final Map<String, List<int>> dailyPools;
  final Map<int, HadithSummary> byId;

  late final Map<int, List<HadithTopic>> _children = () {
    final map = <int, List<HadithTopic>>{};
    for (final topic in topics) {
      map.putIfAbsent(topic.parentId, () => []).add(topic);
    }
    return map;
  }();

  /// Every topic's hadiths, its sub-topics' included.
  late final Map<int, List<HadithSummary>> _byTopic = () {
    final parents = {for (final t in topics) t.id: t.parentId};
    final map = <int, List<HadithSummary>>{};
    for (final item in items) {
      final all = <int>{};
      for (var id in item.topicIds) {
        while (parents.containsKey(id) && all.add(id)) {
          id = parents[id]!;
        }
      }
      for (final id in all) {
        map.putIfAbsent(id, () => []).add(item);
      }
    }
    return map;
  }();

  List<HadithTopic> childrenOf(int topicId) => _children[topicId] ?? const [];

  List<HadithSummary> inTopic(int topicId) => _byTopic[topicId] ?? const [];
}
