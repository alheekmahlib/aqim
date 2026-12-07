# الإصلاح 03 — رمز الدولة في كل المسارات + المذهب الافتراضي للدولة (موجز تنفيذ بمرحلتين)

**الدور:** وكيل منفّذ لكل مرحلة (ثم وكيل مراجعة مستقل). **الأولوية:** حرجة. **الاعتمادات:** الإصلاحان 01 و02 منفَّذان: `madhabFromSelection` و`loadMadhabSelection()` في `prayers/domain/madhab_selection.dart` و`AdhanController`؛ والمستودع `CountryDefaultsRepository` (`lookup({code, name})` و`byCode`/`byName` متزامنتان بعد التحميل، و`fallback`، و`load()`) في `lib/presentation/prayers/data/country_defaults/`؛ وفحص زوايا طريقة الحساب في صلاحية الكاش عبر `MonthlyPrayerCache.currentCalculationDefaults()` (نُفِّذ في 02).
**المرجع الأعلى:** `docs/plans/2026-12-04-fixes-00-master.md` — اقرأ «قواعد عابرة لكل المهام» فيه أولًا؛ فهي ملزمة لك حرفيًا.

## كيف تُنفَّذ

مرحلتان متتاليتان؛ لكل مرحلة وكيلها ومراجعتها ولقطتها، ولا تبدأ المرحلة ب قبل اعتماد المرحلة أ. في هذا الإطلاق تُنفَّذ **مرحلة واحدة فقط** (يحددها المنسّق في ندائه). الحقائق الكاملة بأسطرها (أُعيد جمعها من الكود الحالي بعد 02 في 2026-12-05) في `/Users/hawazenmahmood/.cache/aqim-sdd/task-03-facts.md`؛ وحقائق المرحلة ب (جُمعت بعد تنفيذ المرحلة أ) في `/Users/hawazenmahmood/.cache/aqim-sdd/task-03b-facts.md` — اقرأها فهي مكمّلة لهذا الموجز.

## الهدف

- **أ.** يعرف التطبيق **رمز ISO** لدولة الموقع في كل مسار (الموقع التلقائي، الخريطة، اختيار مدينة من البحث، الخلفية، المدن المحفوظة) ويحسب به، فلا يتوقف اختيار طريقة الحساب على نصّ الاسم. والانتقال من الإصدار القديم يتم للمستخدم بلا تدخل منه.
- **ب.** من لم يختر مذهبًا يدويًا يُحسَب بمذهب دولته من الملف، وواجهته وكاشه وجميع مسارات الحساب تعرضه وتحترمه.

## السبب الجذري (حقائق مقيسة 2026-12-04 على شجرة العمل)

**1. لغة `country` تختلف باختلاف المسار:**

| المسار | ما يُكتب في `country` | الموضع |
|---|---|---|
| الموقع التلقائي (GPS/HMS وسطح المكتب) والخلفية | الإنجليزية (Nominatim بـ`en`) | `lib/core/services/location/location_helper.dart:188-199` (`_reverseGeocode`)، `lib/core/services/prayer_background_manager.dart:46-71` |
| اختيار الموقع من الخريطة أو مدينة من البحث | **لغة التطبيق** أو الحرف `'غير معروف'` | `lib/core/services/location/huawei_location_helper.dart:336-386` (`setManualLocation`، السطران 363-367) |
| الحركة في الخلفية | `''` (يفرَّغ الاسمان) | `location.dart:17-34` (`updateCoordinates`) |

**2. لا رمز دولة في أي مكان:** خريطة `CURRENT_LOCATION` تحمل `latitude, longitude, city, country, timestamp` فقط (`location.dart:49-55`)؛ خدمة الترميز العكسي تُخرج `city` و`country` فقط ولا تقرأ `address.country_code` (`nominatim_reverse_geocoding_service.dart:74-78`)؛ كاشها `NOMINATIM_REVERSE_CACHE_V1` بلا رمز. الرمز الوحيد الموجود في الشيفرة (`'countryCode'` من بحث Nominatim في `huawei_location_helper.dart:275-284`) بلا مستهلك.

**3. كل كتّاب `CURRENT_LOCATION` (خمسة، يجب أن يعرفها المنفّذ):** `Location.updateLocation` (`location.dart:38-59`، يستبدل الخريطة كاملة)، و`Location.updateCoordinates` (`:17-34`)، و`LocationHelper.getPositionDetails` (`location_helper.dart:166`)، و`LocationHelper._reverseGeocode` (`:194`)، و`HuaweiLocationHelper.setManualLocation` (`huawei_location_helper.dart:370`)، و`PrayerBackgroundManager.checkAndUpdatePrayerTimes` (`prayer_background_manager.dart:61`). (و`set currentLocation` في `location_helper.dart:269-275` بلا مستدعٍ — لا يُلمس.)

**4. طلب الترميز العكسي لمسار الخريطة بلا مهلة ولا `addressdetails`** (`huawei_location_helper.dart:389-437`).

**5. كشف تغيّر الدولة نصي بين لغات مختلطة** (`lib/presentation/controllers/general/general_controller.dart:298` و`:339-341`).

**6. المذهب:** مفتاح `SHAFI` لا يُحذف أبدًا والكاتب الإنتاجي الوحيد له `hanafiOnTap` (`adhan_ui.dart:6-12`) يكتب `true` و`false` معًا؛ فغيبه = لم يختر. كل قراءته اليوم يعامل الغياب كـ`false` (شافعي): `loadMadhabSelection`، و`monthly_prayer_cache.dart:178-196` (`_areParamsValid`)، و`prayer_times_serialization.dart:99-111` (`fromJson`). وعمود `madhab` في الملف لا يُطبَّق في أي موضع. و`_loadFromMonthlyCache` في `AdhanController` لا يزامن علم الواجهة مع ما حُمِّل.

**7. فحص طريقة الحساب في صلاحية الكاش نُفِّذ في 02 بالاسم فقط** (يبقى أعمى عن الرمز حتى تربطه المرحلة أ)، والفرع غير المتصل في `initializeStoredAdhan` يحمّل الكاش الشهري بلا أي فحص (تعليقه صريح بذلك).

## القرارات (لا تُناقش)

