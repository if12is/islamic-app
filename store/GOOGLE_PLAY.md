# النشر على Google Play — الدليل الكامل

الحساب: **taif.dev** · المعرّف على Play: `com.if12is.alfajr` (نسخة GitHub: `com.if12is.fajr`) · Play Console: <https://play.google.com/console>

الفكرة باختصار: كل push على `master` يبني نسخة Play (`.aab`) ويرفعها تلقائياً على Play.
نسخة GitHub (الـ APK) تفضل زي ما هي بالتحديث الداخلي بتاعها. الاتنين بيتبنوا من نفس
الكود؛ الفرق إن نسخة Play:

| | نسخة GitHub (APK) | نسخة Google Play (AAB) |
|---|---|---|
| التحديث | يحمّل الـ APK من GitHub ويثبّته | من Play نفسه (In-App Update) |
| `REQUEST_INSTALL_PACKAGES` | موجودة | **محذوفة** (ممنوعة على Play) |
| `USE_EXACT_ALARM` | موجودة | **محذوفة** (لتطبيقات المنبّه والتقويم فقط) |
| `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS` | موجودة | **محذوفة**، والتطبيق يفتح قائمة البطارية بدلها |
| البناء | `android-apk.yml` | `play-store.yml` |

---

## ١) إكمال إعداد الحساب (الشريط الأزرق في الصورة)

1. Play Console ← **عرض التفاصيل** في الشريط «لنشر التطبيقات، يجب إكمال عملية إعداد حساب المطوّر».
2. أكمل **التحقق من الهوية** (بطاقة/جواز)، و**رقم الهاتف**، و**البريد الإلكتروني للتواصل**.
3. لو الحساب **شخصي**: جوجل بتطلب التحقق من إنك عندك **جهاز Android حقيقي**. نزّل تطبيق
   **Google Play Console** على موبايلك وسجّل دخول بنفس الحساب:
   <https://play.google.com/store/apps/details?id=com.google.android.apps.playconsole>
4. **التحقق من مطوّري Android** (الكارت الأخضر): التطبيقات الجديدة اللي بتتعمل من Console
   بيتسجّل اسم الحزمة بتاعها تلقائياً. `com.if12is.fajr` طلع محجوز على Play لحساب تاني، فنسخة
   Play اسمها `com.if12is.alfajr`. لو طلب إثبات ملكية لـ `com.if12is.fajr` (نسخة GitHub/Uptodown)، ارفع له أي APK من
   <https://github.com/if12is/islamic-app/releases/tag/apk-latest>، لأنه موقّع بنفس المفتاح.
   المرجع: <https://support.google.com/googleplay/android-developer/answer/16984799>

## ٢) إنشاء التطبيق

Play Console ← **Create app**:

- App name: `فجر المسلم: قرآن ومواقيت صلاة` (اتعمل وقتها باسم `الفجر - مواقيت الصلاة والقرآن`) · Package: `com.if12is.alfajr` · Default language: **Arabic – ar**
- App or game: **App** · Free or paid: **Free**
- وافق على الإقرارات ← **Create app**

## ٣) توقيع التطبيق (Play App Signing) — قرار واحد مهم

أول ما ترفع أول AAB، Play هيسألك عن مفتاح التوقيع:

- **(المقترح) Use Google-generated key**: أسهل حاجة. المفتاح المخزّن في GitHub Secrets
  هيبقى «مفتاح الرفع» (upload key) ومش هتحتاج تعمل حاجة تانية.
  العيب: اللي مثبّت نسخة GitHub مش هيقدر يحدّث لنسخة Play فوقها. لازم يمسح القديمة ويثبّت
  من Play. يقدر يحافظ على بياناته بالنسخة الاحتياطية من الإعدادات قبل المسح.
- **Use existing key**: نسخة Play ونسخة GitHub يبقوا نفس التوقيع، فينفع التحديث من واحدة
  للتانية. بس محتاج ملف الـ keystore الأصلي على جهازك (اللي اتعمل بـ
  `scripts/mint-signing-key.sh`) وتشغّل أداة PEPK بنفسك من الخطوات اللي Play بيعرضها.

