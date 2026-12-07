# الإصلاح 02 — افتراضات الدول: بيانات + مستودع + احتياطي آمن (موجز تنفيذ)

**الدور:** وكيل منفّذ (ثم وكيل مراجعة مستقل). **الأولوية:** حرجة. **الاعتمادات:** الإصلاح 01 منفَّذ (دالة `madhabFromSelection` في `prayers/domain/madhab_selection.dart`، و`loadMadhabSelection()` في `AdhanController`).
**المرجع الأعلى:** `docs/plans/2026-12-04-fixes-00-master.md` — اقرأ «قواعد عابرة لكل المهام» فيه أولًا؛ فهي ملزمة لك حرفيًا.

## الهدف

تحديد افتراضات أي دولة (طريقة الحساب، اسمها، المذهب) من `assets/json/madhabV2.json` عبر **رمز ISO-3166-1 alpha-2** من مستودع واحد محمَّل مرة واحدة، وأن يكون فشل التحديد احتياطيًّا آمنًا (رابطة العالم الإسلامي) بدل `CalculationMethod.other`.

## السبب الجذري (مؤكد بقراءة الكود — أرقام الأسطر على شجرة العمل بعد الإصلاح 01)

| الدليل | الموضع |
|---|---|
| المطابقة بالاسم الإنجليزي **الحرفي** فقط، والملف يُحمَّل من `rootBundle` في كل طلب | `lib/presentation/prayers/controller/adhan/extensions/location_extension.dart:36-78` (المقارنة `item['country'] == countryName` في السطر 42) |
| `params` غير معروف في الملف ← `CalculationMethod.other`؛ وأي طريقة خارج القائمة ← `other.getParameters()` | `location_extension.dart:6, 30-31, 71-72` |
| عند الفشل: `_readMonthlyCachedParams() ?? CalculationMethod.other.getParameters()` في موضعي بناء المعاملات | `adhan_controller.dart:222-224` (داخل `_buildPrayerState`، السطور 211-251) و`:818-820` (داخل `_calculateSelectedDateManually`)؛ وتعريف `_readMonthlyCachedParams` في `:253-263` |
| `other` في حزمة adhan = `fajrAngle: 0.0, ishaAngle: 0.0` (الفجر وقت الشروق والعشاء وقت الغروب) | `adhan-2.0.0+1/lib/src/calculation_method.dart:145-149` |
| خدمة المدن تُسقط على `other` كذلك | `lib/presentation/prayers_of_cites/services/city_prayer_times_service.dart` — `_resolveParams` (`:184-194`) |
| `getCountryList()` يحلّل الملف بنفسه بشكل منفصل | `adhan_controller.dart:579-608` |
| حالة `case 'Saudi Arabia'` ميتة (تقارن حقل `params` بقيمة دولة) | `location_extension.dart:51-52` |

**حقائق الملف (تحقق منها المنسّق بقراءة آلية 2026-12-04):** 185 مدخلًا بحقول `country, cals, params, madhab` فقط، وكلها نصوص. قيم `params` التسع كلها أسماء صالحة في `CalculationMethod.values` (`muslim_world_league` 162، `umm_al_qura` 9، `egyptian` 5، `north_america` 4، و`kuwait`/`qatar`/`turkey`/`dubai`/`karachi` مدخل واحد لكل). `madhab` إما `"Shafi"` (159) أو `"Hanafi"` (26) بحرف كبير أول. أسماء مكررة حرفيًا: «Saudi Arabia» (المدخل 138 بـ`cals = 'Umm al-Qura, Makkah'` والمدخل 181 بـ`'umm al qura'`؛ `params` واحد)، و«United Arab Emirates» (المدخل 171 بـ`umm_al_qura` والمدخل 183 بـ`dubai` = **تعارض حقيقي**). و«United States» (المدخل 182، `north_america`) تطابق «USA» (المدخل 174) بالحساب نفسه. «Karachi» (المدخل 184) مدينة لا دولة. أخطاء إملائية (`Belgiums`، `Trinidad And Tobago`، `Isle Of Man`) — **لا تُلمس هنا** (الإصلاح 06).

