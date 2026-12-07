# الإصلاح 04 — ترجمة أسماء الدول في منتقي طريقة الحساب (موجز تنفيذ بثلاث مراحل)

**الدور:** وكيل منفّذ لكل مرحلة (ثم وكيل مراجعة مستقل). **الأولوية:** عالية. **الاعتمادات:** الإصلاح 02 (رمز `code` والمستودع) والإصلاح 03 ب (دالة `currentCalculationDefaults()`) — **وكلاهما منفَّذ.** بعد 03ب صار `MonthlyPrayerCache.currentCalculationDefaults()` القارئ الوحيد لافتراضات طريقة الحساب (فـ`_buildPrayerState` و`_calculateSelectedDateManually` تمرّان بـ`_currentCalculationParams` ثم به)، و`MonthlyPrayerCache.expectedMadhabNow()` القارئ الوحيد للمذهب: فقرّاء الوضع اليدوي صاروا في موضعين فقط من `monthly_prayer_cache.dart` — انظر «القراء» أدناه.
**المرجع الأعلى:** `docs/plans/2026-12-04-fixes-00-master.md` — اقرأ «قواعد عابرة لكل المهام» فيه أولًا؛ فهي ملزمة لك حرفيًا. ملف الحقائق المؤقت فُقد مع مسح `/tmp` (2026-12-05)؛ الجدول في «السبب الجذري» أدناه هو المرجع، وأعد القياس من الكود عند الحاجة (لُقط قبل جولة إصلاح 02: عدد المداخل الآن **184** والقائمة **183** اسمًا).

## كيف تُنفَّذ

- **المرحلة أ (كود بلا ترجمات):** المنتقي يعمل بالرموز ويعرض الاسم المترجم إن وُجد وإلا الإنجليزي — فلا تتغير تجربة المستخدم حتى تُدمج الترجمات.
- **المرحلة ب-1 (اقتراح):** توليد أسماء الدول باللغات العشر من مرجع قياسي — **للمراجعة فقط**، بلا تعديل على ملفات اللغة. يُطلق بالتوازي مع مهام أخرى (لا يستعمل أدوات flutter).
- **المرحلة ب-2 (تطبيق):** بعد اعتماد المستخدم فقط.

## الهدف

تُعرض أسماء الدول في منتقي طريقة الحساب بلغة المستخدم، ويُبحث عنها بلغته، ويُحفظ اختياره برمز ISO لا باسم إنجليزي — مع بقاء القيم القديمة المحفوظة بالاسم تعمل.

## السبب الجذري (حقائق مقيسة 2026-12-04)

| الدليل | الموضع |
|---|---|
| القائمة `List<String>` من الأسماء الإنجليزية في الملف وتُعرض بـ`Text(country)` خامًا؛ والبحث `contains` على الاسم الإنجليزي الصغير فقط | `lib/presentation/prayers/widgets/settings/country_picker_bottom_sheet.dart:23-29` و`:160-161` |
| القيمة المختارة تُخزَّن **كاسم إنجليزي** في `PRAYER_CALCULATION_COUNTRY` (المكتِب الإنتاجي الوحيد) وتُستعمل مفتاح بحث ولقطة صلاحية كاش | `country_picker_bottom_sheet.dart:182-197`؛ القراء: `adhan_getters.dart:758-762` (`getShared`) و`monthly_prayer_cache.dart:25` (`_settingsSnapshot`) |
| الاسم الخام معروض أيضًا في زر فتح المنتقي وفي تسمية الوصول | `lib/presentation/prayers/widgets/settings/pick_calculation_method.dart:20` و`:42` |
| لا ترجمة لدولة واحدة في ملفات اللغة الـ11 | قِيس 2026-12-04 من ملفات `assets/locales/` الـ11 |
| الاصطلاح القائم لقوائم «معرّف←عنوان» هو `<بادئة>_<معرّف>` مع `'qiblaStyle_${style.id}'.tr` | `lib/presentation/qibla/widgets/styles/qibla_style_registry.dart:11` (**اقتدِ بالنمط ولا تلمس ملفات القبلة**) |
| `state.countries` حقل عادي لا `Rx`، والشيت يفترض أن `FutureBuilder` اكتمل قبل فتحه | `controller/adhan/adhan_state.dart:44`، `country_picker_bottom_sheet.dart:23` |

## القرارات (لا تُناقش)

