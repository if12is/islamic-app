/// Extra UI strings for the home shell, dashboard and wird tab.
///
/// This file exists so parallel work never has to touch the 2,900-line
/// `app_localizations.dart`. Add keys here, in **both** maps, and read them
/// through the usual `tr` call exactly like any other string:
///
/// ```dart
/// const Map<String, String> kEnHome = {'home_my_key': 'My text'};
/// const Map<String, String> kArHome = {'home_my_key': 'نصي'};
/// ```
///
/// Rules (enforced by `test/localization_keys_test.dart`):
///  * every key is in both maps;
///  * a key must not already exist in the base dictionary or in another extra
///    file — extras never override silently (debug builds assert);
///  * keep keys `snake_case` and prefixed by the feature to stay unique.
library;

const Map<String, String> kEnHome = {
  'home_next_prayer': 'Next prayer',
  'home_wird_all_done': 'Everything done for now. May Allah accept it.',
  'home_wird_remaining': '{n} left today',
  'home_last_read_progress': '{percent} of the surah',
  'home_error_title': 'Prayer times did not load',
  'home_error_hint':
      'Check your connection and try again. Your last saved times are used when you are offline.',
  'home_ayah_copied': 'Verse copied.',
  'home_wird_mine_empty_title': 'Build your own wird',
  'home_wird_mine_count': '{done} of {total} done',
  'home_wird_open_quran': 'Choose from the Quran',
  'home_wird_open_azkar': 'Choose from the Azkar',
  'home_onb_vp_times': 'Accurate prayer times and Qibla',
  'home_onb_vp_quran': 'The Quran, read and recited',
  'home_onb_vp_azkar': 'Azkar, tasbeeh and a daily wird',
  'home_onb_why_location': 'Used only to work out prayer times and the Qibla.',
  'home_onb_why_notifications':
      'Gentle reminders. You can change them any time in Settings.',
  'home_onb_page_of': 'Step {n} of {total}',
  'home_exit_title': 'Leave the app?',
  'home_exit_confirm': 'Exit',
  'home_exit_stay': 'Stay',
};

const Map<String, String> kArHome = {
  'home_next_prayer': 'الصلاة القادمة',
  'home_wird_all_done': 'أتممت كل ما عليك الآن، تقبّل الله منك.',
  'home_wird_remaining': 'متبقٍّ {n} اليوم',
  'home_last_read_progress': '{percent} من السورة',
  'home_error_title': 'تعذّر تحميل المواقيت',
  'home_error_hint':
      'تأكد من اتصالك وأعد المحاولة. تُستخدم آخر مواقيت محفوظة عند انقطاع الاتصال.',
  'home_ayah_copied': 'تم نسخ الآية.',
  'home_wird_mine_empty_title': 'ابدأ وردك الخاص',
  'home_wird_mine_count': 'تم {done} من {total}',
  'home_wird_open_quran': 'اختر من القرآن',
  'home_wird_open_azkar': 'اختر من الأذكار',
  'home_onb_vp_times': 'مواقيت دقيقة واتجاه القبلة',
  'home_onb_vp_quran': 'القرآن قراءةً وتلاوة',
  'home_onb_vp_azkar': 'أذكار وتسبيح وورد يومي',
  'home_onb_why_location': 'نستخدمه فقط لحساب مواقيت الصلاة واتجاه القبلة.',
  'home_onb_why_notifications':
      'تذكيرات هادئة، ويمكنك تغييرها في أي وقت من الإعدادات.',
  'home_onb_page_of': 'الخطوة {n} من {total}',
  'home_exit_title': 'تخرج من التطبيق؟',
  'home_exit_confirm': 'خروج',
  'home_exit_stay': 'البقاء',
};