> **اللي حصل فعلاً (٢١ ديسمبر ٢٠٢٦):** Play ما سألش. أول ما اترفع الـ AAB فعّل التوقيع
> بمفتاح من Google تلقائياً، والمفتاح بتاعنا اتسجّل كـ «مفتاح التحميل». تقدر تتأكد من
> **Protect with Google Play → App signing**.

## ٤) ربط GitHub بـ Play (الرفع التلقائي)

### أ. حساب خدمة في Google Cloud

1. فعّل **Google Play Android Developer API**:
   <https://console.cloud.google.com/apis/library/androidpublisher.googleapis.com> ← **Enable**
   (اعمل مشروع جديد لو مفيش، باسم `fajr-play` مثلاً).
2. اعمل Service Account:
   <https://console.cloud.google.com/iam-admin/serviceaccounts> ← **Create service account**
   - الاسم: `github-play-upload` ← Create and continue ← **من غير أي Role** ← Done.
3. افتح الحساب ← تبويب **Keys** ← **Add key** ← **Create new key** ← **JSON** ← هيتحمّل ملف.
   **الملف ده سرّي، متبعتهوش في الشات لأي حد.**
4. انسخ إيميل الحساب (`github-play-upload@….iam.gserviceaccount.com`).

### ب. إدّيله صلاحية في Play Console

Play Console ← **Users and permissions** ← **Invite new users**:

- Email: إيميل حساب الخدمة.
- **App permissions** ← اختار «فجر المسلم» ← فعّل:
  - Release to production, exclude devices, and use Play App Signing
  - Release apps to testing tracks
  - Manage testing tracks and edit tester lists
- **Invite user**. ملحوظة: الصلاحية ممكن تاخد لحد ٢٤ ساعة على ما تشتغل.

### ج. حط المفتاح في GitHub

1. <https://github.com/if12is/islamic-app/settings/secrets/actions/new>
   - Name: `PLAY_SERVICE_ACCOUNT_JSON`
   - Secret: افتح ملف الـ JSON بأي محرر نصوص، انسخ **كل** محتواه، والصقه هنا.
2. (اختياري) <https://github.com/if12is/islamic-app/settings/variables/actions/new>
   - `PLAY_TRACK`: `internal` (الافتراضي)، أو `alpha` أثناء الاختبار المغلق، أو `production`
     بعد الموافقة.
   - `PLAY_RELEASE_STATUS`: `completed` (الافتراضي)، أو `draft` لو عايز تراجع كل إصدار بإيدك
     قبل ما يتنشر.

## ٥) أول رفع لازم يكون بإيدك

الـ API بتاع Play **مش بيقدر يعمل أول إصدار** لتطبيق جديد.

1. افتح <https://github.com/if12is/islamic-app/actions/workflows/play-store.yml> ← آخر تشغيل
   ← **Artifacts** ← نزّل `Fajr-play-…` وفكّ الضغط ← هتلاقي `app-release.aab`.
2. Play Console ← فجر المسلم ← **Test and release → Testing → Internal testing** ← **Create new release**
   ← ارفع الـ `app-release.aab` ← اختار طريقة التوقيع (البند ٣) ← **Next** ← **Save and publish**.
3. من بعد كده كل push على `master` يرفع لوحده على المسار اللي في `PLAY_TRACK`، ومعاه
   «ما الجديد» بالعربي والإنجليزي من `whats_new.json`.
4. لو عايز ترفع يدوي على مسار معيّن: Actions ← **Google Play** ← **Run workflow** واختار المسار.

> **اتعمل (٢١ ديسمبر ٢٠٢٦):** الإصدار 3666215 (1.8.1) على Internal testing، بملاحظة
> «الإصدار الأول». قائمة المختبرين اسمها «Fajr internal testers».
> رابط الانضمام: <https://play.google.com/apps/internaltest/4701744281402706301>
>
> الـ AAB حوالي ١٤٠ ميجا، فارفعه بنفسك من نافذة الملفات. وما تختارهوش من جوه
> `AppData\Local\Temp` لأن نافذة اختيار الملفات بترفض الفولدر ده، انسخه على Downloads الأول.