## ما كشفه تنفيذ الإصلاح 01 (يلزمك هنا)

- موضعا بناء المعاملات (`_buildPrayerState` و`_calculateSelectedDateManually`) يحددان الآن الطريقة أولًا، وينتهيان بـ`loadMadhabSelection();` ثم `..madhab = madhabFromSelection(state.isHanafi)`. **هذان السطران وكل ما بعدهما لا يتغيران في هذه المهمة.**
- الاختبارات الـ19 في `test/madhab_selection_test.dart` تمرّ عبر المسار الرئيسي (`hydratePrayerStateFromStorage`) بدولة `'Saudi Arabia'` وتتوقع `umm_al_qura`؛ يجب أن تبقى خضراء عبر المستودع **دون تعديلها**.
- في `prayer_times_serialization.dart:81` و`monthly_prayer_cache.dart:407` العبارة `orElse: () => CalculationMethod.other` — **هذه تسلسلٌ لاسم طريقة الكاش وليست مسار حساب؛ لا تلمسها.** وكذلك بذرة `test/iqama_times_test.dart:221`.

## القرارات (لا تُناقش)

1. يُضاف حقل `code` (رمز ISO alpha-2 بحروف كبيرة) لكل دولة بالجدول أدناه.
2. **يُحذف مدخلان حرفيان بنفس الحساب تمامًا:** «Saudi Arabia» الثاني (بـ`cals = 'umm al qura'`) و«United States» (لأن «USA» يحمل الحساب نفسه والعنوان الأفضل). ← 183 مدخلًا.
3. تعارض «United Arab Emirates» **يبقى كما هو**: أول مطابقة تفوز (`umm_al_qura` = السلوك الحالي)، ويُحال إلى الإصلاح 06.
4. «Karachi» تبقى مدخلة بالاسم فقط **بلا** `code`.
5. **لا تغيير في أي قيمة `cals`/`params`/`madhab` ولا في نص أي `country`.**
6. **المذهب يُقرأ ويُخزَّن في المستودع لكن لا يُطبَّق هنا** — تطبيقه في الإصلاح 03.
7. الاحتياطي عند عدم معرفة الدولة = `CalculationMethod.muslim_world_league` (فجر 18°/عشاء 17°)، ولا يبقى أي `CalculationMethod.other.getParameters()` في مسارات الحساب.

## تعديلات بعد التنفيذ الأول (حكم المنسّق على مخاوف المنفّذ — 2026-12-04)

**ع-1. يُعاد مدخل «United States» (يعكس القرار 2 جزئيًا).** حذفه يُرجع من اختاره يدويًا (قيمة مخزَّنة `PRAYER_CALCULATION_COUNTRY = 'United States'`) إلى الاحتياطي بدل `north_america`. يُعاد المدخل **بقيمه الأصلية** (`cals = 'north america'`، `params = 'north_america'`، `madhab = 'Shafi'`) في موضعه الأصلي (بعد «Saudi Arabia» الثاني وقبل مدخل «United Arab Emirates» الثاني) وبـ`code = 'US'`. تصبح المداخل **184**، والرمزان المكرران `AE` و`US` (أول مطابقة تفوز: `byCode('US')` ← مدخل «USA»)، و`byName('United States')` ← `north_america`، وقائمة الدول **183 اسمًا كما هي اليوم**. وتنظيف التكرارات كلها يكون في الإصلاح 06.

