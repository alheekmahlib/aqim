# الإصلاح 05 — مفاتيح الإعدادات لا تتحدث عند تغييرها (موجز تنفيذ)

**الدور:** وكيل منفّذ (ثم وكيل مراجعة مستقل). **الأولوية:** عالية. **الاعتمادات:** لا شيء (مستقل عن 02 و03).
**المرجع الأعلى:** `docs/plans/2026-12-04-fixes-00-master.md` — اقرأ «قواعد عابرة لكل المهام» فيه أولًا؛ فهي ملزمة لك حرفيًا.

> **تحديث 2026-12-05:** أرقام الأسطر أدناه قِست قبل تنفيذ الإصلاحين 02 و03؛ وملفات `adhan_ui.dart` و`general_controller.dart` و`location_helper.dart` و`adhan_getters.dart` تغيّرت مواضع أسطرها منذئذ — أعد القياس بـgrep قبل كل تعديل. (الحقائق المؤقتة الأصلية فُقدت مع مسح `/tmp`؛ والجدولان أدناه هما المرجع.) **وبعد 03ب تغيّر `adhan_ui.dart` فعلًا:** `hanafiOnTap` (الأسطر 6–32 اليوم) صار النموذج المعتمد لمسار الموقع غير النشط — `_recomputeFromStored()`، ومع إخفاقه إسقاط علم التحميل، ثم إعادة الجدولة — فطابِقه في البند 3 من التصميم.

## الهدف

بعد أي نقر على مفتاح في الإعدادات يعرض المفتاح **قيمة المصدر** (قيمة `Rx`/التخزين) فور اكتمال المعالج — نجح أو فشل — وتبقى مظهرَه ومكوّنَه كما هما.

## السبب الجذري (مؤكد بقراءة الكود 2026-12-04)

| الدليل | الموضع |
|---|---|
| المفتاح يعرض قيمة متفائلة أثناء `onChanged` ثم يعود إلى `widget.value` (قيمة الأب وقت آخر بناء). ومعامله `controller` لا يُستعمل أبدًا | `lib/core/widgets/custom_switch_widget.dart:53` و`:57-80` |
| الأب `GetBuilder` لا يُعاد بناؤه بكتابة `Rx`؛ فإن لم يستدعِ المعالج `update`، أو رمى قبله، بقي المفتاح على القيمة القديمة بينما التخزين يحمل الجديدة | `lib/presentation/prayers/widgets/settings/prayer_settings.dart:17-27` و`:38-50` و`:83-106` |
| `toggleIqamaNotifications` و`togglePrayerCountdownNotification` يستدعيان `update` **بعد** `await` نداء منصة بلا `try/finally` | `lib/presentation/prayers/controller/adhan/extensions/adhan_ui.dart:78-84` و`:95-100` |
| `switchAutoCalculation` لا يستدعي `update` في مسار الفشل | `adhan_ui.dart:28-35` |
| تفعيل الموقع: `_activateLocation` يكتب `ACTIVE_LOCATION = true` في كل مساراته ثم `Get.forceAppUpdate()`، لكن `activeLocation.value` لا يصير `true` إلا عند نجاح جلب الموقع (فشل الجلب أو انقطاع الإنترنت = التخزين `true` والواجهة `false`) | `lib/presentation/controllers/general/general_controller.dart:283-368` و`:414-453`؛ الضبط إلى `true` في `lib/core/services/location/location_helper.dart:113, 150, 174, 178` فقط |

**غير محسوم:** سبب حصر العيب بالأندرويد لم يُثبت من الكود (لا فروع منصة في هذه المعالجات). المرجح أن نداءات المنصة (الإشعارات، الموقع) ترمي أو تنتهي بمهلة هناك. يلزم تحقق على جهاز (انظر «التحقق اليدوي»).

## المستعملون (ثلاثة عشر موضع استدعاء — قِست 2026-12-05؛ أعد عدّها بـ`grep -rn "CustomSwitchWidget" lib` أولًا)

| الموضع | الأب | المعالج |
|---|---|---|
| `prayer_settings.dart:20` «detectLocation» | `GetBuilder<GeneralController>` بلا معرف | `generalCtrl.toggleLocationService()` |
| `prayer_settings.dart:43` «showIqamaTimes» | `GetBuilder<AdhanController>(id: 'init_athan')` | `adhanCtrl.toggleShowIqamaTimes` |
| `prayer_settings.dart:91` «iqamaNotifications» | كما أعلاه | `adhanCtrl.toggleIqamaNotifications` |
| `prayer_settings.dart:99` «prayerCountdownNotification» | كما أعلاه | `adhanCtrl.togglePrayerCountdownNotification` |
| `prayer_settings.dart:174` «menuBarMode» (macOS) | داخل `Obx` | `menuBar.setEnabled` |
| `lib/presentation/ramadan/widgets/ramadan_notifications_settings.dart:234` (`_ModernNotificationTile`) | افحصه بنفسك: من أين يصل `value` ومن المعالج | `onChanged` |

