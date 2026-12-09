/// Extra UI strings for memorisation, review and the recitation check.
///
/// See `strings_home.dart` for the rules. Both maps must carry the same keys;
/// a key must not exist in the base dictionary or in another extra file.
library;

const Map<String, String> kEnHifz = {
  // Recitation check — hidden-words mode
  'recite_x_hidden_title': 'Hide the words',
  'recite_x_hidden_sub': 'Words appear as you recite.',
  'recite_x_letter_hint': 'First-letter hint',
  'recite_x_word_hidden': 'Hidden word',
  'recite_x_idle': 'Ready when you are',
  'recite_x_start_hint': 'Tap the mic and recite from memory.',
  'recite_x_lag': 'Delay {s} s',
  'recite_x_lag_title': 'Your phone is a little behind you',
  'recite_x_lag_body':
      'The Lite listener is lighter and keeps up better on slower phones, '
      'with slightly lower accuracy.',
  'recite_x_use_lite': 'Use Lite',
  'recite_x_not_now': 'Not now',
  // Download card
  'recite_x_download_once': 'One-time download, then fully offline',
  'recite_x_downloading': 'Downloading the listener…',
  'recite_x_tier_full': 'Full',
  'recite_x_tier_full_desc': 'Most accurate, but only for a fast phone',
  'recite_x_tier_lite': 'Lite',
  'recite_x_tier_lite_desc':
      'Smoother and smaller — the right one for most phones',
  'recite_x_recommended': 'Recommended',
  // Error card
  'recite_x_details': 'Details',
  'recite_x_copy': 'Copy details',
  // Session summary
  'recite_x_sum_title': 'This session',
  'recite_x_sum_recited': 'Words recited',
  'recite_x_sum_silent':
      'No words were heard. Check the microphone, bring the phone closer and '
      'try again.',
  'recite_x_sum_slips':
      'A few slips were found. Words in red are the ones to look at again.',
  'recite_x_sum_gaps':
      'No slip was confirmed, but some words were not heard clearly. They may '
      'have been skipped, or just too quiet.',
  'recite_x_sum_partial':
      'You recited {n} of {total} words. Come back to the rest whenever you '
      'are ready.',
  'recite_x_sum_complete':
      'Every word was heard and nothing was flagged. Alhamdulillah.',
  'recite_x_sum_mirror':
      'A mirror, not a judge: the listener can miss words in a noisy room.',
  'recite_x_again': 'Recite again',
  'recite_x_show_text': 'Show text',
  'recite_x_hide_text': 'Hide text',
  // Memorisation desk, review and quiz
  'hifz_x_count': '{n} passages',
  'hifz_x_up_to_date': '{n} of {total} up to date',
  'hifz_x_reviews': '{n} reviews',
  'hifz_x_recite': 'Check by reciting',
  'hifz_x_word_hidden': 'Hidden word, tap to reveal',
  'hifz_x_reveal': 'Show the answer',
  'hifz_x_tomorrow': 'Tomorrow',
  'hifz_x_in_days': 'in {n} d',
  'hifz_x_done_title': 'Review complete',
  'hifz_x_done_body': '{n} passages reviewed today. See you tomorrow.',
  'hifz_x_quiz_see_result': 'See the result',
  'hifz_x_quiz_done': 'Round complete',
  'hifz_x_quiz_msg_high': 'Beautiful. You know these verses well.',
  'hifz_x_quiz_msg_mid':
      'Good progress. A little more review will settle them.',
  'hifz_x_quiz_msg_low': 'Every round teaches something. Try again.',
};

const Map<String, String> kArHifz = {
  // Recitation check — hidden-words mode
  'recite_x_hidden_title': 'إخفاء الكلمات',
  'recite_x_hidden_sub': 'تظهر كل كلمة حين تتلوها.',
  'recite_x_letter_hint': 'تلميح الحرف الأول',
  'recite_x_word_hidden': 'كلمة مخفية',
  'recite_x_idle': 'جاهز متى شئت',
  'recite_x_start_hint': 'اضغط الميكروفون وسمِّع من حفظك.',
  'recite_x_lag': 'تأخّر {s} ث',
  'recite_x_lag_title': 'هاتفك يتأخّر قليلًا عن صوتك',
  'recite_x_lag_body':
      'المستمع الخفيف أخفّ على الهواتف البطيئة ويلحق بك أسرع، '
      'مع دقّة أقل قليلًا.',
  'recite_x_use_lite': 'استخدم الخفيف',
  'recite_x_not_now': 'ليس الآن',
  // Download card
  'recite_x_download_once': 'تنزيل لمرة واحدة، ثم يعمل دون إنترنت',
  'recite_x_downloading': 'جارٍ تنزيل المستمع…',
  'recite_x_tier_full': 'الكامل',
  'recite_x_tier_full_desc': 'الأدق، لكن للهاتف السريع فقط',
  'recite_x_tier_lite': 'الخفيف',
  'recite_x_tier_lite_desc': 'أسلس وأصغر — المناسب لأغلب الهواتف',
  'recite_x_recommended': 'موصى به',
  // Error card
  'recite_x_details': 'التفاصيل',
  'recite_x_copy': 'نسخ التفاصيل',
  // Session summary
  'recite_x_sum_title': 'جلسة اليوم',
  'recite_x_sum_recited': 'كلمات تُليت',
  'recite_x_sum_silent':
      'لم تُسمع أي كلمة. تأكّد من الميكروفون وقرّب الهاتف ثم أعد المحاولة.',
  'recite_x_sum_slips': 'وُجدت زلّات. الكلمات الحمراء هي التي تستحق نظرة أخرى.',
  'recite_x_sum_gaps':
      'لم تتأكد زلّة، لكن بعض الكلمات لم تُسمع بوضوح. ربما تُركت، '
      'وربما كان الصوت خافتًا.',
  'recite_x_sum_partial': 'تلوتَ {n} من {total} كلمة. أكمل ما بقي متى شئت.',
  'recite_x_sum_complete': 'سُمعت كل الكلمات ولم يُرصد خطأ. الحمد لله.',
  'recite_x_sum_mirror': 'مرآة لا حَكَم: قد يفوت المستمع كلماتٍ في مكان صاخب.',
  'recite_x_again': 'سمِّع مرة أخرى',
  'recite_x_show_text': 'إظهار النص',
  'recite_x_hide_text': 'إخفاء النص',
  // Memorisation desk, review and quiz
  'hifz_x_count': '{n} مقاطع',
  'hifz_x_up_to_date': '{n} من {total} على الموعد',
  'hifz_x_reviews': '{n} مراجعات',
  'hifz_x_recite': 'سمِّع هذا المقطع',
  'hifz_x_word_hidden': 'كلمة مخفية، اضغط لإظهارها',
  'hifz_x_reveal': 'أظهر الإجابة',
  'hifz_x_tomorrow': 'غدًا',
  'hifz_x_in_days': 'بعد {n} يوم',
  'hifz_x_done_title': 'اكتملت المراجعة',
  'hifz_x_done_body': 'رجعتَ إلى {n} من المقاطع اليوم. نلتقي غدًا.',
  'hifz_x_quiz_see_result': 'عرض النتيجة',
  'hifz_x_quiz_done': 'انتهت الجولة',
  'hifz_x_quiz_msg_high': 'أحسنت، حفظك لهذه الآيات متين.',
  'hifz_x_quiz_msg_mid': 'تقدّم جيد. قليل من المراجعة يثبّتها.',
  'hifz_x_quiz_msg_low': 'كل جولة تعلّمك شيئًا. أعد المحاولة.',
};