1. **«اختيار يدوي للمذهب» = وجود مفتاح `SHAFI` في التخزين** (قيمته `true`/`false`). لا مفتاح جديد.
2. المذهب الافتراضي يتبع **دولة الموقع** (رمزها ثم اسمها)؛ فإن لم تُعرف والمستخدم اختار دولةً للطريقة يدويًا (التحديد التلقائي معطّل) فمن دولته المختارة؛ وإلا الشافعي.
3. اسم الدولة المخزَّن يبقى كما هو (بلغة التطبيق في مسار الخريطة): **الرمز مصدر الحساب**، والاسم للعرض وللترحيل.
4. **بلا رفع لإصدار كاش Nominatim العكسي:** السجل القديم بلا رمز يُقرأ برمز فارغ، ويُحلّ الرمز من الاسم أو بترميز عكسي. (رفع الإصدار يُسقط كاش العمل دون اتصال.)
5. **ترحيل المواقع القديمة** (اسمها بلغة التطبيق أو `'غير معروف'`): ترميز عكسي واحد **غير حاجب** بعد أول عرض للمواقيت؛ لا يُنفَّذ دون اتصال.
6. عند الحركة في الخلفية يُفرَّغ الاسمان كما اليوم **ويبقى آخر رمز معروف** حتى يحدّثه الترميز العكسي اللاحق.
7. لا جديد في الواجهة ولا نصوص ترجمة جديدة؛ مفتاحا «شافعي/حنفي» كما هما.
8. `AppConstants.COUNTRY_CODE` (`'country_code'`) هو منطقة لغة الواجهة — **يُحظر استعماله** لرمز دولة الموقع.

---

## المرحلة أ — رمز الدولة عبر كل المسارات

> **حامل من مراجعة الإصلاح 02 (ملزم في هذه المرحلة):** م-1 (توحيد قارئ «الدولة الآن») في A9؛ م-2 (القاعدة 12) في «قيود خاصة بهذه المهمة»؛ ث-3 (مساعد الاحتياطي) في A11.
>
> **ملاءمة مع ملف الحقائق (2026-12-05):** كل مخالفة في قسم 0 من ملف الحقائق حُسمت في نص التصميم أدناه (A1 وA3-6 وA4 وA5 وA7 وA8 وA10) — فحيث يخالف نص التصميم ملفَ الحقائق فهو الملزم.

### التصميم

**A1. نموذج الموقع** — `lib/core/services/location/location.dart` (جزء من `locations.dart`):
- `static const String countryCodeKey = 'countryCode';` (مفتاح داخل خريطة الموقع، وليس مفتاح GetStorage) وحقل `String _countryCode = ''` و`String get countryCode`.
- `updateLocation` تُضاف إليها المعامل `String? countryCode`: `null` = لا معلومة جديدة فيبقى آخر رمز معروف؛ `''` = مسح صريح؛ غير ذلك يُقص ويُكبر. تُكتب `'countryCode'` في الخريطة.
- `restoreFromStorage` يقرأ `'countryCode'` (الخرائط القديمة بلا المفتاح ← `''`). **انتبه:** في الدالة `return;` مبكر (السطر 81 اليوم) عند تعذّر تحليل الإحداثيات — ضع قراءة الرمز عند قراءة الاسمين (69–70) قبل العائد المبكر كي يُستعاد للخرائط بلا إحداثيات صالحة. (كاتب سادس لمفتاح `CURRENT_LOCATION` غير المذكورة: `PrayerCacheManager.savePrayerData` (`prayer_cache_manager.dart:133-141`) دمجٌ يحفظ بقية المفاتيح — بلا تغيير.)
- دالة جديدة `void updateCountryCode(String code)`: تُقص وتُكبر؛ إن كانت فارغة أو مساوية للحالية فلا تفعل شيئًا؛ وإلا حدّثت الحقل وأعادت كتابة الخريطة المخزَّنة **مع حفظ بقية مفاتيحها**.
- `updateCoordinates`: بلا تغيير (يبقى الرمز بفضل قاعدة `null`).

**A2. الترميز العكسي** — `nominatim_reverse_geocoding_service.dart`: نوع الإرجاع يصبح `({String city, String country, String countryCode})`. استخرج التحويل إلى دالة نقية `@visibleForTesting static ({String city, String country, String countryCode}) parseReverseResponse(Map<String, dynamic> data)` (الرمز من `address['country_code']`: قصّ ثم أحرف كبيرة). الكاش يخزّن `'countryCode'`، والقراءة تعيد الرمز مقصوصًا مكبَّرًا أو `''` للسجلات القديمة. المستدعيان الأخريان (`adhan_getters.dart:30` و`prayers_of_cites_controller.dart:219`، للعرض) لا يتغيران.

**A3. الكتّاب والمستهلكون (عدّها بـgrep أولًا):**
1. `LocationHelper.getPositionDetails` (`location_helper.dart:166-170`): `countryCode: moved ? '' : null` (الحركة الكبيرة تفرّغ كما تفرّغ الاسمين).
2. `LocationHelper._reverseGeocode` و`PrayerBackgroundManager.checkAndUpdatePrayerTimes`: يمرّران `result.countryCode` إن كان غير فارغ، وإلا `null` (سجل قديم بلا رمز لا يمحو رمزًا صحيحًا).
3. `setManualLocation` (`huawei_location_helper.dart:362-374`): يقرأ `address['country_code']` (أحرف كبيرة) ويمرره؛ الاسم بلغة التطبيق يبقى كما هو.
4. `getAddressFromLatLng` (`:389-437`): أضف `'addressdetails': '1'` ومهلتين (اتصال واستلام 8 ثوانٍ). **لا تلمس السطرين 58-59 ولا 145-147 في هذا الملف ولا تنسخ محتواهما في أي مخرجات.**
5. `prayer_cache_manager.dart` (بجوار `getStoredCountry`): `static String getStoredCountryCode()` — من الخريطة المخزَّنة، مقصوصًا مكبَّرًا، أو `''`.
6. `_buildPrayerState` و`_calculateSelectedDateManually` في `AdhanController` (بأسماء الدوال؛ منطقهما مطابق اليوم — `:215-219` و`:800-804`): في الوضع التلقائي `lookup(code: PrayerCacheManager.getStoredCountryCode(), name: country)`؛ وفي اليدوي كما هو (اسم الدولة المختارة). ويُستعمل فيهما `CountryDefaultsRepository.parametersFor` (A11).

