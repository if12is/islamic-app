# تقارير الأعطال (Crashlytics) وإرسال التعديلات مباشرة (Shorebird)

الاتنين **متقفلين** لحد ما تعمل الحسابين وتحط المفاتيح في GitHub. من غيرهم البناء زي ما هو
بالظبط. متبعتش أي مفتاح أو ملف من دول في الشات، ومتعملهوش commit.

| الاسم في GitHub | نوعه | لإيه | لازم؟ |
|---|---|---|---|
| `GOOGLE_SERVICES_JSON_BASE64` | Secret | إعدادات Firebase (تقارير الأعطال) | لتقارير الأعطال |
| `FIREBASE_SERVICE_ACCOUNT_JSON` | Secret | رفع رموز Dart عشان الأعطال تبقى مقروءة | اختياري |
| `SHOREBIRD_APP_ID` | **Variable** | معرّف التطبيق في Shorebird (مش سر) | للتحديث المباشر |
| `SHOREBIRD_TOKEN` | Secret | مفتاح حساب خدمة Shorebird | للتحديث المباشر |

الأسرار: <https://github.com/if12is/islamic-app/settings/secrets/actions> ·
المتغيرات: <https://github.com/if12is/islamic-app/settings/variables/actions>

> **قبل أول push فيه المفاتيح دي:** سياسة الخصوصية (`docs/privacy.html`) بتتنشر مع الـ push
> وبتقول إن التطبيق بيبعت تقارير أعطال وبيفحص التحديثات. انشرها مع نسخة متظبطة فعلاً،
> وعدّل إجابات Data safety في Play Console في نفس الوقت (`store/GOOGLE_PLAY.md` البند ٧).

## ١) Firebase (مرة واحدة)

1. <https://console.firebase.google.com> ← **Create a project**. لما يسألك عن
   **Google Analytics اقفله**.
2. **Add app → Android** مرتين في نفس المشروع:
   - `com.if12is.alfajr` (نسخة Play)
   - `com.if12is.fajr` (نسخة GitHub)

   لازم الاتنين، وإلا بناء النسخة الناقصة هيفشل (`No matching client found`).
3. بعد إضافة **التانية**، نزّل `google-services.json` (فيه الاتنين).
4. من القايمة: **Crashlytics** ← Enable.
5. حوّل الملف Base64 وانسخه (PowerShell):

   ```powershell
   [Convert]::ToBase64String([IO.File]::ReadAllBytes("$HOME\Downloads\google-services.json")) | Set-Clipboard
   ```

6. الصقه في Secret جديد باسم `GOOGLE_SERVICES_JSON_BASE64`.
7. (للتجربة على جهازك بس) حط الملف في `android/app/google-services.json`. هو في `.gitignore`.
   التقارير بتتبعت من نسخة **release** بس.

### رموز Dart (اختياري)

البناء بيستخدم `--obfuscate`، فتتبّع العطل في Console بيظهر أرقام. عشان يبقى مقروء:
Google Cloud Console لنفس مشروع Firebase ← **IAM → Service accounts** ← اعمل حساب بدور
**Firebase Crashlytics Admin** ← **Keys → Add key → JSON** ← حط محتوى الملف كله في Secret
`FIREBASE_SERVICE_ACCOUNT_JSON`.

### إزاي تتأكد

ثبّت نسخة release من CI، افتحها، وبص على **Crashlytics** في Console. كل تقرير فيه
`edition` (play/github) و`version` و`shorebird_patch`.

## ٢) Shorebird (مرة واحدة، نسخة Google Play بس)

نسخة GitHub فضلت بالتحديث الداخلي بتاعها ومفيهاش Shorebird.

1. اعمل حساب على <https://console.shorebird.dev>.
2. ثبّت الأداة على جهازك (<https://docs.shorebird.dev>) وبعدين:

   ```powershell
   shorebird login
   shorebird init
   ```

3. انسخ `app_id` من ملف `shorebird.yaml` اللي اتعمل، وبعدين **رجّع التغييرات** (الـ CI بيكتب
   الملف وقت البناء):

   ```powershell
   git checkout pubspec.yaml
   Remove-Item shorebird.yaml
   ```

4. حط القيمة في **Variable** باسم `SHOREBIRD_APP_ID`.
5. في Console: **Settings → Service accounts** ← اعمل حساب بدور **Developer** وانسخ مفتاحه في
   Secret باسم `SHOREBIRD_TOKEN`. (توكنات `shorebird login:ci` القديمة بطلت تشتغل.)
6. أول push بعد كده: workflow **Google Play** هيبني بـ `shorebird release` بـ Flutter `3.50.4`
   ويرفع على Play زي العادي. **اكتب رقم الإصدار** اللي في ملخص التشغيل (مثلاً
   `1.9.0+3666215`)، هو اللي هتبعت له التعديلات. التعديلات بتوصل بس للي ثبّت إصدار اتبنى كده.

رقم Flutter متثبّت في `SHOREBIRD_FLUTTER_VERSION` في `play-store.yml`. حدّثه لما Shorebird
يدعم إصدار أحدث.

## ٣) تبعت تعديل

1. اعمل التعديل في فرع **متفرّع من commit الإصدار** المنشور (Dart بس).
2. Actions ← **Shorebird patch** ← **Run workflow** ← اختار الفرع، واكتب
   `release_version`، وسيب المسار `staging`.
3. جرّبه: `shorebird preview --release-version 1.9.0+3666215 --track staging` على موبايل موصّل.
4. لو تمام، ابعته للكل:

   ```powershell
   shorebird patches promote --release-version 1.9.0+3666215 --patch-number 1
   ```

التطبيق بيفحص عند الفتح، ينزّل في الخلفية، ويطبّق **في الفتحة اللي بعدها**. رقم التحديث بيظهر
في الإعدادات تحت «تحديث التطبيق».

## ٤) ترجّع تحديث

```powershell
shorebird patches rollback --release-version 1.9.0+3666215 --patch-number 1
# ولو عايز ترجّعه تاني
shorebird patches rollforward --release-version 1.9.0+3666215 --patch-number 1
```

(الأوامر دي محتاجة `shorebird login`، ومن Console كمان.)

## ٥) اللي ما ينفعش يتبعت كتحديث

- أي كود native (Kotlin/Java/Swift)، أو الـ Manifest، أو الأذونات.
- إضافة أو تحديث plugin.
- تغيير إصدار Flutter.
- ملفات الصور والصوت والـ JSON: بتتبعت بس لو الإصدار مبني بـ Flutter 3.50.2 أو أحدث.

الـ workflow بيفشل لو فيه حاجة من دي. متستخدمش `--allow-native-diffs`: ابعت إصدار عادي على المتجر.

## ٦) الحدود

الخطة المجانية: **٥٬٠٠٠ تثبيت تحديث (patch install) في الشهر**. يعني تحديث واحد وصل لـ ١٬٠٠٠
موبايل = ١٬٠٠٠. تابع الاستهلاك في Console.

وسياسة Google Play: التحديث المباشر مسموح لإصلاحات وتحسينات كود Dart، مش لتغيير وظيفة
التطبيق الأساسية اللي اتراجعت.
