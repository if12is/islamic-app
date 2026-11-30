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
  'show_ornaments': 'Mushaf ornaments',
  'show_ornaments_desc':
      'The illuminated surah banner, the frame on a surah\'s first page, '
      'and verse-end medallions.',
};

const Map<String, String> kArQuran = {
  'reading_theme_mushafGreen': 'مصحف أخضر',
  'reading_theme_mushafBlue': 'مصحف أزرق',
  'show_ornaments': 'زخارف المصحف',
  'show_ornaments_desc':
      'لوحة السورة المذهّبة، وإطار الصفحة الأولى من السورة، '
      'وميداليات نهايات الآيات.',
};