**A4. تعلّم الرمز من الاسم (بلا شبكة)** — في ملف جزء جديد `lib/presentation/prayers/controller/adhan/extensions/stored_country_code.dart` (أضف `part` في `prayers.dart`): دالة `Future<void> learnStoredCountryCode()` تُستدعى في `_buildPrayerState` و`_calculateSelectedDateManually` (الموضعان اللذان يستعلمان `lookup` بالاسم) بعد `lookup` في الوضع التلقائي: إن كان الرمز المخزَّن فارغًا والنتيجة ذات رمز غير فارغ ← `Location.instance.updateCountryCode(defaults.code)`.

**A5. ترحيل غير حاجب** — في الملف نفسه: `Future<void> resolveStoredCountryCodeInBackground()` في `extension` على `AdhanController`:
- تُستدعى **غيرَ منتظَرة** (`unawaited`) في نهاية `_finalizePrayerTimeInitialization`، وتُنتظر صراحةً في `prayer_background_manager.dart` داخل `checkAndUpdatePrayerTimes` **قبل فحص صلاحية الكاش** (بعد عوائده المبكرة عند «التحديد التلقائي معطّل» و«لا موقع مخزَّن») لا بعده: كي يرى الفحص الرمزَ الجديد فيعيد الحساب والجدولة في الاحتياج نفسه إن تغيّرت الطريقة. (`executeDailyTasks` ينادي `checkAndUpdatePrayerTimes` فلا يحتاج نداءً ثانيًا؛ والانتظار عند السطر 114 بعد `reschedulePrayers()` داخل فرع «الكاش غير صالح» لا يكفي.)
- الشروط: الرمز المخزَّن فارغ، وموقع مخزَّن موجود، و`ConnectionController.instance.isOnline`، ولا تنفيذًا مزدوجًا: إن كان ترحيل جارٍ فالنداء المتزامن **ينتظر المستقبل الجاري نفسه** (`Future<void>?` محفوظ بدل علم `bool`) ويعود بعده لا فورًا — ففحص الصلاحية الذي يليه يرى النتيجة. إن لم تتوفر بقية الشروط فتعود فورًا.
- الخطوات: `reverse` للإحداثيات المخزَّنة (اللغة الافتراضية) ← إن عاد رمز غير فارغ: `Location.instance.updateCountryCode(code)` ثم إعادة بناء: `initializeStoredAdhan(forceUpdate: true)` إن كان الموقع نشطًا (`GeneralController.instance.state.activeLocation.value`)، وإلا إعادة الحساب من المخزَّن (استخرج جسم `_hydrateFromStorage` دون فحص الجاهزية إلى دالة خاصة يعاد استعمالها). ثم `await PrayersNotificationsCtrl.instance.reschedulePrayers();` بعد إعادة البناء في الفرعين — وإلا بقيت إشعارات العصر بطريقة قديمة (الكاش المعاد بناؤه يبدو صالحًا فلا يمرّ مسار الخلفية بالجدولة). **حارس الاستجابة المتأخرة:** بعد `reverse` أعد قراءة الإحداثيات المخزَّنة؛ فإن تغيّرت منذ بدء الطلب فتجاهل النتيجة وسجّلها — فلا يُكتب رمز المكان القديم فوق رمز مكان جديد.
- كل الاستثناءات تُلتقط وتُسجَّل ولا ترمي.
- ثقب اختبار: `@visibleForTesting static bool enableBackgroundCountryCodeMigration = true;` في الصنف `AdhanController` نفسه (جوار `_prayerNotificationsBootstrapped`، ويُقرأ `AdhanController.enableBackgroundCountryCodeMigration`)؛ تطفئه الاختبارات إلا الاختبار المعني. **فحص العلم أول عبارة في الدالة، وجسمها كلّه داخل `try/catch`:** `ConnectionController.instance` يرمي `StateError` إن لم تُسجَّل خدمة الاتصال، وكثير من اختبارات المخزَّن القائمة لا تسجّلها.

**A6. كشف تغيّر الدولة** — دالة نقية أعلى المستوى في `location.dart`:
```dart
/// هل تغيّرت الدولة؟ الرمز أولًا؛ فإن كان الجديد غير معروف فبالاسم كما كان.
bool didCountryChange({
  required String previousName,
  required String previousCode,
  required String name,
  required String code,
}) {
  if (code.trim().isNotEmpty) return code.trim() != previousCode.trim();
  return name.isNotEmpty && name != previousName;
}
```
تُستعمل في `_activateLocation` (`general_controller.dart:298` و`:339-341`) مع تسجيل `previousCountryCode` بجانب `previousCountry`.

**A7. المدن المحفوظة:**
- `SavedCity` (`lib/presentation/prayers_of_cites/data/model/saved_city.dart`): حقل `final String countryCode` (افتراضي `''` في المُنشئ و`copyWith`)، يُكتب في `toJson` ويُقرأ في `fromJson` بـ`?? ''` (السجلات القديمة تبقى قابلة للقراءة).
- `addFromSearchResult` (`prayers_of_cites_controller.dart:37-75`): يقرأ `city['countryCode']` إن وُجد. إن كان `countryRaw` فارغًا: فإن عُرف الرمز وكان في المستودع فخذ الاسم الإنجليزي من `byCode(code).name` **بلا طلب شبكي**؛ وإلا فالطلب العكسي كما اليوم ويُؤخذ منه `country_code` أيضًا. (الرمز يوجد اليوم في نتائج Nominatim وحدها — `huawei_location_helper.dart:284`؛ نتائج HMS والمدن الاحتياطية بلا رمز فتبقى على مسارها الحالي، ويُرحَّل رمزها بالاسم في `load()`.)
- `load()` (`prayers_of_cites_controller.dart:22-35`): ترحيل بالقراءة — لكل مدينة قديمة بلا رمز: `byName(countryRaw)` فإن وُجد فانسخها برمزها، واكتب القائمة مرة واحدة إن تغيّر شيء. **ترتيب إلزامي:** `cities = _storage.readAll();` تبقى أول سطر وبلا انتظار قبلها (سلوك الدالة المتزامن لا يتبدل)، ثم `await CountryDefaultsRepository.load();` ثم الترحيل؛ فالمستدعي الوحيد (`onInit`) لا ينتظرها أصلًا. (`byName` متزامنة ولا تحمّل: بلا هذا الانتظار لا يُرحَّل شيء في الإقلاع البارد.)
- `city_prayer_times_service.dart` — `_resolveParams`: `lookup(code: city.countryCode, name: countryName)` ثم `?? fallback`.