**المواضع السبعة الأخرى التي لم تُدرج في الجدول أول مرة (الإصلاح المركزي في `_run` يشملها تلقائيًا):** `lib/presentation/prayers/features/presentation/widgets/prayer_feature_toggle.dart:35`، و`lib/presentation/prayers/hijri_prayer_widget/active_location_or_prayer_widget.dart:34` (`<GeneralController>`)، و`lib/presentation/prayers/widgets/settings/setting_prayer_times.dart:199` و`:208` و`:216` (`<AdhanController>`)، و`lib/presentation/prayers/widgets/settings/set_timing_calculations.dart:25` (`<AdhanController>`)، و`lib/presentation/prayers/widgets/dashboard/dashboard_customization_sheet.dart:115`.

**لكل موضع من الثلاثة عشر:** افحص من أين يصل `value` (حقل عادي تحت `GetBuilder`، أم `Rx` تحت `Obx`، أم بلا آلية إعادة بناء أصلًا) ومن المعالج، وسجّل في التقرير جدولًا بذلك؛ فإن وُجد موضع يصل إليه `value` بلا آلية إعادة بناء أصلًا فطبّق عليه القاعدة 2 (المعالج يستدعي `update`) واذكره.

## القرارات (لا تُناقش)

1. **الإصلاح المركزي في `_run`:** في `finally` وقبل إسقاط القيمة المتفائلة يُستدعى `widget.controller.update()` بلا معرفات، فيُعاد بناء كل `GetBuilder` لذلك المتحكم. لا تغيير في المظهر ولا في `CustomSwitch` (المكوّن الرسومي) ولا في التواقيع. **(تصحيح بعد التنفيذ 2026-12-05 — تحقّق المنسّق من مصدر get 4.7.3: `update()` بلا معرفات تنبّه `GetBuilder` العاري وحده؛ و`GetBuilder(id: 'init_athan')` لا يُعاد بناؤه إلا بـ`update(['init_athan'])` في معالجه (القاعدة 2). فالإصلاح المركزي يغطي 4 مواضع من 13، والسبعة تحت `init_athan` تغطيها القاعدة 2، وموضعا `Obx` يكفيان.)
2. **قاعدة لكل معالج:** يكتب `Rx` والتخزين أولًا، ثم نداء المنصة داخل `try/finally`، و`finally` يستدعي `update([...])`.
3. **الموقع:** بعد كل مسار لـ`_activateLocation` لا يرمي: `activeLocation.value` تساوي قيمة `ACTIVE_LOCATION` المكتوبة.
4. لا افتراض عن المنصة ولا معالجة خاصة بأندرويد.
5. المفاتيح التي في «الوضع الصامت» وبقية `PrayerFeaturesSection` خارج النطاق إن كانت تستعمل مكوّنًا آخر.

## التصميم — التغييرات المطلوبة

1. `custom_switch_widget.dart` — `_run`:
   ```dart
   } finally {
     if (mounted) {
       // أعد بناء الأب من المتحكم قبل إسقاط القيمة المتفائلة، فيعرض المفتاح
       // قيمة المصدر ولو لم يستدعِ المعالج update أو رمى قبل استدعائه.
       widget.controller.update();
       setState(() {
         _busy = false;
         _optimisticValue = null;
       });
     }
   }
   ```