1. **مفاتيح الترجمة:** `country_<الرمز صغيرًا>` (مثل `country_sa`)؛ والمدخل بلا رمز (`Karachi`): `country_<اسم مبسّط>` (حروف صغيرة وما ليس حرفًا/رقمًا ← `_`) ← `country_karachi`.
2. **صفٌّ لكل رمز:** الرمز المكرر (`US`: «USA» و«United States»؛ `AE`: مدخلان) يظهر صفًّا واحدًا، وأول مدخل في الملف يفوز. عدد الصفوف اليوم **182** (181 رمزًا فريدًا + Karachi)؛ والأسماء الإنجليزية الفريدة في الملف 183 (للرمز `US` اسمان: «USA» و«United States»).
3. **الحفظ بالرمز** في `PRAYER_CALCULATION_COUNTRY` و`state.selectedCountry`؛ والمدخل بلا رمز يُحفظ باسمه الإنجليزي كما اليوم.
4. **ترحيل بالقراءة:** كل قارئ لقيمة مخزَّنة يحلّها بالرمز أولًا ثم بالاسم — فالقيم القديمة (`'United States'`) تبقى تعمل، ولا يُعاد كتابة التخزين إلا بحفظ جديد.
5. **الاحتياطي عند غياب الترجمة = الاسم الإنجليزي من الملف**، فلا يظهر مفتاح خام أبدًا.
6. **لا تُدمج ترجمة قبل اعتماد المستخدم.**
7. تُستعمل **أسماء CLDR القياسية** (Unicode Common Locale Data Repository) مصدرًا للغات العشر حيث توجد، لا ترجمات مختلَقة.

---

## المرحلة أ — المنتقي بالرموز (بلا ترجمات)

### التصميم

**1. دوال نقية في `lib/presentation/prayers/domain/country_defaults.dart`** (أو ملف `domain/country_picker.dart` مستقل بوسائطه إن فضّلت):
```dart
/// مفتاح ترجمة الدولة: country_<الرمز صغيرًا>، أو country_<اسم مبسّط> لمدخل بلا رمز.
String countryTranslationKey(CountryDefaults country);

/// صفوف المنتقي: صف لكل رمز (أول مدخل يفوز) + المداخل بلا رمز، مرتبة بالاسم المعروض.
List<CountryDefaults> pickerEntries({
  required List<CountryDefaults> all,
  required String Function(CountryDefaults) displayName,
});

/// الاسم المعروض: الترجمة إن وُجدت وإلا الاسم الإنجليزي (لا مفتاح خام).
String countryDisplayName(CountryDefaults country);

/// حلّ قيمة مخزَّنة: رمز أولًا ثم اسم (القيم القديمة) — null إن لم تُعرف.
CountryDefaults? resolveSelectedCountry(String stored);
```
**حلّ القيمة المخزَّنة بدالة واحدة لا اثنتين:** ضع الحلّ المتزامن في المستودع — `CountryDefaultsRepository.resolveSelected(String raw) => byCode(raw) ?? byName(raw)` — واستعمله قارئا الوضع اليدوي في `monthly_prayer_cache.dart` وزر المنتقي؛ فإن أبقيت `resolveSelectedCountry` في `domain/` فلتكن نداءً له لا منطقًا مكررًا. (`byCode('')` يعيد `null`، فالقيمة الفارغة لا تحلّ إلى Karachi.)
`countryDisplayName` تعتمد `Get` (`.tr`) — ضعها في ملف مستقل بوسائطه (`domain/country_display.dart`) إن لزم لتبقى `domain/country_defaults.dart` نقية.

**2. المنتقي** — `country_picker_bottom_sheet.dart`:
- المتحكم يبني صفوفه من `pickerEntries(all: CountryDefaultsRepository.all, displayName: countryDisplayName)` (الأصل محمَّل كما اليوم).
- البحث: يطابق الاسم الإنجليزي الصغير **أو** الاسم المعروض الصغير.
- الترتيب: بالاسم المعروض `toLowerCase()` دائمًا (اليوم يُفرز نتائج البحث فقط).
- التمييز: بالرمز (`entry.code == المختار`)، والمدخل بلا رمز بالاسم.
- العرض: `countryDisplayName(entry)`؛ والنقر يحفظ الرمز (القرار 3) ثم يبقى `initializeStoredAdhan(forceUpdate: true)` و`reschedulePrayers()` كما هما.
- `pick_calculation_method.dart`: النص وتسمية الوصول من `countryDisplayName(resolveSelectedCountry(selected) ?? <القيمة كما هي>)`.

