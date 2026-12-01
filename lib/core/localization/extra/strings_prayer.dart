/// Extra UI strings for prayer times, qibla, the calendar and travel mode.
///
/// See `strings_home.dart` for the rules. Both maps must carry the same keys;
/// a key must not exist in the base dictionary or in another extra file.
library;

const Map<String, String> kEnPrayer = {
  'mosques_key_title': 'Turn on the Google map',
  'mosques_key_body':
      'Paste a Google Maps key (Maps Embed API) to see every mosque around you on the map. It stays on this phone only.',
  'mosques_key_invalid':
      'That does not look like a Google key — it starts with AIza.',
  'mosques_key_save': 'Show the map',
  'prayer_next': 'Next',
  'prayer_year_suffix': 'AH',
  'prayer_legend_occasion': 'Occasion',
  'prayer_legend_fasting': 'Fasting',
  'prayer_legend_odd_night': 'Odd night',
  'prayer_hijri_month_1': 'Muharram',
  'prayer_hijri_month_2': 'Safar',
  'prayer_hijri_month_3': "Rabi' al-awwal",
  'prayer_hijri_month_4': "Rabi' al-thani",
  'prayer_hijri_month_5': 'Jumada al-awwal',
  'prayer_hijri_month_6': 'Jumada al-thani',
  'prayer_hijri_month_7': 'Rajab',
  'prayer_hijri_month_8': "Sha'ban",
  'prayer_hijri_month_9': 'Ramadan',
  'prayer_hijri_month_10': 'Shawwal',
  'prayer_hijri_month_11': "Dhu al-Qi'dah",
  'prayer_hijri_month_12': 'Dhu al-Hijjah',
  'prayer_log_today_count': '{done} of {total} today',
  'prayer_radar_north': 'N',
};

const Map<String, String> kArPrayer = {
  'mosques_key_title': 'تشغيل خريطة جوجل',
  'mosques_key_body':
      'ألصق مفتاح خرائط جوجل (Maps Embed API) لترى كل المساجد حولك على الخريطة. يبقى على هذا الهاتف فقط.',
  'mosques_key_invalid': 'هذا لا يشبه مفتاح جوجل — يبدأ بـ AIza.',
  'mosques_key_save': 'إظهار الخريطة',
  'prayer_next': 'التالية',
  'prayer_year_suffix': 'هـ',
  'prayer_legend_occasion': 'مناسبة',
  'prayer_legend_fasting': 'صيام',
  'prayer_legend_odd_night': 'ليلة وترية',
  'prayer_hijri_month_1': 'محرم',
  'prayer_hijri_month_2': 'صفر',
  'prayer_hijri_month_3': 'ربيع الأول',
  'prayer_hijri_month_4': 'ربيع الآخر',
  'prayer_hijri_month_5': 'جمادى الأولى',
  'prayer_hijri_month_6': 'جمادى الآخرة',
  'prayer_hijri_month_7': 'رجب',
  'prayer_hijri_month_8': 'شعبان',
  'prayer_hijri_month_9': 'رمضان',
  'prayer_hijri_month_10': 'شوال',
  'prayer_hijri_month_11': 'ذو القعدة',
  'prayer_hijri_month_12': 'ذو الحجة',
  'prayer_log_today_count': '{done} من {total} اليوم',
  'prayer_radar_north': 'ش',
};