## ٦) شرط الحساب الشخصي: ١٢ مختبر × ١٤ يوم

الحساب **شخصي** (Play Console بيقول كده)، فالشرط ده عليك. مش هتقدر تطلب النشر للعامة قبل:

- **Closed testing** فيه **١٢ مختبر على الأقل** عاملين opt-in
- لمدة **١٤ يوم متواصلين**

المرجع: <https://support.google.com/googleplay/android-developer/answer/14151465>

الخطوات:

1. **Testing → Closed testing** ← Create track (أو استخدم Alpha) ← **Testers**:
   اعمل Google Group، أو قائمة إيميلات فيها ١٥ أو أكتر من حسابات Gmail، عشان لو حد خرج متقعش
   تحت ١٢.
2. ارفع إصدار على المسار ده. حط `PLAY_TRACK=alpha` في GitHub Variables وكل push هيوصل للمختبرين.
3. ابعت للمختبرين **رابط الانضمام (opt-in link)**. لازم كل واحد يضغطه ويثبّت من Play.
4. اطلب منهم يفتحوا التطبيق كام مرة خلال الأسبوعين. جوجل بتسأل عن تفاعلهم.
5. بعد ١٤ يوم: **Dashboard → Apply for production** وجاوب على الأسئلة (مين المختبرين، إيه
   اللي اتحسّن، ليه التطبيق جاهز).

> حساب **المؤسسة** (Organization، محتاج D-U-N-S) معفي من الشرط ده.

## ٧) محتوى التطبيق (App content) — الإجابات الجاهزة

Play Console ← **Policy and programs → App content**. جاوب كده:

| البند | الإجابة |
|---|---|
| **Privacy policy** | `https://if12is.github.io/islamic-app/privacy.html` |
| **App access** | All functionality is available without special access |
| **Ads** | No, my app does not contain ads |
| **Content rating** | الاستبيان دلوقتي فيه ٣ فئات بس، اختار **«كل أنواع التطبيق الأخرى»** ووافق على شروط IARC. الإجابات: محتوى مصنّف جوه الحزمة = No · تفاعل المستخدمين = No · **محتوى أونلاين = Yes** (إذاعات وقناتي مكة والسنة، وتلاوات وتفسير بيتنزّلوا) · العنف والجنس واللغة والمخدرات = No · ترويج لحاجات مقيدة بالسن = No · مشاركة الموقع مع مستخدمين = No · شراء بضائع رقمية = No · مكافآت نقدية = No · متصفح = No · **أخبار أو تعليمي بشكل أساسي = No** (التطبيق Lifestyle). الناتج: **Everyone / PEGI 3 / 3+** |
| **Target audience** | **13–15، 16–17، 18+** (متختارش أقل من ١٣، عشان متدخلش في سياسة العائلات Families). Appeals to children: **No** |
| **News app** | No (البيان ده ما ظهرش في Console لحد دلوقتي) |
| **Advertising ID** | **No**. نسخة Play مفيهاش إذن `AD_ID` ولا أي مكتبة إعلانات |
| **Data safety** | الجدول تحت |
| **Government app** | No |
| **Financial features** | My app doesn't provide any financial features (حاسبة الزكاة حساب محلي، مش خدمة مالية) |
| **Health** | My app does not have any health features |
| **Exact alarm (لو ظهر)** | نسخة Play مش بتطلب `USE_EXACT_ALARM`. بتستخدم `SCHEDULE_EXACT_ALARM` اللي المستخدم يوافق عليها من الإعدادات. |
| **Full-screen intent** | السؤال: «ما هي الوظيفة الأساسية لتطبيقك؟». اختار **«أخرى»** مش «ساعة منبّه»، لأن وظيفة التطبيق الأساسية المواقيت والقرآن. النتيجة إن الإذن مش هيتمنح تلقائياً على Android 14+، فالتطبيق لازم يطلبه من المستخدم، ومن غيره الأذان بيظهر كإشعار عائم ٦٠ ثانية |
| **Location permissions** | بيظهر عشان `ACCESS_FINE_LOCATION`. الميزة: **«البحث في الأماكن القريبة»**. السبب: «أقرب المساجد» بتترتّب بالمسافة الفعلية، والموقع التقريبي (حوالي ٢ كم) بيرتّبها غلط، والقبلة بتتحسب من مكان المستخدم. الموقع بيتاخد لما المستخدم يفتح الميزة بس، ومفيش تتبّع في الخلفية |
| **Foreground service** | `mediaPlayback`: تشغيل التلاوة والشاشة مقفولة مع أزرار التحكم، وتشغيل الأذان وقت الصلاة (أزرار الصوت بتعلّيه وتوطّيه، وبيقف من الإشعار أو بقلب الموبايل، والخدمة بتشتغل طول مدة الأذان بس). `specialUse`: إشعار ثابت بالصلاة الجاية والعدّ التنازلي، المستخدم بيفعّله من الإعدادات. **مطلوب رابط فيديو** (YouTube غير مُدرج) لكل واحد: سجّل الشاشة وإنت بتشغّل سورة وبتقفل الشاشة، وإنت بتفعّل «الصلاة القادمة في شريط الإشعارات». في Console: علّم «تشغيل الوسائط» تحت mediaPlayback، و«أخرى» تحت specialUse، وحط رابط كل فيديو مع وصفه. **اتعمل (٢١ ديسمبر ٢٠٢٦)** |