**3. القراء (L1 — عدّها بـgrep أولًا؛ أُعيدت بعد 03ب التي وحّدت المسار):**
- `getShared` (`adhan_getters.dart`، نحو `:754-762` اليوم): يبقى يقرأ القيمة الخام (رمزًا كانت أو اسمًا قديمًا) في `state.selectedCountry` — بلا تغيير في المنطق.
- **قارئا الوضع اليدوي (الوحيدان):** `MonthlyPrayerCache.currentCalculationDefaults()` (`monthly_prayer_cache.dart:157-164`) و`MonthlyPrayerCache.expectedMadhabNow()` (`:173-187`) — كلاهما في الوضع اليدوي يحلّ **بالاسم وحده** (`byName(_currentCountryName())`)، فقيمةٌ رمزية بعد الحفظ بالرمز لا تُحلّ اليوم: الأولى تسقط إلى الاحتياطي (رابطة العالم الإسلامي) والثانية إلى الشافعي. اجعل كليهما يحلّ بالرمز أولًا ثم بالاسم عبر `CountryDefaultsRepository.resolveSelected(...)`؛ والوضع التلقائي والافتراضي `'Saudi Arabia'` كما هما.
- `_buildPrayerState` و`_calculateSelectedDateManually`: **بلا تغيير** (لم يعد فيهما نداء `lookup` منذ 03ب).
- `prayer_times_serialization.dart` (`toJson`/`fromJson` لـ`selectedCountry`): القيمة الخام كما هي — بلا تغيير.
- `_settingsSnapshot` (`monthly_prayer_cache.dart:29-40`): القيمة الخام — بلا تغيير (يتغير مرة واحدة عند إعادة الاختيار فيُبطل الكاش مرة واحدة، وهذا مقبول).

**4. لا تغيير في `getCountryList()` ولا في `state.countries`** (يبقيان مسار التحميل كما هما؛ اختبارات 02 تثبتهما).

### الاختبارات (TDD إلزامي)

**ملف `test/country_picker_domain_test.dart` (نقية + تخزين):**
1. `countryTranslationKey`: `'US'` ← `country_us`؛ Karachi ← `country_karachi`.
2. `pickerEntries`: 182 صفًا؛ صف واحد للرمز `US` (الاسم `'USA'`) وصف واحد للرمز `AE` (أول مدخل: `umm_al_qura`)؛ Karachi موجود؛ وترتيبها أبجدي بالاسم المعروض.
3. `countryDisplayName`: بلا ترجمة ← الاسم الإنجليزي؛ وبترجمة محقونة (`Get.addTranslations`) ← المترجم.
4. `resolveSelectedCountry`: `'US'` ← مدخل «USA»؛ `'United States'` (قيمة قديمة) ← مدخل «USA»؛ `'SA'` ← السعودية؛ `' libya '` ← ليبيا؛ `'ZZ'` ← null.
5. الوضع اليدوي (بذر `AUTO_CALCULATION = false` ثم `hydratePrayerStateFromStorage()`): `PRAYER_CALCULATION_COUNTRY = 'US'` ← `north_america`؛ و`'United States'` (قديم) ← `north_america`؛ و`'YE'` ← `umm_al_qura`.
6. صلاحية الكاش في الوضع اليدوي بقيمة رمز: كاش بزوايا رابطة العالم مع `PRAYER_CALCULATION_COUNTRY = 'YE'` ← غير صالح؛ وبزوايا أم القرى ← صالح.
6ب. **المذهب في الوضع اليدوي بقيمة رمز (حمراء الآن: القارئ يحلّ بالاسم وحده):** `AUTO_CALCULATION = false` وبلا موقع مخزَّن وبلا `SHAFI`: `PRAYER_CALCULATION_COUNTRY = 'GB'` ← `MonthlyPrayerCache.expectedMadhabNow() == Madhab.hanafi` و`currentCalculationDefaults().method == CalculationMethod.north_america`؛ و`'United Kingdom'` (قيمة قديمة) ← المثلان؛ و`'YE'` ← شافعي و`umm_al_qura`.