**A8. حقل ميت:** يُحذف `calculationMethodString` (`adhan_state.dart:42`) وكتابته في `toJson` (`prayer_times_serialization.dart:35`) وقراءته في `fromJson` (`:134`). (المفاتيح القديمة في الكاش تُقرأ دون ضرر.)

**A9. صلاحية الكاش تعرف الرمز** — `MonthlyPrayerCache.currentCalculationDefaults()` (من 02): في الوضع التلقائي تصير `byCode(PrayerCacheManager.getStoredCountryCode()) ?? byName(الاسم المخزَّن)`؛ والوضع اليدوي كما هو. **ملزم (م-1 من مراجعة 02):** «الاسم المخزَّن» يُقرأ بالقارئ القائم `PrayerCacheManager.getStoredCountry()` لا بقراءة `CURRENT_LOCATION` يدويًا، والمنطق المشترك «أي دولة الآن (خامًا كما خُزِّن)» يُستخرج إلى مساعد خاص واحد في `MonthlyPrayerCache` (مثل `static String _currentCountryName()`: الوضع التلقائي ← `getStoredCountry()`، وإلا الدولة المختارة `?? 'Saudi Arabia'`) تستعمله `_settingsSnapshot` و`currentCalculationDefaults` معًا — فلا تبقى سياسة الدولة في نسختين تتعدين إحداهما في 03أ. لا يتغير معنى لقطة الإعدادات: تبقى قيمها الخام كما كانت (القارئ القائم يعيد الاسم نفسه أو `''`)؛ ولقطة الإعدادات `_settingsSnapshot` تقارن **اسم** الدولة الخام نصًّا (`:18-32` و`:124-130`) وتبقى كذلك — الرمز لا يدخل اللقطة. **وأضف إلى `matchesCurrentCalculation` مقارنة اسم الطريقة** (`params.method == expected.method`) إلى جانب الزوايا: فالزوايا وحدها لا تفرّق بين `muslim_world_league` و`turkey` (كلتاهما 18°/17°) وتختلفان بتعديلات دقيقة تبلغ 7 دقائق؛ والكاشان (الشهري واليومي) يحفظان `method` بالاسم.

**A10. ضمان تحميل المستودع قبل فحص الصلاحية** (مخاوف منفّذ 02، القسم 12): مواضع `isMonthlyDataValid` في `lib/` عشرة (ملف الحقائق يسردُها)؛ منها ما لا يضمن التحميل قبله، فتُعالَج هكذا: (1) `lib/core/services/prayer_background_manager.dart` — `await CountryDefaultsRepository.load();` في **أول** `checkAndUpdatePrayerTimes` (قبل عوائده المبكرة عند «التحديد التلقائي معطّل» و«لا موقع مخزَّن») وفي أول `executeDailyTasks`؛ (2) `lib/presentation/prayers/data/dashboard/adhan_dashboard_repository.dart` — في أول `load` بعد حارسها المبكر (64–66)؛ (3) `adhan_controller.dart` — في أول `updateMonthlyDataInBackground` و`cleanupOldData` إن كانت غير متزامنتين (وإلا فالتحميل غير المنتظَر). **بلا تغيير:** الـgetter المتزامن `isMonthlyDataAvailable` و`cacheStatistics` و`getStats()` سلسلة بلا مستهلك في `lib/` و`test/` (كود ميت؛ يُسجَّل للمراجعة النهائية)؛ والمواضع التي يسبقها `await load()` أصلًا (`initializeStoredAdhan` و`_tryUseCachedData`). اختبار: بعد `reset()` ثم نداء غير متزامن واحد إلى `checkAndUpdatePrayerTimes` (بلا موقع مخزَّن) يصير `CountryDefaultsRepository.isLoaded == true`.

**A11. مساعد موحَّد للاحتياطي (ث-3 من مراجعة 02):** يُضاف إلى `CountryDefaultsRepository`: `static CalculationParameters parametersFor({String code = '', String name = ''})` = `(lookup(code: code, name: name) ?? fallback).method.getParameters()`؛ ويُستعمل في المواضع الثلاثة التي تكرر التعبير نفسه اليوم (`adhan_controller.dart:220` و`:805` و`city_prayer_times_service.dart:192-196`). لا تغيير في السلوك — تمركز لسياسة الاحتياطي في مكان واحد. (`monthly_prayer_cache.dart:162` تبقى كما هي: تحتاج كائن الافتراضات لا معاملاته.)

### الاختبارات (TDD إلزامي) — `test/country_code_wiring_test.dart` جديد

**الهيكل:** كما في `test/madhab_selection_test.dart` و`test/location_services_disabled_startup_test.dart` (تهيئة GetStorage بمجلد مؤقت، تسجيل خدمة الاتصال والمتحكمات الاختبارية، `tz.initializeTimeZones()` حيث يلزم). ضبط الاتصال: `ConnectionController.instance.connectionStatus.value = ConnectivityStatus.wifi` (متصل) أو `ConnectivityStatus.offline`. الشبكة في `flutter test` محجوبة، فاستعمل كاش الترميز العكسي المزروع في `NOMINATIM_REVERSE_CACHE_V1` بالمفتاح `'$lat,$lon:en'`.

