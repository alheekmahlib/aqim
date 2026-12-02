# خطة: إصلاح توقّف تحديث ويدجت أندرويد + تدقيق WidgetKit (iOS/macOS)

## السياق

**العَرَض** (من إجاباتك): ويدجت أندرويد على جهاز حقيقي Android 17 لا يتحدّث في الخلفية منذ 1 ديسمبر؛ يتحدّث عند فتح أقم فقط، وبعد الفتح يتقدّم بين الصلوات من تلقاء نفسه. قبلها بيوم أُطفئ مفتاح الموقع في النظام (خيار «تحديد الموقع تلقائيًا» في أقم بقي مفعّلًا).

**الخلاصة:** تعديلاتنا الأخيرة (استمرارية macOS/شريط القوائم) ليست سبب العطل — `android/` و`background_services.dart` بلا أي تعديل معلّق، وكل الفروع الجديدة في الملفات المعدَّلة `isMacOS` أو iOS فقط. السبب عيبان قديمان ثبتا بقراءة الكود:

1. **D1 — حدّ الشهر (السبب المباشر):** `android/app/src/main/java/com/alheekmah/alheekmahLibrary/PrayerWidget.kt:111-119` يقرأ المفتاح العام `monthly_prayer_times` فقط، وهذا يُكتب للشهر الجاري وقت آخر كتابة من Dart (`lib/core/widgets/home_widget/prayers_widget/prayers_widget_config.dart:714-718`)، ويشترط أن يطابق الشهر الحالي. Dart يكتب أيضًا مفتاحًا لكل شهر `monthly_prayer_times_2026_12` (`:700-711`) لكن Kotlin لا يقرأه، بينما Provider في iOS/macOS يقرأ المفتاح المُعرَّف أولًا (`ios/prayer_widgetExtension/Provider.swift:135-141`). ففي اليوم الأول من كل شهر يفشل التحقق، ويسقط الويدجت على مفاتيح أمس، فيتجمد بعد أول صلاة حتى يُفتح التطبيق.
2. **D4 — مهمة الخلفية المستقلة ميتة (سبب عدم التعافي):** `lib/core/services/background_services.dart:43-45` تُنشئ `ConnectionController()` قبل تسجيل `ConnectionService`؛ ومُنشئ المكتبة يرمي `StateError` حينئذ (`connectivity_kit 0.4.1: lib/src/connection_controller.dart:17-26`)، و`ConnectionService` لا يُسجَّل إلا في `main()` (`lib/main.dart:40-47`) الذي لا يعمل في العملية المستقلة (`HeadlessTask.java:137-164` ينشئ محركًا بنقطة دخول المهمة). فيُلتقط الاستثناء في `:58-63` وتنتهي المهمة قبل حساب المواقيت أو تحديث الويدجت — في كل استيقاظ.

**لماذا «اليوم الثاني» تحديدًا:** هو 1 ديسمبر — أول حدّ شهر تمرّ به هذه النسخة. قبله كانت السلسلة الأصلية (ملف الشهر + المنبّه الذاتي + بثّ DATE_CHANGED) تُغطّي تحديث الويدجت وتخفي موت مهمة الخلفية. إطفاء مفتاح الموقع في النظام لا علاقة له بالعطل: `fetchCurrentPosition` يعيد `null` فورًا ويُستخدم الموقع المخزَّن (`lib/core/services/prayer_background_manager.dart:125-135`).

**ما ثبتت سلامته في iOS/macOS:** App Group واحد متطابق في ملفات الاستحقاق الستة؛ kind `prayerWidget` يطابق المكتوب في Dart؛ كل مفتاح يُكتب له قارئ؛ الامتدادان مضمّنان في المشروعين؛ سياسة الجدول `.after(الصلاة التالية أو منتصف الليل)` سليمة.

## التنفيذ (كل خطوة بتحقّقها؛ اختبار فاشل قبل كل إصلاح Dart)

### 0) إعادة إنتاج على الجهاز قبل أي تعديل (بناء debug، `run-as` متاح)
- **حدّ الشهر:** نسخة احتياطية من `shared_prefs/HomeWidgetPreferences.xml`، حذف مدخل `monthly_prayer_times` العام، `am kill` للتطبيق، بثّ `APPWIDGET_UPDATE` إلى `PrayerWidget` → المتوقع: الويدجت يعرض بيانات أمس (إعادة إنتاج الحادثة).
- **headless:** `logcat -c` ثم `cmd jobscheduler run -f com.alheekmah.aqimApp <jobId>` والتطبيق مغلق → المتوقع: `[HeadlessTask …]` ثم انتهاء فوري بلا كتابة في prefs.
- `git diff --stat` (قراءة فقط) لتأكيد أن الملفين بلا تعديل معلّق.

### 1) إصلاح D1 — Kotlin
`PrayerWidget.kt:110-119`: حساب `curYear/curMonth` قبل القراءة، ثم قراءة `"monthly_prayer_times_$curYear_$curMonth"` (بلا حشو = صيغة Dart وiOS) ثم الرجوع للمفتاح العام؛ يبقى تحقق السنة/الشهر.
عقد Dart: استخراج `monthlyWidgetStorageKey(year, month)` من `prayers_widget_config.dart:700-701` + اختبار `test/prayers_widget_monthly_key_test.dart` يثبت `monthly_prayer_times_2026_12` و`monthly_prayer_times_2027_1`.

