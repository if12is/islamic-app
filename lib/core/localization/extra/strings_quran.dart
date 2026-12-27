/// Extra UI strings for the Quran reader, search, audio and downloads.
///
/// See `strings_home.dart` for the rules. Both maps must carry the same keys;
/// a key must not exist in the base dictionary or in another extra file.
library;

const Map<String, String> kEnQuran = {
  // The bookmark button in the reader's header.
  'reader_bookmark_save': 'Bookmark this verse',
  'reader_bookmark_remove': 'Remove this verse from bookmarks',
  'reader_bookmark_saved': 'Saved verse {verse} · {surah}',
  'reader_bookmark_removed': 'Removed verse {verse} · {surah}',
  'reader_bookmark_removed_note':
      'Removed verse {verse} · {surah} and its note',
  'reader_bookmark_view': 'View',
  'tour_bookmark_title': 'Keep your place',
  'tour_bookmark_body':
      'The bookmark button at the top saves the verse you selected, or the '
      'first one on screen; press it again to remove it. All your bookmarks '
      'are under More beside it.',
  'bookmarks_empty_hint':
      'No bookmarks yet. In the Mushaf, press the bookmark button at the top '
      'to save a verse, or tap a verse twice to open its actions.',
  // Reciting in the Mushaf page.
  'recite_page_gone':
      'The listener stopped, most likely because the phone ran short of memory. Close other apps and try again.',
  'recite_scope_verse': 'This verse',
  'recite_scope_page': 'To end of page',
  'recite_scope_surah': 'To end of surah',
  'recite_close': 'Close recitation',
  'recite_peek': 'Show the next word',
  'recite_words_of': '{n} of {total} words',
  'recite_short': 'Recite',
  // Word meanings and the tafsirs kept on the phone.
  'word_meanings': 'Word meanings',
  'word_meanings_desc':
      'A dotted line under the words with a meaning; tap one to read it. Hafs only.',
  'word_meanings_search': 'Search the meanings',
  'word_meanings_none': 'Nothing found.',
  'word_meanings_surah': 'Meanings in this surah',
  'word_meaning_tafsir': 'Verse tafsir',
  'word_meaning_share': 'Share the meaning',
  'tafsir_library': 'Tafsirs on your phone',
  'tafsir_library_offline': 'Work without a connection',
  'tafsir_library_online': 'Need a connection the first time, per surah',
  'tafsir_library_built_in': 'in the app',
  'tafsir_library_saved': 'saved on your phone',
  'tafsir_library_download': 'Download',
  'tafsir_library_downloading': 'Downloading…',
  'tafsir_library_saving': 'Saving…',
  'tafsir_library_update': 'New version',
  'tafsir_library_update_action': 'Update',
  'tafsir_library_failed':
      'The download did not finish. Check your connection.',
  'tafsir_library_delete_body':
      'It is removed from this phone. You can download it again at any time.',
  'tafsir_library_note':
      'New versions are checked for once a week.\nSource: QuranEnc.com',
  'tafsir_version': 'version',
  'tafsir_source': 'Source',
  'tafsir_download_offer':
      'Download it once to read it any time without a connection.',
  'megabytes_short': 'MB',
  'swipe_next_surah': 'Swipe to the next Surah',
  'swipe_next_surah_desc':
      'At the end of a Surah, pull the page sideways to carry on to the next.',
  'swipe_next_hint': 'Swipe for the next Surah',
  'swipe_next_release': 'Let go to continue',
  // The two illuminated pages, after the printed Madinah Mushaf. (The older
  // "Green" is the deep emerald night page.)
  'reading_theme_mushafGreen': 'Green Mushaf',
  'reading_theme_mushafBlue': 'Blue Mushaf',
  // The shape of the surah title.
  'title_style': 'Surah title',
  'title_style_auto': 'By page colour',
  'title_style_arch': 'Arch',
  'title_style_plaque': 'Plaque',
  'title_style_khatam': 'Star banner',
  'title_style_bar': 'Simple bar',
  'title_style_plain': 'Plain',
};