### Data safety — الإجابات

- Does your app collect or share any of the required user data types? **Yes**
- Is all data encrypted in transit? **Yes** (كل الاتصالات HTTPS)
- Do you provide a way for users to request that their data is deleted? **No** (مفيش حساب، كل
  البيانات على الجهاز وبتتمسح لما تمسح التطبيق)

| نوع البيانات | Collected | Shared | معالجة لحظية (Ephemeral) | إلزامي؟ | الغرض |
|---|---|---|---|---|---|
| **Location → Approximate** | Yes | **Yes** | Yes | Optional | App functionality (للجمع وللمشاركة) |
| **Location → Precise** | Yes | **Yes** | Yes | Optional | App functionality (للجمع وللمشاركة) |
| **App info and performance → Crash logs** | Yes | No | No | Optional (مفتاح في الإعدادات) | App functionality, Analytics |
| **App info and performance → Diagnostics** | Yes | No | No | **Required** (Shorebird بيبعت نتيجة تركيب التحديث) | App functionality, Analytics |
| **Device or other IDs** | Yes | No | No | **Required** (فحص التحديثات ما بيتقفلش) | App functionality, Analytics |

> **Shared = Yes** للموقع لأن الإحداثيات بتتبعت لخدمات طرف تالت: `api.aladhan.com` (المواقيت
> أونلاين) و`overpass-api.de` (أقرب المساجد). وكمان: Account creation = «لا يسمح التطبيق
> بإنشاء حساب»، وتسجيل الدخول بحساب من بره = No.
>
> **تقارير الأعطال** (Firebase Crashlytics) و**فحص التحديثات** (Shorebird): Google وShorebird
> بيعالجوا البيانات لحسابنا (service providers)، فمش «مشاركة». الغرض Analytics هنا معناه متابعة
> الأعطال بس، مفيش تحليل استخدام. المعرّف عشوائي لكل تثبيت، مش Advertising ID.
>
> **اتعدّلت في Console يوم ٢٨ ديسمبر ٢٠٢٦ مع النسخة 1.10.0.**

باقي الأنواع (الحسابات، الإيميل، الصور، **الصوت**، الملفات، سجل التصفح، تفاعل المستخدم): **لا**.
الميكروفون بيشتغل على الجهاز ومفيش صوت بيطلع منه، وده مش بيتعدّ «جمع بيانات» في Data safety.

خطوات تشغيل تقارير الأعطال وإرسال تعديلات الكود: [docs/CODE_PUSH.md](../docs/CODE_PUSH.md).

## ٨) صفحة المتجر (Main store listing)

