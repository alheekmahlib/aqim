# الإصلاح 08 — قاعدة خطوط العرض العليا لا تُطبَّق فورًا (موجز تنفيذ)

**الدور:** وكيل منفّذ (ثم وكيل مراجعة مستقل). **الأولوية:** منخفضة. **الاعتمادات:** الإصلاحان 03 (مرحلتاه) و05 منفَّذان: فيهما `_recomputeFromStored()` (إعادة الحساب من الموقع المخزَّن) ونمط `try/finally` في معالجات الإعدادات.
**المرجع الأعلى:** `docs/plans/2026-12-04-fixes-00-master.md` — اقرأ «قواعد عابرة لكل المهام» فيه أولًا؛ فهي ملزمة لك حرفيًا. ملف الحقائق المؤقت فُقد مع مسح `/tmp` (2026-12-05)؛ أعد قياس المواضع من الكود بـgrep قبل كل تعديل (أرقام الأسطر تتغير بعد 03 و05).

## الهدف

تغيير «قاعدة خطوط العرض العليا» في إعدادات المواقيت يُطبَّق فورًا على مواقيت الشاشة وتصفّح التواريخ والإشعارات المجدولة، ويحرسه فحص الكاش اليومي كما يحرس المذهبَ فحصُه.

## السبب الجذري (مؤكد بقراءة الكود 2026-12-04)

| الدليل | الموضع |
|---|---|
| `getHighLatitudeRule` يحدّث الأعلام والتخزين و`highLatitudeRuleIndex` و`update(['init_athan'])` فقط؛ **لا يعيد حساب المواقيت ولا يعيد جدولة الإشعارات** | `lib/presentation/prayers/controller/adhan/extensions/adhan_getters.dart:793-824` |
| لا يصحّ إضافة `initializeStoredAdhan(forceUpdate: true)` داخلها كما هي: الدالة نفسها تُستدعى من `_buildPrayerState` و`_calculateSelectedDateManually` **لتحويل الفهرس إلى enum**، فيصير النداء دائريًا | أسماء الدوال في `adhan_controller.dart`؛ سلسلة التعاود في `facts-08.md` §3 |
| الكاش اليومي يستعيد `highLatitudeRule` من الكاش بلا فحص (خلافًا للمذهب) | `lib/presentation/prayers/controller/prayers_notifications/extensions/prayer_times_serialization.dart:113-117` |
| تصفّح التواريخ يقرأ الكاش الشهري بلا فحص صلاحية، فيعرض تواريخ الشهر بالقاعدة القديمة | `AdhanController.calculatePrayerTimesForDate` (باسم الدالة) |
| علمّان مختاران في القيم الابتدائية (`middleOfTheNight` و`seventhOfTheNight` = `true`)، و`getShared` يزامن الفهرس فقط لا الأعلام | `controller/adhan/adhan_state.dart:38-39`، `adhan_getters.dart:755` |
| الاختبار الحالي يثبّت `notified == 1` حرفيًا وينشئ `AdhanController()` عاريًا، ولا يختبر إعادة الحساب | `test/high_latitude_rule_update_test.dart:34-48` |

## القرارات (لا تُناقش)

1. **فصل المسؤوليتين:** التحويل فهرس←enum في مسار الحساب يصير بالدالة النقية `getHighLatitudeRuleFromIndex` بلا أثر جانبي؛ و`getHighLatitudeRule` تبقى فعلَ الواجهة (لا يستدعيها إلا `set_timing_calculations.dart:80,85,90` والاختبار) وتُتمّ بإعادة الحساب وإعادة الجدولة.
2. إعادة الحساب تتبع نمط `hanafiOnTap` **كما صار بعد 03ب** (`adhan_ui.dart:6-32`): الموقع نشط ← `initializeStoredAdhan(forceUpdate: true)` (يعيد توليد الكاش الشهري)؛ وغير نشط ← `_recomputeFromStored()`، وإن أعاد `false` (لا موقع مخزَّن) أُسقط علم التحميل؛ وتُعاد الجدولة بعدها في الفرع النشط دائمًا وفي غير النشط فقط إن نجحت إعادة الحساب.
3. الإشعارات تُعاد جدولتها بعدها كما يفعل منتقي الدول (`country_picker_bottom_sheet.dart:189-194`).
4. لا تخطٍّ عند تكرار الفهرس نفسه (العمل idempotent)؛ يُصحَّح التعليق في أول الدالة ليطابق الكود.

