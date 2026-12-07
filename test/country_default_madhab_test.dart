import 'dart:io';

import 'package:adhan/adhan.dart';
import 'package:aqim/core/services/background_services.dart';
import 'package:aqim/core/services/location/locations.dart';
import 'package:aqim/core/services/services_locator.dart';
import 'package:aqim/core/utils/constants/shared_preferences_constants.dart';
import 'package:aqim/presentation/controllers/general/general_controller.dart';
import 'package:aqim/presentation/prayers/data/country_defaults/country_defaults_repository.dart';
import 'package:aqim/presentation/prayers/domain/madhab_selection.dart';
import 'package:aqim/presentation/prayers/prayers.dart';
import 'package:aqim/presentation/prayers_of_cites/cites.dart';
import 'package:connectivity_kit/connectivity_kit.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:latlong2/latlong.dart';
import 'package:timezone/data/latest.dart' as tz;

/// موقع مكة (السعودية — شافعية في الملف) الذي تُبنى عليه مواقيت الاختبارات.
const _makkah = LatLng(21.4225, 39.8262);

/// صنعاء — اليمن شافعية في الملف (umm_al_qura).
const _sanaa = LatLng(15.3694, 44.1910);

/// لندن — المملكة المتحدة حنفية في الملف (north_america).
const _london = LatLng(51.5074, -0.1278);

/// أنقرة — تركيا: من الدول الـ14 التي صار مذهبها حنفيًّا في 06-ج (كانت شافعية).
const _ankara = LatLng(39.9334, 32.8597);

/// نسخة اختبارية تخطّي دورة حياة GeneralController الثقيلة (خدمات خلفية/ودجت).
class _TestGeneralController extends GeneralController {
  // التجاوز مقصود: onInit الأصلي يسجّل مهام خلفية ويهيّئ الويدجت.
  @override
  // ignore: must_call_super
  void onInit() {}
}

/// نسخة اختبارية تخطّي دورة حياة AdhanController الثقيلة (جدولة إشعارات/مؤقتات).
/// وتحفظ معاملات ids في كل نداء update() لفحص ما يُعاد بناؤه بمعرفه.
class _TestAdhanController extends AdhanController {
  final List<List<Object>?> updateIds = <List<Object>?>[];

  /// هل أعاد أي نداء update() بناء [id]؟
  bool rebuilt(String id) => updateIds.any((ids) => ids?.contains(id) ?? false);

  @override
  void update([List<Object>? ids, bool condition = true]) {
    updateIds.add(ids);
    super.update(ids, condition);
  }

  @override
  // ignore: must_call_super
  Future<void> onInit() async {}
}

/// نسخة اختبارية من متحكم الإشعارات تخطّي onInit الثقيل (كتالوج الأصوات عن
/// الشبكة). تُسجَّل مكان الحقيقي في GetX فيجدها instance؛ وإعادة الجدولة نفسها —
/// عضو extension يُرسَل استاتيكيًّا فلا يعترضه بديل مسجَّل — تعمل كما هي فتُرى
/// آثارها في التخزين.
class _QuietNotificationsCtrl extends PrayersNotificationsCtrl {
  @override
  // ignore: must_call_super
  Future<void> onInit() async {}
}

/// أثر إعادة الجدولة المرئي بلا تسجيل إضافة الإشعارات: حين الإقامة معطّلة —
/// والاختبار كذلك — آخر ما تفعله إعادة الجدولة هو إلغاء إشعاراتها ثم توثيق «لا
/// إقامة مجدولة» (علم GetStorage `iqama_notifications_scheduled`): غائبٌ قبلها في
/// تخزين نظيف، false بعدها.
bool? iqamaScheduledFlag() =>
    GetStorage().read<bool>('iqama_notifications_scheduled');

/// كاش يومي بالحقول التي يكتبها toJson لمعاملات [params] ويقرأها fromJson؛
/// [madhab] و[isHanafi] كما كُتبا في الكاش.
Map<String, dynamic> _dailyCacheOf(
  CalculationParameters params, {
  required LatLng at,
  required String madhab,
  required bool isHanafi,
}) => {
  'latitude': at.latitude,
  'longitude': at.longitude,
  'method': params.method.name,
  'fajrAngle': params.fajrAngle,
  'ishaAngle': params.ishaAngle,
  'ishaInterval': params.ishaInterval,
  'madhab': madhab,
  'highLatitudeRule': 'HighLatitudeRule.middle_of_the_night',
  'isHanafi': isHanafi,
};