**ع-2. فحص طريقة الحساب في صلاحية الكاش (نُقل من الإصلاح 03 لضرورته هنا).** كاشٌ قديم حُسب بـ`other` (الفجر وقت الشروق) يُعدّ «صالحًا» اليوم لأن الفحص لا ينظر إلى الطريقة، فيبقى المصاب على أوقاته الخاطئة حتى يُبطل الكاش سببٌ آخر. المطلوب:
- في `MonthlyPrayerCache` دالة متزامنة `static CountryDefaults currentCalculationDefaults()`: الوضع التلقائي ← `CountryDefaultsRepository.byName(الاسم المخزَّن في CURRENT_LOCATION)`؛ واليدوي ← `byName(PRAYER_CALCULATION_COUNTRY ?? 'Saudi Arabia')` (الافتراض نفسه المعتمد في `getShared` و`_settingsSnapshot`: المفتاح لا يُكتب إلا عند انتقاء دولة)؛ وإلا `CountryDefaultsRepository.fallback`. (رمز الدولة يُضاف إليها في الإصلاح 03.)
- في `_areParamsValid`: بعد فحصي المذهب والقاعدة، **إن كان المستودع محمَّلًا** قارن زوايا الكاش (`fajrAngle` و`ishaAngle` و`ishaInterval`) بزوايا `currentCalculationDefaults().method.getParameters()`؛ وإن اختلفت فغير صالح. إن لم يكن المستودع محمَّلًا فلا فحص للطريقة (لا أساس للحكم).
- في `AdhanState.fromJson`: الفحص نفسه على `restoredParams` بالشرط نفسه؛ المخالفة ← `false` (كاشٌ مرفوض يُعاد حسابه).
- لضمان التحميل قبل أي فحص: `CountryDefaultsRepository.load();` (غير منتظرة) أول سطر في `AdhanController.onInit`، و`await CountryDefaultsRepository.load();` أول سطر قابل للانتظار في `initializeStoredAdhan` و`_tryUseCachedData`.
- **ع-5 (حكم بعد عائق مقيس):** تسعة اختبارات في `test/madhab_selection_test.dart` (صلاحية الكاش الشهري ×3، تسلسل `AdhanState` ×3، الكاش اليومي ×3) تزرع كاشًا بمعاملات أم القرى **بلا موقع مخزَّن**، فيُرفض كاشها بالقاعدة الجديدة (المتوقع = الاحتياطي). القاعدة تبقى حرفيًا — «بلا دولة مخزَّنة» حالة المصابين الحقيقيين لا ركن نادر — ويُرفع الحظر عن الملف لهذه البذرات فقط: يُزرع `CURRENT_LOCATION` بالإحداثيات نفسها وبـ`country: 'Saudi Arabia'` قبل بذر الكاش، أو تُبدَّل طريقة معاملات البذرة إلى رابطة العالم مع إبقاء المذهب المختبر إن أثار زرعُ الموقع أثرًا جانبيًا. لا يُمسّ توقعٌ ولا اسم اختبار. وإن فشل اختبار قائم آخر لأنه يزرع كاشًا بمعاملات `other` فبدّل بذرته إلى طريقة حقيقية واذكره.
- زاوية مسجَّلة بلا معالجة (تُعالج في 04): كاش يومي قديم يحمل `selectedCountry` مختلفًا والمفتاح غائب — يُعاد حسابه عند كل إقلاع.

**ع-3. مسار خطأ قائمة الدول يعود كما كان.** فشل قراءة الأصل كان يُظهر نصّ `failedToLoadCountries`؛ وبعد المستودع صارت القائمة فارغة بلا تفسير. في `getCountryList`: بعد `await CountryDefaultsRepository.load();` إن كان `!CountryDefaultsRepository.isLoaded` فارمِ `StateError('country defaults asset unavailable')`.

**ع-4. إعادة المحاولة بعد فشل التحميل.** فشل `load()` (أصل غائب) أو `loadFromString` (نص فاسد) لا يُثبَّت: يُصفَّر المستقبل المحفوظ بحيث يحاول النداء التالي من جديد (سلوك الكود القديم: كل طلب قراءة مستقل). بعد فشل `loadFromString` قد يقرأ النداءُ التالي الأصلَ الحقيقي.

