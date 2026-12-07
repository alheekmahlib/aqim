import 'dart:io';

import 'package:adhan/adhan.dart';
import 'package:aqim/core/services/background_services.dart';
import 'package:aqim/core/services/location/locations.dart';
import 'package:aqim/core/services/services_locator.dart';
import 'package:aqim/core/utils/constants/shared_preferences_constants.dart';
import 'package:aqim/presentation/controllers/general/general_controller.dart';
import 'package:aqim/presentation/prayers/data/country_defaults/country_defaults_repository.dart';
import 'package:aqim/presentation/prayers/domain/country_defaults.dart';
import 'package:aqim/presentation/prayers/domain/country_picker.dart';
import 'package:aqim/presentation/prayers/prayers.dart';
import 'package:connectivity_kit/connectivity_kit.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:latlong2/latlong.dart';
import 'package:timezone/data/latest.dart' as tz;

/// منتقي الدول بالرموز — الإصلاح 04 مرحلة أ: دوال النطاق والوضع اليدوي والتخزين.
///
/// كان المنتقي يحفظ الدولة المختارة **باسمها الإنجليزي** في
/// `PRAYER_CALCULATION_COUNTRY`، وقارئا الوضع اليدوي في MonthlyPrayerCache
/// يحلّانها بالاسم وحده. فحين صار الحفظ بالرمز (القرار 3: `'YE'`) لم يعد
/// القارئان يحلّانها: طريقةُ الحساب تسقط إلى الاحتياطي (رابطة العالم
/// الإسلامي) والمذهب إلى الشافعي. الإصلاح: الحلّ بالرمز أولًا ثم بالاسم (قرار 4:
/// ترحيل بالقراءة — القيم القديمة تبقى تعمل)، من دالة واحدة
/// (CountryDefaultsRepository.resolveSelected) يستعملها القارئان.

/// مكة — السعودية (شافعية، أم القرى في الملف): بلدُ الموقع في الاختبارات.
const _makkah = LatLng(21.4225, 39.8262);

/// صنعاء — اليمن (شافعية، أم القرى في الملف).
const _sanaa = LatLng(15.3694, 44.1910);

/// نسخة اختبارية تخطّي دورة حياة GeneralController الثقيلة (خدمات خلفية/ودجت).
class _TestGeneralController extends GeneralController {
  // التجاوز مقصود: onInit الأصلي يسجّل مهام خلفية ويهيّئ الويدجت.
  @override
  // ignore: must_call_super
  void onInit() {}
}

/// نسخة اختبارية تخطّي دورة حياة AdhanController الثقيلة (جدولة إشعارات/مؤقتات).
class _TestAdhanController extends AdhanController {
  @override
  // ignore: must_call_super
  Future<void> onInit() async {}
}

