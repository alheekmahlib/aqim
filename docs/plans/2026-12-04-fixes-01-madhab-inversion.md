# الإصلاح 01 — انقلاب المذهب في حساب العصر (موجز تنفيذ)

**الدور:** وكيل منفّذ (ثم وكيل مراجعة مستقل). **الأولوية:** حرجة. **الاعتمادات:** لا شيء.
**المرجع الأعلى:** `docs/plans/2026-12-04-fixes-00-master.md` — اقرأ «قواعد عابرة لكل المهام» فيه أولًا؛ فهي ملزمة لك حرفيًا.

## الهدف

اختيار المستخدم للمذهب (حنفي/شافعي) يُحسَب به وقت العصر كما اختار في **كل** مسارات الحساب، وتعرضه الواجهة بصدق. من لم يختر مذهبًا يدويًا يبقى حسابه شافعيًا (كما هو اليوم) وتعرضه الواجهة شافعيًا (بدل «حنفي» الخاطئة اليوم).

## السبب الجذري (مؤكد بقراءة الكود)

| الدليل | الموضع |
|---|---|
| `getMadhab(bool)` تُرجع `Madhab.shafi` عندما يكون الحقل `true` | `lib/presentation/prayers/controller/adhan/extensions/adhan_getters.dart:793-799` |
| تُستدعى بـ`state.isHanafi` في المسار الرئيسي | `adhan_controller.dart:227` و`:816` |
| الواجهة تعرض «حنفي» محددًا عندما يكون `isHanafi == true`، والنقر عليها يكتب `true` | `widgets/settings/set_timing_calculations.dart:51-60`، `adhan_ui.dart:6-12` |
| الافتراضي `true` (فاليوم: الواجهة «حنفي» والحساب شافعي) | `adhan_state.dart:34`، `adhan_getters.dart:754`، `prayer_times_serialization.dart:92` |
| فحص صلاحية الكاش الشهري يعكس الانقلاب نفسه بتعليق صريح | `monthly_prayer_cache.dart:147-162` |
| خدمة المدن تستخدم الاتجاه الصحيح (`isHanafi ? hanafi : shafi`) فيختلف العصر بين القسمين | `lib/presentation/prayers_of_cites/services/city_prayer_times_service.dart:182` |

حزمة `adhan`: `Madhab.shafi` = ظلّ واحد، `Madhab.hanafi` = ظلّان؛ تُستخدم في `prayer_times.dart` لحساب العصر فقط.

## القرارات (لا تُناقش)

1. **مصدر واحد للتحويل:** دالة نقية `Madhab madhabFromSelection(bool isHanafi)` في ملف جديد `lib/presentation/prayers/domain/madhab_selection.dart` — `true` تعني أن المستخدم اختار الحنفي. تحل محل `getMadhab` وتستدعيها كل المواضع.
2. **الافتراضي لمن لم يختر** (مفتاح GetStorage `SHAFI` غير موجود): `isHanafi = false` (شافعي) في الحساب والواجهة معًا. مواقيت من لم يختر لا تتغير.
3. **أثر معلَن ومقبول:** من اختار «حنفي» صراحةً سيتغير عصره ليطابق اختياره، وكاشه الشهري المحسوب بالانقلاب يصير غير صالح (فحص الصلاحية) فيُعاد حسابه تلقائيًا.
4. ثابت `HANAFI` ( `'HANAFI'` في `shared_preferences_constants.dart:11`) غير مستخدم: يُحذف بعد التأكد بـ`grep -rn "HANAFI" lib test` ألّا له مرجع (الحروف الكبيرة فقط؛ `isHanafi`/`Madhab.hanafi` ليست مراجع له).
5. اسم المفتاح المخزَّن `SHAFI` ومتحه `isHanafi` يبقيان كما هما (توافق التخزين)؛ يُوثَّق المعنى في تعليق الدالة.

## التصميم — التغييرات المطلوبة