**اختبارات جولة الإصلاح (تُضاف إلى `test/country_defaults_repository_test.dart`):**
- ر1: `all.length == 184`؛ الرمزان المكرران `AE` و`US`؛ `byName('United States')` ← `north_america`؛ `byCode('US')` ← مدخل «USA» (اسمه `'USA'`)؛ قائمة `getCountryList()` 183 اسمًا وتساوي قائمة الكود القديم عنصرًا بعنصر (احسبها من `snap-02` بالطريقة نفسها: أسماء فريدة مرتبة بـ`toLowerCase()`).
- ر2: كاش شهري بمعاملات `other` لموقع مخزَّن دولته `'غير معروف'` ← `isMonthlyDataValid == false`؛ وبمعاملات رابطة العالم ← `true`.
- ر3: كاش يومي (JSON) طريقته `other` ← `fromJson` تعيد `false` حين المستودع محمَّل، و`true` حين غير محمَّل (بعد `reset()`).
- ر4: `initializeStoredAdhan` (بهيكل `location_services_disabled_startup_test.dart`، متصل، الموقع نشط) مع كاش شهري قديم بمعاملات `other` «صالح بالقاعدة القديمة» ← بعد النداء `state.params.method == CalculationMethod.muslim_world_league` والكاش الشهري صار بزوايا رابطة العالم.
- ر5: مدخل محقون بـ`params` غير معروف ← كاش بزوايا رابطة العالم صالح له.
- ر6: بعد فشل `load()` (اعتراض الأصل كما في اختبارك) وزوال الاعتراض ← `await load()` ينجح و`isLoaded == true`.
- ر7: `getCountryList()` حين يفشل تحميل الأصل ترمي `StateError`.

**توقع الأحمر:** ر1 و ر2 و ر4 و ر6 و ر7 حمراء قبل التعديلات؛ ر3 و ر5 حسب موضعك.

## التصميم — التغييرات المطلوبة

**أ. نموذج** — `lib/presentation/prayers/domain/country_defaults.dart` (ملف مستقل بوسائطه):
```dart
import 'package:adhan/adhan.dart';

/// افتراضات دولة من ملف madhabV2.json: طريقة الحساب ومذهب العصر.
class CountryDefaults {
  const CountryDefaults({
    required this.code,
    required this.name,
    required this.method,
    required this.methodLabel,
    required this.madhab,
  });

  /// رمز ISO-3166-1 alpha-2 بحروف كبيرة ('YE')؛ '' لمدخلة بلا رمز (Karachi).
  final String code;
  /// الاسم الإنجليزي كما في الملف — مفتاح البحث القديم.
  final String name;
  final CalculationMethod method;
  /// حقل cals — للعرض فقط.
  final String methodLabel;
  final Madhab madhab;
}
```

**ب. مستودع** — `lib/presentation/prayers/data/country_defaults/country_defaults_repository.dart` — **ملف مستقل بوسائطه وليس `part`** (لأن `cites.dart` سيستورده). وسائطه: `dart:convert`، `dart:developer show log`، `package:adhan/adhan.dart`، `package:flutter/services.dart show rootBundle`.
```dart
class CountryDefaultsRepository {
  CountryDefaultsRepository._();
  static const String assetPath = 'assets/json/madhabV2.json';

  /// الاحتياطي حين لا تُعرف الدولة: رابطة العالم الإسلامي + شافعي.
  static final CountryDefaults fallback = CountryDefaults(
    code: '', name: '',
    method: CalculationMethod.muslim_world_league,
    methodLabel: 'Muslim World League',
    madhab: Madhab.shafi,
  );

  static bool get isLoaded;
  /// يُحمَّل مرة واحدة (idempotent) من rootBundle. آمن للاستدعاء المتكرر والمتزامن.
  static Future<void> load();
  /// يحلّل نصًا محقونًا (اختبارات). يطمس ما قبله.
  static void loadFromString(String jsonString);
  /// يعيد الحالة قبل التحميل (اختبارات).
  static void reset();

  /// البحث بالرمز أولًا ثم بالاسم المطبَّع؛ null إن لم يوجد.
  static Future<CountryDefaults?> lookup({String code = '', String name = ''});
  static CountryDefaults? byCode(String code); // trim + toUpperCase
  static CountryDefaults? byName(String name); // trim + toLowerCase
  /// كل المداخل بترتيب الملف.
  static List<CountryDefaults> get all;
}
```
**قواعد السلوك:**
- `load()` تُنفَّذ مرة واحدة فقط؛ الاستدعاء المتزامن (عند الإقلاع يستدعيها `_buildPrayerState` و`getCountryList` معًا) لا يحلّل الملف مرتين ولا يرمي.
- `loadFromString` تستبدل ما قبلها وتجعل `isLoaded == true` (ولو كانت القائمة فارغة).
- **التحليل الفاشل لا يرمي أبدًا** (نص ليس JSON، أو عنصر ليس خريطة): يُسجَّل تحذيرًا، تُفرَّغ القائمة، وتبقى `isLoaded == false`. عندئذٍ `lookup` تعيد `null` فيقع المنادي على الاحتياطي. (غياب الأصل في `load()` يعامل المعاملة نفسها.)
- `lookup` تحمّل عند الحاجة إن لم يكن محمَّلًا (ولا نداء لها في `main.dart`).
- التحليل: `code` غائب/فارغ ← `''`. `params` غير معروف في `CalculationMethod.values` بالاسم ← `fallback.method` مع `log` تحذيري (لا `other` أبدًا). `madhab`: `'hanafi'` (بغضّ النظر عن حالة الأحرف) ← حنفي، وإلا شافعي. رمز مكرر: أول مدخل يفوز (موثَّق في تعليق). `all` للقراءة فقط.