/// قراء المذهب والطريقة من دالة واحدة، للفرض على قائمة النتائج دفعةً واحدة
/// (فيظهر كل انحراف في رسالة الفشل لا أولُه فقط).
typedef _Reading = ({Madhab madhab, CalculationMethod method});

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // مجلد واحد للملف كله: GetStorage يكتب بـflush مؤجَّل قد يقع بعد نهاية الاختبار.
  late Directory tempDir;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('aqim_country_picker');
    // في التطبيق تُهيَّأ قاعدة المناطق الزمنية في ServicesLocator.init().
    tz.initializeTimeZones();
    // تهيئة المواقيت (hydrate) ينسّق الأوقات عبر DateFormatter.formatPrayerTime
    // وإلا رمى LocaleDataException.
    await initializeDateFormatting();
  });

  tearDownAll(() async {
    await GetStorage().save();
    // save() لا ينتظر الـflush ولا كتابة .bak (get_storage يطلقها بلا انتظار):
    // مهلة سماحٍ قبل الحذف.
    await Future<void>.delayed(const Duration(milliseconds: 500));
    // GetStorage قد يكتب نسخة مؤجلة أثناء الحذف (Directory not empty)، وفشلُ حذف
    // مجلد مؤقت ليس فشلَ اختبار.
    try {
      await tempDir.delete(recursive: true);
    } on FileSystemException {
      // تجاهل
    }
  });

  setUp(() async {
    // ثقب الاختبار: ترحيل رمز الدولة غير الحاجب لا ينطلق من تهيئة المواقيت إلا
    // في الاختبارات المعنية به؛ وإلا رمى بلا خدمة اتصال أو حاول طلب شبكة.
    AdhanController.enableBackgroundCountryCodeMigration = false;
    // البدء بلا رأس يمنع إطلاق إعادة الجدولة المؤجَّلة بعد السبلاش، وقد تبني
    // متحكم الإشعارات الحقيقي (زلة التوقيت المعروفة).
    BGServices.isHeadless = true;

    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (call) async => tempDir.path,
    );
    // إنترنت متصل (wifi) بلا أحداث لاحقة — الحالة تُضبط يدويًا بعد التسجيل.
    messenger.setMockMethodCallHandler(
      const MethodChannel('dev.fluttercommunity.plus/connectivity'),
      (call) async => <String>['wifi'],
    );
    messenger.setMockMethodCallHandler(
      const MethodChannel('dev.fluttercommunity.plus/connectivity_status'),
      (call) async => null,
    );

    await GetStorage.init();
    await GetStorage().erase();

    // نفس ترتيب ServicesLocator في التطبيق: الخدمة أولًا ثم المتحكم — منذ
    // connectivity_kit 0.4.1 يرمي ConnectionController() بلا خدمة مسجَّلة.
    await ServicesLocator.registerConnectionService(
      service: ConnectionService(
        options: const ConnectionOptions(enableReachability: false),
      ),
    );
    // تصريف المهام الدقيقة حتى تُحسم حالة الاتصال، ثم الضبط اليدوي.
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    ConnectionController.instance.connectionStatus.value =
        ConnectivityStatus.wifi;

    // الملف الحقيقي محمَّل قبل كل اختبار (idempotent).
    await CountryDefaultsRepository.load();
  });

  tearDown(() async {
    BGServices.isHeadless = false;
    AdhanController.enableBackgroundCountryCodeMigration = true;
    if (Get.isRegistered<ConnectionService>()) {
      await Get.find<ConnectionService>().dispose();
    }
    // Get.reset() لا يستدعي onClose(): بدون هذا يبقى _currentPrayerTimer
    // (ومؤقت الحالة وrefillTicker) حيًّا بزمن حقيقي بعد الاختبار.
    await Get.delete<AdhanController>(force: true);
    await GetStorage().save(); // تصريف أي كتابات معلقة قبل إعادة التهيئة
    Get.reset();
  });

  /// يبذر الموقع المخزَّن كما يكتبه التطبيق.
  Future<void> seedStoredLocation({
    LatLng at = _makkah,
    String city = 'Makkah',
    String country = 'Saudi Arabia',
    String? countryCode,
  }) => GetStorage().write(CURRENT_LOCATION, {
    'latitude': at.latitude,
    'longitude': at.longitude,
    'city': city,
    'country': country,
    if (countryCode != null) Location.countryCodeKey: countryCode,
    'timestamp': DateTime.now().toIso8601String(),
  });

  /// يسجّل المتحكمين الاختباريين — قبل أي استدعاء لـAdhanController.instance
  /// (يستخدم putOrFind فيبني المتحكم الحقيقي ثقيل onInit إن لم يُجد).
  AdhanController registerControllers() {
    Get.put<GeneralController>(_TestGeneralController(), permanent: true);
    return Get.put<AdhanController>(_TestAdhanController(), permanent: true);
  }

  /// يزيل متحكمات الاختبار ليعمل الاختبار بمتحكم جديد — كعملية جديدة — فلا
  /// تُعاد استخدام حالةٍ جاهزة لليوم (hydrate يعود فورًا حينئذ).
  void forgetControllers() {
    Get.delete<PrayerProgressController>(force: true);
    Get.delete<AdhanController>(force: true);
    Get.delete<GeneralController>(force: true);
  }

  /// تصريف رد نداء تحديث الويدجت المؤجل (500ms) داخل حدود الاختبار.
  Future<void> settle() =>
      Future<void>.delayed(const Duration(milliseconds: 700));

  /// يملأ الحالة من المخزَّن وحده (بلا موقع حي) عبر نقطة الدخول نفسها التي
  /// يستخدمها مسار من أطفأ تحديد الموقع.
  Future<AdhanController> hydrateFromStorage() async {
    final controller = registerControllers();
    final hydrated = await controller.hydratePrayerStateFromStorage();
    await settle();
    expect(hydrated, isTrue, reason: 'يجب أن تُملأ الحالة من الموقع المخزَّن');
    return controller;
  }

  /// يزرع كاش الشهر الحالي لموقع [at] بطريقة [method] ومذهب [madhab].
  Future<void> saveMonthlyAt(
    LatLng at, {
    required CalculationMethod method,
    required Madhab madhab,
  }) {
    final now = DateTime.now();
    return MonthlyPrayerCache.saveMonthlyPrayerData(
      location: at,
      params: method.getParameters()..madhab = madhab,
      month: DateTime(now.year, now.month, 1),
    );
  }

  group('دوال النطاق النقية', () {
    /// مدخل مصطنع لقواعد لا توجد أمثلتها في الملف.
    CountryDefaults entry(String code, String name) => CountryDefaults(
      code: code,
      name: name,
      method: CalculationMethod.other,
      methodLabel: '',
      madhab: Madhab.shafi,
    );

    test(
      '1. countryTranslationKey: country_<الرمز صغيرًا>؛ والمدخل بلا رمز country_<الاسم المبسّط>',
      () {
        const key = countryTranslationKey;
        expect(key(CountryDefaultsRepository.byCode('US')!), 'country_us');
        expect(
          key(CountryDefaultsRepository.byName('Karachi')!),
          'country_karachi',
        );

        // حروف صغيرة (والرمز يُقرَّب إن لم يكن)، وما ليس حرفًا/رقمًا ← _
        expect(key(entry('sa', 'Saudi Arabia')), 'country_sa');
        expect(key(entry('', 'Guinea-Bissau')), 'country_guinea_bissau');
        // ورمز المدخل مقدَّم على اسمه: مدخلا US في الملف مفتاحهما واحد.
        expect(key(entry('US', 'United States')), 'country_us');
      },
    );

    test(
      '2. pickerEntries: 182 صفًا؛ صف واحد لكل رمز مكرر (US = USA، AE = أم القرى)؛ Karachi موجود؛ ومرتبة بالاسم المعروض',
      () {
        final all = CountryDefaultsRepository.all;
        expect(all, hasLength(184), reason: 'القياس المرجعي لملف البيانات');

        final entries = pickerEntries(
          all: all,
          displayName: countryDisplayName,
        );

        expect(entries, hasLength(182), reason: '181 رمزًا فريدًا + Karachi');
        final us = entries.where((e) => e.code == 'US').toList();
        expect(us, hasLength(1));
        expect(us.single.name, 'USA', reason: 'أول مدخل في الملف يفوز');
        final ae = entries.where((e) => e.code == 'AE').toList();
        expect(ae, hasLength(1));
        expect(
          ae.single.method,
          CalculationMethod.umm_al_qura,
          reason: 'أول مدخل في الملف يفوز (لا دبي)',
        );
        expect(entries.where((e) => e.code.isEmpty).map((e) => e.name), [
          'Karachi',
        ]);

        // أبجدي بالاسم المعروض (بلا ترجمة = الإنجليزي): غير تنازلي، وأوله
        // أفغانستان وآخره زمبابوي — لا بترتيب الملف.
        final shown = entries
            .map((e) => countryDisplayName(e).toLowerCase())
            .toList();
        expect(shown, orderedEquals([...shown]..sort()));
        expect(entries.first.name, 'Afghanistan');
        expect(entries.last.name, 'Zimbabwe');

        // الترتيب تابعٌ لدالة العرض: بدالةٍ أخرى (الرمز) يصير بترتيب الرموز.
        final byCode = pickerEntries(all: all, displayName: (e) => e.code);
        final codes = byCode.map((e) => e.code).toList();
        expect(codes, orderedEquals([...codes]..sort()));
        expect(codes, hasLength(182));
        expect(codes.first, '', reason: 'Karachi بلا رمز يتقدم بترتيب الرموز');
      },
    );

    test(
      '2ج. حالات حافة لا أمثلة لها في الملف: المدخل بلا اسم لا يُعرض، والرمز يُطبَّع قبل إزالة التكرار (أول مدخل يفوز)، ومدخلان بلا رمز وبالاسم نفسه صفٌ واحد، والفرز بأسماء صغيرة',
      () {
        final rows = pickerEntries(
          all: [
            entry('', ''),
            entry(' us ', 'Padded'),
            entry('US', 'Exact'),
            entry('', 'zeta land'),
            entry('', 'Zeta Land'),
            entry('b', 'Zeta'),
            entry('a', 'alpha'),
          ],
          displayName: (e) => e.name,
        );

        // أربعة صفوف: «Padded» فاز برمز US لأن رمزه طُبِّع («Exact» سقط)،
        // و«zeta land» صفٌّ واحد ولو اختلفت حالة اسمَيه، والمدخل بلا اسم لا
        // صفَّ له. والفرز بأسماء صغيرة: «alpha» أولًا (وبفرز خام كان «Padded»
        // أولًا).
        expect(rows.map((e) => e.name), [
          'alpha',
          'Padded',
          'Zeta',
          'zeta land',
        ]);
      },
    );

    test(
      '2ب. تمييز الصف المختار: بالرمز للرموز (والاسم القديم يحلّ إلى صفه)، وبالاسم للمدخل بلا رمز',
      () {
        final entries = pickerEntries(
          all: CountryDefaultsRepository.all,
          displayName: countryDisplayName,
        );
        final us = entries.firstWhere((e) => e.code == 'US');
        final karachi = entries.firstWhere((e) => e.code.isEmpty);
        const resolve = CountryDefaultsRepository.resolveSelected;
        const isRow = pickerEntryIsSelected;

        // قيمة رمزية: الصف صاحب الرمز نفسه.
        expect(isRow(us, resolve('US')), isTrue);
        // والاسم القديم يحلّ بالاسم إلى مدخل US الآخر في الملف: التمييز بالرمز
        // يصيب صفَّ US الوحيد في المنتقي.
        expect(isRow(us, resolve('United States')), isTrue);
        // والمدخل بلا رمز بالاسم.
        expect(isRow(karachi, resolve('Karachi')), isTrue);

        // قيمة لا تحلّ لا تميّز صفًّا، والرمز الفارغ لا يطابق صفًّا برمز.
        expect(isRow(us, null), isFalse);
        expect(isRow(karachi, null), isFalse);
        expect(isRow(karachi, us), isFalse);
        // وفوق كل الصفوف: قيمة رمزية تميّز صفًّا واحدًا هو صاحب الرمز.
        expect(
          entries.where((e) => isRow(e, resolve('YE'))).map((e) => e.code),
          ['YE'],
        );
      },
    );

    test(
      '3. countryDisplayName: بلا ترجمة ← الإنجليزي؛ وبترجمة محقونة ← المترجم (لا مفتاح خام أبدًا)',
      () {
        final yemen = CountryDefaultsRepository.byCode('YE')!;
        // Get.locale == null: الترجمة غير متاحة أصلًا ← الاسم الإنجليزي.
        expect(countryDisplayName(yemen), 'Yemen');

        Get.addTranslations({
          'ar': {'country_ye': 'يمن الاختبار', 'country_sa': '   '},
        });
        Get.locale = const Locale('ar');
        addTearDown(Get.clearTranslations);
        addTearDown(() => Get.locale = null);

        expect(countryDisplayName(yemen), 'يمن الاختبار');
        expect(
          countryDisplayName(CountryDefaultsRepository.byCode('SA')!),
          'Saudi Arabia',
          reason: 'ترجمة فارغة (مسافات) كأنها غائبة',
        );
        // وكل ما عدا اليمن بلا ترجمة: الاسم الإنجليزي، ولا مفتاح خام في مدخل.
        for (final e in CountryDefaultsRepository.all.where(
          (e) => e.code != 'YE',
        )) {
          expect(countryDisplayName(e), e.name, reason: e.code);
        }
      },
    );

    test(
      '4. resolveSelected: US ← USA؛ United States (قديمة) ← صف US؛ SA ← السعودية؛ " libya " ← ليبيا؛ ZZ ← null',
      () {
        const resolve = CountryDefaultsRepository.resolveSelected;
        expect(resolve('US')?.name, 'USA');

        // القيمة القديمة تُحلّ بالاسم: صفُّ US نفسه (الرمز والطريقة والمذهب
        // ومفتاح الترجمة واحد)، ومدخلُها في الملف هو الثاني بالاسم United States.
        final old = resolve('United States')!;
        expect(old.code, 'US');
        expect(old.method, CalculationMethod.north_america);
        expect(old.madhab, Madhab.shafi);
        expect(
          countryTranslationKey(old),
          countryTranslationKey(resolve('US')!),
        );

        expect(resolve('SA')?.name, 'Saudi Arabia');
        expect(resolve('SA')?.method, CalculationMethod.umm_al_qura);
        expect(resolve(' libya ')?.code, 'LY');
        expect(resolve(' libya ')?.method, CalculationMethod.egyptian);
        expect(resolve('ZZ'), isNull);

        // والقيمة الفارغة لا تحلّ (لا رمز ولا اسم): لا تسقط إلى Karachi.
        expect(resolve(''), isNull);
        expect(resolve('   '), isNull);
        // والمدخل بلا رمز يُحلّ باسمه الإنجليزي (كما يُحفظ).
        expect(resolve('Karachi')?.method, CalculationMethod.karachi);
      },
    );
  });

  group('الوضع اليدوي بقيمة رمز (القرار 4: ترحيل بالقراءة)', () {
    test(
      '5. بعد hydrate: US وUnited States (قديمة) ← north_america؛ وYE ← umm_al_qura',
      () async {
        await GetStorage().write(AUTO_CALCULATION, false);
        await seedStoredLocation();

        final methods = <CalculationMethod>[];
        for (final stored in ['US', 'United States', 'YE']) {
          await GetStorage().write(PRAYER_CALCULATION_COUNTRY, stored);
          // متحكم جديد لكل قيمة: hydrate يعود فورًا إن كانت الحالة جاهزة لليوم.
          forgetControllers();
          final controller = await hydrateFromStorage();
          methods.add(controller.state.params.method);
        }

        expect(methods, [
          CalculationMethod.north_america,
          CalculationMethod.north_america,
          CalculationMethod.umm_al_qura,
        ]);
      },
    );

    test(
      '6. صلاحية الكاش: لليمن (YE) كاش رابطة العالم غير صالح وكاش أم القرى صالح',
      () async {
        await GetStorage().write(AUTO_CALCULATION, false);
        await GetStorage().write(PRAYER_CALCULATION_COUNTRY, 'YE');
        await seedStoredLocation(
          at: _sanaa,
          city: 'Sanaa',
          country: 'Yemen',
          countryCode: 'YE',
        );

        final verdicts = <bool>[];
        for (final method in [
          CalculationMethod.muslim_world_league,
          CalculationMethod.umm_al_qura,
        ]) {
          await saveMonthlyAt(_sanaa, method: method, madhab: Madhab.shafi);
          verdicts.add(
            MonthlyPrayerCache.isMonthlyDataValid(currentLocation: _sanaa),
          );
        }

        expect(verdicts, [
          false,
          true,
        ], reason: 'اليمن أم القرى في الملف: لا يُعتمد كاشٌ بزوايا أخرى');
      },
    );

    test(
      '6ب. المذهب والطريقة بلا موقع مخزَّن وبلا SHAFI: GB وUnited Kingdom (قديمة) ← حنفي/north_america؛ وYE ← شافعي/umm_al_qura',
      () async {
        await GetStorage().write(AUTO_CALCULATION, false);
        // الضمان: بلا موقع مخزَّن ولا اختيار مذهب — فالافتراض من الدولة المختارة.
        expect(PrayerCacheManager.getStoredLocation(), isNull);
        expect(GetStorage().read(SHAFI), isNull);

        final readings = <_Reading>[];
        for (final stored in ['GB', 'United Kingdom', 'YE']) {
          await GetStorage().write(PRAYER_CALCULATION_COUNTRY, stored);
          readings.add((
            madhab: MonthlyPrayerCache.expectedMadhabNow(),
            method: MonthlyPrayerCache.currentCalculationDefaults().method,
          ));
        }

        expect(readings, [
          (madhab: Madhab.hanafi, method: CalculationMethod.north_america),
          (madhab: Madhab.hanafi, method: CalculationMethod.north_america),
          (madhab: Madhab.shafi, method: CalculationMethod.umm_al_qura),
        ]);
      },
    );
  });
}