- **أنشئ:** `lib/presentation/prayers/domain/madhab_selection.dart` (ملف مستقل بوسطه الخاص، كنمط ملفات `prayers/domain/`):
  ```dart
  import 'package:adhan/adhan.dart';

  /// المذهب الفقهي لحساب العصر من اختيار المستخدم — المصدر الوحيد لهذا التحويل.
  ///
  /// [isHanafi] هو العلم المخزَّن تحت مفتاح GetStorage المسمّى تاريخيًا `SHAFI`:
  /// `true` تعني أن المستخدم اختار المذهب الحنفي (عصر ظلّين)، و`false` الشافعي.
  Madhab madhabFromSelection(bool isHanafi) =>
      isHanafi ? Madhab.hanafi : Madhab.shafi;
  ```
- `lib/presentation/prayers/prayers.dart`: أضف `import 'domain/madhab_selection.dart';` بين استيرادي `domain/dashboard_layout.dart` و`domain/macos_schedule_policy.dart`.
- `lib/presentation/prayers_of_cites/cites.dart`: أضف `import '../prayers/domain/madhab_selection.dart';`.
- `adhan_controller.dart:227` و`:816`: `..madhab = madhabFromSelection(state.isHanafi)`.
- `adhan_getters.dart`: احذف `getMadhab` (793-799)؛ وفي `getShared` (754) اجعل الافتراضي `?? false`.
- `adhan_state.dart:34`: `bool isHanafi = false;` مع تعليق سطر واحد يشرح المعنى (`true` = اختيار الحنفي).
- `monthly_prayer_cache.dart:147-162`: 
  ```dart
  final isHanafi = _storage.read(SHAFI) ?? false;
  final expectedMadhab = madhabFromSelection(isHanafi);
  ```
  واحذف التعليق القائل إن `getMadhab` يفسّر SHAFI كـtrue.
- `prayer_times_serialization.dart:92`: `json['isHanafi'] ?? false`. (السطران 41-43 سليمة: يخزّنان مذهب المعاملات الفعلي.)
- `city_prayer_times_service.dart:182`: `params.madhab = madhabFromSelection(userState.isHanafi);`.
- **فُتحة اختبار في خدمة المدن:** `getForCity(SavedCity city, {DateTime? date, String? timeZoneId})` — إن مُرّر `timeZoneId` غير فارغ يُستخدم مباشرة بدل طلب open-meteo الشبكي (المهمة تحتاج اختبار الدالة بلا شبكة). السلوك الافتراضي بلا تغيير.
- `test/location_services_disabled_startup_test.dart:134-136`: التعليق يفترض خطأً أن الافتراضي حنفي والبذرة `Madhab.hanafi` تجعل الكاش غير صالح فعليًا؛ صحّحهما إلى `Madhab.shafi` مع تعليق «شافعي = الافتراضي عند غياب SHAFI» كي يصبح الكاش المزروع صالحًا فعلًا كما يقصد الاختبار.

## الاختبارات (TDD إلزامي) — `test/madhab_selection_test.dart` جديد

**الهيكل:** انسخ هيكل التهيئة من `test/location_services_disabled_startup_test.dart` (تهيئة `TestWidgetsFlutterBinding`، محاكاة قناة `path_provider` بمجلد مؤقت واحد على مستوى الملف، `GetStorage.init()` + `erase()` في setUp، `_TestGeneralController` و`_TestAdhanController` المعاد تعريف onInit فيهما، التسجيل بـ`Get.put(..., permanent: true)`، `Get.reset()` و`GetStorage().save()` في tearDown). **سجّل المتحكم قبل أي استدعاء لـ`AdhanController.instance`** (يستخدم `putOrFind`).

**نقطة دخول المسار الرئيسي بلا موقع ولا شبكة:** `AdhanController.instance.hydratePrayerStateFromStorage()` بعد بذرة `CURRENT_LOCATION` في التخزين (`{'latitude': 21.4225, 'longitude': 39.8262, 'city': 'Makkah', 'country': 'Saudi Arabia', 'timestamp': ...}`). يقرأ `getShared` ثم يبني المعاملات عبر الدالة قيد الإصلاح. أضف في نهاية كل اختبار يستدعيها `await Future<void>.delayed(const Duration(milliseconds: 700));` كما في الملف المرجعي. الأصول تعمل في `flutter test` عبر `rootBundle` (يستخدمها `madhabV2.json`).

**الحالات المطلوبة (بالأسماء):**