**ج. جرد كامل لمواضع القراءة (قِيس بـgrep قبل كتابة هذا الموجز — عالِج كل سطر):**

| الموضع الحالي | المطلوب |
|---|---|
| `location_extension.dart` كاملًا (السطور 4، 36، 39) | حذف الملف وسطر `part` الخاص به في `prayers.dart` |
| `adhan_controller.dart:212-226` (بداية `_buildPrayerState`) | الاستبدال في البند 1 |
| `adhan_controller.dart:222-224` و`:253-263` (`_readMonthlyCachedParams`) | حذف الدالة نهائيًا (لا مرجع لها غير الموضعين) |
| `adhan_controller.dart:808-822` (`_calculateSelectedDateManually`) | الاستبدال نفسه بالحرف |
| `adhan_controller.dart:593-602` (`getCountryList`) | المصدر المستودع (البند 3) |
| `city_prayer_times_service.dart:189-193` (`_resolveParams`) | `lookup(name:)` ثم `?? fallback` داخل `try/catch` القائم |

1. `adhan_controller.dart` — `_buildPrayerState`: استبدل **فقط** السطور 212-226 بهذا، ولا شيئًا بعدها:
   ```dart
   final defaults = await CountryDefaultsRepository.lookup(
     name: state.autoCalculationMethod.value
         ? country
         : state.selectedCountry.value,
   );
   state.params = (defaults ?? CountryDefaultsRepository.fallback)
       .method
       .getParameters();
   ```
2. `adhan_controller.dart` — `_calculateSelectedDateManually`: الاستبدال نفسه (في الوضع التلقائي الاسم هو `Location.instance.country`، وفي اليدوي `state.selectedCountry.value`).
3. `adhan_controller.dart` — `getCountryList`: المصدر يصبح المستودع (`await CountryDefaultsRepository.load();` ثم الأسماء من `all`) **مع الإبقاء على السلوك الحالي حرفيًا**: أسماء فريدة (`Set` — الإمارات مرتين في الملف ومرة واحدة في القائمة)، مقصوصة الفراغات، بلا فراغات، مرتبة بـ`toLowerCase()`، ونوع الإرجاع `Future<List<String>>` (يستدعيه `pick_calculation_method.dart:11`). القائمة الناتجة اليوم 182 اسمًا، ويجب أن تساوي الجديدةُ القديمةَ عنصرًا بعنصر.
4. `city_prayer_times_service.dart` — `_resolveParams`: `lookup(name: countryName)` ثم `?? fallback` ثم `.method.getParameters()`؛ وعند الاستثناء `fallback`. أضف الاستيرادين في `cites.dart`.
5. **حذف** `location_extension.dart` وسطر `part` الخاص به في `prayers.dart`، وإضافة `import 'data/country_defaults/country_defaults_repository.dart';` و`import 'domain/country_defaults.dart';` إلى `prayers.dart` (في موضعهما الأبجدي بين استيرادات `data/` و`domain/`).
6. لا تضف نداءً لـ`load()` في `main.dart` (النداءات غير المتزامنة تحمّله عند الحاجة).

