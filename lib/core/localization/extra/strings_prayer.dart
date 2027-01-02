/// Extra UI strings for prayer times, qibla, the calendar and travel mode.
///
/// See `strings_home.dart` for the rules. Both maps must carry the same keys;
/// a key must not exist in the base dictionary or in another extra file.
library;

const Map<String, String> kEnPrayer = {
  'adhan_flip_stop': 'Flip the phone to stop the adhan',
  'adhan_flip_stop_desc':
      'A quick turn face down is enough, even in your hand or with the screen off. The volume keys change the adhan volume without stopping it.',
  'location_guess_title': 'We could not find your location',
  'location_guess_services':
      'Location (GPS) is switched off on this phone. Turn it on so the times are worked out for where you are.',
  'location_guess_denied':
      'The app needs the location permission to work out the times for where you are.',
  'location_guess_forever':
      'The location permission was refused. Allow it from the app settings so the times fit where you are.',
  'location_guess_nofix':
      'No location signal right now. The app keeps trying — or pick your city yourself.',
  'location_guess_note': 'The times shown now are not for your place.',
  'location_guess_open_location': 'Turn on location',
  'location_guess_allow': 'Allow location',
  'location_guess_open_settings': 'Open settings',
  'location_guess_retry': 'Try again',
  'location_guess_pick': 'Pick a city',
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
  'saved_adhans_heading': 'Your sounds',
  'saved_adhan_added': 'Added {date}',
  'saved_adhan_rename': 'Rename',
  'saved_adhan_delete': 'Delete this sound',
  'saved_adhan_delete_title': 'Delete this sound?',
  'saved_adhan_delete_message': '“{name}” will be removed from your list.',
  'saved_adhan_used_general':
      'The prayers use it now. They will change to “{fallback}”.',
  'saved_adhan_used_others':
      'The prayers other than Fajr use it. They will change to “{fallback}”.',
  'saved_adhan_used_fajr':
      'Fajr uses it now. Fajr will change to “{fallback}”.',
  'saved_adhan_deleted': 'Sound deleted.',
};

const Map<String, String> kArPrayer = {
  'adhan_flip_stop': 'إيقاف الأذان بقلب الهاتف',
  'adhan_flip_stop_desc':
      'تكفي قلبة سريعة على وجهه، ولو في يدك أو والشاشة مغلقة. وأزرار الصوت تغيّر صوت الأذان دون أن توقفه.',
  'location_guess_title': 'تعذّر تحديد موقعك',
  'location_guess_services':
      'خدمة الموقع (GPS) متوقفة على هذا الهاتف. شغّلها ليحسب التطبيق الأوقات لمكانك.',
  'location_guess_denied': 'يحتاج التطبيق إلى إذن الموقع ليحسب الأوقات لمكانك.',
  'location_guess_forever':
      'إذن الموقع مرفوض. فعّله من إعدادات التطبيق لتناسب الأوقات مكانك.',
  'location_guess_nofix':
      'لا تتوفر إشارة موقع الآن. يعيد التطبيق المحاولة تلقائيًا، أو اختر مدينتك بنفسك.',
  'location_guess_note': 'الأوقات الظاهرة الآن ليست لمكانك.',
  'location_guess_open_location': 'تشغيل الموقع',
  'location_guess_allow': 'السماح بالموقع',
  'location_guess_open_settings': 'فتح الإعدادات',
  'location_guess_retry': 'إعادة المحاولة',
  'location_guess_pick': 'اختيار مدينة',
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
  'saved_adhans_heading': 'أصواتك',
  'saved_adhan_added': 'أُضيف في {date}',
  'saved_adhan_rename': 'تغيير الاسم',
  'saved_adhan_delete': 'حذف هذا الصوت',
  'saved_adhan_delete_title': 'حذف هذا الصوت؟',
  'saved_adhan_delete_message': 'سيُحذف «{name}» من قائمتك.',
  'saved_adhan_used_general':
      'الصلوات تستخدمه الآن، وسيحلّ محله «{fallback}».',
  'saved_adhan_used_others':
      'الصلوات غير الفجر تستخدمه، وسيحلّ محله «{fallback}».',
  'saved_adhan_used_fajr': 'أذان الفجر يستخدمه الآن، وسيحلّ محله «{fallback}».',
  'saved_adhan_deleted': 'تم حذف الصوت.',
};