**ملف `test/country_picker_widget_test.dart`** (اختبار واجهة؛ استعمل المهارة `flutter-add-widget-test` وهيكل GetX من اختبار واجهة قائم):
7. الشيت يعرض الاسم المترجم لمدخل حقنته في خرائط الترجمة (`country_ye` ← `'يمن الاختبار'`) والاسم الإنجليزي لمدخل لم تُترجم.
8. البحث بـ`'يمن الا'` يبقي صف اليمن فقط؛ والبحث بـ`'yem'` يبقيه أيضًا. (لا مفتاح خام يظهر في أي صف.)
9. النقر على صف يحفظ الرمز: `PRAYER_CALCULATION_COUNTRY == 'YE'` و`state.selectedCountry.value == 'YE'`. (النداءان غير المنتظرين في `onTap` يحتاجان تسجيل المتحكمات كما في اختبارات المسار الرئيسي؛ إن تعذّر عزل `reschedulePrayers` فسجّل بديلًا اختباريًا، وإن تعذّر ذلك فاذكر في التقرير كيف تحققت.)

**توقع الأحمر:** 1-9 (و6ب) تفشل أو لا تُترجم قبل التنفيذ.

**زلة توقيت معروفة (تعليم 03ب):** كل تهيئة مواقيت في اختبار تُطلق إعادة جدولة مؤجَّلة بعد السبلاش (على macOS بعد نحو 15 ثانية) قد تبني متحكم الإشعارات الحقيقي. الاختبارات 5 و6 و6ب و9 تمرّ بمسار تهيئة: ليكن ملفك قصيرًا، وإن استمر أكثر من 15 ثانية بعد أول تهيئة فاضبط `BGServices.isHeadless = true` في `setUp` و`false` في `tearDown` كما في `test/country_default_madhab_test.dart` (الأسطر 130 و172) واذكر ذلك في التقرير.

### التحقق النهائي (المرحلة أ)
1. الملفان الجديدان أخضران.
2. `flutter test test/country_defaults_repository_test.dart test/country_default_madhab_test.dart test/country_code_wiring_test.dart test/madhab_selection_test.dart test/monthly_prayer_cache_regression_test.dart` — بلا إخفاق جديد.
3. المجموعة الكاملة بـ`--reporter json` — **الخط المتحرك قبل المهمة: 262 ناجح / 2 إخفاق سابقَين / 0 خطأ تحميل، والمحلّل 91 مسألة (قِيس 2026-12-05 بعد 05 وجولة إصلاحها)**؛ لا إخفاق جديد. الإخفاقان السابقان لا تُحتسب عليك ولا تعالجهما: `test/macos_widget_monthly_data_test.dart` و`test/our_apps_screen_back_button_test.dart :: OurApps portrait RTL`، بسبب سابق هو `ConnectionService` غير مسجَّلة في GetX.
4. `flutter analyze` — **91 مسألة**؛ لا مسألة جديدة.

**تصحيح بعد التنفيذ (2026-12-05):** (أ) الاختبار 4: القيمة القديمة `'United States'` تُحلّ بالاسم إلى مدخل الملف الذي اسمه كذلك (المؤشر 181) لا إلى مدخل «USA» (174)، ومدخلا الرمز `US` واحدًا في الطريقة والمذهب (`north_america`/Shafi) — فالاختبار يثبت هوية الصف (الرمز والطريقة والمذهب ومفتاح الترجمة)، والزر يعرض «United States» حتى إعادة الاختيار. (ب) المحلّل بعد هذه المرحلة **92 مسألة**: المفاتيح نفسها تمامًا + تكرارٌ لمعلومة إهمال استيراد `material.dart` في اختبار الواجهة الجديد، كالتسعة القائمة في `test/`؛ وبقرار المنسّق أُزيل `// ignore: deprecated_member_use` الذي وضعه المنفّذ، فلا يُكتم بلاغ في هذا المستودع (تنبيهات الإهمال مقبولة مؤقتًا بقرار المستخدم). (ج) عيبان سابقان في المنتقي كشفهما اختبار الواجهة — مسجَّلان في الفهرس «ملاحظات مسجَّلة بلا خطة» ولم يُلمسهما هذا الإصلاح.

---

## المرحلة ب-1 — اقتراح أسماء الدول (للمراجعة فقط)

