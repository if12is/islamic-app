/// Every dua, hadith, athar and ruling the seasonal themes show.
///
/// **Source of truth:** the verified list produced for the seasonal proposal
/// (`TEXTS_VERIFIED.json`, kept beside the tests as
/// `test/fixtures/seasonal_texts_verified.json`). Only items whose verdict is
/// *include* or *include-without-attribution* appear here, with the exact
/// Arabic, English, source and grading line from that file; anything marked
/// *exclude* (the «اللهم لك صمت» iftar wording, the «أوله رحمة» hadith, the
/// mid-Sha'ban hadith, the Ibn Majah ghusl report, Ahmad 5446) is deliberately
/// absent. `test/seasonal_texts_test.dart` fails if this file and that one
/// ever disagree, or if a card asks for an id that does not exist.
///
/// A text with `attributed == true` is shown with its source and grading; one
/// that is include-without-attribution is shown as plain text — it states a
/// scholarly position or a Companion's practice, and is not presented as a
/// hadith. The wording itself was matched against search summaries of dorar.net,
/// sunnah.com and islamqa.info, not diffed against the primary pages; the
/// owner's reviewer should still read every line once.
///
/// Qur'anic verses are never retyped: a [SeasonalQuranRef] is a surah and verse
/// range, resolved through `QuranLocalService`.
library;

import '../../features/quran/data/services/quran_local_service.dart';

enum SeasonalTextKind { hadith, dua, athar, ruling }

/// One verified text.
class SeasonalText {
  const SeasonalText({
    required this.id,
    required this.kind,
    required this.ar,
    required this.en,
    required this.source,
    required this.grading,
    required this.attributed,
  });

  final String id;
  final SeasonalTextKind kind;

  /// The Arabic wording, exactly as verified.
  final String ar;

  /// An English rendering, for the English interface.
  final String en;

  /// Where it is from, e.g. `Bukhari 1923; Muslim 1095 (Anas)`.
  final String source;

  /// The grading line(s) recorded for it.
  final List<String> grading;

  /// Whether to print [source] and [grading] under it.
  final bool attributed;

  /// The text for a language code.
  String textFor(String languageCode) => languageCode == 'ar' ? ar : en;

  /// The source line (`Bukhari 1923; Muslim 1095 (Anas)`), or null when the
  /// item is shown without attribution.
  String? get attribution => attributed ? source : null;

  static const Map<String, (String, String)> _authorities = {
    'al-Albani': ('الألباني', 'al-Albani'),
    'Tirmidhi': ('الترمذي', 'Tirmidhi'),
    "Shu'ayb al-Arna'ut": ('شعيب الأرناؤوط', "Shu'ayb al-Arna'ut"),
  };

  /// One short grading label from the recorded grading lines — «حسّنه الألباني»,
  /// «متفق عليه», «صحيح» — or null when none of them is a plain, short grade
  /// (the long research notes in the list are not shown to users).
  String? gradeLabel(String languageCode) {
    if (!attributed) {
      return null;
    }
    final ar = languageCode == 'ar';
    for (final line in grading) {
      if (line.startsWith("Muttafaq 'alayh")) {
        return ar ? 'متفق عليه' : "Agreed upon (Muttafaq 'alayh)";
      }
    }
    for (final line in grading) {
      if (RegExp(r'^Sahih \((Bukhari|Muslim)\)$').hasMatch(line)) {
        return ar ? 'صحيح' : 'Sahih';
      }
    }
    final pattern = RegExp(
      r"^(al-Albani|Tirmidhi|Shu'ayb al-Arna'ut): (hasan sahih|sahih|hasan)(?=[ ;(]|$)",
    );
    for (final line in grading) {
      final match = pattern.firstMatch(line);
      if (match == null) {
        continue;
      }
      final (nameAr, nameEn) = _authorities[match.group(1)]!;
      final grade = match.group(2)!;
      if (!ar) {
        return '$nameEn: $grade';
      }
      return switch (grade) {
        'sahih' => 'صحّحه $nameAr',
        'hasan' => 'حسّنه $nameAr',
        _ => 'قال $nameAr: حسن صحيح',
      };
    }
    return null;
  }

  /// The label under an item that is *not* attributed to the Prophet ﷺ: a
  /// Companion's report, a scholarly position, or a recommendation. Never
  /// presented as «قال النبي ﷺ».
  String? plainLabel(String languageCode) {
    if (attributed) {
      return null;
    }
    final ar = languageCode == 'ar';
    if (id == 'opt_friday_kahf') {
      return ar ? 'يُستحب' : 'Recommended';
    }
    // Reported, but its grading is disputed: never printed as the Prophet's
    // own «قال».
    if (id == 'dh_arafah_dua') {
      return ar
          ? 'مرويّ، واختُلف في تصحيحه'
          : 'Reported; its grading is disputed';
    }
    return switch (kind) {
      SeasonalTextKind.athar =>
        ar ? 'مأثور عن الصحابة رضي الله عنهم' : 'Reported from the Companions',
      SeasonalTextKind.ruling =>
        ar ? 'من أقوال أهل العلم' : 'A position of the scholars',
      SeasonalTextKind.hadith => ar ? 'يُستحب' : 'Recommended',
      SeasonalTextKind.dua => ar ? 'دعاء' : 'A supplication',
    };
  }
}

/// A verse or verse range, by number.
class SeasonalQuranRef {
  const SeasonalQuranRef({
    required this.surah,
    required this.from,
    required this.to,
  });

  final int surah;
  final int from;
  final int to;

  /// The bundled text of the range, joined with a space.
  String get text => [
    for (var v = from; v <= to; v++) QuranLocalService.verseText(surah, v),
  ].join(' ');

  /// `سورة البقرة ١٨٥`-style reference, built from the surah index.
  String label(String languageCode) {
    final info = QuranLocalService.surahInfo(surah);
    final name = languageCode == 'ar' ? info.nameAr : info.nameEn;
    return from == to ? '$name $from' : '$name $from-$to';
  }
}

/// Lookups for the cards.
class SeasonalTexts {
  SeasonalTexts._();

  static SeasonalText get(String id) {
    final text = all[id];
    assert(text != null, 'No verified seasonal text with id "$id"');
    return text!;
  }

  static SeasonalQuranRef quran(String id) {
    final ref = quranRefs[id];
    assert(ref != null, 'No Qur\'an reference with id "$id"');
    return ref!;
  }

  /// Ramadan's rotating line for the home card: one per day of the month.
  static const List<String> ramadanDaily = [
    'ram_suhoor',
    'ram_hasten_iftar',
    'ram_gates',
    'ram_siyam',
    'ram_qiyam',
    'ram_feed_fasting',
    'ram_iftar_foods',
    'ram_tarawih_imam',
  ];

  static const Map<String, SeasonalQuranRef> quranRefs = {
    'ram_quran_185': SeasonalQuranRef(surah: 2, from: 185, to: 185),
    'ram_quran_183': SeasonalQuranRef(surah: 2, from: 183, to: 183),
    'lt_quran_97': SeasonalQuranRef(surah: 97, from: 1, to: 5),
    'dh_quran_22_28': SeasonalQuranRef(surah: 22, from: 28, to: 28),
    'dh_quran_2_203': SeasonalQuranRef(surah: 2, from: 203, to: 203),
  };