## التصميم — التغييرات المطلوبة

1. `_buildPrayerState` و`_calculateSelectedDateManually` (بأسماء الدوال): `..highLatitudeRule = getHighLatitudeRuleFromIndex(state.highLatitudeRuleIndex.value)` — متزامنة، بلا `await` ولا كتابة تخزين ولا `update` داخل مسار الحساب.
2. دالة نقية صغيرة في `adhan_getters.dart`: `void syncHighLatitudeRuleFlags(int index)` تضبط الأعلام الثلاثة (`middleOfTheNight` و`seventhOfTheNight` و`twilightAngle`) حسب الفهرس 0/1/2. تُستعمل في `getHighLatitudeRule` بدل التكرار الثلاثي، وفي `getShared` بعد قراءة الفهرس (كي تكون الأعلام متسقة عند الإقلاع). والقيم الابتدائية في `adhan_state.dart` تصير متسقة مع الفهرس 0: `seventhOfTheNight = false.obs`.
3. `getHighLatitudeRule(int index)`: للفهرس الصالح — `syncHighLatitudeRuleFlags(index)` ثم كتابة التخزين ثم `state.highLatitudeRuleIndex.value = index`، ثم:
   ```dart
   state.isLoadingPrayerData.value = true;
   try {
     bool recalculated;
     if (GeneralController.instance.state.activeLocation.value) {
       await initializeStoredAdhan(forceUpdate: true);
       recalculated = true;
     } else {
       // الموقع غير نشط: initializeStoredAdhan(forceUpdate) لا يعيد حسابًا هنا.
       recalculated = await _recomputeFromStored();
       if (!recalculated) {
         // لا موقع مخزَّن: لا شيء يُحسب، فلا يبقى مؤشر التحميل دائرًا.
         state.isLoadingPrayerData.value = false;
         update(['loading_state']);
       }
     }
     if (recalculated) {
       await PrayersNotificationsCtrl.instance.reschedulePrayers();
     }
   } finally {
     state.isLoadingPrayerData.value = false;
     update(['init_athan', 'loading_state']);
   }
   return getHighLatitudeRuleFromIndex(index);
   ```
   والفهرس غير الصالح كما هو (يعود مبكرًا بلا أي تغيير ولا تنبّه).
4. `prayer_times_serialization.dart` — `fromJson`: بعد استعادة `highLatitudeRule` من الكاش قارنه بقاعدة الفهرس المخزَّن (`HIGH_LATITUDE_RULE`، والافتراضي 0)؛ المخالفة ← `false` **قبل إسناد حقول الحالة** (بنموضع فحص المذهب نفسه وبأسلوبه). **(حامل من مراجعة 03ب، م-1 — ملزم):** هذا الفحص يصلح أيضًا مسارًا ضيقًا في الفرع غير المتصل من `initializeStoredAdhan`: رفضُ الكاش الشهري بمخالفة القاعدة (منذ 03ب) يقع ثم يُقبل الكاش اليومي الذي لا يفحصها، فتبقى مواقيت اليوم بالقاعدة القديمة — يثبته الاختبار 4ب.
5. تصفّح التواريخ: بعد النقر يعكس `calculatePrayerTimesForDate` القاعدةَ الجديدة. اختبره (الحالة 4)؛ فإن قرأ كاشًا شهريًا قديمًا (يتوقع ذلك في حالة الموقع غير النشط) فأضف قبل قراءته فحص `MonthlyPrayerCache.isMonthlyDataValid` واحسب التاريخ يدويًا عند عدم صلاحيته. اذكر في التقرير أي المسارين لزم.
6. الحقل الميت `late final HighLatitudeRule highLatitudeRule;` (`adhan_state.dart:45`): احذفه بعد `grep` يؤكد عدم المرجع له في `lib` و`test`.