**تجهيزات إلزامية من ملف الحقائق:** (أ) `Location` مفرد على مستوى العملية ولا يُعاد ضبطه، فحقل الرمز الجديد قد يبقى من اختبار سابق — ابدأ كل اختبار حساس للرمز بـ`Location.instance.restoreFromStorage()` من خريطة مزروعة (خريطة بلا `countryCode` تُعيده `''`). (ب) تسجيل خدمة الاتصال على النمط الجاهز في `country_defaults_repository_test.dart:831-848`: قناتا connectivity محاكاتان + `ServicesLocator.registerConnectionService(...)` ثم `Future.delayed(Duration.zero)` مرتين، ثم ضبط الحالة يدويًا. (ج) أطفئ علم الثقب `AdhanController.enableBackgroundCountryCodeMigration = false` في `setUp` لكل ملف قائم يمرّ بـ`_finalizePrayerTimeInitialization` — وهي الأربعة: `test/madhab_selection_test.dart` و`test/country_defaults_repository_test.dart` و`test/location_services_disabled_startup_test.dart` و`test/macos_widget_monthly_data_test.dart` — وفي ملف الاختبار الجديد إلا الاختبارين 12 و14؛ فبدونه يطلق كل اختبار قائم ترحيلًا غير منتظَر (يرمي `StateError` بلا خدمة اتصال، أو يحاول طلب شبكة).

**نقية (بلا تخزين):**
1. `parseReverseResponse`: `{address: {city: 'Sanaa', country: 'Yemen', country_code: 'ye'}}` ← `('Sanaa', 'Yemen', 'YE')`؛ بلا `country_code` ← `''`؛ بلا `address` ← `('Unknown', 'Unknown', '')`.
2. `didCountryChange`: جدول حالات — رمز جديد مختلف ← true؛ الرمز نفسه ← false؛ رمز جديد فارغ والاسم تغيّر ← true؛ الاسمان فارغان ← false.
3. `SavedCity.toJson/fromJson` دورة كاملة بـ`countryCode`؛ JSON قديم بلا المفتاح ← `''`.

**تخزين:**
4. `updateLocation` بلا `countryCode` يبقي الرمز السابق؛ بـ`'ye'` يخزّن `'YE'`؛ بـ`''` يمحوه.
5. `restoreFromStorage`: خريطة قديمة ← `''`؛ خريطة بالرمز ← يُستعاد.
6. `updateCoordinates` يفرّغ الاسمين ويبقى الرمز.
7. `updateCountryCode('SA')` يحفظ بقية المفاتيح؛ بالفارغ أو بالقيمة نفسها لا يغيّر شيئًا.
8. `PrayerCacheManager.getStoredCountryCode()`.
9. كاش الترميز العكسي: سجل قديم ← `countryCode == ''`؛ سجل بـ`'sa'` ← `'SA'`.

**تكامل (بذر `CURRENT_LOCATION` ثم `AdhanController.instance.hydratePrayerStateFromStorage()` والوضع التلقائي مفعّل):**
10. `{country: 'Saudi Arabia'}` بلا رمز ← `params.method == CalculationMethod.umm_al_qura` **وتُكتب `'countryCode': 'SA'` في الخريطة المخزَّنة** (تعلّم من الاسم).
11. `{country: 'غير معروف', countryCode: 'YE'}` ← `umm_al_qura` (الرمز أولًا).
12. ترحيل: `{country: 'غير معروف'}` بلا رمز + كاش عكسي `{city: 'Sanaa', country: 'Yemen', countryCode: 'ye'}` + متصل: بعد `await resolveStoredCountryCodeInBackground()` ← الرمز المخزَّن `'YE'` و`params.method == umm_al_qura`.
13. الحالة 12 دون اتصال ← لا تغيير: `muslim_world_league` والرمز `''`.
14. الحالة 12 متصلًا وبلا كاش (فشل الطلب) ← لا يرمي؛ `muslim_world_league` والرمز `''`.
15. مدينة `countryCode: 'YE'` و`countryRaw: ''` و`countryDisplay: 'اليمن'` و`getForCity(city, timeZoneId: 'Asia/Riyadh')` ← `umm_al_qura`.
16. `addFromSearchResult` بنتيجة فيها `countryCode: 'YE'` ← المدينة المحفوظة رمزها `'YE'` و`countryRaw == 'Yemen'`.
17. ترحيل المدن: قائمة مخزَّنة بلا رمز و`countryRaw: 'Yemen'` ← بعد `await load()` رمزها `'YE'`.
18. الكاش يعرف الرمز: موقع رمزه `'YE'` واسمه `'غير معروف'` — كاش شهري بزوايا رابطة العالم ← غير صالح؛ وبزوايا أم القرى ← صالح.
19. اسم الطريقة في فحص الصلاحية: كاش محسوب بـ`turkey` والمنتظر `muslim_world_league` (زواياهما متطابقة) ← غير صالح، والعكس كذلك؛ وبالطريقة نفسها ← صالح.
20. (A10) بعد `CountryDefaultsRepository.reset()` ثم نداء غير متزامن واحد إلى `PrayerBackgroundManager.checkAndUpdatePrayerTimes` (بلا موقع مخزَّن) ← `CountryDefaultsRepository.isLoaded == true`.
21. (A5) نداءان متزامنان — غير منتظَر ثم منتظَر — ← المنتظَر لا يعود قبل اكتمال الترحيل، والرمز مكتوب مرة واحدة.
22. (A5) استجابة متأخرة لمكان قديم: تغيّرت الإحداثيات المخزَّنة أثناء الطلب ← لا يُكتب الرمز ولا إعادة بناء.
23. (A5) بعد ترحيل ناجح استُدعيت إعادة جدولة الإشعارات (بمتحكم إشعارات اختباري أو أخف ثقب قائم؛ إن لم يوجد ثقب خفيف بلا سقالة ثقيلة فنفّذ النداء وسجّل في التقرير أنه غير مختبر).

**توقع الأحمر:** 1-20 تفشل أو لا تُترجم قبل التنفيذ؛ وفي جولة إصلاح A5: 21-23 حمراء قبل الإصلاح تثبت الفجوة، وخضراء بعده.