const Map<String, String> kArQuran = {
  // زر المرجعية في رأس صفحة المصحف.
  'reader_bookmark_save': 'حفظ الآية في المرجعيات',
  'reader_bookmark_remove': 'إزالة الآية من المرجعيات',
  'reader_bookmark_saved': 'حُفظت الآية {verse} · {surah}',
  'reader_bookmark_removed': 'أُزيلت الآية {verse} · {surah}',
  'reader_bookmark_removed_note': 'أُزيلت الآية {verse} · {surah} وملاحظتها',
  'reader_bookmark_view': 'عرض',
  'tour_bookmark_title': 'احفظ موضعك',
  'tour_bookmark_body':
      'زر المرجعية أعلى الصفحة يحفظ الآية التي حدّدتها، أو أول آية أمامك، '
      'وضغطة ثانية تزيلها. وكل مرجعياتك في «المزيد» بجانبه.',
  'bookmarks_empty_hint':
      'لا توجد مرجعيات بعد. في المصحف اضغط زر المرجعية أعلى الصفحة لحفظ '
      'الآية، أو اضغط الآية مرتين لفتح أدواتها.',
  'recite_page_gone':
      'توقّف المستمع، والأغلب أن ذاكرة الهاتف لم تكفِ. أغلق التطبيقات الأخرى وحاول مرة أخرى.',
  'recite_scope_verse': 'هذه الآية',
  'recite_scope_page': 'لآخر الصفحة',
  'recite_scope_surah': 'لآخر السورة',
  'recite_close': 'إغلاق التسميع',
  'recite_peek': 'أظهر الكلمة التالية',
  'recite_words_of': '{n} من {total} كلمة',
  'recite_short': 'تسميع',
  'word_meanings': 'معاني الكلمات',
  'word_meanings_desc':
      'خط منقّط تحت الكلمات التي لها معنى، والمسها لتقرأه. في رواية حفص فقط.',
  'word_meanings_search': 'ابحث في المعاني',
  'word_meanings_none': 'لا توجد نتائج.',
  'word_meanings_surah': 'معاني كلمات السورة',
  'word_meaning_tafsir': 'تفسير الآية',
  'word_meaning_share': 'مشاركة المعنى',
  'tafsir_library': 'التفاسير على جهازك',
  'tafsir_library_offline': 'تعمل بلا إنترنت',
  'tafsir_library_online': 'تحتاج إنترنت أول مرة لكل سورة',
  'tafsir_library_built_in': 'داخل التطبيق',
  'tafsir_library_saved': 'محفوظ على جهازك',
  'tafsir_library_download': 'تنزيل',
  'tafsir_library_downloading': 'جارٍ التنزيل…',
  'tafsir_library_saving': 'جارٍ الحفظ…',
  'tafsir_library_update': 'إصدار جديد',
  'tafsir_library_update_action': 'تحديث',
  'tafsir_library_failed': 'لم يكتمل التنزيل. تحقّق من الاتصال.',
  'tafsir_library_delete_body':
      'سيُحذف من هذا الجهاز، ويمكنك تنزيله مرة أخرى في أي وقت.',
  'tafsir_library_note':
      'نتحقق من الإصدارات الجديدة كل أسبوع.\nالمصدر: QuranEnc.com',
  'tafsir_version': 'الإصدار',
  'tafsir_source': 'المصدر',
  'tafsir_download_offer': 'نزّله مرة واحدة لتقرأه في أي وقت بلا إنترنت.',
  'megabytes_short': 'ميغا',
  'swipe_next_surah': 'السحب للسورة التالية',
  'swipe_next_surah_desc':
      'في آخر السورة، اسحب الصفحة جانبًا لتكمل في السورة التي بعدها.',
  'swipe_next_hint': 'اسحب للسورة التالية',
  'swipe_next_release': 'أفلت لتكمل',
  'reading_theme_mushafGreen': 'مصحف أخضر',
  'reading_theme_mushafBlue': 'مصحف أزرق',
  'title_style': 'شكل عنوان السورة',
  'title_style_auto': 'حسب لون الصفحة',
  'title_style_arch': 'قوس',
  'title_style_plaque': 'لوحة',
  'title_style_khatam': 'شريط نجمي',
  'title_style_bar': 'شريط بسيط',
  'title_style_plain': 'سادة',
};