### 2) إصلاح D4 — Dart
- `lib/core/services/services_locator.dart`: `static Future<ConnectionService> registerConnectionService({ConnectionService? service})` — تُسجّل الخدمة (وتُهيّئها) ثم `ConnectionController(service:)`؛ idempotent.
- `lib/main.dart:40-47` و`background_services.dart:43-45` يستدعيانها (بلا تكرار).
- دفاع إضافي: `background_services.dart:172` لفّ `ConnectionController.instance` بـtry/catch حتى لا يوقف غياب الاتصال مهمةَ الويدجت.
- اختبار `test/background_headless_connectivity_test.dart`: (أ) `ConnectionController()` بلا خدمة ترمي `StateError` (توثيق السبب)؛ (ب) بعد `registerConnectionService` بخدمة مزيفة (`enableReachability: false` + مصدر اتصال مزيف) يعمل `ConnectionController.instance`.

### 3) إصلاح D5 — تقييم التسجيل مرة واحدة فقط
`lib/presentation/controllers/general/general_controller.dart:87-119`: عند العودة المبكرة (`:97`/`:103`) يُصفَّر `_prayerBackgroundRegistration` ليُعاد التقييم عند التفعيل التالي — اليوم أول تقييم بلا موقع يُقفل الباب حتى إعادة تشغيل التطبيق، خلاف مقصود قرار N2. اختبار في `test/prayer_background_registration_test.dart`.

### 4) تكافؤ أندرويد مع iOS (قرارك اليوم)
- `lib/presentation/prayers/domain/adhan_window_policy.dart:69-89`: `isIOS` → `isMobile`؛ والاستدعاءات في `schedule_daily_extension.dart:219` و`prayer_background_manager.dart:271` تمرّر `Platform.isIOS || Platform.isAndroid`.
- `prayer_background_manager.dart:31-35`: حارس «تخطّي الموقع الحي» يمتد لأندرويد (منطق القرار 8 نفسه: لا تنتقل مواقيت مَن أطفأ الخيار إلى موقعه الحي). أبلغني إن أردت أندرويد يبقى على الموقع الحي.
- اختبارات: `test/adhan_window_policy_test.dart` (إعادة تسمية المعامل + حالة أندرويد) + حالة تسجيل في `prayer_background_registration_test.dart`.

### 5) إصلاح D3 — Kotlin (كامن؛ لا يصيب جهازك)
`PrayerWidget.kt:447-466`: فحص `canScheduleExactAlarms()` في API 31+ والرجوع لـ`setAndAllowWhileIdle` (نمط `HomeWidgetScheduler.armNext` في حزمة home_widget) بدل ابتلاع `SecurityException` بصمت على Android 14+ بلا إذن.

### 6) iOS — `ios/prayer_widgetExtension/Provider.swift:93`
لفّ `debugDumpPrayerWidgetKeys` بـ`#if DEBUG` كما في macOS.

## التحقق
- `dart format` للملفات المعدَّلة فقط (لا ملفات qibla)؛ `flutter analyze` = 11 مسألة سابقة في `test/` فقط؛ `flutter test --reporter json` مقارنة بخط الأساس 402/23 بلا فاشل جديد.
- **الجهاز (Android 17):** إعادة خطوات (0) → بعد الإصلاح: الويدجت يعرض مواقيت اليوم من مفتاح الشهر رغم حذف المفتاح العام؛ ومهمة headless تعيد كتابة prefs وتُحدّث `last_widget_update_date` والتطبيق مغلق.
- **التكافؤ:** إطفاء «تحديد الموقع تلقائيًا» مع موقع مخزَّن → تبقى المهمة مسجَّلة (`dumpsys jobscheduler`) والويدجت يتحدّث خلفيًا.
- **iOS/macOS:** الاختبارات نفسها + `flutter build macos --debug` ينجح؛ `hot_restart` عبر dtd بعد تعديل `lib/` إن كان تطبيق يعمل.
- تحديث الذاكرة: «الشك السابق» في aqim-ios-location-off-hydration-plan صار مؤكدًا + عقد مفتاح الشهر.
- لا commit/push إلا بطلبك.

## ملاحظات بلا تغيير (لعلمك)
- iOS: `prayer_widget_small_fajr` غير مُدرج في Bundle (كود ميت)؛ `displaySize` ثابت 300×300؛ دالة التقدّم تختلف منطقيًا عن macOS؛ معرّف BGTask `com.alheekmah.midnightWidgetUpdate` بلا مستخدم ظاهر؛ هدف الامتداد 17.6 والتطبيق 15.6.
- iOS/macOS: عند غياب ملف الشهر الحالي يعرضان 12:00 لكل الصلوات حتى يُفتح التطبيق؛ يخفّ أثره بعودة headless للعمل.
- أثر متوقع بعد الإصلاح: خطوات المهمة الدورية (مزامنة الإقامة/التذكير، المنشورات، ردود الملاحظات) ستعمل فعلًا في الخلفية لأول مرة منذ مدة؛ تُراقَب مهلة الـ30ث أثناء التحقق.