### التحقق النهائي (المرحلة أ)
1. `flutter test test/country_code_wiring_test.dart` — كل الحالات خضراء.
2. `flutter test test/country_defaults_repository_test.dart test/madhab_selection_test.dart test/monthly_prayer_cache_regression_test.dart test/location_services_disabled_startup_test.dart test/location_helper_current_location_test.dart` — بلا إخفاق جديد.
3. المجموعة الكاملة بـ`--reporter json` — **الخط المتحرك قبل المهمة (قِيس 2026-12-05 11:44): 200 ناجح / 2 إخفاق / 0 خطأ تحميل**؛ والفاشلان فاقدا خط الأساس (`test/macos_widget_monthly_data_test.dart` و`our_apps_screen_back_button_test.dart`، سببهما `ConnectionService غير مسجَّل في GetX`)، وزلة `tearDownAll` العرضية (`Directory not empty`) في `madhab_selection_test` معروفة ولا تُعدّ إخفاقًا إن لم تتكرر. لا إخفاق جديد. (طريقة موحَّدة للعدّ: `bash /Users/hawazenmahmood/.cache/aqim-sdd/verify.sh 03a-impl post02` ثم اقرأ `03a-impl-summary.txt` في المسار نفسه.)
4. `flutter analyze` — **91 مسألة**؛ لا مسألة جديدة.
5. `grep -rn "updateLocation(" lib` — كل مستدعٍ إما يمرّر `countryCode` عن علم أو تعلّق سطرًا يبرر بقاءه.
6. `grep -n "CURRENT_LOCATION" lib/presentation/prayers/controller/adhan/extensions/monthly_prayer_cache.dart` و`grep -rn "CountryDefaultsRepository.fallback" lib` — لا قراءة خام لخريطة الموقع داخل `currentCalculationDefaults` (المساعد المشترك فقط)، ولا `?? CountryDefaultsRepository.fallback` خارج المستودع و`monthly_prayer_cache.dart`.

---

## المرحلة ب — المذهب الافتراضي وسلامة الكاش ومؤجَّلات 01

> **ملاءمة مع ملف حقائق المرحلة ب (2026-12-05):** كل مخالفة في قسم 0 من ملف الحقائق حُسمت في نص التصميم والاختبارات أدناه — فحيث يخالف نص الموجز ملفَ الحقائق فهو الملزم.

### التصميم

**B0. حامل من مراجعة المرحلة أ (ملزم):** في `stored_country_code.dart`: مرّر `StackTrace.current` إلى تسجيل الخطأ في `catch`ـَيه. (ولم يُحمَل منها شيء آخر: موضع الترحيل المنتظَر في `checkAndUpdatePrayerTimes` يُترك كما هو — `_getCurrentLocation()` يعيد الموقع المخزَّن احتياطيًّا (`prayer_background_manager.dart:149`) فلا يعود `null` مع موقع مخزَّن، فلا فجوة هناك.)

**B1. دالة نقية** — تُضاف إلى `prayers/domain/madhab_selection.dart`:
```dart
/// المذهب الفعلي: اختيار المستخدم إن اختار ([manualIsHanafi] != null)، وإلا
/// افتراض دولته ([countryDefault])، وإلا الشافعي.
Madhab effectiveMadhab({required bool? manualIsHanafi, required Madhab? countryDefault}) =>
    manualIsHanafi != null
        ? madhabFromSelection(manualIsHanafi)
        : (countryDefault ?? Madhab.shafi);
```

**B2. المصدر الوحيد** — في `MonthlyPrayerCache` (ملف `monthly_prayer_cache.dart`، متزامنتان بعد تحميل المستودع؛ المستدعي المتزامن يضمن التحميل):
- `currentCalculationDefaults()` (من 02، وربطها بالرمز في A9): تُستعمل هنا لتحديد الطريقة في `_buildPrayerState` بدل تكرار منطق الاختيار.
- `static Madhab expectedMadhabNow()`: `effectiveMadhab(manualIsHanafi: _storage.read(SHAFI) is bool ? القيمة : null, countryDefault: <دولة الموقع من الرمز ثم الاسم>)`؛ فإن لم تُعرف دولة الموقع والتحديد التلقائي معطّل فدولة المختارة؛ وإلا `null` (← الشافعي). (خلافًا لسياسة الطريقة عمدًا: في الوضع اليدوي تتبع الطريقةُ الدولةَ المختارة، ويبقى المذهبُ تابعًا لبلد الموقع، فإن لم تُعرف فالمختارة.)

**B3. المستهلكون (كل قارئ لـ`isHanafi` و`SHAFI` — عدّها بـgrep):**
1. `_buildPrayerState` و`_calculateSelectedDateManually` (بأسماء الدوال): `await CountryDefaultsRepository.load();` ثم `state.params..madhab = MonthlyPrayerCache.expectedMadhabNow()` و`state.isHanafi = (المذهب == Madhab.hanafi)`. **مصدر واحد للافتتراضات:** المسار الحي والمسار من المخزَّن يمرّان اليوم بـ`_currentCalculationParams` (`adhan_controller.dart:259-269`) التي تنادي `parametersFor` مباشرة، بينما صلاحية الكاش تنادي `currentCalculationDefaults()` — سياسة واحدة في مسارَين. اجعل `_currentCalculationParams` مبنيةً على `MonthlyPrayerCache.currentCalculationDefaults().method.getParameters()` (مع `learnStoredCountryCode` كما هي)، فلا يبقى انتخابان للافتتراضات ولا بحثان بالاسم.
2. `loadMadhabSelection()` تصبح: تستدعي `CountryDefaultsRepository.load()` (غير منتظرة، idempotent) ثم `state.isHanafi = MonthlyPrayerCache.expectedMadhabNow() == Madhab.hanafi`، **وتعيد المزامنة بعد اكتمال التحميل** (`.then` غير منتظَر): في الإقلاع البارد يُنداء أولُ مرة (`onInit`) قبل تحميل المستودع، فبدون ذلك يظهر الشافعي مؤقتًا.
3. (أُسقط بعد الحقائق: مسار الموقع النشط يمرّ بـ`_buildPrayerState` فيضبط العلم أصلًا، ومسار غير النشط لا يحمّل شيئًا.)
4. `monthly_prayer_cache.dart` — `_areParamsValid`: المذهب المتوقع من `expectedMadhabNow()`. ومعه (ث-7 من مراجعة 02): سطر تسجيل في `catch` الذي يعيد `true` بلا أثر (`monthly_prayer_cache.dart:198-200`) كي لا يُبتلع خطأ الفحص صامتًا.
5. `prayer_times_serialization.dart` — `fromJson`: فحص المذهب المتوقع من `expectedMadhabNow()` بدل القراءة المباشرة من `SHAFI` (فحص الزوايا نُفِّذ في 02 ولا يتغير)، وبعد الاجتياز `isHanafi = (المذهب == Madhab.hanafi)`.
6. `city_prayer_times_service.dart` — `_applyUserSettings`: بلا تغيير (يقرأ مذهب الحالة الفعلي).
7. `adhan_ui.dart` — `hanafiOnTap` (أُضيف بعد حقائق 08): (أ) إن كان الموقع غير نشط فلا يعيد `initializeStoredAdhan(forceUpdate: true)` شيئًا، فيُستعمل `_recomputeFromStored()` (من المرحلة أ) بدلًا منه — ومعه: إن لم يوجد موقع مخزَّن فأعِد `isLoadingPrayerData = false` ولا تتركه معلَّقًا (`_recomputeFromStored` يعيد `false` بلا أن يمسّ العلم)؛ (ب) بعد إعادة الحساب `await PrayersNotificationsCtrl.instance.reschedulePrayers();` كما يفعل منتقي الدول (`country_picker_bottom_sheet.dart:189-194`) — فاليوم لا يُعاد جدولة إشعار العصر بعد تبديل المذهب حتى إقلاع لاحق. و`set_timing_calculations.dart`: **بلا تغيير**.

