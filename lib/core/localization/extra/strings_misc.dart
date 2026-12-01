/// Extra UI strings for settings, onboarding, shared widgets and anything that
/// belongs to no single feature.
///
/// See `strings_home.dart` for the rules. Both maps must carry the same keys;
/// a key must not exist in the base dictionary or in another extra file.
library;

const Map<String, String> kEnMisc = {
  // Settings sections.
  'settings_section_notifications': 'Notifications',
  'settings_section_prayer': 'Prayer',
  'settings_section_appearance': 'Appearance & language',
  'settings_section_tools': 'Tools & content',
  'settings_section_data': 'Data & updates',
  'settings_section_support': 'Support',
  'settings_section_labs': 'Design',
  'settings_prayer_alerts_hint':
      'Tap a prayer to turn its own alert on or off.',
  'settings_notifications_on': 'On',
  'settings_notifications_off': 'Off',
  'settings_contact_hint': 'Questions, ideas, a bug — we read every message.',
  // Gregorian month names for the date wheel, joined by |.
  'misc_months':
      'January|February|March|April|May|June|July|August|September|October|November|December',
};

const Map<String, String> kArMisc = {
  'settings_section_notifications': 'التنبيهات',
  'settings_section_prayer': 'الصلاة',
  'settings_section_appearance': 'المظهر واللغة',
  'settings_section_tools': 'الأدوات والمحتوى',
  'settings_section_data': 'البيانات والتحديثات',
  'settings_section_support': 'الدعم',
  'settings_section_labs': 'التصميم',
  'settings_prayer_alerts_hint': 'اضغط على الصلاة لتشغيل تنبيهها أو إيقافه.',
  'settings_notifications_on': 'مفعّل',
  'settings_notifications_off': 'متوقف',
  'settings_contact_hint': 'سؤال أو فكرة أو خلل — نقرأ كل رسالة.',
  'misc_months':
      'يناير|فبراير|مارس|أبريل|مايو|يونيو|يوليو|أغسطس|سبتمبر|أكتوبر|نوفمبر|ديسمبر',
};