2. `adhan_ui.dart` — `toggleIqamaNotifications` و`togglePrayerCountdownNotification`: نداء المنصة داخل `try/finally`، و`update(['init_athan'])` في `finally`. القيم تُكتب في `Rx` والتخزين قبل النداء كما هي. **أعد كتابة التعليق الموجز** أعلى كل دالة ليذكر أن `finally` يضمن عرض قيمة المصدر.
3. `adhan_ui.dart` — `switchAutoCalculation`: `try { await initializeStoredAdhan(forceUpdate: true); await PrayersNotificationsCtrl.instance.reschedulePrayers(); } finally { state.isLoadingPrayerData.value = false; update(['init_athan']); }` — فاليوم لا تُعاد جدولة الإشعارات بعد تبديل طريقة الحساب حتى إقلاع لاحق (نمط منتقي الدول `country_picker_bottom_sheet.dart:189-194`). وإن كان الموقع غير نشط فلا يعيد `initializeStoredAdhan(forceUpdate: true)` شيئًا (منذ 03أ): استعمل `_recomputeFromStored()` في هذه الحالة كذلك — **بنمط `hanafiOnTap` بعد 03ب حرفيًّا** (الموقع النشط: `initializeStoredAdhan(forceUpdate: true)`؛ وغير النشط: `_recomputeFromStored()`، وإن أعاد `false` فأعِد `isLoadingPrayerData = false` و`update(['loading_state'])`؛ ثم `await PrayersNotificationsCtrl.instance.reschedulePrayers()` في الفرع النشط دائمًا وفي غير النشط بعد نجاح إعادة الحساب). لا تُعد كتابة `hanafiOnTap` ولا تلمس اختبارات 03ب.
4. `general_controller.dart` — `_activateLocation`: بعد كتابة `ACTIVE_LOCATION` (نحو `:350` اليوم) وفي مسار عدم الاتصال كذلك: `state.activeLocation.value = true` — وضعه حيث يُكتب التخزين لا في `getPositionDetails`. ويبقى الإيقاف (`toggleLocationService` فرع الإلغاء) كما هو. **وحلَّل أثر التقديم:** صيرورة `activeLocation` `true` قبل نجاح الجلب تُحرِّك بواباتٍ كثيرة (القرّاء في `adhan_controller.dart` و`prayer_background_manager.dart` و`adhan_dashboard_repository.dart` و`syncPrayerBackgroundRegistration` وغيرها — `grep -rn "activeLocation" lib`)؛ فلسّ كل قارئ في سطر: هل يتغير سلوكه إذا صار العلم `true` والموقعُ غيرُ مجلوبٍ بعد، وهل يحرسه فحصُ `Location.instance.position == null` القائم؟ إن وجدت قارئًا يكتب بياناتٍ فاسدةً أو يرمي في هذه الحالة فأبلغ قبل التنديد بالحل.
5. `ramadan_notifications_settings.dart`: افحص الأب والمعالج؛ فإن كان الأب `GetBuilder` والمعالج لا يستدعي `update` فالإصلاح المركزي يكفيه؛ وإن كان يرمي قبل تحديث `Rx`/التخزين فطبّق القاعدة 2 واذكر ذلك في التقرير.
6. التعليق في `adhan_getters.dart` قرب `getHighLatitudeRule` (`~:828-829`) إن كان يذكر أن الواجهة تُحدَّث لاحقًا: صحّحه ليطابق الواقع بعد الإصلاح.

## الاختبارات (TDD إلزامي) — `test/custom_switch_widget_test.dart` جديد

**الهيكل:** اختبار واجهة. انسخ تهيئة بيئة GetX و`.tr` من اختبار واجهة قائم (ابحث في `test/` عن `GetMaterialApp` أو `testWidgets`، مثل `test/high_latitude_rule_update_test.dart`). استخدم المهارة الرسمية `flutter-add-widget-test`.

**متحكم اختباري:** `class _SwitchCtrl extends GetxController { bool flag = false; int calls = 0; int updates = 0; @override void update([List<Object>? ids, bool condition = true]) { updates++; super.update(ids, condition); } }`.

**الحالات:**
1. **الإعادة الأساسية (حمراء الآن):** أب `GetBuilder<_SwitchCtrl>` يمرّر `value: ctrl.flag`، ومعالج يقلب `flag` **بلا** `update`. بعد `tester.tap` و`pumpAndSettle`: `tester.widget<CustomSwitch>(find.byType(CustomSwitch)).value == true`.
2. معالج يقلب `flag` ثم **يرمي**: لا يرمي الاختبار، والمفتاح يعرض `true`.
3. معالج يعيد `Future` لم يكتمل: أثناء الانتظار النقر الثاني لا يبدأ عملًا ثانيًا (`calls == 1`) وبعد الإكمال يعرض القيمة الجديدة (سلوك الحجب القائم يُثبَّت).
4. `ctrl.updates >= 1` بعد كل اكتمال.
5. **الموقع (حمراء الآن):** بهيكل `test/location_services_disabled_startup_test.dart` مع `_FailingFetchGeolocator` (الخدمة مفعلة والجلب يرمي) وموقع مخزَّن: بعد `await GeneralController.instance.toggleLocationService()` ← `state.activeLocation.value == true` و`GetStorage().read(ACTIVE_LOCATION) == true`.
6. معالجات الإشعارات: إن أمكن تسجيل بديل يرمي لخدمة الإشعارات فاختبر أن `update(['init_athan'])` يُستدعى رغم الرمي؛ وإن لم يمكن بلا تعديل كود إنتاجي فاكتب «بند مراجعة كود» في التقرير ولا تضف ثقوبًا جديدة.