| الحقل | منين |
|---|---|
| App name | `فجر المسلم: قرآن ومواقيت صلاة` |
| Short description (٨٠ حرف) | `store/listing.md` ← «الوصف القصير» |
| Full description | `store/listing.md` ← «الوصف الطويل» |
| App icon 512×512 | `store/play/icon-512.png` |
| Feature graphic 1024×500 | `store/play/feature-graphic.png` |
| Phone screenshots (من ٢ لـ ٨) | `ads/cards/*.png` (1080×1920). اللي اترفع: home، quran، prayer_times، **صفحة المصحف**، azkar، wird، prayer_tools، home_dark |
| Category | **Lifestyle** (في **Store settings**، مش في صفحة المتجر) |
| Contact email | `grmeen05@gmail.com` (في **Store settings** ← تفاصيل الاتصال) |
| الإفصاح عن مواد AI | «عدم تصنيف مواد العرض»، مفيش حاجة اتعملت بمولّد صور |
| Website | `https://if12is.github.io/islamic-app/` |

> متستخدمش `ads/screens/*.png`: نسبتهم أطول من ٢:١ وPlay بيرفضهم. استخدم `ads/cards`.
> للإنجليزي: **Add translations → English (United States)**، وخد النص الإنجليزي من نفس الملف.
> الصور بتتاخد من العربي تلقائياً.
>
> اللقطات و`feature-graphic.png` بيتعملوا من `ads/build_cards.js` و`ads/build_feature.js`
> (الطريقة في `ads/README.md`)، وعليهم اسم «فجر المسلم» من ٢٦ ديسمبر ٢٠٢٦.
>
> لقطات التابلت (٧ و١٠ بوصة) مرفوعة، ومتصوّرة من إيموليتور تابلت حقيقي (٢٥٤٤×١٤٣١).
> الـ Foldable والـ Desktop والـ XR اختيارية وما اترفعتش.

## ٩) المتطلبات التقنية (اتظبطت خلاص في الكود)

- **Target API 36**: إلزامي لكل تطبيق جديد أو تحديث من ٣١ أغسطس ٢٠٢٦. الكود بياخده من Flutter
  3.50 (`targetSdk = 36`). المرجع: <https://support.google.com/googleplay/android-developer/answer/11926878>
- **صفحات 16 KB**: مكتبات ffmpeg متراصّة على 16 KB، والـ workflow بيفحص كل مكتبة 64-bit
  ويوقف البناء لو فيه مشكلة.
- **AAB** بدل APK، مع ملف الـ mapping (للأعطال المشوّشة) مرفوع مع كل إصدار.
- **التحديث من Play بس** في نسخة Play (سياسة Device and Network Abuse).
- الصلاحيات المقيّدة اتشالت من نسخة Play، والـ workflow بيفشل لو رجعت بالغلط.
- `minSdk 24` (Android 7) ← بيشتغل على كل الأجهزة من ٢٠١٦ لحد دلوقتي.

## ١٠) الحاجات المطلوبة منك (Checklist)

- [ ] تكمّل التحقق من الحساب (الهوية، الهاتف، والجهاز) لو Play طلبه.
- [x] الحساب **شخصي**.
- [x] التطبيق اتعمل في Console (البند ٢).
- [x] التوقيع: مفتاح من Google (البند ٣).
- [ ] تعمل Service Account وتحط `PLAY_SERVICE_ACCOUNT_JSON` في GitHub Secrets (البند ٤).
  **متبعتليش الملف في الشات.**
- [x] إيميل التواصل `grmeen05@gmail.com` متحطوط في Store settings.
- [x] أول AAB اترفع على Internal testing (البند ٥).
- [ ] ١٥ إيميل Gmail أو أكتر للاختبار المغلق (البند ٦).
- [x] فيديوهين الـ Foreground service (البند ٧): <https://www.youtube.com/watch?v=cTV70cVXxAE> و<https://www.youtube.com/watch?v=xkaXoZ1o1tk>.
- [x] App content (كله ماعدا الـ Foreground service) والـ Store listing بالعربي والإنجليزي.
- [ ] تبعت التغييرات للمراجعة من **نظرة عامة على النشر** (النشر المُدار مقفول).