**B4. صلابة الفرع غير المتصل (مؤجَّل Minor-8):** `_loadFromMonthlyCache({bool requireValidParams = false})`؛ وعند `true` يرفض ما لا يجتاز فحص المعاملات. يُستدعى بها في الفرع غير المتصل من `initializeStoredAdhan` (الموضع الذي يقول تعليقه «حتى لو لم نتحقق من صلاحيته»). **وعند الرفض يُمحى الكاش الشهري المرفوض** ولا يُترك في مكانه: فمواقيت اليوم تُبنى محليًا بالمذهب المتوقع أصلًا، لكن `calculatePrayerTimesForDate` (`adhan_controller.dart:756-766`) يقرأ الكاش الشهري بلا فحص صلاحية فتبقى مواقيت التواريخ المختارة بالمذهب القديم؛ وبمحه تُحسب هذه التواريخ عند الطلب.

**B5. تمركز الافتراضات (مؤجَّل Minor-5):** لا يبقى في المكتبة `?? false` مقروءًا من `SHAFI` خارج `expectedMadhabNow()` (الاستثناء: تعليق القراءة في `fromJson` — `prayer_times_serialization.dart:117-119` — يسجّل العلم كما هو).

### الاختبارات (TDD إلزامي) — `test/country_default_madhab_test.dart` جديد

**الهيكل:** نفس هيكل مرحلة أ. ملاحظة: مكة/السعودية شافعية في الملف، فاختبارات 01 تبقى صحيحة كما هي إلا ما ذُكر في «تعديل اختبارات سابقة».

**نقية:**
1. `effectiveMadhab`: يدوي حنفي/شافعي ← اختياره؛ بلا يدوي + دولة حنفية ← حنفي؛ بلا يدوي + دولة شافعية ← شافعي؛ بلا يدوي + `null` ← شافعي.

**المسار الرئيسي (بذر خريطة الموقع ثم `hydratePrayerStateFromStorage()`):**
2. `{country: 'United Kingdom', countryCode: 'GB'}` بلا `SHAFI` ← `params.madhab == Madhab.hanafi` و`state.isHanafi == true`.
3. `{country: 'Yemen', countryCode: 'YE'}` بلا `SHAFI` ← شافعي و`state.isHanafi == false`.
4. يدوي شافعي (`SHAFI=false`) في بريطانيا ← شافعي.
5. يدوي حنفي (`SHAFI=true`) في اليمن ← حنفي.
6. بلا `SHAFI` ودولة غير معروفة ← شافعي.
7. التحديد التلقائي معطّل + موقع مجهول الدولة + `PRAYER_CALCULATION_COUNTRY = 'India'` بلا `SHAFI` ← حنفي.
8. تغيّر الدولة: بلا `SHAFI`، كاشٍ محسوب لبريطانيا ثم الانتقال إلى خريطة اليمن ← يتبع الدولة الجديدة (شافعي)؛ ومع `SHAFI=true` يبقى حنفيًا.

**الكاش:**
9. الشهري: بلا `SHAFI` في بريطانيا — كاشٌ حنفي صالح وشافعي غير صالح (الحالية الشهرية للموقع نفسه).
10. اليومي `fromJson`: كاش شافعي لمستخدم بريطاني بلا `SHAFI` ← `false`؛ حنفي ← `true` ويصير `isHanafi == true`.
11. Minor-8: غير متصل + موقع نشط + كاش شهري بمذهب يخالف المتوقع ← مواقيت اليوم بالمذهب المتوقع (تُبنى محليًا)، **وبعد اختيار تاريخ آخر في الشهر نفسه ← `selectedDatePrayerTimes` بالمذهب المتوقع لا بالمخالف** (حمراء الآن: `calculatePrayerTimesForDate` يقرأ الكاش الشهري بلا فحص صلاحية).

**الشاشة والمدن والتاريخ المختار:**
12. المدن: مستخدم بريطاني بلا `SHAFI` ← `getForCity` لمدينة يمنية ← `params.madhab == Madhab.hanafi`.
13. Minor-3: `SHAFI=true` ثم الدالة العامة التي تستدعي `_calculateSelectedDateManually` لتاريخ غدٍ ← `state.selectedDatePrayerTimes.asr` يساوي عصرَ حسابٍ حنفي مرجعي بالإحداثيات والتاريخ نفسيهما (ولا يساوي الشافعي).
14. `getShared`/`onInit` في متحكم حقيقي: بريطاني بلا `SHAFI` ← `state.isHanafi == true` بعد أول بناء.
15. موقع غير نشط (التحديد التلقائي للواجهة يعمل من المخزَّن): بعد `await hanafiOnTap(true)` في اليمن ← `state.params.madhab == Madhab.hanafi` **دون إعادة تشغيل** (حمراء الآن).
16. بعد `hanafiOnTap` أُعيدت جدولة الإشعارات — يُرصد بالعلم `iqama_notifications_scheduled == false` بعد التبديل (الإشارة نفسها التي استُعملت في الاختبار 23 من مرحلة أ؛ فعدّ الاستدعاءات ببديل GetX غير ممكن لأن العضو `extension` يُرسَل استاتيكيًّا).