## الاختبارات (TDD إلزامي) — `test/country_defaults_repository_test.dart` جديد

**الهيكل:** كما في `test/madhab_selection_test.dart` (انسخ هيكل تهيئته: `TestWidgetsFlutterBinding`، محاكاة قناة `path_provider`، `GetStorage.init()` + `erase()`، `_TestGeneralController` و`_TestAdhanController`، `ServicesLocator.registerConnectionService`، `Get.reset()` في tearDown، و`tz.initializeTimeZones()` و`initializeDateFormatting()` حيث يمرّ المسار بـ`initTimes`). الأصول تعمل في `flutter test` عبر `rootBundle`.

**تنبيه على الحالة الساكنة:** داخل الملف الواحد حالتها مشتركة بين الاختبارات؛ فبعد أي `loadFromString` وقبل اختبار يعتمد الملف الحقيقي استدعِ `CountryDefaultsRepository.reset()` ثم `load()`. رتّب الملف: مجموعة الملف الحقيقي أولًا ثم المحقون.

**حالات المستودع (على الملف الحقيقي عبر `load()`، وعلى نصوص محقونة للحالات الخاطئة):**
1. `all.length == 183`؛ كل مدخل له `code` من حرفين بحروف كبيرة **إلا «Karachi»** (`''`). والنداء المتزامن (`reset()` ثم `load()` مرتين دون انتظار) لا يرمي ويعطي 183.
2. الرموز فريدة **باستثناء** `'AE'` (مرتين — موثَّق).
3. `byCode('YE')` ← `umm_al_qura`، `Madhab.shafi`، `methodLabel == 'Umm al-Qura, Makkah'`؛ `byCode('ly')` (صغيرة) ← `egyptian`؛ `byCode('TR')` ← `turkey`.
4. `byName(' libya ')` ← `egyptian` (تطبيع)؛ `byName('USA')` ← `north_america`؛ `byName('Karachi')` ← `karachi`.
5. `byCode('ZZ')` و`byName('غير معروف')` و`byName('United States')` ← `null`.
6. أول مطابقة تفوز: `byCode('AE').method == CalculationMethod.umm_al_qura` و`methodLabel == 'Umm al-Qura, Makkah'`.
7. لا مدخل يعطي `CalculationMethod.other`؛ وكل `params` في الملف اسم طريقة معروفة في adhan.
8. `fallback.method.getParameters().fajrAngle == 18.0` و`ishaAngle == 17.0` (وليس 0).
9. نص محقون فيه `params` غير معروف ← `fallback.method`؛ `madhab: 'HANAFI'` ← حنفي؛ مدخل بلا `code` ← `''`.
10. `loadFromString('{{{')` لا يرمي: `isLoaded == false` و`all` فارغة و`byName('Yemen')` ← `null`.

**حالات التكامل (بذر `CURRENT_LOCATION` مكة ثم `AdhanController.instance.hydratePrayerStateFromStorage()`)، والوضع التلقائي مفعّل:**
11. دولة غير معروفة نصًّا (`'country': 'غير معروف'`) ← `state.params.method == CalculationMethod.muslim_world_league` و`fajrAngle == 18.0` (كان `other` أو كاشًا قديمًا).
12. `'country': 'Saudi Arabia'` ← `umm_al_qura` و`params.method == CalculationMethod.umm_al_qura`.
13. خدمة المدن: مدينة بـ`countryRaw: 'غير معروف'` و`getForCity(city, timeZoneId: 'Asia/Riyadh')` ← `params.method == muslim_world_league` و`fajrAngle == 18.0`.
14. `AdhanController.instance.getCountryList()`: 182 اسمًا، بلا تكرار، مرتبة بـ`toLowerCase()`، ومجموعتها تساوي `(await CountryDefaultsRepository.load(), CountryDefaultsRepository.all).map((d) => d.name).toSet()`.
15. لا يبقى في `lib/` أي مرجع لـ`getCalculationParameters(` ولا `getCalculationParametersFromJson` ولا `CalculationMethod.other.getParameters()` ولا `_readMonthlyCachedParams` ولا `location_extension` في مسارات الحساب (تحقّق بـgrep واذكر أمره ومخرجاته في التقرير).