/// المذهب الافتراضي للدولة — الإصلاح 03 مرحلة ب.
///
/// كان مفتاح `SHAFI` يُقرأ في كل موضع كأن غيبه شافعي، وعمود `madhab` في الملف لا
/// يُطبَّق في أي موضع: فمن لم يختر مذهبًا يُحسَب شافعيًا ولو كان في بلد حنفي.
/// الإصلاح: مصدر واحد (`MonthlyPrayerCache.expectedMadhabNow`) — اختيار المستخدم
/// إن وُجد المفتاح، وإلا افتراض دولة الموقع (رمزها ثم اسمها)، فإن لم تُعرف
/// والتحديد التلقائي معطّل فدولته المختارة، وإلا الشافعي — يستعمله الحساب
/// (المسار الرئيسي والتاريخ المختار) والكاش (الشهري واليومي) والواجهة وخدمة
/// المدن؛ ومعه صلابة الفرع غير المتصل (لا يُحمَّل كاش شهري بمذهب مخالف بل يُمحى)
/// وإعادة جدولة الإشعارات بعد تبديل المذهب.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // مجلد واحد للملف كله: GetStorage يكتب بـflush مؤجَّل قد يقع بعد نهاية الاختبار.
  late Directory tempDir;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp(
      'aqim_country_default_madhab',
    );
    // في التطبيق تُهيَّأ قاعدة المناطق الزمنية في ServicesLocator.init()؛ وقسم
    // المدن يقرأ tz.local عند إخفاق getLocation، وهي حقل late قبل التهيئة.
    tz.initializeTimeZones();
    // وفيه تُسجَّل بيانات locales عبر flutter_localizations؛ وقسم المدن ينسّق
    // الأوقات عبر DateFormatter.formatPrayerTime وإلا رمى LocaleDataException.
    await initializeDateFormatting();
  });

  tearDownAll(() async {
    await GetStorage().save();
    // save() لا ينتظر الـflush ولا كتابة .bak (get_storage يطلقها بلا انتظار):
    // مهلة سماحٍ قبل الحذف، وإلا رمى الحذفُ المتسابق PathNotFoundException على
    // آخر اختبار مكتمل.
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
    // إعادة الجدولة المؤجَّلة بعد السبلاش لا مكان لها في هذا الملف: تنتظر مهلةً
    // (10 ثوانٍ للإطار الأول على macOS + 5 ثوانٍ) ثم تكتب علمَ الجدولة نفسه الذي
    // ترصده اختبارات 16، فبدون تعطيلها صار «العلم غائبٌ قبل التبديل» رهينَ سرعة
    // الآلة (قيس: كُتب عند الثانية 15.2 من أول تهيئة في الملف بلا نداء صريح).
    // البدء بلا رأس (كاستيقاظ خلفية) هو ما يمنع إطلاقها أصلًا.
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
    // صندوق الأصوات: إعادة الجدولة تقرؤه، كما يُهيَّأ في إقلاع التطبيق.
    await GetStorage.init('AdhanSounds');
    await GetStorage('AdhanSounds').erase();

    // نفس ترتيب ServicesLocator في التطبيق: الخدمة أولًا ثم المتحكم — منذ
    // connectivity_kit 0.4.1 يرمي ConnectionController() بلا خدمة مسجَّلة.
    await ServicesLocator.registerConnectionService(
      service: ConnectionService(
        options: const ConnectionOptions(enableReachability: false),
      ),
    );
    // تصريف المهام الدقيقة حتى تُحسم حالة الاتصال، ثم الضبط اليدوي
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    ConnectionController.instance.connectionStatus.value =
        ConnectivityStatus.wifi;

    // الملف الحقيقي محمَّل قبل كل اختبار (idempotent).
    await CountryDefaultsRepository.load();
  });

  tearDown(() async {
    BGServices.isHeadless = false;
    if (Get.isRegistered<ConnectionService>()) {
      await Get.find<ConnectionService>().dispose();
    }
    await GetStorage().save(); // تصريف أي كتابات معلقة قبل إعادة التهيئة
    Get.reset();
  });

  /// يبذر الموقع المخزَّن كما يكتبه التطبيق. [countryCode] = null يحذف المفتاح
  /// كليًّا (خريطة قديمة من قبل معرفة الرمز). ويعيد المفرد Location إلى ما بُذر:
  /// المفرد لا يُعاد ضبطه بين الاختبارات.
  Future<void> seedStoredLocation({
    LatLng at = _makkah,
    String city = 'Makkah',
    String country = 'Saudi Arabia',
    String? countryCode,
  }) async {
    await GetStorage().write(CURRENT_LOCATION, {
      'latitude': at.latitude,
      'longitude': at.longitude,
      'city': city,
      'country': country,
      if (countryCode != null) Location.countryCodeKey: countryCode,
      'timestamp': DateTime.now().toIso8601String(),
    });
    Location.instance.restoreFromStorage();
  }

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

  /// يوم آخر في الشهر الحالي (غير اليوم): آخر يوم فيه، أو الأول إن كان اليوم
  /// هو الأخير.
  DateTime anotherDayThisMonth() {
    final now = DateTime.now();
    final lastDay = DateTime(now.year, now.month + 1, 0).day;
    return DateTime(now.year, now.month, now.day == lastDay ? 1 : lastDay);
  }

  /// عصر حسابٍ بالإحداثيات والتاريخ المعطاتين وبمذهب [madhab] على معاملات [params]
  /// (يُعاد مذهب [params] كما كان).
  DateTime asrWith(
    Coordinates coordinates,
    DateComponents dateComponents,
    CalculationParameters params,
    Madhab madhab,
  ) {
    final original = params.madhab;
    params.madhab = madhab;
    final asr = PrayerTimes(coordinates, dateComponents, params).asr;
    params.madhab = original;
    return asr;
  }

  group('1. effectiveMadhab (نقية)', () {
    test('يدوي حنفي/شافعي ← اختياره ولو خالف افتراض الدولة', () {
      expect(
        effectiveMadhab(manualIsHanafi: true, countryDefault: Madhab.shafi),
        Madhab.hanafi,
      );
      expect(
        effectiveMadhab(manualIsHanafi: false, countryDefault: Madhab.hanafi),
        Madhab.shafi,
      );
    });

    test('بلا يدوي + دولة حنفية ← حنفي، ودولة شافعية ← شافعي', () {
      expect(
        effectiveMadhab(manualIsHanafi: null, countryDefault: Madhab.hanafi),
        Madhab.hanafi,
      );
      expect(
        effectiveMadhab(manualIsHanafi: null, countryDefault: Madhab.shafi),
        Madhab.shafi,
      );
    });

    test('بلا يدوي + null ← الشافعي', () {
      expect(
        effectiveMadhab(manualIsHanafi: null, countryDefault: null),
        Madhab.shafi,
      );
    });
  });

  group('المسار الرئيسي (بذر CURRENT_LOCATION ثم hydratePrayerStateFromStorage)', () {
    test(
      '2. بريطانيا (GB) بلا SHAFI ← المعاملات حنفية وstate.isHanafi صحيح',
      () async {
        await seedStoredLocation(
          at: _london,
          city: 'London',
          country: 'United Kingdom',
          countryCode: 'GB',
        );

        final controller = await hydrateFromStorage();

        expect(controller.state.params.madhab, Madhab.hanafi);
        expect(controller.state.isHanafi, isTrue);
      },
    );

    test('3. اليمن (YE) بلا SHAFI ← شافعي وstate.isHanafi خطأ', () async {
      await seedStoredLocation(
        at: _sanaa,
        city: 'Sanaa',
        country: 'Yemen',
        countryCode: 'YE',
      );

      final controller = await hydrateFromStorage();

      expect(controller.state.params.madhab, Madhab.shafi);
      expect(controller.state.isHanafi, isFalse);
    });

    test('4. يدوي شافعي (SHAFI=false) في بريطانيا ← شافعي', () async {
      await GetStorage().write(SHAFI, false);
      await seedStoredLocation(
        at: _london,
        city: 'London',
        country: 'United Kingdom',
        countryCode: 'GB',
      );

      final controller = await hydrateFromStorage();

      expect(controller.state.params.madhab, Madhab.shafi);
      expect(controller.state.isHanafi, isFalse);
    });

    test('5. يدوي حنفي (SHAFI=true) في اليمن ← حنفي', () async {
      await GetStorage().write(SHAFI, true);
      await seedStoredLocation(
        at: _sanaa,
        city: 'Sanaa',
        country: 'Yemen',
        countryCode: 'YE',
      );

      final controller = await hydrateFromStorage();

      expect(controller.state.params.madhab, Madhab.hanafi);
      expect(controller.state.isHanafi, isTrue);
    });

    test('6. بلا SHAFI ودولة غير معروفة ← شافعي', () async {
      await seedStoredLocation(country: 'غير معروف');

      final controller = await hydrateFromStorage();

      expect(controller.state.params.madhab, Madhab.shafi);
      expect(controller.state.isHanafi, isFalse);
    });

    test(
      '7. التحديد التلقائي معطّل + موقع مجهول الدولة + India مختارة بلا SHAFI ← حنفي',
      () async {
        await GetStorage().write(AUTO_CALCULATION, false);
        await GetStorage().write(PRAYER_CALCULATION_COUNTRY, 'India');
        await seedStoredLocation(country: 'غير معروف');

        final controller = await hydrateFromStorage();

        expect(controller.state.params.madhab, Madhab.hanafi);
        expect(controller.state.isHanafi, isTrue);
      },
    );

    test(
      '7ب. التحديد التلقائي معطّل + موقع رمزه YE (شافعية) + India مختارة (حنفية) بلا SHAFI ← المذهب كبلد الموقع شافعي، والطريقة كالدولة المختارة حنفية',
      () async {
        await GetStorage().write(AUTO_CALCULATION, false);
        await GetStorage().write(PRAYER_CALCULATION_COUNTRY, 'India');
        await seedStoredLocation(
          at: _sanaa,
          city: 'Sanaa',
          country: 'Yemen',
          countryCode: 'YE',
        );
        await CountryDefaultsRepository.load();

        // المذهب يتبع بلد الموقع أولًا ولو عُيِّنت دولةٌ أخرى يدويًا
        expect(MonthlyPrayerCache.expectedMadhabNow(), Madhab.shafi);
        // والطريقة تتبع الدولة المختارة: فمعاملاتها هنا حنفية (عمود الملف)
        expect(
          MonthlyPrayerCache.currentCalculationDefaults().madhab,
          Madhab.hanafi,
        );
      },
    );

    test(
      '8. تغيّر الدولة: كاش لبريطانيا ثم الانتقال إلى خريطة اليمن ← يتبع الدولة الجديدة؛ ومع SHAFI=true يبقى حنفيًا',
      () async {
        // كاش الشهر محسوب لبريطانيا (حنفي).
        await seedStoredLocation(
          at: _london,
          city: 'London',
          country: 'United Kingdom',
          countryCode: 'GB',
        );
        expect((await hydrateFromStorage()).state.params.madhab, Madhab.hanafi);
        await saveMonthlyAt(
          _london,
          method: CalculationMethod.north_america,
          madhab: Madhab.hanafi,
        );

        // الانتقال إلى خريطة اليمن في متحكم جديد (كعملية جديدة).
        await seedStoredLocation(
          at: _sanaa,
          city: 'Sanaa',
          country: 'Yemen',
          countryCode: 'YE',
        );
        forgetControllers();

        final controller = await hydrateFromStorage();

        expect(controller.state.params.madhab, Madhab.shafi);
        expect(controller.state.isHanafi, isFalse);
        // الكاش البريطاني لا يُعتمد على الموقع الجديد
        expect(
          MonthlyPrayerCache.isMonthlyDataValid(currentLocation: _sanaa),
          isTrue,
          reason: 'ملء الحالة أعاد بناء الكاش على الموقع الجديد',
        );
        expect(
          MonthlyPrayerData.fromJson(
            MonthlyPrayerCache.dataForMonth(DateTime.now())!,
          ).params.madhab,
          Madhab.shafi,
          reason: 'بُني للموقع الجديد بمذهبه لا بالكاش البريطاني الحنفي',
        );

        // ومع اختيار يدوي حنفي: يبقى حنفيًا مهما تغيّرت الدولة
        await GetStorage().write(SHAFI, true);
        forgetControllers();
        expect((await hydrateFromStorage()).state.params.madhab, Madhab.hanafi);
      },
    );

    test(
      '8ج. تركيا (TR) — من الدول الـ14 التي صار مذهبها حنفيًّا (06-ج): بلا SHAFI ← حنفي، وparams كما هي (turkey)، ومن اختار شافعيًّا يدويًّا لا يتأثر',
      () async {
        await seedStoredLocation(
          at: _ankara,
          city: 'Ankara',
          country: 'Turkey',
          countryCode: 'TR',
        );
        final controller = await hydrateFromStorage();

        expect(controller.state.params.madhab, Madhab.hanafi);
        expect(controller.state.isHanafi, isTrue);
        expect(MonthlyPrayerCache.expectedMadhabNow(), Madhab.hanafi);
        expect(
          controller.state.params.method,
          CalculationMethod.turkey,
          reason: 'params لم تتغير بتغيّر المذهب',
        );

        // بلا رمز مخزَّن (خريطة قديمة): الاسم وحده يكفي
        await seedStoredLocation(
          at: _ankara,
          city: 'Ankara',
          country: 'Turkey',
        );
        expect(MonthlyPrayerCache.expectedMadhabNow(), Madhab.hanafi);

        // ومن اختار مذهبه يدويًّا لا يتأثر
        await GetStorage().write(SHAFI, false);
        expect(MonthlyPrayerCache.expectedMadhabNow(), Madhab.shafi);
      },
    );
  });

  group('الكاش', () {
    test(
      '9. الشهري: بلا SHAFI في بريطانيا — كاش حنفي صالح وشافعي غير صالح',
      () async {
        await seedStoredLocation(
          at: _london,
          city: 'London',
          country: 'United Kingdom',
          countryCode: 'GB',
        );
        bool isValid() =>
            MonthlyPrayerCache.isMonthlyDataValid(currentLocation: _london);

        await saveMonthlyAt(
          _london,
          method: CalculationMethod.north_america,
          madhab: Madhab.hanafi,
        );
        expect(isValid(), isTrue, reason: 'بريطانيا حنفية في الملف');

        await saveMonthlyAt(
          _london,
          method: CalculationMethod.north_america,
          madhab: Madhab.shafi,
        );
        expect(isValid(), isFalse);
      },
    );

    test(
      '9ج. الشهري: تركيا بلا SHAFI — كاش الشهر الشافعي (بُني قبل 06-ج) غير صالح فيُعاد بناؤه، والحنفي صالح',
      () async {
        await seedStoredLocation(
          at: _ankara,
          city: 'Ankara',
          country: 'Turkey',
          countryCode: 'TR',
        );
        bool isValid() =>
            MonthlyPrayerCache.isMonthlyDataValid(currentLocation: _ankara);

        await saveMonthlyAt(
          _ankara,
          method: CalculationMethod.turkey,
          madhab: Madhab.shafi,
        );
        expect(isValid(), isFalse, reason: 'تركيا حنفية في الملف بعد 06-ج');

        await saveMonthlyAt(
          _ankara,
          method: CalculationMethod.turkey,
          madhab: Madhab.hanafi,
        );
        expect(isValid(), isTrue);
      },
    );

    test(
      '10. اليومي fromJson: كاش شافعي لمستخدم بريطاني بلا SHAFI ← false؛ وحنفي ← true وisHanafi صحيح',
      () async {
        await seedStoredLocation(
          at: _london,
          city: 'London',
          country: 'United Kingdom',
          countryCode: 'GB',
        );
        final params = CalculationMethod.north_america.getParameters();

        expect(
          AdhanState().fromJson(
            _dailyCacheOf(
              params,
              at: _london,
              madhab: 'shafi',
              isHanafi: false,
            ),
          ),
          isFalse,
          reason: 'المتوقع الحنفي: كاش العصر الشافعي لا يُقبل',
        );

        final restored = AdhanState();
        expect(
          restored.fromJson(
            _dailyCacheOf(
              params,
              at: _london,
              madhab: 'hanafi',
              isHanafi: false,
            ),
          ),
          isTrue,
        );
        expect(restored.isHanafi, isTrue);
        expect(restored.params.madhab, Madhab.hanafi);
      },
    );

    test(
      '11. Minor-8: غير متصل + موقع نشط + كاش شهري بمذهب مخالف ← اليوم والتاريخ المختار بالمذهب المتوقع، والكاش محو',
      () async {
        // اليمن شافعية بلا SHAFI؛ والكاش الشهري حنفي (ببناء قديم).
        await seedStoredLocation(
          at: _sanaa,
          city: 'Sanaa',
          country: 'Yemen',
          countryCode: 'YE',
        );
        await saveMonthlyAt(
          _sanaa,
          method: CalculationMethod.umm_al_qura,
          madhab: Madhab.hanafi,
        );
        final controller = registerControllers();
        Get.find<GeneralController>().state.activeLocation.value = true;
        ConnectionController.instance.connectionStatus.value =
            ConnectivityStatus.offline;

        await controller.initializeStoredAdhan();
        await settle();

        final state = controller.state;
        // مواقيت اليوم تُبنى محليًا بالمذهب المتوقع، لا تُحمَّل من الكاش المخالف
        expect(state.prayerTimes, isNotNull);
        expect(state.params.madhab, Madhab.shafi);
        expect(PrayerCacheManager.getCachedPrayerData(), isNotNull);
        // والكاش الشهري المرفوض لا يُترك في مكانه
        expect(
          MonthlyPrayerCache.dataForMonth(DateTime.now()),
          isNull,
          reason: 'الكاش الشهري بمذهب مخالف يُمحى',
        );

        // تاريخ آخر في الشهر نفسه: كان يُخدم من الكاش الشهري بلا فحص صلاحية
        final otherDay = anotherDayThisMonth();
        await controller.updateSelectedDate(otherDay);

        final selected = state.selectedDatePrayerTimes;
        expect(selected, isNotNull, reason: 'يُحسب يدويًا لا من الكاش المرفوض');
        expect(selected!.calculationParameters.madhab, Madhab.shafi);
        final shafiAsr = asrWith(
          state.coordinates,
          state.dateComponents,
          state.params,
          Madhab.shafi,
        );
        final hanafiAsr = asrWith(
          state.coordinates,
          state.dateComponents,
          state.params,
          Madhab.hanafi,
        );
        expect(shafiAsr, isNot(hanafiAsr), reason: 'الموقع والتاريخ يفرّقان');
        expect(selected.asr, shafiAsr);
        expect(selected.asr, isNot(hanafiAsr));
      },
    );

    test(
      '11ب. غير متصل + كاش شهري صالح (شافعي في اليمن) ← يُقبل ولا يُمحى',
      () async {
        await seedStoredLocation(
          at: _sanaa,
          city: 'Sanaa',
          country: 'Yemen',
          countryCode: 'YE',
        );
        await saveMonthlyAt(
          _sanaa,
          method: CalculationMethod.umm_al_qura,
          madhab: Madhab.shafi,
        );
        final controller = registerControllers();
        Get.find<GeneralController>().state.activeLocation.value = true;
        ConnectionController.instance.connectionStatus.value =
            ConnectivityStatus.offline;

        await controller.initializeStoredAdhan();
        await settle();

        expect(controller.state.prayerTimes, isNotNull);
        expect(controller.state.params.madhab, Madhab.shafi);
        // الفحص لا يفرّغ كاشًا سليمًا: يبقى في مكانه لخدمة بقية أيام الشهر
        expect(MonthlyPrayerCache.dataForMonth(DateTime.now()), isNotNull);
        expect(
          MonthlyPrayerCache.getPrayerTimesForDate(anotherDayThisMonth()),
          isNotNull,
        );
      },
    );
  });

  group('الشاشة والمدن والتاريخ المختار', () {
    test(
      '12. المدن: مستخدم بريطاني بلا SHAFI ← getForCity لمدينة يمنية ← حنفي',
      () async {
        await seedStoredLocation(
          at: _london,
          city: 'London',
          country: 'United Kingdom',
          countryCode: 'GB',
        );
        await hydrateFromStorage();

        const city = SavedCity(
          id: '15.36940,44.19100',
          name: 'Sanaa',
          countryDisplay: 'اليمن',
          countryRaw: 'Yemen',
          countryCode: 'YE',
          latitude: 15.3694,
          longitude: 44.1910,
          sortOrder: 0,
        );
        final result = await CityPrayerTimesService().getForCity(
          city,
          timeZoneId: 'Asia/Riyadh',
        );

        // طريقة المدينة كما هي، والمذهب لمستخدم التطبيق لا لبلد المدينة
        expect(result.params.method, CalculationMethod.umm_al_qura);
        expect(result.params.madhab, Madhab.hanafi);
      },
    );

    test(
      '13. Minor-3: SHAFI=true ثم تاريخ غدٍ (بلا كاش له) ← عصر التاريخ المختار حنفي',
      () async {
        // السعودية شافعية في الملف: الاختيار اليدوي هو ما يفرّق هنا.
        await GetStorage().write(SHAFI, true);
        await seedStoredLocation();
        final controller = registerControllers();
        Get.find<GeneralController>().state.activeLocation.value = true;
        expect(await controller.hydratePrayerStateFromStorage(), isTrue);
        // تصريف رد نداء تحديث الويدجت المؤجل (500ms) داخل هذا الاختبار
        await settle();
        // بلا كاش شهري: تاريخ غدٍ لا يُخدم من كاش فيُحسب يدويًا.
        final now = DateTime.now();
        final tomorrow = DateTime(now.year, now.month, now.day + 1);
        // ملء الحالة صار يكتب الكاش الشهري (الإصلاح 13): يُمسح ليُختبر المسار اليدوي.
        await GetStorage().remove('MONTHLY_PRAYER_DATA_BY_MONTH_V2');
        await GetStorage().remove(MonthlyPrayerCache.MONTHLY_PRAYER_DATA);

        await controller.updateSelectedDate(tomorrow);

        final state = controller.state;
        expect(state.selectedDatePrayerTimes, isNotNull);
        final hanafiAsr = asrWith(
          state.coordinates,
          state.dateComponents,
          state.params,
          Madhab.hanafi,
        );
        final shafiAsr = asrWith(
          state.coordinates,
          state.dateComponents,
          state.params,
          Madhab.shafi,
        );
        expect(hanafiAsr, isNot(shafiAsr), reason: 'الموقع والتاريخ يفرّقان');
        expect(state.selectedDatePrayerTimes!.asr, hanafiAsr);
        expect(state.selectedDatePrayerTimes!.asr, isNot(shafiAsr));
      },
    );

    group('14. getShared/onInit في متحكم حقيقي', () {
      // المتحكم الحقيقي (onInit لم يُتجاوز) مسجَّل في GetX قبل أي استدعاء
      // لـAdhanController.instance؛ والموقع غير نشط فلا مؤقتات. (ومع بدء الملف
      // بلا رأس — انظر setUp — يمرّ onInit بـgetShared ثم يعود، كما في استيقاظ
      // الخلفية؛ والمذهب يُحمَّل في الحالين قبل ذلك.)
      AdhanController realController() {
        Get.put<GeneralController>(_TestGeneralController(), permanent: true);
        return Get.put<AdhanController>(AdhanController(), permanent: true);
      }

      Future<void> seedBritain() => seedStoredLocation(
        at: _london,
        city: 'London',
        country: 'United Kingdom',
        countryCode: 'GB',
      );

      test('بريطاني بلا SHAFI ← state.isHanafi صحيح بعد أول بناء', () async {
        await seedBritain();

        final controller = realController();
        await controller.hydratePrayerStateFromStorage();
        await settle();

        expect(controller.state.params.madhab, Madhab.hanafi);
        expect(controller.state.isHanafi, isTrue);
      });

      test(
        '14ب. إقلاع بارد: العلم يُزامَن بعد اكتمال تحميل المستودع بلا حاجة إلى بناء',
        () async {
          await seedBritain();
          CountryDefaultsRepository.reset();

          final controller = realController();
          // لحظة onInit لم يكتمل التحميل: القيمة حينها افتراض مؤقت
          expect(CountryDefaultsRepository.isLoaded, isFalse);

          await CountryDefaultsRepository.load();
          await Future<void>.delayed(Duration.zero);

          expect(
            controller.state.isHanafi,
            isTrue,
            reason: 'دون إعادة المزامنة يظهر الشافعي حتى أول بناء',
          );
          // وبلا بناء: لم تُحسب المواقيت (onInit بلا رأس يمرّ بـgetShared ثم يعود)
          expect(controller.state.prayerTimes, isNull);
        },
      );
    });

    group('موقع غير نشط (التحديد التلقائي للواجهة يعمل من المخزَّن)', () {
      Future<AdhanController> hydratedInYemen() async {
        await seedStoredLocation(
          at: _sanaa,
          city: 'Sanaa',
          country: 'Yemen',
          countryCode: 'YE',
        );
        final controller = await hydrateFromStorage();
        expect(controller.state.params.madhab, Madhab.shafi);
        return controller;
      }

      test(
        '15. بعد hanafiOnTap(true) في اليمن ← المعاملات حنفية دون إعادة تشغيل',
        () async {
          // hanafiOnTap يعيد الجدولة في الفرع غير النشط أيضًا: بديل هادئ بدل
          // المتحكم الحقيقي (onInit ثقيل بشبكة) — كما في 16.
          Get.put<PrayersNotificationsCtrl>(
            _QuietNotificationsCtrl(),
            permanent: true,
          );
          final controller = await hydratedInYemen();
          final asrBefore = controller.state.prayerTimes!.asr;

          await controller.hanafiOnTap(true);
          await settle();

          expect(controller.state.params.madhab, Madhab.hanafi);
          expect(controller.state.isHanafi, isTrue);
          expect(
            controller.state.prayerTimes!.asr,
            isNot(asrBefore),
            reason: 'مواقيت اليوم تُعاد بالمذهب الجديد في الجلسة نفسها',
          );
          expect(controller.state.isLoadingPrayerData.value, isFalse);
          // والاختيار مكتوب فيبدأ به حتى في متحكم جديد
          expect(GetStorage().read(SHAFI), isTrue);
        },
      );

      test(
        '15ب. وبلا موقع مخزَّن: hanafiOnTap لا يترك مؤشر التحميل دائرًا',
        () async {
          Get.put<PrayersNotificationsCtrl>(
            _QuietNotificationsCtrl(),
            permanent: true,
          );
          final controller = registerControllers() as _TestAdhanController;

          await controller.hanafiOnTap(true);

          expect(controller.state.prayerTimes, isNull);
          expect(controller.state.isLoadingPrayerData.value, isFalse);
          // الاختيار غيّر state.isHanafi: أزرار المذهب تُعاد مع مؤشر التحميل
          expect(
            controller.rebuilt('init_athan'),
            isTrue,
            reason: 'GetBuilder(id: init_athan) في set_timing_calculations',
          );
          expect(GetStorage().read(SHAFI), isTrue);
          // وبلا إعادة حساب ناجحة لا إعادة جدولة
          expect(
            iqamaScheduledFlag(),
            isNull,
            reason: 'إعادة الجدولة في غير النشط فقط عند نجاح إعادة الحساب',
          );
        },
      );

      test(
        '16. بعد hanafiOnTap أُعيدت جدولة الإشعارات (علم iqama_notifications_scheduled)',
        () async {
          Get.put<PrayersNotificationsCtrl>(
            _QuietNotificationsCtrl(),
            permanent: true,
          );
          final controller = await hydratedInYemen();
          expect(iqamaScheduledFlag(), isNull);

          await controller.hanafiOnTap(true);
          await settle();

          expect(
            iqamaScheduledFlag(),
            isFalse,
            reason: 'تبديل المذهب يغيّر العصر فتُعاد جدولة الإشعارات',
          );
        },
      );
    });

    test(
      '16ب. موقع نشط: بعد hanafiOnTap أُعيدت جدولة الإشعارات أيضًا',
      () async {
        Get.put<PrayersNotificationsCtrl>(
          _QuietNotificationsCtrl(),
          permanent: true,
        );
        await seedStoredLocation(
          at: _sanaa,
          city: 'Sanaa',
          country: 'Yemen',
          countryCode: 'YE',
        );
        final controller = registerControllers();
        Get.find<GeneralController>().state.activeLocation.value = true;
        expect(await controller.hydratePrayerStateFromStorage(), isTrue);
        await settle();
        expect(controller.state.prayerTimes, isNotNull);
        expect(iqamaScheduledFlag(), isNull);

        await controller.hanafiOnTap(true);
        await settle();

        expect(controller.state.params.madhab, Madhab.hanafi);
        expect(iqamaScheduledFlag(), isFalse);
      },
    );
  });
}