**تعديل اختبارات سابقة:** إن فشل اختبار في `test/madhab_selection_test.dart` فحص سببه: يُعدَّل **فقط** إن كان يفترض قبول كاشٍ حنفي بلا مفتاح `SHAFI` (صار مرفوضًا بموجب القاعدة الجديدة) — ازرع `SHAFI=true`. اذكر كل تعديل في التقرير.

**توقع الأحمر:** 1-16 تفشل أو لا تُترجم قبل التنفيذ.

### التحقق النهائي (المرحلة ب)
1. `flutter test test/country_default_madhab_test.dart` — كل الحالات خضراء.
2. `flutter test test/country_code_wiring_test.dart test/country_defaults_repository_test.dart test/madhab_selection_test.dart test/monthly_prayer_cache_regression_test.dart test/location_services_disabled_startup_test.dart test/iqama_times_test.dart test/high_latitude_rule_update_test.dart` — بلا إخفاق جديد.
3. المجموعة الكاملة بـ`--reporter json` — **الخط المتحرك قبل المهمة (قِيس 2026-12-05 بعد المرحلة أ وجولة إصلاحها): 228 ناجح / 2 إخفاق / 0 خطأ تحميل، والمحلّل 91**؛ والإخفاقان فاقدا خط الأساس (سببهما `ConnectionService غير مسجَّل في GetX`). زلة `tearDownAll` عرضية معروفة في `location_services_disabled_startup_test` (كتابة GetStorage مؤجلة بعد حذف المجلد المؤقت): أعِد القياس إن انفردت، ولا تعدّها إخفاقًا جديدًا ما دامت لا تتكرر. لا إخفاق جديد. (طريقة موحَّدة: `bash /Users/hawazenmahmood/.cache/aqim-sdd/verify.sh 03b-impl 03a-coord2` ثم اقرأ `03b-impl-summary.txt`.)
4. `flutter analyze` — **91 مسألة**؛ لا مسألة جديدة.

---

## قيود خاصة بهذه المهمة

- **لا تلمس `lib/presentation/qibla/**` ولا `qibla.dart`** (ومنها `qibla_controller.dart` الذي يقرأ `CURRENT_LOCATION` للإحداثيين فقط).
- **لا تغيّر أي قيمة في `assets/json/madhabV2.json`** (تدقيق القيم في الإصلاح 06).
- **لا تغيّر نصوص الواجهة ولا تضف مفاتيح ترجمة.**
- مسار بحث المدن (`searchCities` و`_searchCitiesWithNominatimAPI` والقائمة الاحتياطية) ومهلة الخدمة Open-Meteo للمنطقة الزمنية **خارج النطاق** (مؤجَّلة بقرار المستخدم).
- مهلة `getAddressFromLatLng` فقط هي المطلوبة (A3-4).
- `dart format` على الملفات الجديدة فقط. لا تُمرّره على ملفات غير منسّقة في الأصل (`monthly_prayer_cache.dart` و`prayer_times_serialization.dart` و`city_prayer_times_service.dart` و`location_helper.dart` و`huawei_location_helper.dart`) — اكتب أسطرك بأسلوب الملف.
- أوامر `flutter test` بلا أنابيب: وجّه المخرجات إلى ملف وتحقق من `$?`.
- **حذف المجلد المؤقت في `tearDown`/`tearDownAll` يُلفّ بـ`try { … } on FileSystemException { /* تجاهل */ }`** (القاعدة 12 في الفهرس: GetStorage قد يكتب نسخة مؤجلة أثناء الحذف). طبيقه في الملفات القائمة التي تعدّلها (`test/madhab_selection_test.dart` و`test/country_defaults_repository_test.dart` و`test/location_services_disabled_startup_test.dart`، و`test/macos_widget_monthly_data_test.dart` إن كان فيه حذف مجلد مؤقت) وفي كل ملف اختبار جديد. وفي الملفات القائمة لا تغيير آخر سوى إطفاء علم الثقب في `setUp`.
- لا تلمس كود الإصلاحين 01 و02 إلا في المواضع المذكورة هنا.

## خارج النطاق (خطط لاحقة)

ترجمة أسماء الدول وتحويل المنتقي إلى الرموز (04)، المفاتيح في الإعدادات (05)، تدقيق القيم الدينية (06)، بطاقة الوضع الصامت غير التفاعلية في `prayer_settings.dart`.

## ما لم يُتحقق منه بعد (يُبلَّغ المستخدم)

- **مفتاح «العودة إلى افتراضي الدولة» بعد اختيار يدوي غير موجود** (السياسة المعتمدة لم تذكره): من اختار يدويًا يبقى على اختياره.
- **بذرة `test/macos_widget_monthly_data_test.dart`** تزرع كاشًا حنفيًا بلا `SHAFI`. إخفاق الاختبار سابق وسببُه الفعلي المقيس (2026-12-05) آخر: `ConnectionService غير مسجَّل في GetX`؛ وتصحيح البذرة مؤجَّل إلى المراجعة النهائية.
- **مسار الودجت الاحتياطي `_updateFromMonthlyCache`** يقرأ الكاش الشهري بلا فحص صلاحية (سابق؛ يُسجَّل للمراجعة النهائية).

## صيغة التقرير

اكتب التقرير الكامل في `/Users/hawazenmahmood/.cache/aqim-sdd/task-03<أ|ب>-report.md` (ما نُفِّذ، أدلة TDD بالأوامر والمخرجات، الملفات المتغيرة، نتيجة التحقق بكل بنوده بالأرقام، مراجعة ذاتية، مخاوف)، ثم أعد في ردّك **15 سطرًا كحد أقصى**: الحالة (DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT)، سطر النتائج قبل/بعد، الملفات، المخاوف، مسار التقرير. **لا commit ولا push.**