**المخرجان:** `docs/plans/2026-12-04-fixes-04-country-names-proposal.md` (جدول للمراجعة: الاسم الإنجليزي | الرمز | 10 أعمدة للغات) و`/Users/hawazenmahmood/.cache/aqim-sdd/country_names_translations.json` (مسودة آلية بالبنية `{code: {lang: name}}`، ومفتاح Karachi بـ`"KARACHI"`). **لا تعدّل أي ملف لغة ولا أي ملف آخر، ولا تشغّل flutter.**

- **المصدر:** أسماء الأقاليم القياسية من CLDR (مثل `cldr-localizations-full/main/<locale>/territories.json`) للغات `ar bn es fil id ku ms so tr ur`. تحقق من **نظام كتابة الكردية** المستعمل في `assets/locales/ku.json` (عربي أم لاتيني) واختر نسخة CLDR المطابقة، واذكر ذلك.
- ما لا يغطيه CLDR (مدخل «Karachi» كدولة) يُترجم يدويًا ويُعلَّم في جدول المراجعة.
- رتّب الجدول أبجديًا بالإنجليزية، وأعلى كل لغة سطر «المصدر: CLDR الإصدار كذا» أو «يدوي».
- اذكر في التقرير أي اسم اضطررت للاجتهاد فيه.

## المرحلة ب-2 — التطبيق (بعد اعتماد المستخدم فقط)

- يُحفظ الجدول المعتمد في `tool/data/country_names.translations.json`، ويُضاف سكربت `tool/add_country_translation_keys.dart` (يعمل بـ`dart run tool/add_country_translation_keys.dart`) يدرج `country_*` في الملفات الـ11 **بالتنسيق الحالي حرفيًا** (مسافتان، `LF`، UTF-8 خام، سطر جديد واحد في النهاية، بلا تهريب) ويتحقق آليًا من أن بقية كل ملف لم يتغير.
- يُضاف إلى `test/country_names_translation_test.dart` (يُنشأ فارغًا في المرحلة أ بقيد «لا مفتاح `country_*` يتيمًا»): كل رمز في ملف البيانات له مفتاح غير فارغ في اللغات الـ11 كلها.
- لا يُحذف الاحتياطي الإنجليزي (القرار 5).
- **المصدر المستعمل فعليًا في الاقتراح (أُنجز 2026-12-05):** CLDR 49.0.0 (حزمة npm `cldr-localenames-full`، الملف `main/<locale>/territories.json`)، والكردية من `ckb` لأن `ku.json` سورانية بحروف عربية. المسودة الآلية تحوي 10 لغات (`ar bn es fil id ku ms so tr ur`) لكل مفتاح من مفاتيح الـ182 (181 رمزًا + `KARACHI`).
- **قيم `en`:** المسودة لا تحويها؛ تُؤخذ في هذه المرحلة من حقل `country` في `madhabV2.json` (وللرمز `US` الاسم الذي يفوز في المنتقي، أي «USA»).
- **قراران يُعرضان على المستخدم مع الجدول قبل التطبيق:** (1) الأسماء القياسية الطويلة لبعض الأقاليم (مثل `HK`) ولها صيغ قصيرة في CLDR — يبقى المعيار الصيغة القياسية (القرار 7) ما لم يقرّر المستخدم غير ذلك؛ (2) اسم Karachi بالعربية («كراتشي» في المسودة) وبالفلبينية (بقيت «Karachi»).

## قيود خاصة بهذه المهمة

- لا تلمس `lib/presentation/qibla/**` ولا `qibla.dart`.
- لا تغيّر قيم `assets/json/madhabV2.json` (الإصلاح 06).
- لا تغيّر شكل المنتقي ولا ألوانه؛ فقط مصدر البيانات والبحث والترتيب والحفظ.
- ملفات اللغة محرَّمة قبل اعتماد المستخدم.
- `dart format` على الملفات الجديدة فقط.
- أوامر `flutter test` بلا أنابيب: وجّه المخرجات إلى ملف وتحقق من `$?`.

## صيغة التقرير

- المرحلة أ: `/Users/hawazenmahmood/.cache/aqim-sdd/task-04a-report.md` ثم ردّ **15 سطرًا كحد أقصى** (الحالة، سطر النتائج قبل/بعد، الملفات، المخاوف، مسار التقرير).
- المرحلة ب-1: `/Users/hawazenmahmood/.cache/aqim-sdd/task-04b1-report.md` ثم ردّ **12 سطرًا كحد أقصى**.

**لا commit ولا push.**
