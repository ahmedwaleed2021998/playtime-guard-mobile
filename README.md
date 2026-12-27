<p align="center">
  <img src="assets/icon/ic_launcher-1024.png" width="120" alt="Playtime Guard icon" />
</p>

<h1 align="center">Playtime Guard Mobile</h1>

<p align="center">
  تطبيق أندرويد أنيق بألوان دافئة للتحكم عن بُعد في خدمة <b>Playtime Guard</b> على البلايستيشن 4.
</p>

<p align="center">
  <a href="https://github.com/ahmedwaleed2021998/playtime-guard-mobile/actions/workflows/android.yml"><img src="https://github.com/ahmedwaleed2021998/playtime-guard-mobile/actions/workflows/android.yml/badge.svg" alt="Build Android APK" /></a>
  <a href="https://github.com/ahmedwaleed2021998/playtime-guard-mobile/releases/latest"><img src="https://img.shields.io/github/v/release/ahmedwaleed2021998/playtime-guard-mobile?label=latest%20APK&color=C2410C" alt="Latest release" /></a>
  <img src="https://img.shields.io/badge/Flutter-stable-02569B?logo=flutter&logoColor=white" alt="Flutter" />
  <img src="https://img.shields.io/badge/Android-7.0%2B-3DDC84?logo=android&logoColor=white" alt="Android 7.0+" />
</p>

---

## 📥 تحميل التطبيق