**توقع الأحمر:** 1 و5 تفشل قبل التنفيذ.

**زلة توقيت معروفة (تعليم 03ب):** كل تهيئة مواقيت في اختبار تُطلق إعادة جدولة مؤجَّلة بعد السبلاش (`_bootstrapPrayerNotificationsAfterSplash`: على macOS مهلة 10 ثوانٍ للإطار الأول + 5 ثوانٍ)، وهي تنتهي بكتابة `iqama_notifications_scheduled = false` وقد تبني متحكم الإشعارات الحقيقي (onInit ثقيل) في اختبارات بلا بديل هادئ. الاختبار 5 هنا يمرّ بمسار تهيئة حقيقي، فليكن ملفك قصيرًا؛ وإن استمر أكثر من 15 ثانية بعد أول تهيئة (أو ظهر كاتبٌ دخيل) فاضبط `BGServices.isHeadless = true` في `setUp` و`false` في `tearDown` كما في `test/country_default_madhab_test.dart` (الأسطر 130 و172)، واذكر ذلك في التقرير.

## قيود خاصة بهذه المهمة

- لا تغيّر مظهر المفتاح ولا أبعاده ولا ألوانه ولا حركته.
- لا تحوّل أي مكوّن إلى `StatefulWidget` جديد، ولا تعيد بناء `PrayerSettings`.
- لا تلمس `lib/presentation/qibla/**` ولا `qibla.dart`.
- المفاتيح التي تتغير قيمتها عبر `Obx` لا تحتاج شيئًا؛ تأكد فقط أن `update()` لا يضرّها (اختبار 1 يغطي مسار `GetBuilder`، واذكر في التقرير ما تحققت منه لـ`Obx`).
- `dart format` على الملف الجديد فقط، وعلى الملفات المعدَّلة فقط إن كانت منسّقة في HEAD.
- أوامر `flutter test` بلا أنابيب: وجّه المخرجات إلى ملف وتحقق من `$?`.

## التحقق النهائي

1. `flutter test test/custom_switch_widget_test.dart` — كل الحالات خضراء.
2. `flutter test test/location_services_disabled_startup_test.dart test/madhab_selection_test.dart test/high_latitude_rule_update_test.dart test/country_default_madhab_test.dart test/country_code_wiring_test.dart` — بلا إخفاق جديد (ملفا 03ب يمرّان بـ`adhan_ui.dart` الذي تعدّله).
3. المجموعة الكاملة بـ`--reporter json` — **الخط المتحرك قبل المهمة (قِيس 2026-12-05 بعد 03ب وجولتي إصلاحها): 251 ناجح / 2 إخفاق / 0 خطأ تحميل، والمحلّل 91**؛ والإخفاقان فاقدا خط الأساس (`test/macos_widget_monthly_data_test.dart` و`our_apps_screen_back_button_test.dart`، سببهما `ConnectionService غير مسجَّل في GetX`). الزلتان العرضيتان المعروفتان عولج جذرُهما (التصريف قبل الحذف في القاعدة 12، والتحصين بـ`BGServices.isHeadless` في ملفَي 03): فإن ظهرت إحداهما في قياسك فحقّق سببها وبلّغ — لا تتجاهلها. لا إخفاق جديد. (طريقة موحَّدة: `bash /Users/hawazenmahmood/.cache/aqim-sdd/verify.sh 05-impl 03b-coord4` ثم اقرأ `05-impl-summary.txt` في المسار نفسه.)
4. `flutter analyze` — **91 مسألة**؛ لا مسألة جديدة.

## التحقق اليدوي (على المستخدم — لم يُنفَّذ)

على جهاز أندرويد: انقر كل مفتاح في إعدادات الصلاة ومفاتيح رمضان ولاحظ أنه يبقى على القيمة الجديدة، ثم أطفأ الإنترنت وفعّل «تحديد الموقع تلقائيًا»: يبقى المفتاح مضاءً.

## خارج النطاق (خطط لاحقة)

بطاقة الوضع الصامت غير التفاعلية (`prayer_settings.dart:111-120`)، وقاعدة خطوط العرض العليا (08).

## صيغة التقرير

اكتب التقرير الكامل في `/Users/hawazenmahmood/.cache/aqim-sdd/task-05-report.md` (ما نُفِّذ، أدلة TDD بالأوامر والمخرجات، الملفات المتغيرة، نتيجة التحقق بكل بنوده بالأرقام، مراجعة ذاتية، مخاوف)، ثم أعد في ردّك **15 سطرًا كحد أقصى**: الحالة (DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT)، سطر النتائج قبل/بعد، الملفات، المخاوف، مسار التقرير. **لا commit ولا push.**
