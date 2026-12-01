/// Extra UI strings for the Quran reader, search, audio and downloads.
///
/// See `strings_home.dart` for the rules. Both maps must carry the same keys;
/// a key must not exist in the base dictionary or in another extra file.
library;

const Map<String, String> kEnQuran = {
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