من صفحة **[أحدث إصدار (Releases)](https://github.com/ahmedwaleed2021998/playtime-guard-mobile/releases/latest)** حمّل الملف:

```
PlaytimeGuard-Mobile-v1.0.0.apk
```

أو من تبويب **Actions** افتح آخر بناء ناجح ثم نزّل الـ Artifact باسم `PlaytimeGuard-APK`.

> التطبيق موقّع بمفتاح التطوير (debug key) المناسب للتثبيت المباشر على الهاتف، وليس للنشر على Google Play.

---

## ✨ المميزات

- **لوحة حالة حيّة**: حالة المؤقت، عدّاد تنازلي بالثانية، حلقة تقدّم، حالة اللعبة (تعمل الآن أم على القائمة الرئيسية)، ونوع المؤقت.
- **بدء سريع**: 30 دقيقة، ساعة، ساعتان، 3 ساعات بضغطة واحدة.
- **مدة مخصصة (1 – 720 دقيقة)** مع خيارات متقدمة:
  - طريقة العدّ: **أثناء اللعب فقط** (`in_game`) أو **من الآن** (`session`).
  - نوع المؤقت: **جلسة واحدة** (`session`) أو **حصة يومية** (`daily`).
- **تمديد الوقت**: +15 / +30 / +60 دقيقة للمؤقت النشط.
- **إيقاف مؤقت / استئناف** و**إلغاء المؤقت** (مع تأكيد قبل الإلغاء).
- **إشعار تجريبي** على البلايستيشن للتحقق من عمل التنبيهات.
- **استخدام اليوم**: إجمالي وقت اللعب المستخدم اليوم، ورصيد اليوم عند استخدام الحصة اليومية.
- **واجهة عربية بالكامل (RTL)** بخط **Tajawal** وأيقونة وألوان دافئة (تراكوتا، عنبر، كريمي).
- **تحديث تلقائي** كل 3 ثوانٍ، مع تحديث فوري عند العودة للتطبيق، وسحب للأسفل للتحديث اليدوي.
- **بدون إنترنت**: يتصل مباشرة بخدمة Playtime Guard على شبكتك المحلية عبر المنفذ `34288`.

---

## 📱 طريقة الاستخدام

1. ثبّت ملف APK على هاتفك (اسمح بالتثبيت من مصادر غير معروفة إذا طلب منك ذلك).
2. تأكد أن الهاتف والـ PS4 متصلان بنفس شبكة الواي فاي.
3. شغّل خدمة **Playtime Guard** على PS4 (النسخة المعدّلة التي تستمع على `INADDR_ANY`).
4. افتح التطبيق، أدخل عنوان IP البلايستيشن (مثال: `192.168.1.15`) واضغط **اتصال**.
5. اختر مدة من الأزرار السريعة أو **مدة مخصصة**، وتابع العدّ التنازلي من الشاشة الرئيسية.

### كيف أعرف عنوان IP البلايستيشن؟

على PS4: **الإعدادات (Settings)** ← **الشبكة (Network)** ← **عرض حالة الاتصال (View Connection Status)** ← عنوان IP.

للتأكد من عمل الخدمة يمكنك فتح الرابط التالي في متصفح الهاتف:

```
http://<IP_البلايستيشن>:34288/api/status
```

---

## 🧪 تجربة التطبيق بدون بلايستيشن (سيرفر وهمي)

لو مش عندك PS4 متاح دلوقتي، يمكنك تجربة التطبيق كاملاً عبر سيرفر وهمي على الكمبيوتر يتحدث نفس HTTP API على المنفذ `34288`:

```bash
python tool/mock_ps4_server.py
```

أو على ويندوز: اضغط مرتين على `start_demo_server.bat`.

- سيطبع السيرفر عنوان IP الكمبيوتر (مثل `192.168.1.50`) — اكتب هذا العنوان في التطبيق بدل IP البلايستيشن.
- يجب أن يكون الموبايل والكمبيوتر على نفس شبكة الواي فاي، واسمح لـ Python في جدار الحماية إذا ظهرت رسالة.
- يحاكي السيرفر: بدء المؤقت، التمديد، الإيقاف المؤقت/الاستئناف، الإلغاء، الحصة اليومية، والإشعار التجريبي، مع عدّاد تنازلي حقيقي.
- عند انتهاء الوقت ينتقل إلى حالة `expiring` لثانيتين ثم يعود `idle` (بدون إطفاء حقيقي بالطبع).
- السيرفر للاختبار المحلي فقط ولا يجب فتحه على الإنترنت.

للتحقق من عمل السيرفر من نفس الكمبيوتر: `http://127.0.0.1:34288/api/status`.

---

## 🖥️ متطلبات جهة البلايستيشن

التطبيق يتصل بخدمة Playtime Guard المفتوحة المصدر (GPL-3.0) بعد تعديل سطر واحد في `service/http_api.c` لتستمع على كل عناوين الشبكة بدلاً من loopback فقط:

```c
// قبل
addr.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
// بعد
addr.sin_addr.s_addr = htonl(INADDR_ANY);
```

- نسخة PS4 المعدّلة: [ahmedwaleed2021998/ps4-playtime-guard](https://github.com/ahmedwaleed2021998/ps4-playtime-guard)
- المشروع الأصلي: [hmz4z/ps4-playtime-guard](https://github.com/hmz4z/ps4-playtime-guard)

### نقاط النهاية المستخدمة

| الطلب | المسار | الجسم (JSON) |
|---|---|---|
| `GET` | `/api/status` | — |
| `POST` | `/api/start` | `{"minutes": 30, "mode": "in_game", "scope": "session"}` |
| `POST` | `/api/extend` | `{"minutes": 15}` |
| `POST` | `/api/pause` | `{}` (تبديل إيقاف/استئناف) |
| `POST` | `/api/cancel` | `{}` |
| `POST` | `/api/test-notify` | `{}` |

---

## 🛠️ البناء والتطوير

المتطلبات: Flutter (stable) + Android SDK + Java 17.

مجلد `android/` غير محفوظ في المستودع، بل يُولَّد تلقائياً داخل GitHub Actions عبر `flutter create` ثم يُعدَّل بواسطة `tool/prepare_android.py` (إضافة إذن الإنترنت، السماح بـ HTTP المحلي، الأيقونة، وشاشة البداية). للبناء محلياً:

```bash
flutter create --platforms=android --org com.playtimeguard --project-name playtime_guard_mobile .
python3 tool/prepare_android.py     # على ويندوز: python tool/prepare_android.py
flutter pub get
flutter run                         # للتجربة على هاتف موصول
flutter build apk --release         # لإنتاج APK
```

ملف البناء: `build/app/outputs/flutter-apk/app-release.apk`.

### البناء على GitHub Actions

- عند كل `push` على الفرع `main` (أو يدوياً من **Actions ← Build Android APK ← Run workflow**):
  1. تثبيت Java 17 وFlutter.
  2. توليد مجلد `android/` وتجهيز الأيقونة والمانيفست.
  3. `flutter pub get` ثم `flutter analyze` ثم `flutter build apk --release`.
  4. رفع الـ APK كـ Artifact.
  5. تحديث الإصدار `v1.0.0` على صفحة **Releases** وإرفاق ملف APK.

لإصدار نسخة جديدة: ارفع قيمة `version` في `pubspec.yaml` وحدّث اسم الملف والوسم (`tag_name`) في `.github/workflows/android.yml` ثم ادفع التعديلات.

---

## 📂 هيكل المشروع

```
playtime-guard-mobile/
├── lib/
│   ├── main.dart                  # نقطة الدخول، الثيم العربي، RootGate
│   ├── api.dart                   # عميل HTTP ونموذج GuardStatus وترجمة الأخطاء
│   ├── format.dart                # تنسيق الوقت والمدد والنصوص العربية
│   ├── storage.dart               # حفظ عنوان IP عبر shared_preferences
│   ├── theme.dart                 # الألوان الدافئة والثيم والعناصر المشتركة
│   ├── screens/
│   │   ├── setup_page.dart        # شاشة إدخال عنوان IP والتحقق من الاتصال
│   │   └── home_page.dart         # لوحة التحكم الرئيسية
│   └── widgets/
│       └── sheets.dart            # نافذة المدة المخصصة ونافذة الإعدادات
├── assets/
│   ├── fonts/                     # خط Tajawal + رخصة OFL
│   └── icon/                      # أيقونة التطبيق بعدة كثافات
├── tool/
│   ├── prepare_android.py         # تجهيز مجلد android المولَّد
│   └── make_icon.py               # توليد الأيقونة (Pillow)
└── .github/workflows/android.yml  # بناء APK ونشره على Releases
```

---

## ⚠️ ملاحظات أمان

- خدمة PS4 تعمل **بدون كلمة مرور** بناءً على اختيارك، لذا فأي جهاز على نفس الشبكة المحلية يمكنه التحكم في المؤقت.
- لا تفتح المنفذ `34288` على الراوتر للإنترنت العام.
- الاتصال يتم عبر HTTP غير مشفّر داخل الشبكة المحلية فقط.
- إذا فعّلت **الرقم السري للمراقبة الأبوية** من تطبيق PS4 فلن يستطيع التطبيق تنفيذ أوامر البدء/التمديد/الإيقاف (لا توجد شاشة لإدخال الرقم السري).

---

## 📄 التراخيص

- خط **Tajawal** مرخّص تحت SIL Open Font License 1.1 — انظر `assets/fonts/OFL.txt`.
- خدمة Playtime Guard على PS4 مرخّصة تحت GPL-3.0.