  static const Map<String, SeasonalText> all = {
    'ram_suhoor': SeasonalText(
      id: 'ram_suhoor',
      kind: SeasonalTextKind.hadith,
      ar: "«تَسَحَّرُوا؛ فَإِنَّ فِي السَّحُورِ بَرَكَةً»",
      en: "Eat suhoor; there is blessing in suhoor.",
      source: "Bukhari 1923; Muslim 1095 (Anas)",
      grading: ["Muttafaq 'alayh (sahih)"],
      attributed: true,
    ),
    'ram_hasten_iftar': SeasonalText(
      id: 'ram_hasten_iftar',
      kind: SeasonalTextKind.hadith,
      ar: "«لَا يَزَالُ النَّاسُ بِخَيْرٍ مَا عَجَّلُوا الْفِطْرَ»",
      en: "People remain in good as long as they hasten to break the fast.",
      source: "Bukhari 1957; Muslim 1098 (Sahl b. Sa'd)",
      grading: ["Muttafaq 'alayh (sahih)"],
      attributed: true,
    ),
    'ram_iftar_foods': SeasonalText(
      id: 'ram_iftar_foods',
      kind: SeasonalTextKind.hadith,
      ar:
          "«كَانَ النَّبِيُّ ﷺ يُفْطِرُ قَبْلَ أَنْ يُصَلِّيَ عَلَى رُطَبَاتٍ، فَإِنْ لَمْ تَكُنْ رُطَبَاتٌ فَتُمَيْرَاتٌ، فَإِنْ لَمْ تَكُنْ تُمَيْرَاتٌ حَسَا حَسَوَاتٍ مِنْ مَاءٍ»",
      en:
          "He used to break his fast before praying with fresh dates; if none, dried dates; if none, a few sips of water.",
      source:
          "Tirmidhi 696 (this exact wording, Anas); Abu Dawud 2356 has a different wording: «يُفْطِرُ عَلَى رُطَبَاتٍ قَبْلَ أَنْ يُصَلِّيَ، فَإِنْ لَمْ تَكُنْ رُطَبَاتٌ فَعَلَى تَمَرَاتٍ، فَإِنْ لَمْ تَكُنْ حَسَا حَسَوَاتٍ مِنْ مَاءٍ»",
      grading: [
        "al-Albani: hasan sahih (Sahih Abi Dawud); isnad hasan (Silsila Sahiha)",
        "al-Daraqutni: isnad sahih (as quoted on Dorar)",
        "Tirmidhi: hasan gharib (recalled)",
        "Tirmidhi: «حسن غريب» (read on the islamweb page)",
      ],
      attributed: true,
    ),
    'ram_iftar_dua': SeasonalText(
      id: 'ram_iftar_dua',
      kind: SeasonalTextKind.dua,
      ar:
          "«ذَهَبَ الظَّمَأُ، وَابْتَلَّتِ الْعُرُوقُ، وَثَبَتَ الْأَجْرُ إِنْ شَاءَ اللَّهُ»",
      en:
          "The thirst is gone, the veins are moist, and the reward is established, if Allah wills.",
      source:
          "Abu Dawud 2357 (Ibn 'Umar); al-Nasa'i al-Kubra 3329; al-Hakim; al-Tabarani",
      grading: [
        "al-Albani: hasan (Sahih Abi Dawud 2357)",
        "Shu'ayb al-Arna'ut: isnad hasan",
        "Ibn 'Uthaymin: isnad hasan (Majmu' al-Fatawa, as quoted on Dorar)",
        "Abu Dawud: silent (= salih per his letter to Makkah)",
        "islamweb fatwa 60453 (read): «ثبت في سنن أبي داود … وحسنه الشيخ الألباني»",
        "islamweb fatwa 162607 (read) calls it «حديث صحيح رواه أبو داود» — loose wording; the explicit grader on the page is al-Albani: hasan",
      ],
      attributed: true,
    ),
    'ram_gates': SeasonalText(
      id: 'ram_gates',
      kind: SeasonalTextKind.hadith,
      ar:
          "«إِذَا جَاءَ رَمَضَانُ فُتِّحَتْ أَبْوَابُ الْجَنَّةِ، وَغُلِّقَتْ أَبْوَابُ النَّارِ، وَصُفِّدَتِ الشَّيَاطِينُ»",
      en:
          "When Ramadan comes the gates of Paradise are opened, the gates of Hell are closed and the devils are chained.",
      source:
          "Muslim 1079 (Abu Hurayrah) - the page shows three routes: «إِذَا جَاءَ رَمَضَانُ فُتِّحَتْ أَبْوَابُ الْجَنَّةِ وَغُلِّقَتْ أَبْوَابُ النَّارِ وَصُفِّدَتِ الشَّيَاطِينُ» and «إِذَا كَانَ رَمَضَانُ فُتِّحَتْ أَبْوَابُ الرَّحْمَةِ وَغُلِّقَتْ أَبْوَابُ جَهَنَّمَ وَسُلْسِلَتِ الشَّيَاطِينُ»; Bukhari 1899 has «أَبْوَابُ السَّمَاءِ» (not fetched)",
      grading: [
        "Muttafaq 'alayh (sahih)",
        "al-Albani: sahih (Sahih al-Jami' 470)",
      ],
      attributed: true,
    ),
    'ram_siyam': SeasonalText(
      id: 'ram_siyam',
      kind: SeasonalTextKind.hadith,
      ar:
          "«مَنْ صَامَ رَمَضَانَ إِيمَانًا وَاحْتِسَابًا غُفِرَ لَهُ مَا تَقَدَّمَ مِنْ ذَنْبِهِ»",
      en:
          "Whoever fasts Ramadan with faith and seeking reward, his previous sins are forgiven.",
      source:
          "Bukhari 38 (islamweb number 38 = standard number; chapter «صوم رمضان احتسابا من الإيمان»); Muslim 760 (Abu Hurayrah)",
      grading: ["Muttafaq 'alayh (sahih)"],
      attributed: true,
    ),
    'ram_qiyam': SeasonalText(
      id: 'ram_qiyam',
      kind: SeasonalTextKind.hadith,
      ar:
          "«مَنْ قَامَ رَمَضَانَ إِيمَانًا وَاحْتِسَابًا غُفِرَ لَهُ مَا تَقَدَّمَ مِنْ ذَنْبِهِ»",
      en:
          "Whoever stands in prayer in Ramadan with faith and seeking reward, his previous sins are forgiven.",
      source:
          "Bukhari 37 (verified on page: chapter «تطوع قيام رمضان من الإيمان»); Muslim 759 (verified on page) - Abu Hurayrah",
      grading: ["Muttafaq 'alayh (sahih)"],
      attributed: true,
    ),
    'ram_tarawih_imam': SeasonalText(
      id: 'ram_tarawih_imam',
      kind: SeasonalTextKind.hadith,
      ar:
          "«إِنَّهُ مَنْ قَامَ مَعَ الْإِمَامِ حَتَّى يَنْصَرِفَ كُتِبَ لَهُ قِيَامُ لَيْلَةٍ»",
      en:
          "Whoever prays with the imam until he finishes is recorded as having prayed the whole night.",
      source:
          "Tirmidhi 806 (this wording: «إِنَّهُ مَنْ قَامَ مَعَ الْإِمَامِ حَتَّى يَنْصَرِفَ كُتِبَ لَهُ قِيَامُ لَيْلَةٍ»); Abu Dawud 1375 and al-Nasa'i 1364 read «إِنَّ الرَّجُلَ إِذَا صَلَّى مَعَ الْإِمَامِ حَتَّى يَنْصَرِفَ حُسِبَ لَهُ قِيَامُ لَيْلَةٍ» (Abu Dharr)",
      grading: [
        "al-Albani: sahih (Sahih Abi Dawud; Sahih al-Jami' 2417)",
        "Tirmidhi (read on page): «حديث حسن صحيح»",
      ],
      attributed: true,
    ),
    'ram_feed_fasting': SeasonalText(
      id: 'ram_feed_fasting',
      kind: SeasonalTextKind.hadith,
      ar:
          "«مَنْ فَطَّرَ صَائِمًا كَانَ لَهُ مِثْلُ أَجْرِهِ، غَيْرَ أَنَّهُ لَا يَنْقُصُ مِنْ أَجْرِ الصَّائِمِ شَيْئًا»",
      en:
          "Whoever feeds a fasting person at iftar gets the same reward, without reducing the fasting person's reward.",
      source: "Tirmidhi 807; Ibn Majah 1746 (Zayd b. Khalid al-Juhani)",
      grading: [
        "Tirmidhi: hasan sahih",
        "al-Albani: sahih (Sahih al-Tirmidhi; Sahih Ibn Majah 1428)",
        "Tirmidhi (read on page): «حديث حسن صحيح»",
      ],
      attributed: true,
    ),
    'lt_last10': SeasonalText(
      id: 'lt_last10',
      kind: SeasonalTextKind.hadith,
      ar:
          "«تَحَرَّوْا لَيْلَةَ الْقَدْرِ فِي الْعَشْرِ الْأَوَاخِرِ مِنْ رَمَضَانَ»",
      en: "Seek Laylat al-Qadr in the last ten nights of Ramadan.",
      source: "Bukhari 2020 ('A'ishah)",
      grading: ["Sahih (Bukhari)"],
      attributed: true,
    ),
    'lt_odd': SeasonalText(
      id: 'lt_odd',
      kind: SeasonalTextKind.hadith,
      ar:
          "«تَحَرَّوْا لَيْلَةَ الْقَدْرِ فِي الْوِتْرِ مِنَ الْعَشْرِ الْأَوَاخِرِ مِنْ رَمَضَانَ»",
      en: "Seek Laylat al-Qadr in the odd nights of the last ten of Ramadan.",
      source: "Bukhari 2017 ('A'ishah)",
      grading: ["Sahih (Bukhari)"],
      attributed: true,
    ),
    'lt_tighten': SeasonalText(
      id: 'lt_tighten',
      kind: SeasonalTextKind.hadith,
      ar:
          "«كَانَ النَّبِيُّ ﷺ إِذَا دَخَلَ الْعَشْرُ شَدَّ مِئْزَرَهُ، وَأَحْيَا لَيْلَهُ، وَأَيْقَظَ أَهْلَهُ»",
      en:
          "When the last ten began, he tightened his waist-wrapper, revived his night and woke his family.",
      source:
          "Bukhari 2024 ('A'ishah) - verified; Muslim 1174 reads «إِذَا دَخَلَ الْعَشْرُ أَحْيَا اللَّيْلَ وَأَيْقَظَ أَهْلَهُ وَجَدَّ وَشَدَّ الْمِئْزَرَ» (page); Abu Dawud 1376: «أَحْيَا اللَّيْلَ وَشَدَّ الْمِئْزَرَ وَأَيْقَظَ أَهْلَهُ»",
      grading: ["Muttafaq 'alayh (sahih)"],
      attributed: true,
    ),
    'lt_itikaf': SeasonalText(
      id: 'lt_itikaf',
      kind: SeasonalTextKind.hadith,
      ar:
          "«كَانَ النَّبِيُّ ﷺ يَعْتَكِفُ الْعَشْرَ الْأَوَاخِرَ مِنْ رَمَضَانَ حَتَّى تَوَفَّاهُ اللَّهُ، ثُمَّ اعْتَكَفَ أَزْوَاجُهُ مِنْ بَعْدِهِ»",
      en:
          "He used to do i'tikaf in the last ten of Ramadan until Allah took him; then his wives did i'tikaf after him.",
      source:
          "Bukhari 2026 ('A'ishah) - wording verified on page; Muslim 1172: «كَانَ رَسُولُ اللَّهِ ﷺ يَعْتَكِفُ الْعَشْرَ الْأَوَاخِرَ مِنْ رَمَضَانَ»",
      grading: ["Muttafaq 'alayh (sahih)"],
      attributed: true,
    ),
    'lt_qiyam_qadr': SeasonalText(
      id: 'lt_qiyam_qadr',
      kind: SeasonalTextKind.hadith,
      ar:
          "«مَنْ قَامَ لَيْلَةَ الْقَدْرِ إِيمَانًا وَاحْتِسَابًا غُفِرَ لَهُ مَا تَقَدَّمَ مِنْ ذَنْبِهِ»",
      en:
          "Whoever stands (in prayer) on Laylat al-Qadr with faith and seeking reward is forgiven his previous sins.",
      source:
          "Bukhari 35 («مَنْ يَقُمْ لَيْلَةَ الْقَدْرِ إِيمَانًا وَاحْتِسَابًا غُفِرَ لَهُ مَا تَقَدَّمَ مِنْ ذَنْبِهِ» - number 35 verified, chapter «قيام ليلة القدر من الإيمان»); Bukhari 2014 (chapter «فضل ليلة القدر»); Muslim 760 - Abu Hurayrah",
      grading: ["Muttafaq 'alayh (sahih)"],
      attributed: true,
    ),
    'lt_qadr_dua': SeasonalText(
      id: 'lt_qadr_dua',
      kind: SeasonalTextKind.dua,
      ar: "«اللَّهُمَّ إِنَّكَ عَفُوٌّ تُحِبُّ الْعَفْوَ فَاعْفُ عَنِّي»",
      en: "O Allah, You are Pardoning and love pardon, so pardon me.",
      source:
          "Tirmidhi 3513; Ibn Majah 3850; al-Nasa'i al-Kubra 10708; Ahmad 25384/26215 ('A'ishah, introduced by «قُولِي»)",
      grading: [
        "al-Albani: sahih (Sahih Ibn Majah 3850; Sahih al-Tirmidhi 3513; Silsila Sahiha 3337)",
        "Tirmidhi: hasan sahih",
        "Shu'ayb al-Arna'ut: sahih (Musnad tahqiq)",
        "al-Mundhiri: hasan; al-Wadi'i notes the Ibn Buraydah-'A'ishah hearing is questioned but apparent isnad hasan",
        "Tirmidhi (page): «حديث حسن صحيح»",
        "islamweb fatwa 216220 / 340561 (read): al-Albani, Silsila Sahiha: «وقع في سنن الترمذي بعد قوله عفو زيادة كريم، ولا أصل لها … مدرجة من بعض الناسخين أو الطابعين»",
      ],
      attributed: true,
    ),
    'lt_27': SeasonalText(
      id: 'lt_27',
      kind: SeasonalTextKind.ruling,
      ar:
          "«أَرْجَى لَيَالِي الْقَدْرِ عِنْدَ كَثِيرٍ مِنَ الْعُلَمَاءِ لَيْلَةُ سَبْعٍ وَعِشْرِينَ، وَلَا يُجْزَمُ بِذَلِكَ؛ وَتُطْلَبُ فِي أَوْتَارِ الْعَشْرِ الْأَوَاخِرِ»",
      en:
          "Many scholars consider the 27th the most hoped-for night, without certainty; it is sought in the odd nights of the last ten.",
      source:
          "Muslim 762 (Ubayy b. Ka'b; the page includes «وَإِنَّمَا شَكَّ شُعْبَةُ فِي هَذَا الْحَرْفِ»); islamweb fatwa 140547 (Ibn 'Uthaymin: «أرجى الليالي ليلة سبع وعشرين ولا تتعين فيها»); fatwa 41038 (al-Nawawi on Muslim; Ibn Hajar)",
      grading: [
        "Muslim 762: sahih as Ubayy's report (not a Prophetic statement) - page",
        "islamweb fatwa 41038 (read): al-Nawawi: «وأرجاها ليلة سبع وعشرين … وقال المحققون إنها تنتقل … وهذا أظهر»; Ibn Hajar: «وأرجحها أنها تنتقل»",
        "islamweb fatwa 140547 (read): scholars differ widely; «لعل الراجح أنها تنتقل في ليالي العشر الأخير … وهي في ليلة سبع وعشرين أرجى ما تكون»",
      ],
      attributed: false,
    ),
    'lt_last_third': SeasonalText(
      id: 'lt_last_third',
      kind: SeasonalTextKind.hadith,
      ar:
          "«يَنْزِلُ رَبُّنَا تَبَارَكَ وَتَعَالَى كُلَّ لَيْلَةٍ إِلَى السَّمَاءِ الدُّنْيَا حِينَ يَبْقَى ثُلُثُ اللَّيْلِ الْآخِرُ، يَقُولُ: مَنْ يَدْعُونِي فَأَسْتَجِيبَ لَهُ، مَنْ يَسْأَلُنِي فَأُعْطِيَهُ، مَنْ يَسْتَغْفِرُنِي فَأَغْفِرَ لَهُ»",
      en:
          "Our Lord descends every night to the lowest heaven when the last third of the night remains. He says: who calls on Me that I may answer him; who asks Me that I may give him; who seeks My forgiveness that I may forgive him.",
      source: "Bukhari 1145; Muslim 758 (Abu Hurayrah)",
      grading: [
        "Muttafaq 'alayh (sahih)",
        "al-Albani: mutawatir (as quoted on Dorar)",
      ],
      attributed: true,
    ),
    'zf_before_prayer': SeasonalText(
      id: 'zf_before_prayer',
      kind: SeasonalTextKind.hadith,
      ar:
          "«أَمَرَ رَسُولُ اللَّهِ ﷺ بِزَكَاةِ الْفِطْرِ أَنْ تُؤَدَّى قَبْلَ خُرُوجِ النَّاسِ إِلَى الصَّلَاةِ»",
      en:
          "The Messenger ﷺ commanded that zakat al-Fitr be paid before people go out to the (Eid) prayer.",
      source:
          "Muslim 986 (verified wording: «أَمَرَ بِزَكَاةِ الْفِطْرِ أَنْ تُؤَدَّى قَبْلَ خُرُوجِ النَّاسِ إِلَى الصَّلَاةِ»); Bukhari 1503: «أَمَرَ بِزَكَاةِ الْفِطْرِ قَبْلَ خُرُوجِ النَّاسِ إِلَى الصَّلَاةِ» (Ibn 'Umar)",
      grading: ["Muttafaq 'alayh (sahih)"],
      attributed: true,
    ),
    'zf_purity': SeasonalText(
      id: 'zf_purity',
      kind: SeasonalTextKind.hadith,
      ar:
          "«فَرَضَ رَسُولُ اللَّهِ ﷺ زَكَاةَ الْفِطْرِ طُهْرَةً لِلصَّائِمِ مِنَ اللَّغْوِ وَالرَّفَثِ، وَطُعْمَةً لِلْمَسَاكِينِ؛ فَمَنْ أَدَّاهَا قَبْلَ الصَّلَاةِ فَهِيَ زَكَاةٌ مَقْبُولَةٌ، وَمَنْ أَدَّاهَا بَعْدَ الصَّلَاةِ فَهِيَ صَدَقَةٌ مِنَ الصَّدَقَاتِ»",
      en:
          "He made zakat al-Fitr a purification for the fasting person from idle talk and obscenity and food for the poor; accepted if paid before the prayer, otherwise ordinary charity.",
      source: "Abu Dawud 1609; Ibn Majah 1827 (Ibn 'Abbas)",
      grading: [
        "al-Albani: hasan (Sahih Abi Dawud 1609)",
        "Ibn al-Mulaqqin: sahih (al-Badr al-Munir)",
        "Ibn Hajar: hasan (as quoted on Dorar - not page-verified)",
        "Ibn Qudamah: isnad hasan (as quoted)",
      ],
      attributed: true,
    ),
    'zf_early': SeasonalText(
      id: 'zf_early',
      kind: SeasonalTextKind.ruling,
      ar:
          "«وَكَانُوا يُعْطُونَ قَبْلَ الْفِطْرِ بِيَوْمٍ أَوْ يَوْمَيْنِ» (عَنْ أَصْحَابِ النَّبِيِّ ﷺ)",
      en: "They (the Companions) used to give it one or two days before the Eid.",
      source:
          "Bukhari (Ibn 'Umar: «وَكَانُوا يُعْطُونَ قَبْلَ الْفِطْرِ بِيَوْمٍ أَوْ يَوْمَيْنِ» - quoted in islamweb fatwa 26574 and verified on the Bukhari page); Malik, al-Muwatta' via fatwa 305146 (Ibn 'Umar used to send it 2-3 days before)",
      grading: [
        "Sahih (Bukhari) as a Companions' report",
        "islamweb fatwa 26574 (read): Malik and Ahmad (best-known): 1-2 days before; al-Shafi'i: from the start of Ramadan; Abu Hanifa: even before Ramadan — preferred: 28th of Ramadan onwards",
        "islamweb fatwa 576 (read): due from sunset of the last day of Ramadan until the prayer; 1-2 days earlier permitted",
      ],
      attributed: false,
    ),
    'ef_takbir_ibnmasud': SeasonalText(
      id: 'ef_takbir_ibnmasud',
      kind: SeasonalTextKind.athar,
      ar:
          "«اللَّهُ أَكْبَرُ، اللَّهُ أَكْبَرُ، لَا إِلَهَ إِلَّا اللَّهُ، وَاللَّهُ أَكْبَرُ، اللَّهُ أَكْبَرُ، وَلِلَّهِ الْحَمْدُ»",
      en:
          "Allah is greatest, Allah is greatest; there is no god but Allah; Allah is greatest, Allah is greatest, and to Allah belongs praise.",
      source:
          "Ibn Abi Shayba, al-Musannaf, Kitab Salat al-'Idayn: chapter «كيف يكبر يوم عرفة» (2) and (4) [first takbir twice] and chapter «التكبير من أي يوم هو إلى أي ساعة» (3) [first takbir three times] - read on islamweb; Ibn Hajar (Fath, quoted in fatwa 44130): «جاء ذلك عن عمر وعن ابن مسعود»",
      grading: [
        "Companion report (mawquf) - wording read on the Musannaf page",
        "islamweb fatwa 44130 / 130945 (read): «التكبير ثلاثاً ثابت عن السلف كما ثبتت عنهم تثنيته» (reported by al-Bayhaqi, Ibn Abi Shayba, al-Daraqutni, 'Abd al-Razzaq)",
        "Zayla'i / Haythami / Albani on this exact form: search-level only",
      ],
      attributed: false,
    ),
    'ef_takbir_salman': SeasonalText(
      id: 'ef_takbir_salman',
      kind: SeasonalTextKind.athar,
      ar: "«اللَّهُ أَكْبَرُ، اللَّهُ أَكْبَرُ، اللَّهُ أَكْبَرُ كَبِيرًا»",
      en: "Allah is greatest, Allah is greatest, Allah is greatest - greatly.",
      source:
          "'Abd al-Razzaq, al-Musannaf (from Salman, mawquf) - as quoted by Ibn Hajar; hadith number not verified",
      grading: [
        "Ibn Hajar, Fath al-Bari (read in islamweb fatwa 44130 and 130945): «وأما صيغة التكبير فأصح ما ورد فيه ما أخرجه عبد الرزاق بسند صحيح عن سلمان قال: كبروا الله: الله أكبر الله أكبر الله أكبر كبيرا»",
      ],
      attributed: false,
    ),
    'ef_takbir_ibnabbas': SeasonalText(
      id: 'ef_takbir_ibnabbas',
      kind: SeasonalTextKind.athar,
      ar:
          "«اللَّهُ أَكْبَرُ كَبِيرًا، اللَّهُ أَكْبَرُ كَبِيرًا، اللَّهُ أَكْبَرُ وَأَجَلُّ، اللَّهُ أَكْبَرُ وَلِلَّهِ الْحَمْدُ»",
      en:
          "Allah is greatest, greatly (x2); Allah is greatest and most majestic; Allah is greatest and to Allah belongs praise.",
      source:
          "Ibn Abi Shayba, al-Musannaf, «التكبير من أي يوم…» (16) and «كيف يكبر يوم عرفة» (6) - from 'Ikrimah, Ibn 'Abbas (read on islamweb)",
      grading: [
        "Companion report - read on page; no grade printed. (Search-level only: al-Albani sahih isnad in Irwa' 3/126.)",
      ],
      attributed: false,
    ),
    'ef_takbir_timing': SeasonalText(
      id: 'ef_takbir_timing',
      kind: SeasonalTextKind.ruling,
      ar:
          "«يُسَنُّ التَّكْبِيرُ مِنْ غُرُوبِ شَمْسِ لَيْلَةِ الْعِيدِ إِلَى أَنْ يَبْدَأَ الْإِمَامُ صَلَاةَ الْعِيدِ»",
      en:
          "Takbir is sunnah from sunset on the eve of Eid until the imam begins the Eid prayer.",
      source:
          "Basis: Qur'an 2:185; practice of Ibn 'Umar (al-Albani, Irwa' 650 - Nafi' report: he would go out to the prayer-ground takbir-ing until the imam came)",
      grading: [
        "islamweb fatwa 6594 (read): Ibn 'Abbas: «حَقٌّ عَلَى الْمُسْلِمِينَ إِذَا رَأَوْا هِلَالَ شَوَّالٍ أَنْ يُكَبِّرُوا»; the takbir of Fitr is general (not after-prayer); ends when the imam comes out / begins the prayer (Shafi'i, preferred in the fatwa); a Hanbali view runs to the end of the sermon",
        "Hanafi/Maliki 'from leaving for the musalla' - search-level only (Dar al-Ifta)",
      ],
      attributed: false,
    ),
    'ef_dates': SeasonalText(
      id: 'ef_dates',
      kind: SeasonalTextKind.hadith,
      ar:
          "«كَانَ رَسُولُ اللَّهِ ﷺ لَا يَغْدُو يَوْمَ الْفِطْرِ حَتَّى يَأْكُلَ تَمَرَاتٍ»",
      en: "On the day of Fitr he would not go out until he had eaten some dates.",
      source:
          "Bukhari 953 (Anas); the addition «وَيَأْكُلُهُنَّ وِتْرًا» is a mu'allaq note by Murajja' b. Rajā' in Bukhari",
      grading: [
        "Sahih (Bukhari); the 'odd number' wording is mu'allaq in Bukhari (Ahmad has it connected)",
      ],
      attributed: true,
    ),
    'ef_eat_before_pray': SeasonalText(
      id: 'ef_eat_before_pray',
      kind: SeasonalTextKind.hadith,
      ar:
          "«كَانَ رَسُولُ اللَّهِ ﷺ لَا يَخْرُجُ يَوْمَ الْفِطْرِ حَتَّى يَطْعَمَ، وَلَا يَطْعَمُ يَوْمَ الْأَضْحَى حَتَّى يُصَلِّيَ»",
      en:
          "He would not go out on Fitr until he ate, and would not eat on Adha until he prayed.",
      source: "Tirmidhi 542; Ibn Majah 1756; Ahmad 22983 (Buraydah)",
      grading: [
        "al-Albani: sahih (Sahih al-Tirmidhi 542)",
        "Ibn al-Qattan: sahih; Ibn al-Mulaqqin: hasan sahih",
        "Tirmidhi: gharib",
        "Tirmidhi (read on page): «حديث بريدة بن حصيب الأسلمي حديث غريب»",
        "Tirmidhi on the page quotes Muhammad (al-Bukhari): «لا أعرف لثواب بن عتبة غير هذا الحديث» - a reason some graders hesitate",
      ],
      attributed: true,
    ),
    'ef_route': SeasonalText(
      id: 'ef_route',
      kind: SeasonalTextKind.hadith,
      ar: "«كَانَ النَّبِيُّ ﷺ إِذَا كَانَ يَوْمُ عِيدٍ خَالَفَ الطَّرِيقَ»",
      en: "On the day of Eid he would take a different road (back).",
      source: "Bukhari 986 (Jabir); Riyad al-Salihin 718",
      grading: [
        "Sahih (Bukhari - 'Jabir's report is more authentic' than Abu Hurayra's)",
        "Recommended in all four schools (as relayed by Dorar fiqh)",
      ],
      attributed: true,
    ),
    'ef_greeting': SeasonalText(
      id: 'ef_greeting',
      kind: SeasonalTextKind.athar,
      ar: "«تَقَبَّلَ اللَّهُ مِنَّا وَمِنْكُمْ»",
      en: "May Allah accept from us and from you.",
      source:
          "Companions' greeting reported by Jubayr b. Nufayr; al-Muhamili, Salat al-'Idayn (cited in al-Albani, Tamam al-Minna p.354)",
      grading: [
        "Ibn Hajar, Fath al-Bari: «بإسناد حسن عن جبير بن نفير: كان أصحاب رسول الله صلى الله عليه وسلم إذا التقوا يوم العيد يقول بعضهم لبعض: تقبل منا ومنك» (read in islamweb fatwa 20065)",
        "Ahmad: the isnad of the Abu Umamah report is jayyid (read in fatwa 6747); Malik: «لا أعرفه ولا أنكره» (search-level)",
        "al-Albani's grade for the Jubayr report: search-level only",
      ],
      attributed: false,
    ),
    'ef_ghusl_athar': SeasonalText(
      id: 'ef_ghusl_athar',
      kind: SeasonalTextKind.athar,
      ar:
          "«كَانَ ابْنُ عُمَرَ يَغْتَسِلُ يَوْمَ الْفِطْرِ قَبْلَ أَنْ يَغْدُوَ إِلَى الْمُصَلَّى»",
      en:
          "Ibn 'Umar used to bathe on Fitr before going out to the prayer-ground.",
      source: "Malik, al-Muwatta' (from Nafi'); also 'Ali (al-Shafi'i)",
      grading: [
        "al-Nawawi, al-Majmu' (read): «أن ابن عمر كان يغتسل يوم الفطر قبل أن يغدو … فصحيح رواه مالك في الموطأ عن نافع، ورواه الشافعي وغيره عن مالك عن نافع»; the 'Ali athar (al-Shafi'i, al-Bayhaqi) is weak",
        "islamweb fatwa 128032 (read): al-Nawawi: ghusl on the two Eids is recommended without dispute; the reliance is Ibn 'Umar's athar and analogy with Friday",
      ],
      attributed: false,
    ),
    'ef_clothes': SeasonalText(
      id: 'ef_clothes',
      kind: SeasonalTextKind.athar,
      ar: "«كَانَ ابْنُ عُمَرَ يَلْبَسُ فِي الْعِيدَيْنِ أَحْسَنَ ثِيَابِهِ»",
      en: "Ibn 'Umar used to wear his best clothes on the two Eids.",
      source:
          "al-Bayhaqi (via Ibn Rajab, Fath al-Bari 302/1521); al-Bukhari (Umar's jubba, via fatwa 20398)",
      grading: [
        "Ibn Rajab, Fath al-Bari (islamweb 302/1521, read): «وخرج البيهقي بإسناد صحيح عن نافع أن ابن عمر كان يلبس في العيدين أحسن ثيابه»; Malik: «سمعت أهل العلم يستحبون الزينة والطيب في كل عيد»",
        "islamweb fatwa 20398 (read): Bukhari - 'Umar offered the brocade jubba «ابتع هذه تجمل بها للعيد والوفود» (the Prophet ﷺ did not reject adornment itself)",
      ],
      attributed: false,
    ),
    'ef_prayer_time': SeasonalText(
      id: 'ef_prayer_time',
      kind: SeasonalTextKind.ruling,
      ar:
          "«وَقْتُ صَلَاةِ الْعِيدِ يَبْدَأُ بِارْتِفَاعِ الشَّمْسِ قَدْرَ رُمْحٍ بَعْدَ الشُّرُوقِ، وَيَنْتَهِي بِالزَّوَالِ»",
      en:
          "The Eid prayer time begins when the sun has risen about a spear's length after sunrise and ends at zawal.",
      source:
          "Majority of jurists; Dar al-Ifta (Egypt) fatwa 18444; al-Shafi'i: from sunrise, best after it rises a spear's length",
      grading: [
        "islamweb fatwa 80340 (read): «ويبتدئ وقتها عند جمهور الفقهاء من الحنفية والمالكية والحنابلة من حين ارتفاع الشمس قدر رمح … ويمتد إلى ابتداء الزوال»; the Shafi'is: from sunrise to zawal; best time at a spear's length",
        "'About 15 minutes': not on these pages (a search-level approximation; one source says 10-15 minutes)",
      ],
      attributed: false,
    ),
    'ef_no_fast_eid': SeasonalText(
      id: 'ef_no_fast_eid',
      kind: SeasonalTextKind.hadith,
      ar: "«نَهَى النَّبِيُّ ﷺ عَنْ صَوْمِ يَوْمِ الْفِطْرِ وَيَوْمِ النَّحْرِ»",
      en: "The Prophet ﷺ forbade fasting on the day of Fitr and the day of Nahr.",
      source:
          "Bukhari 1991 (Abu Sa'id: «نَهَى النَّبِيُّ ﷺ عَنْ صَوْمِ يَوْمِ الْفِطْرِ وَالنَّحْرِ …» - verified); Muslim 1138 is Abu Hurayrah's: «نَهَى عَنْ صِيَامِ يَوْمَيْنِ يَوْمِ الْأَضْحَى وَيَوْمِ الْفِطْرِ» (verified); Abu Sa'id's Muslim number not verified",
      grading: ["Muttafaq 'alayh (sahih)"],
      attributed: true,
    ),
    'ef_six_shawwal': SeasonalText(
      id: 'ef_six_shawwal',
      kind: SeasonalTextKind.hadith,
      ar:
          "«مَنْ صَامَ رَمَضَانَ ثُمَّ أَتْبَعَهُ سِتًّا مِنْ شَوَّالٍ كَانَ كَصِيَامِ الدَّهْرِ»",
      en:
          "Whoever fasts Ramadan then follows it with six days of Shawwal, it is as if he fasted the whole year.",
      source: "Muslim 1164 (Abu Ayyub al-Ansari)",
      grading: ["Sahih (Muslim)"],
      attributed: true,
    ),
    'dh_best_days': SeasonalText(
      id: 'dh_best_days',
      kind: SeasonalTextKind.hadith,
      ar:
          "«مَا الْعَمَلُ فِي أَيَّامٍ أَفْضَلَ مِنْهَا فِي هَذِهِ؟ قَالُوا: وَلَا الْجِهَادُ؟ قَالَ: وَلَا الْجِهَادُ، إِلَّا رَجُلٌ خَرَجَ يُخَاطِرُ بِنَفْسِهِ وَمَالِهِ فَلَمْ يَرْجِعْ بِشَيْءٍ»",
      en:
          "No deed on other days is better than in these (ten days) - not even jihad, except a man who went out risking his life and wealth and returned with nothing.",
      source:
          "Bukhari 969 (Fath numbering; islamweb shows it as 926, chapter «فضل العمل في أيام التشريق»); Abu Dawud 2438 (Ibn 'Abbas: «مَا مِنْ أَيَّامٍ الْعَمَلُ الصَّالِحُ فِيهَا أَحَبُّ إِلَى اللَّهِ مِنْ هَذِهِ الْأَيَّامِ - يَعْنِي أَيَّامَ الْعَشْرِ …»); Tirmidhi 757",
      grading: [
        "Sahih (Bukhari)",
        "Tirmidhi on the page: «حديث ابن عباس حديث حسن صحيح غريب»",
      ],
      attributed: true,
    ),
    'dh_maaloomat': SeasonalText(
      id: 'dh_maaloomat',
      kind: SeasonalTextKind.athar,
      ar:
          "«وَقَالَ ابْنُ عَبَّاسٍ: ﴿وَاذْكُرُوا اللَّهَ فِي أَيَّامٍ مَعْلُومَاتٍ﴾ أَيَّامُ الْعَشْرِ، وَالْأَيَّامُ الْمَعْدُودَاتُ أَيَّامُ التَّشْرِيقِ»",
      en: "The 'known days' are the ten days.",
      source:
          "Bukhari, mu'allaq at the start of «باب فضل العمل في أيام التشريق»; (the app should show only the tafsir statement and reference the ayah as 22:28 / 2:203)",
      grading: ["Mu'allaq (Bukhari)"],
      attributed: false,
    ),
    'dh_takbir_markets': SeasonalText(
      id: 'dh_takbir_markets',
      kind: SeasonalTextKind.athar,
      ar:
          "«كَانَ ابْنُ عُمَرَ وَأَبُو هُرَيْرَةَ يَخْرُجَانِ إِلَى السُّوقِ فِي أَيَّامِ الْعَشْرِ يُكَبِّرَانِ، وَيُكَبِّرُ النَّاسُ بِتَكْبِيرِهِمَا»",
      en:
          "Ibn 'Umar and Abu Hurayra would go out to the market in the ten days making takbir, and the people made takbir with them.",
      source: "Bukhari, mu'allaq (before hadith 969)",
      grading: [
        "Mu'allaq (Bukhari); connected elsewhere (per Fath al-Bari - not confirmed)",
      ],
      attributed: false,
    ),
    'dh_aisha_no_ten': SeasonalText(
      id: 'dh_aisha_no_ten',
      kind: SeasonalTextKind.hadith,
      ar: "«مَا رَأَيْتُ رَسُولَ اللَّهِ ﷺ صَائِمًا فِي الْعَشْرِ قَطُّ»",
      en: "I never saw the Messenger ﷺ fasting during the (first) ten.",
      source: "Muslim 1176; Abu Dawud 2439 ('A'ishah)",
      grading: [
        "Sahih (Muslim)",
        "al-Albani: sahih (Sahih Abi Dawud 2439)",
        "Ibn Baz: the Hafsa report of him never leaving fasting the ten has idtirab; 'A'ishah's is more authentic, but not-fasting does not negate the virtue",
        "islamweb fatwa 7166 (read): al-Nawawi on Muslim: «هذا الحديث مما يوهم كراهة صوم العشر… فليس في صوم هذه التسعة كراهة، بل هي مستحبة استحبابا شديدا، لا سيما التاسع منها»",
        "islamweb fatwa 3482 (read): Hafsa: «أربع لم يكن يدعهن … صيام يوم عاشوراء والعشر وثلاثة أيام من كل شهر والركعتين قبل الغداة» (Ahmad, al-Nasa'i, Ibn Hibban who graded it sahih) - a report that supports fasting the nine; scholars reconcile (he fasted most days / not seen by 'A'ishah)",
      ],
      attributed: true,
    ),
    'dh_arafah_fast': SeasonalText(
      id: 'dh_arafah_fast',
      kind: SeasonalTextKind.hadith,
      ar:
          "«صِيَامُ يَوْمِ عَرَفَةَ، أَحْتَسِبُ عَلَى اللَّهِ أَنْ يُكَفِّرَ السَّنَةَ الَّتِي قَبْلَهُ وَالسَّنَةَ الَّتِي بَعْدَهُ»",
      en:
          "Fasting the day of Arafah - I hope from Allah that it expiates the year before it and the year after it.",
      source:
          "Muslim 1162; Tirmidhi 749; Ibn Majah 1730; Abu Dawud 2425 (Abu Qatadah)",
      grading: [
        "Sahih (Muslim)",
        "Tirmidhi: hasan; al-Albani: sahih",
        "Tirmidhi (read on page): «حديث أبي قتادة حديث حسن، وقد استحب أهل العلم صيام يوم عرفة إلا بعرفة»",
        "islamweb fatwa 27542 (read): sunnah for the non-pilgrim; for the pilgrim standing at Arafah the better course is to break the fast (Shafi'i, jumhur) - Ahmad: «إن قدر أن يصوم صام»",
      ],
      attributed: true,
    ),
    'dh_arafah_dua': SeasonalText(
      id: 'dh_arafah_dua',
      kind: SeasonalTextKind.dua,
      ar:
          "«خَيْرُ الدُّعَاءِ دُعَاءُ يَوْمِ عَرَفَةَ، وَخَيْرُ مَا قُلْتُ أَنَا وَالنَّبِيُّونَ مِنْ قَبْلِي: لَا إِلَهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ، لَهُ الْمُلْكُ وَلَهُ الْحَمْدُ، وَهُوَ عَلَى كُلِّ شَيْءٍ قَدِيرٌ»",
      en:
          "The best supplication is the supplication of the day of Arafah; the best of what I and the prophets before me said: there is no god but Allah alone, with no partner; His is the dominion and His the praise, and He is able to do all things.",
      source:
          "Tirmidhi 3585 ('Amr b. Shu'ayb from his father from his grandfather); Malik, al-Muwatta' (mursal, Talha b. 'Ubaydillah b. Kurayz - not verified)",
      grading: [
        "Tirmidhi (read on page): «حديث غريب من هذا الوجه وحماد بن أبي حميد هو محمد بن أبي حميد وهو ضعيف عند أهل الحديث»",
        "islamweb fatwa 94564 (read): «والحديث حسنه الألباني»; and al-Nawawi (al-Majmu'): «وإسناد هذين الحديثين ضعيف، لكن معناهما صحيح، وأحاديث الفضائل يعمل فيها بالأضعف»",
        "al-Muwatta' mursal (read in fatwa 94564): Talha b. 'Ubaydillah b. Kurayz: «أَفْضَلُ الدُّعَاءِ دُعَاءُ يَوْمِ عَرَفَةَ، وَأَفْضَلُ مَا قُلْتُ أَنَا وَالنَّبِيُّونَ مِنْ قَبْلِي: لَا إِلَهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ»",
      ],
      attributed: false,
    ),
    'dh_arafah_freed': SeasonalText(
      id: 'dh_arafah_freed',
      kind: SeasonalTextKind.hadith,
      ar:
          "«مَا مِنْ يَوْمٍ أَكْثَرَ مِنْ أَنْ يُعْتِقَ اللَّهُ فِيهِ عَبْدًا مِنَ النَّارِ مِنْ يَوْمِ عَرَفَةَ»",
      en:
          "There is no day on which Allah frees more servants from the Fire than the day of Arafah.",
      source: "Muslim 1348 ('A'ishah)",
      grading: ["Sahih (Muslim)"],
      attributed: true,
    ),
    'dh_udhiyah_hair': SeasonalText(
      id: 'dh_udhiyah_hair',
      kind: SeasonalTextKind.hadith,
      ar:
          "«إِذَا رَأَيْتُمْ هِلَالَ ذِي الْحِجَّةِ، وَأَرَادَ أَحَدُكُمْ أَنْ يُضَحِّيَ، فَلْيُمْسِكْ عَنْ شَعْرِهِ وَأَظْفَارِهِ»",
      en:
          "When you see the new moon of Dhul-Hijjah and one of you intends to sacrifice, let him refrain from (cutting) his hair and nails.",
      source: "Muslim 1977 (Umm Salamah)",
      grading: [
        "Sahih (Muslim) - the exact wording «إِذَا رَأَيْتُمْ هِلَالَ ذِي الْحِجَّةِ وَأَرَادَ أَحَدُكُمْ أَنْ يُضَحِّيَ فَلْيُمْسِكْ عَنْ شَعْرِهِ وَأَظْفَارِهِ» is in Muslim 1977 (Umm Salamah, via Sa'id b. al-Musayyab) on the page; another route: «مَنْ كَانَ لَهُ ذِبْحٌ يَذْبَحُهُ فَإِذَا أُهِلَّ هِلَالُ ذِي الْحِجَّةِ فَلَا يَأْخُذَنَّ مِنْ شَعْرِهِ وَلَا مِنْ أَظْفَارِهِ شَيْئًا حَتَّى يُضَحِّيَ»",
        "islamweb fatwa 129499 (read): Abu Hanifa: permitted (not haram, not makruh); al-Shafi'i: makruh (tanzih), also a report from Malik; Ahmad & Ishaq: haram (and Ibn al-Musayyab per one report)",
        "islamweb fatwa 189073 (read): the restriction is for the one who sacrifices, not the household for whom it is sacrificed (the preferred view)",
        "Ibn Hazm 'obligatory': search-level only",
      ],
      attributed: true,
    ),
    'dh_takbir_muqayyad': SeasonalText(
      id: 'dh_takbir_muqayyad',
      kind: SeasonalTextKind.ruling,
      ar:
          "«التَّكْبِيرُ الْمُقَيَّدُ عَقِبَ الصَّلَوَاتِ الْمَفْرُوضَةِ مِنْ فَجْرِ يَوْمِ عَرَفَةَ إِلَى عَصْرِ آخِرِ أَيَّامِ التَّشْرِيقِ»",
      en:
          "Takbir after each obligatory prayer from Fajr of Arafah to Asr of the last day of Tashreeq.",
      source:
          "Ibn Abi Shayba, al-Musannaf, «التكبير من أي يوم هو إلى أي ساعة» (islamweb 10/616): 'Ali: from Fajr of Arafah to Asr of the last day of Tashreeq (1-2); Ibn Mas'ud: from Fajr of Arafah to Asr of the day of Nahr (3-4); 'Umar: from Fajr of Arafah to Zuhr of the last Tashreeq day (5); Zayd b. Thabit, Ibn 'Abbas (9), Ibn 'Umar, Sa'id b. Jubayr: from Zuhr of Nahr; Ibn 'Abbas (16): Fajr of Arafah to the end of Tashreeq",
      grading: [
        "Companion reports differ (page)",
        "islamweb fatwa 183751 (read): non-pilgrim from Fajr of Arafah to Asr of the last Tashreeq day (the most commonly preferred); the pilgrim — Hanbali: from Zuhr of Nahr; the Shafi'i (Ibn Hajar al-Haytami): non-pilgrim from Fajr of Arafah, pilgrim from Zuhr of Nahr; Malik/Shafi'i (as reported by Ibn Qudamah): from Zuhr of Nahr to Fajr of the 3rd Tashreeq day",
      ],
      attributed: false,
    ),
    'dh_arafah_date': SeasonalText(
      id: 'dh_arafah_date',
      kind: SeasonalTextKind.ruling,
      ar:
          "«يَوْمُ عَرَفَةَ: التَّاسِعُ مِنْ ذِي الْحِجَّةِ بِحَسَبِ تَقْوِيمِ بَلَدِكَ، وَفِي الْمَسْأَلَةِ خِلَافٌ»",
      en:
          "The day of Arafah is the 9th of Dhul-Hijjah by your country's calendar; scholars differ.",
      source: "Fatwa discussion (IslamQA 40720 / 140011; al-Ain)",
      grading: [
        "islamweb fatwa 58560 (read): «تصوم يوم عرفة وتضحي يوم العيد باعتبار رؤية البلد الذي أنت مقيم فيه»; proof «الصوم يوم تصومون والفطر يوم تفطرون والأضحى يوم تضحون» (Abu Dawud)",
        "islamweb fatwa 103355 (read): «العبرة برؤية هلال ذي الحجة في بلادكم … واختلاف المطالع معتبر، فليس عليكم اتباع رؤية السعودية»",
        "islamweb fatwa 58562 (read): many jurists do not consider the difference of horizons; whoever fasts with Makkah is not rebuked",
      ],
      attributed: false,
    ),
    'ea_sacrifice_after': SeasonalText(
      id: 'ea_sacrifice_after',
      kind: SeasonalTextKind.hadith,
      ar:
          "«إِنَّ أَوَّلَ مَا نَبْدَأُ بِهِ مِنْ يَوْمِنَا هَذَا أَنْ نُصَلِّيَ ثُمَّ نَرْجِعَ فَنَنْحَرَ، فَمَنْ فَعَلَ هَذَا فَقَدْ أَصَابَ سُنَّتَنَا»",
      en:
          "The first thing we begin with on this day is to pray, then return and sacrifice; whoever does so has followed our sunnah.",
      source:
          "Bukhari (chapter «الذبح بعد الصلاة»; Fath no. 5560 - islamweb prints 5344) and Muslim 1961 (al-Bara' b. 'Azib)",
      grading: ["Muttafaq 'alayh (sahih)"],
      attributed: true,
    ),
    'ea_tashreeq_sacrifice': SeasonalText(
      id: 'ea_tashreeq_sacrifice',
      kind: SeasonalTextKind.ruling,
      ar:
          "«وَقْتُ الذَّبْحِ يَوْمُ النَّحْرِ بَعْدَ الصَّلَاةِ، وَيَمْتَدُّ عِنْدَ كَثِيرٍ مِنَ الْعُلَمَاءِ إِلَى آخِرِ أَيَّامِ التَّشْرِيقِ»",
      en:
          "Sacrifice time: Nahr day after the prayer, extending (for many scholars) to the last Tashreeq day.",
      source:
          "Ahmad 16751 («كُلُّ أَيَّامِ التَّشْرِيقِ ذَبْحٌ», Jubayr b. Mut'im); Ibn Hibban 3854; al-Bazzar 3444",
      grading: [
        "islamweb fatwa 43777 (read): preferred - from after the Eid prayer to sunset of the 13th; cites Ahmad & al-Daraqutni «كل أيام التشريق ذبح»; 4 days",
        "islamweb fatwa 129774 (read): al-Nawawi, al-Majmu': the Shafi'is (and 'Ali, Jubayr b. Mut'im, Ibn 'Abbas, 'Ata', al-Hasan, 'Umar b. 'Abd al-'Aziz, Makhul, Dawud): Nahr + 3 Tashreeq days; Malik, Abu Hanifa and Ahmad: Nahr + 2 days",
        "Arna'ut «sahih li-ghayrih» / Albani's grade for Ahmad 16751: search-level only",
      ],
      attributed: false,
    ),
    'ea_eid_days': SeasonalText(
      id: 'ea_eid_days',
      kind: SeasonalTextKind.hadith,
      ar:
          "«يَوْمُ عَرَفَةَ وَيَوْمُ النَّحْرِ وَأَيَّامُ التَّشْرِيقِ عِيدُنَا أَهْلَ الْإِسْلَامِ، وَهِيَ أَيَّامُ أَكْلٍ وَشُرْبٍ»",
      en:
          "The day of Arafah, the day of Nahr and the days of Tashreeq are our Eid, the people of Islam, and they are days of eating and drinking.",
      source:
          "Abu Dawud 2419; Tirmidhi 773; al-Nasa'i 3004; Ahmad 17379 ('Uqbah b. 'Amir)",
      grading: [
        "al-Albani: sahih (Sahih Abi Dawud; Sahih al-Nasa'i)",
        "Tirmidhi: hasan sahih",
        "Tirmidhi (read on page): «وحديث عقبة بن عامر حديث حسن صحيح، والعمل على هذا عند أهل العلم»",
      ],
      attributed: true,
    ),
    'ea_tashreeq_dhikr': SeasonalText(
      id: 'ea_tashreeq_dhikr',
      kind: SeasonalTextKind.hadith,
      ar: "«أَيَّامُ التَّشْرِيقِ أَيَّامُ أَكْلٍ وَشُرْبٍ وَذِكْرٍ لِلَّهِ»",
      en:
          "The days of Tashreeq are days of eating, drinking and remembering Allah.",
      source:
          "Muslim 1141 (Nubayshah al-Hudhali; the «وَذِكْرٍ لِلَّهِ» addition is in Muslim's second route 1141b); Ahmad; al-Nasa'i al-Kubra",
      grading: ["Sahih (Muslim)"],
      attributed: true,
    ),
    'ea_no_fast_tashreeq': SeasonalText(
      id: 'ea_no_fast_tashreeq',
      kind: SeasonalTextKind.ruling,
      ar:
          "«لَمْ يُرَخَّصْ فِي أَيَّامِ التَّشْرِيقِ أَنْ يُصَمْنَ إِلَّا لِمَنْ لَمْ يَجِدِ الْهَدْيَ»",
      en:
          "No concession was given to fast the days of Tashreeq except for one who found no sacrificial animal (Hajj tamattu'/qiran).",
      source:
          "Bukhari 1997 and 1998 ('A'ishah and Ibn 'Umar; numbering differs between sources)",
      grading: [
        "Sahih (Bukhari)",
        "Fasting on Tashreeq is prohibited otherwise (Muslim 1141 context; IslamWeb fatwa)",
        "islamweb fatwa 18245 (read): al-Nawawi: the exception for the one who found no hady is the preferred view; Abu Hanifa and one Shafi'i position: no fasting in any case; Ibn al-Mundhir: some Companions allowed it for everyone",
      ],
      attributed: true,
    ),
    'opt_shaban_aisha': SeasonalText(
      id: 'opt_shaban_aisha',
      kind: SeasonalTextKind.hadith,
      ar:
          "«كَانَ رَسُولُ اللَّهِ ﷺ يَصُومُ حَتَّى نَقُولَ لَا يُفْطِرُ، وَيُفْطِرُ حَتَّى نَقُولَ لَا يَصُومُ، فَمَا رَأَيْتُ رَسُولَ اللَّهِ ﷺ اسْتَكْمَلَ صِيَامَ شَهْرٍ إِلَّا رَمَضَانَ، وَمَا رَأَيْتُهُ أَكْثَرَ صِيَامًا مِنْهُ فِي شَعْبَانَ»",
      en:
          "He fasted until we said he would not break; … I never saw him complete a month's fast except Ramadan, nor fast more in any month than in Sha'ban.",
      source:
          "Bukhari (chapter «صوم شعبان»; Fath 1969 - islamweb prints 1868); Muslim 1156: «لَمْ يَكُنْ رَسُولُ اللَّهِ ﷺ فِي الشَّهْرِ مِنَ السَّنَةِ أَكْثَرَ صِيَامًا مِنْهُ فِي شَعْبَانَ»",
      grading: ["Muttafaq 'alayh (sahih)"],
      attributed: true,
    ),
    'opt_shaban_usama': SeasonalText(
      id: 'opt_shaban_usama',
      kind: SeasonalTextKind.hadith,
      ar:
          "«ذَلِكَ شَهْرٌ يَغْفُلُ النَّاسُ عَنْهُ بَيْنَ رَجَبٍ وَرَمَضَانَ، وَهُوَ شَهْرٌ تُرْفَعُ فِيهِ الْأَعْمَالُ إِلَى رَبِّ الْعَالَمِينَ، فَأُحِبُّ أَنْ يُرْفَعَ عَمَلِي وَأَنَا صَائِمٌ»",
      en:
          "That is a month people neglect, between Rajab and Ramadan; deeds are raised in it to the Lord of the worlds, and I love my deed to be raised while I fast.",
      source: "al-Nasa'i 2357 (Usamah b. Zayd)",
      grading: [
        "al-Albani: hasan (Sahih al-Nasa'i 2356/2357 - numbering differs; Sahih al-Jami' 3711)",
      ],
      attributed: true,
    ),
    'opt_ashura': SeasonalText(
      id: 'opt_ashura',
      kind: SeasonalTextKind.hadith,
      ar:
          "«صِيَامُ يَوْمِ عَاشُورَاءَ، أَحْتَسِبُ عَلَى اللَّهِ أَنْ يُكَفِّرَ السَّنَةَ الَّتِي قَبْلَهُ»",
      en:
          "Fasting the day of Ashura - I hope from Allah that it expiates the year before it.",
      source:
          "Muslim 1162; Abu Dawud 2425; Tirmidhi 752; Ibn Majah 1738 (Abu Qatadah)",
      grading: [
        "Sahih (Muslim)",
        "Tirmidhi (page 2:683, chapter on Ashura): «لا نعلم في شيء من الروايات أنه قال صيام يوم عاشوراء كفارة سنة إلا في حديث أبي قتادة»",
      ],
      attributed: true,
    ),
    'opt_ashura_ninth': SeasonalText(
      id: 'opt_ashura_ninth',
      kind: SeasonalTextKind.hadith,
      ar: "«لَئِنْ بَقِيتُ إِلَى قَابِلٍ لَأَصُومَنَّ التَّاسِعَ»",
      en: "If I live to next year I will certainly fast the ninth.",
      source: "Muslim 1134 (Ibn 'Abbas); Ibn Majah 1736",
      grading: [
        "Sahih (Muslim)",
        "Fasting the 9th with the 10th: recommended per al-Shafi'i, Ahmad, Ishaq (as relayed by IslamQA)",
      ],
      attributed: true,
    ),
    'opt_whitedays': SeasonalText(
      id: 'opt_whitedays',
      kind: SeasonalTextKind.hadith,
      ar:
          "«يَا أَبَا ذَرٍّ، إِذَا صُمْتَ مِنَ الشَّهْرِ ثَلَاثَةَ أَيَّامٍ، فَصُمْ ثَلَاثَ عَشْرَةَ، وَأَرْبَعَ عَشْرَةَ، وَخَمْسَ عَشْرَةَ»",
      en:
          "O Abu Dharr, if you fast three days of the month, fast the 13th, 14th and 15th.",
      source:
          "Tirmidhi 761; al-Nasa'i 2424 (numbering varies 2421-2424); Ahmad 21437 (Abu Dharr)",
      grading: [
        "Tirmidhi: hasan",
        "al-Albani: hasan (Sahih al-Nasa'i)",
        "Tirmidhi (read on page): «حديث أبي ذر حديث حسن»",
        "islamweb fatwa 26206 (read): Shu'ayb al-Arna'ut: «إسناده حسن» (Ahmad); al-Albani: sahih (Sahih al-Jami')",
        "islamweb fatwa 56285 (read): jumhur (Hanafi, Shafi'i, Hanbali) recommend the white days; the Malikis disliked fixing them",
      ],
      attributed: true,
    ),
    'opt_friday_best': SeasonalText(
      id: 'opt_friday_best',
      kind: SeasonalTextKind.hadith,
      ar:
          "«خَيْرُ يَوْمٍ طَلَعَتْ عَلَيْهِ الشَّمْسُ يَوْمُ الْجُمُعَةِ، فِيهِ خُلِقَ آدَمُ، وَفِيهِ أُدْخِلَ الْجَنَّةَ، وَفِيهِ أُخْرِجَ مِنْهَا»",
      en:
          "The best day on which the sun rises is Friday; on it Adam was created, entered Paradise and was expelled from it.",
      source: "Muslim 854 (Abu Hurayrah)",
      grading: ["Sahih (Muslim)"],
      attributed: true,
    ),
    'opt_friday_salawat': SeasonalText(
      id: 'opt_friday_salawat',
      kind: SeasonalTextKind.hadith,
      ar:
          "«إِنَّ مِنْ أَفْضَلِ أَيَّامِكُمْ يَوْمَ الْجُمُعَةِ، فِيهِ خُلِقَ آدَمُ وَفِيهِ قُبِضَ وَفِيهِ النَّفْخَةُ وَفِيهِ الصَّعْقَةُ، فَأَكْثِرُوا عَلَيَّ مِنَ الصَّلَاةِ فِيهِ، فَإِنَّ صَلَاتَكُمْ مَعْرُوضَةٌ عَلَيَّ»",
      en:
          "Among your best days is Friday; send many blessings on me on it, for your blessings are presented to me.",
      source: "Abu Dawud 1047; al-Nasa'i 1374; Ibn Majah 1085 (Aws b. Aws)",
      grading: [
        "al-Albani: sahih (Sahih Abi Dawud 1047; Fadl al-Salat 'ala al-Nabi 22: isnad sahih)",
      ],
      attributed: true,
    ),
    'opt_friday_kahf': SeasonalText(
      id: 'opt_friday_kahf',
      kind: SeasonalTextKind.hadith,
      ar:
          "«مَنْ قَرَأَ سُورَةَ الْكَهْفِ يَوْمَ الْجُمُعَةِ أَضَاءَ لَهُ مِنَ النُّورِ مَا بَيْنَ الْجُمُعَتَيْنِ»",
      en:
          "Whoever recites Surat al-Kahf on Friday, light shines for him between the two Fridays.",
      source:
          "al-Hakim and al-Bayhaqi (Abu Sa'id al-Khudri) - as quoted in islamweb fatwa 27666; al-Hakim number 3392 not matched on islamweb's Mustadrak numbering",
      grading: [
        "islamweb fatwa 27666 / 116671 / 51087 (read): «رواه الحاكم والبيهقي وصححه الألباني» (also «صححه في صحيح الجامع الصغير»); the variants «ما بينه وبين البيت العتيق» (Albani sahih) and Ibn 'Umar's route (al-Mundhiri: «بإسناد لا بأس به», Ibn Mardawayh)",
        "islamweb fatwa 116671 (read): other Kahf-Friday hadiths are weak (e.g. «معصوم ثمانية أيام»)",
        "al-Dhahabi 'mawquf is more correct': search-level only (not on these pages)",
      ],
      attributed: false,
    ),
  };
}