1. `madhabFromSelection(true) == Madhab.hanafi` و`(false) == Madhab.shafi` (نقية).
2. «اختيار حنفي (SHAFI=true) يُحسَب به العصر في المسار الرئيسي»: بذرة `SHAFI=true` ← بعد `hydrate`: `state.params.madhab == Madhab.hanafi` و`state.prayerTimes != null`.
3. «اختيار شافعي (SHAFI=false) يُحسَب به العصر»: `SHAFI=false` ← `Madhab.shafi`.
4. «من لم يختر مذهبًا: الحساب والواجهة شافعيان»: بلا مفتاح ← `params.madhab == shafi` و`state.isHanafi == false`.
5. صلاحية الكاش الشهري (بذرة بـ`MonthlyPrayerCache.saveMonthlyPrayerData` للموقع نفسه والشهر الحالي، ثم `isMonthlyDataValid(currentLocation: ...)`): بلا مفتاح ← شافعي صالح وحنفي غير صالح؛ `SHAFI=true` ← حنفي صالح فقط؛ `SHAFI=false` ← شافعي صالح فقط.
6. تسلسل `AdhanState`: حالة `isHanafi=true` ومعاملات حنفية ← `toJson` ← حالة جديدة `fromJson` ← `isHanafi == true` و`params.madhab == hanafi`؛ وغياب `isHanafi` في JSON ← `false`.
7. «الشاشة الرئيسية وقسم المدن تتفقان على مذهب المستخدم»: `SHAFI=true` ← `hydrate` ثم `CityPrayerTimesService().getForCity(city, timeZoneId: 'Asia/Riyadh')` لمدينة `countryRaw: 'Saudi Arabia'` ← `result.params.madhab == Madhab.hanafi` ويطابق `state.params.madhab`.

**توقع الفشل قبل الإصلاح:** 2 و3 و4 و5 و7 (المسار الرئيسي يعيد المذهب المعكوس)؛ 1 لا يُترجم قبل إنشاء الملف (فشل الترجمة = أحمر مقبول في TDD).

## قيود خاصة بهذه المهمة

- لا تغيّر `hanafiOnTap` ولا `set_timing_calculations.dart` (منطق الواجهة صحيح؛ الخطأ في التحويل والافتراضي فقط).
- لا تغيّر أي قيمة في `assets/json/madhabV2.json`.
- لا تُعدّل منطق صلاحية الكاش الشهري إلا سطري المذهب المذكورين.
- لا تلمس `lib/presentation/qibla/**` ولا `qibla.dart`.
- `dart format` على الملفات التي عدّلتها فقط (وليس على `qibla.dart`).

## التحقق النهائي

1. `flutter test test/madhab_selection_test.dart` — كل الحالات خضراء.
2. `flutter test test/location_services_disabled_startup_test.dart test/monthly_prayer_cache_regression_test.dart test/macos_widget_monthly_data_test.dart` — لا إخفاق جديد عما كان قبل تعديلك.
3. المجموعة الكاملة قبل/بعد بـ`--reporter json` (الأمر في القواعد العابرة) — لا إخفاق جديد.
4. `flutter analyze` — المسائل السابقة نفسها فقط (كلها في `test/`)، ولا مسألة في ملفاتك الجديدة.
5. `grep -rn "getMadhab\|HANAFI" lib test` — لا نتيجة لـ`getMadhab`، ولا مرجع للثابت المحذوف.

## خارج النطاق (خطط لاحقة)

افتراض المذهب من الدولة حسب `madhabV2.json` (الإصلاح 03)، مطابقة الدولة برمز ISO والاحتياطي الآمن بدل `other` (الإصلاح 02)، المفاتيح في الإعدادات (05).

## صيغة التقرير

اكتب التقرير الكامل في `/Users/hawazenmahmood/.cache/aqim-sdd/task-01-report.md` (ما نُفِّذ، أدلة TDD: أحمر ثم أخضر بالأوامر والمخرجات، الملفات المتغيرة، مراجعة ذاتية، مخاوف)، ثم أعد في ردّك **15 سطرًا كحد أقصى**: الحالة (DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT)، سطر نتائج الاختبارات، المخاوف، ومسار ملف التقرير. **لا commit ولا push.**