**توقع الأحمر:** الحالات 1-15 تفشل أو لا تُترجم قبل التنفيذ.

## جدول الرموز (الاسم كما في الملف ← الرمز)

Afghanistan AF · Albania AL · Algeria DZ · Angola AO · Anguilla AI · Antigua and Barbuda AG · Argentina AR · Armenia AM · Aruba AW · Australia AU · Austria AT · Azerbaijan AZ · Bahamas BS · Bahrain BH · Bangladesh BD · Barbados BB · Belarus BY · Belgiums BE · Belize BZ · Benin BJ · Bhutan BT · Bolivia BO · Bosnia-Herzegovina BA · Botswana BW · Brazil BR · British Virgin Islands VG · Bulgaria BG · Burkina Faso BF · Burundi BI · Cambodia KH · Cameroon CM · Canada CA · Cayman Islands KY · Central African Republic CF · Chad TD · Chile CL · China CN · Colombia CO · Congo CG · Costa Rica CR · Croatia HR · Cuba CU · Cyprus CY · Czech Republic CZ · Democratic Republic Congo CD · Denmark DK · Djibouti DJ · Dominica DM · Dominican Republic DO · Ecuador EC · Egypt EG · El Salvador SV · Equatorial Guinea GQ · Eritrea ER · Estonia EE · Ethiopia ET · Falkland Islands FK · Fiji FJ · Finland FI · France FR · French Guiana GF · Gabon GA · Gambia GM · Georgia GE · Germany DE · Ghana GH · Gibraltar GI · Greece GR · Grenada GD · Guatemala GT · Guinea GN · Guinea Bissau GW · Guyana GY · Haiti HT · Honduras HN · Hong Kong HK · Hungary HU · India IN · Indonesia ID · Iran IR · Iraq IQ · Ireland IE · Isle Of Man IM · Italy IT · Jamaica JM · Japan JP · Jordan JO · Kazakhstan KZ · Kenya KE · Kosovo XK · Kuwait KW · Kyrgyzstan KG · Latvia LV · Lebanon LB · Liberia LR · Libya LY · Lithuania LT · Luxembourg LU · Madagascar MG · Malawi MW · Malaysia MY · Maldives MV · Malta MT · Martinique MQ · Mauritania MR · Mauritius MU · Mexico MX · Moldova MD · Monaco MC · Montserrat MS · Morocco MA · Mozambique MZ · Myanmar MM · Namibia NA · Nepal NP · Netherlands NL · New Zealand NZ · Nicaragua NI · Niger NE · Nigeria NG · North Korea KP · Norway NO · Oman OM · Pakistan PK · Panama PA · Papua New Guinea PG · Paraguay PY · Peru PE · Philippines PH · Poland PL · Portugal PT · Puerto Rico PR · Qatar QA · Romania RO · Russia RU · Rwanda RW · Saint Lucia LC · Saint Vincent and the Grenadines VC · Saudi Arabia SA · Senegal SN · Seychelles SC · Sierra Leone SL · Singapore SG · Slovakia SK · Slovenia SI · Solomon Islands SB · Somalia SO · South Africa ZA · South Korea KR · South Sudan SS · Spain ES · Sri Lanka LK · Sudan SD · Suriname SR · Swaziland SZ · Sweden SE · Switzerland CH · Syria SY · Taiwan TW · Tajikistan TJ · Tanzania TZ · Thailand TH · Togo TG · Trinidad And Tobago TT · Tunisia TN · Turkey TR · Turkmenistan TM · Turks Caicos Islands TC · Uganda UG · United Kingdom GB · Ukraine UA · United Arab Emirates AE (المدخلان كلاهما) · United States Virgin Islands VI · Uruguay UY · USA US · Uzbekistan UZ · Venezuela VE · Vietnam VN · Yemen YE · Zambia ZM · Zimbabwe ZW · Karachi (بلا رمز)