## الاختبارات (TDD إلزامي) — تعديل `test/high_latitude_rule_update_test.dart` وإضافات إليه

**الهيكل:** انسخ تهيئة `test/madhab_selection_test.dart` (تسجيل خدمة الاتصال و`_TestGeneralController` و`_TestAdhanController` قبل أي `AdhanController.instance`) — الاختبار الحالي ينشئ المتحكم عاريًا، ولن يكفي بعد إضافة إعادة الحساب.

**تحصين توقيت (تعليم 03ب، إلزامي هنا):** كل تهيئة مواقيت في اختبار تُطلق إعادة جدولة مؤجَّلة بعد السبلاش (على macOS بعد نحو 15 ثانية) تنتهي بكتابة `iqama_notifications_scheduled = false` — العلم نفسه الذي ترصده الحالة 10. فاضبط `BGServices.isHeadless = true` في `setUp` و`false` في `tearDown` كما في `test/country_default_madhab_test.dart` (الأسطر 130 و172) فيثبت أن الكاتب الوحيد هو `getHighLatitudeRule`.

**الحالات:**
1. «اختيار قاعدة ينبّه init_athan ويزامن الفهرس والتخزين» (الموجود): `notified >= 1` بدل `== 1`، والأعلام الثلاثة، والفهرس، والتخزين.
2. «اختيار قاعدة يُطبَّق على المواقيت فورًا» (**حمراء الآن**): بذر موقع مخزَّن ثم `await getHighLatitudeRule(1)` ← `state.params.highLatitudeRule == HighLatitudeRule.seventh_of_the_night` و`state.prayerTimes != null`.
3. «الموقع غير النشط»: نفس توقّع الحالة 2 (`_recomputeFromStored`).
4. «تصفّح تاريخ غد يعكس القاعدة الجديدة» (**حمراء الآن على الأرجح**): بعد `getHighLatitudeRule(2)` يطابق `calculatePrayerTimesForDate(غد)` حسابًا مرجعيًا بـ`HighLatitudeRule.twilight_angle`.
4ب. «غير متصل + موقع نشط + كاش يومي بقاعدة مخالفة» (**حمراء الآن** — حامل من 03ب): ببنية الاختبار 11 من `test/country_default_madhab_test.dart` (خدمة اتصال تُبلغ بعدم الاتصال + الموقع نشط): كاش شهري ويومي محسوبان بالقاعدة 0، والفهرس المخزَّن 1، ثم `initializeStoredAdhan()` غير متصل ← `state.params.highLatitudeRule == HighLatitudeRule.seventh_of_the_night` (اليوم: الكاش اليومي يُقبل بالقاعدة القديمة).
5. «الفهرس غير صالح لا يغيّر الأعلام ولا ينبّه الواجهة» (الموجود): كما هو.
6. «تكرار الفهرس نفسه لا يرمي ويحافظ على الحالة».
7. «الكاش اليومي بقاعدة مخالفة يُرفض» (**حمراء الآن**): JSON كاش بـ`highLatitudeRule = 'HighLatitudeRule.twilight_angle'` والتخزين فهرس 0 ← `fromJson` تعيد `false`؛ وبالقاعدة نفسها ← `true`.
8. «مسار الحساب بلا أثر جانبي» (**حمراء الآن**): مفتاح `HIGH_LATITUDE_RULE` غير موجود في التخزين، ثم `hydratePrayerStateFromStorage()` ← يبقى المفتاح غير موجود (اليوم يُكتب 0).
9. «الأعلام متسقة عند الإقلاع» (**حمراء الآن**): `HIGH_LATITUDE_RULE = 2` في التخزين ثم `getShared` ← `twilightAngle == true` والآخران `false`؛ وبغياب المفتاح ← الأوسط فقط `true`.
10. «إعادة الجدولة» (**حمراء الآن**): يُرصد بالعلم `iqama_notifications_scheduled == false` بعد `getHighLatitudeRule(1)` (كان `null` قبله) — الإشارة نفسها التي استُعملت في الاختبار 16 من 03ب؛ فعدّ الاستدعاءات ببديل GetX غير ممكن لأن العضو `extension` يُرسَل استاتيكيًّا. ومع موقع غير نشط وبلا موقع مخزَّن (إعادة الحساب تفشل) يبقى العلم `null` (لا إعادة جدولة).