**طريقة تعديل الملف:** استخدم سكربتًا مؤقتًا **خارج المستودع** (`/Users/hawazenmahmood/.cache/aqim-sdd/add_codes.dart`، بلا حزم، يعمل بـ`dart /Users/hawazenmahmood/.cache/aqim-sdd/add_codes.dart`): يقرأ الأصل ويكتب الناتج إلى `/Users/hawazenmahmood/.cache/aqim-sdd/madhabV2.new.json` (**لا يكتب فوق الأصل**). مواصفات الناتج: مصفوفة عناصرها خرائط بترتيب الحقول `country, code, cals, params, madhab`، بمسافات بادئة من مسافتين كالأصل (`jsonEncode` مع `indent: '  '` يطابق تنسيقه)، وترميز UTF-8 بلا تهريب للمحارف غير اللاتينية، ونهاية الملف (سطر جديد أو لا) كالأصل. يحذف المدخلين بمطابقة (الاسم + قيمة `cals`): («Saudi Arabia» + `umm al qura`) و(«United States» + `north america`). يتحقق قبل الكتابة: 183 مدخلًا، والمحذوفان هما بالضبط المذكوران، ولكل مدخل محفوظ أن `country/cals/params/madhab` مطابقة للأصل حرفيًا وبالترتيب نفسه. بعدها انسخ الناتج فوق `assets/json/madhabV2.json` ثم احذف السكربت والناتج. لا تغيّر شيئًا آخر في الملف.

## قيود خاصة بهذه المهمة

- لا تُطبّق المذهب من الملف على الحساب (الإصلاح 03).
- لا تغيّر ترتيب المداخل ولا أي قيمة سوى إضافة `code` وحذف المدخلين.
- لا تلمس كود الإصلاح 01 ولا `test/madhab_selection_test.dart`.
- لا تلمس `lib/presentation/qibla/**` ولا `qibla.dart`.
- `dart format` على الملفات الجديدة فقط. لا تُمرّره على ملفات غير منسّقة في الأصل (`city_prayer_times_service.dart` و`monthly_prayer_cache.dart` و`prayer_times_serialization.dart`) — اكتب أسطرك بأسلوب الملف؛ وعلى الملفات المعدَّلة الأخرى فقط إن كانت منسّقة في HEAD.
- أوامر `flutter test` بلا أنابيب: وجّه المخرجات إلى ملف وتحقق من `$?`.

## التحقق النهائي

1. `flutter test test/country_defaults_repository_test.dart` — كل الحالات خضراء.
2. `flutter test test/madhab_selection_test.dart test/monthly_prayer_cache_regression_test.dart test/location_services_disabled_startup_test.dart test/iqama_times_test.dart` — بلا إخفاق جديد.
3. المجموعة الكاملة بـ`--reporter json` — **خط الأساس الحالي: 165 ناجحًا / 2 إخفاقة** (`macos_widget_monthly_data_test` 1، `our_apps_screen_back_button_test` 1)؛ لا إخفاق جديد.
4. `flutter analyze` — **91 مسألة** كخط أساس؛ لا مسألة جديدة.
5. `grep -rn "other.getParameters\|getCalculationParameters\|madhabV2\|_readMonthlyCachedParams\|location_extension" lib` — لا يبقى إلا `assetPath` في المستودع.

## خارج النطاق (خطط لاحقة)

تمرير رمز الدولة من مسارات الموقع وتطبيق المذهب الافتراضي (03)، ترجمة الأسماء (04)، تدقيق القيم الدينية والتعارضات (06).

## صيغة التقرير

اكتب التقرير الكامل في `/Users/hawazenmahmood/.cache/aqim-sdd/task-02-report.md` (ما نُفِّذ، أدلة TDD بالأوامر والمخرجات، الملفات المتغيرة، نتيجة التحقق بكل بنوده بالأرقام، مراجعة ذاتية، مخاوف)، ثم أعد في ردّك **15 سطرًا كحد أقصى**: الحالة (DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT)، سطر النتائج قبل/بعد، الملفات، المخاوف، مسار التقرير. **لا commit ولا push.**