**توقع الأحمر:** 2 و3 و4 و4ب و7 و8 و9 و10.

## قيود خاصة بهذه المهمة

- لا تغيّر نمط اختيار القاعدة في الواجهة ولا نصوصها.
- لا تلمس `lib/presentation/qibla/**` ولا `qibla.dart`.
- `dart format` على الأسطر المعدَّلة فقط، وعلى الملفات غير المنسّقة أصلًا (`prayer_times_serialization.dart`) لا يُمرَّر إطلاقًا.
- أوامر `flutter test` بلا أنابيب: وجّه المخرجات إلى ملف وتحقق من `$?`.

## التحقق النهائي

1. `flutter test test/high_latitude_rule_update_test.dart` — كل الحالات خضراء.
2. `flutter test test/madhab_selection_test.dart test/country_default_madhab_test.dart test/country_code_wiring_test.dart test/monthly_prayer_cache_regression_test.dart` — بلا إخفاق جديد.
3. المجموعة الكاملة بـ`--reporter json` — **الخط المتحرك قبل المهمة: 302 ناجح / 2 إخفاق سابقين / 0 خطأ تحميل، والمحلّل 92 مسألة (قِيس 2026-12-05 بعد الحارسين 06أ و07أ وجولة إصلاحهما)**؛ والإخفاقان فاقدا خط الأساس (`test/macos_widget_monthly_data_test.dart` و`our_apps_screen_back_button_test.dart`، سببهما `ConnectionService غير مسجَّل في GetX`). الزلتان العرضيتان المعروفتان عولج جذرهما (التصريف قبل الحذف في القاعدة 12، والتحصين بـ`BGServices.isHeadless` في ملفَي 03): فإن ظهرت إحداهما فحقّق سببها وبلّغ — لا تتجاهلها. لا إخفاق جديد. (طريقة موحَّدة: `bash /Users/hawazenmahmood/.cache/aqim-sdd/verify.sh 08-impl guards-coord3` ثم اقرأ `08-impl-summary.txt` في المسار نفسه.)
4. `flutter analyze` — **92 مسألة** (المفاتيح نفسها؛ العدد 92 منذ 04أ: +1 تكرار لمعلومة إهمال استيراد `material.dart` في اختبار واجهة جديد)؛ لا مسألة جديدة.

## خارج النطاق (خطط لاحقة)

توحيد المحوّل المكرَّر `MonthlyPrayerCache._highLatitudeRuleFromIndex` مع `getHighLatitudeRuleFromIndex`، وإدراج القاعدة في لقطة إعدادات الكاش الشهري.

## صيغة التقرير

اكتب التقرير الكامل في `/Users/hawazenmahmood/.cache/aqim-sdd/task-08-report.md` (ما نُفِّذ، أدلة TDD بالأوامر والمخرجات، الملفات المتغيرة، نتيجة التحقق بكل بنوده بالأرقام، مراجعة ذاتية، مخاوف)، ثم أعد في ردّك **15 سطرًا كحد أقصى**: الحالة (DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT)، سطر النتائج قبل/بعد، الملفات، المخاوف، مسار التقرير. **لا commit ولا push.**
