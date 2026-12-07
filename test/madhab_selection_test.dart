import 'dart:convert';
import 'dart:io';

import 'package:adhan/adhan.dart';
import 'package:aqim/core/services/location/locations.dart';
import 'package:aqim/core/services/services_locator.dart';
import 'package:aqim/core/utils/constants/shared_preferences_constants.dart';
import 'package:aqim/presentation/controllers/general/general_controller.dart';
import 'package:aqim/presentation/prayers/domain/madhab_selection.dart';
import 'package:aqim/presentation/prayers/prayers.dart';
import 'package:aqim/presentation/prayers_of_cites/cites.dart';
import 'package:connectivity_kit/connectivity_kit.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geolocator_platform_interface/geolocator_platform_interface.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:latlong2/latlong.dart';
import 'package:timezone/data/latest.dart' as tz;

/// geolocator بخدمات معطَّلة: لا موضع حيّ يُجلب، فيُحسب من الموقع المخزَّن.
class _DisabledServicesGeolocator extends GeolocatorPlatform {
  @override
  Future<bool> isLocationServiceEnabled() async => false;

  @override
  Future<LocationPermission> checkPermission() async =>
      LocationPermission.whileInUse;

  @override
  Future<LocationPermission> requestPermission() async =>
      LocationPermission.whileInUse;

  @override
  Future<Position> getCurrentPosition({LocationSettings? locationSettings}) {
    throw const LocationServiceDisabledException();
  }
}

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

/// موقع مكة الذي تُبنى عليه مواقيت الاختبارات.
const _makkah = LatLng(21.4225, 39.8262);

/// كاش يومي بالحقول التي يقرأها fromJson (الأوقات يُعيد حسابها بنفسه)؛
/// [madhab] و[isHanafi] كما كُتبا في الكاش.
Map<String, dynamic> _dailyCache({
  required String madhab,
  required bool isHanafi,
}) => {
  'latitude': _makkah.latitude,
  'longitude': _makkah.longitude,
  'method': 'umm_al_qura',
  'fajrAngle': 18.5,
  'ishaInterval': 90,
  'madhab': madhab,
  'highLatitudeRule': 'HighLatitudeRule.middle_of_the_night',
  'isHanafi': isHanafi,
};

/// انقلاب المذهب: اختيار «حنفي» كان يُحسب شافعيًا والعكس في الشاشة الرئيسية
/// (المسار الرئيسي، الإشعارات، الودجت)، ومن لم يختر مذهبًا كان يُعرض له «حنفي»
/// بينما حسابه شافعي. الإصلاح: مصدر واحد للتحويل `true` = حنفي، والافتراضي
/// شافعي في الحساب والواجهة معًا.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // مجلد واحد للملف كله: GetStorage يكتب بـflush مؤجَّل قد يقع بعد نهاية
  // الاختبار، وحذف مجلد كل اختبار في tearDown كان يرمي PathNotFoundException.
  late Directory tempDir;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('aqim_madhab_selection');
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
    // ترحيل رمز الدولة غير الحاجب (03أ) يطلق من كل تهيئة مواقيت: يُطفأ هنا
    // فلا يرمي بلا خدمة اتصال ولا يحاول طلب شبكة.
    AdhanController.enableBackgroundCountryCodeMigration = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async => tempDir.path,
        );
    await GetStorage.init();
    await GetStorage().erase();
  });

  tearDown(() async {
    await GetStorage().save(); // تصريف أي كتابات معلقة قبل إعادة التهيئة
    Get.reset();
  });

  /// بذرة موقع مخزَّن (مكة) كما لو أن المستخدم فعّل الموقع سابقًا.
  Future<void> seedStoredLocation() => GetStorage().write(CURRENT_LOCATION, {
    'latitude': 21.4225,
    'longitude': 39.8262,
    'city': 'Makkah',
    'country': 'Saudi Arabia',
    'timestamp': DateTime.now().toIso8601String(),
  });

  /// يسجّل المتحكمين الاختباريين — قبل أي استدعاء لـAdhanController.instance
  /// (يستخدم putOrFind فيبني المتحكم الحقيقي ثقيل onInit إن لم يُجد).
  AdhanController registerControllers() {
    Get.put<GeneralController>(_TestGeneralController(), permanent: true);
    return Get.put<AdhanController>(_TestAdhanController(), permanent: true);
  }

  /// يملأ الحالة من المخزَّن وحده (بلا موقع حي ولا شبكة) عبر نقطة الدخول نفسها
  /// التي يستخدمها مسار من أطفأ تحديد الموقع.
  Future<AdhanController> hydrateFromStorage() async {
    final controller = registerControllers();
    final hydrated = await controller.hydratePrayerStateFromStorage();
    // تصريف رد نداء تحديث الويدجت المؤجل (500ms) داخل حدود الاختبار
    await Future<void>.delayed(const Duration(milliseconds: 700));
    expect(hydrated, isTrue, reason: 'يجب أن تُملأ الحالة من الموقع المخزَّن');
    return controller;
  }

  group('madhabFromSelection (نقية)', () {
    test('true = اختيار الحنفي ← Madhab.hanafi', () {
      expect(madhabFromSelection(true), Madhab.hanafi);
    });

    test('false = اختيار الشافعي ← Madhab.shafi', () {
      expect(madhabFromSelection(false), Madhab.shafi);
    });
  });

  group('المسار الرئيسي (hydratePrayerStateFromStorage)', () {
    test(
      'اختيار حنفي (SHAFI=true) يُحسَب به العصر في المسار الرئيسي',
      () async {
        await GetStorage().write(SHAFI, true);
        await seedStoredLocation();

        final controller = await hydrateFromStorage();

        expect(controller.state.params.madhab, Madhab.hanafi);
        expect(controller.state.prayerTimes, isNotNull);
        // الواجهة تقرأ isHanafi: يجب أن يطابق ما حُسِب به فعلًا
        expect(controller.state.isHanafi, isTrue);
      },
    );

    test('اختيار شافعي (SHAFI=false) يُحسَب به العصر', () async {
      await GetStorage().write(SHAFI, false);
      await seedStoredLocation();

      final controller = await hydrateFromStorage();

      expect(controller.state.params.madhab, Madhab.shafi);
      expect(controller.state.isHanafi, isFalse);
    });

    test('من لم يختر مذهبًا: الحساب والواجهة شافعيان', () async {
      await seedStoredLocation();

      final controller = await hydrateFromStorage();

      expect(controller.state.params.madhab, Madhab.shafi);
      expect(controller.state.isHanafi, isFalse);
    });
  });

  group('صلاحية الكاش الشهري', () {
    /// يزرع كاش الشهر الحالي بالموقع نفسه وبمذهب [madhab].
    Future<void> saveCacheWith(Madhab madhab) {
      final now = DateTime.now();
      return MonthlyPrayerCache.saveMonthlyPrayerData(
        location: _makkah,
        params: CalculationMethod.umm_al_qura.getParameters()..madhab = madhab,
        month: DateTime(now.year, now.month, 1),
      );
    }

    bool isValid() =>
        MonthlyPrayerCache.isMonthlyDataValid(currentLocation: _makkah);

    test('بلا مفتاح SHAFI: الكاش الشافعي صالح والحنفي غير صالح', () async {
      await seedStoredLocation();
      await saveCacheWith(Madhab.shafi);
      expect(isValid(), isTrue, reason: 'الشافعي = الافتراضي عند غياب SHAFI');

      await saveCacheWith(Madhab.hanafi);
      expect(isValid(), isFalse);
    });

    test('SHAFI=true: الكاش الحنفي صالح فقط', () async {
      await GetStorage().write(SHAFI, true);
      await seedStoredLocation();

      await saveCacheWith(Madhab.hanafi);
      expect(isValid(), isTrue);

      await saveCacheWith(Madhab.shafi);
      expect(isValid(), isFalse);
    });

    test('SHAFI=false: الكاش الشافعي صالح فقط', () async {
      await GetStorage().write(SHAFI, false);
      await seedStoredLocation();

      await saveCacheWith(Madhab.shafi);
      expect(isValid(), isTrue);

      await saveCacheWith(Madhab.hanafi);
      expect(isValid(), isFalse);
    });
  });

  group('تسلسل AdhanState', () {
    /// حالة مكتملة المواقيت بمذهب [madhab] في المعاملات.
    AdhanState stateWith(Madhab madhab) {
      final params = CalculationMethod.umm_al_qura.getParameters()
        ..madhab = madhab;
      final state = AdhanState()
        ..coordinates = Coordinates(_makkah.latitude, _makkah.longitude)
        ..dateComponents = DateComponents.from(DateTime.now())
        ..params = params;
      state.prayerTimes = PrayerTimes(
        state.coordinates,
        state.dateComponents,
        params,
      );
      state.sunnahTimes = SunnahTimes(state.prayerTimes!);
      return state;
    }

    // من اختار الحنفي: كاشُه الحنفي متسق مع اختياره المخزَّن فيُقبل (انظر فحص
    // fromJson أدناه).
    test(
      'isHanafi=true ومعاملات حنفية تُستعاد كما هي عبر toJson/fromJson',
      () async {
        await GetStorage().write(SHAFI, true);
        await seedStoredLocation();
        final original = stateWith(Madhab.hanafi)..isHanafi = true;

        final restored = AdhanState();
        expect(restored.fromJson(original.toJson()), isTrue);

        expect(restored.isHanafi, isTrue);
        expect(restored.params.madhab, Madhab.hanafi);
      },
    );

    // العلم يتبع التخزين (المصدر الموثوق) لا علم الكاش.
    test('SHAFI=true مع JSON isHanafi=false ← العلم true', () async {
      await GetStorage().write(SHAFI, true);
      await seedStoredLocation();
      final json = (stateWith(Madhab.hanafi)..isHanafi = false).toJson();

      final restored = AdhanState();
      expect(restored.fromJson(json), isTrue);

      expect(restored.isHanafi, isTrue);
    });

    test('غياب SHAFI مع JSON isHanafi=true ← العلم false', () async {
      await seedStoredLocation();
      final json = (stateWith(Madhab.shafi)..isHanafi = true).toJson();

      final restored = AdhanState();
      expect(restored.fromJson(json), isTrue);

      expect(restored.isHanafi, isFalse);
    });
  });

  group('الكاش اليومي في fromJson', () {
    test(
      'كاش بالبناء القديم (madhab=shafi مع SHAFI=true) غير صالح ← false',
      () async {
        await GetStorage().write(SHAFI, true);

        // كتبه البناء القديم لمن اختار الحنفي: كان اختيارُ الحنفي يُحسَب
        // شافعيًا (انقلاب المذهب)
        final stale = _dailyCache(madhab: 'shafi', isHanafi: true);

        expect(
          AdhanState().fromJson(stale),
          isFalse,
          reason:
              'الكاش يخالف اختيار المستخدم المخزَّن فيُعاد الحساب بدل إبقائه',
        );
      },
    );

    test('كاش متسق مع الاختيار المخزَّن ← true', () async {
      await seedStoredLocation();
      // (SHAFI المخزَّن، مذهب الكاش): بلا مفتاح أولًا لأن setUp تمحو التخزين
      const consistent = <(bool?, String)>[
        (null, 'shafi'),
        (true, 'hanafi'),
        (false, 'shafi'),
      ];
      final box = GetStorage();

      for (final (selection, madhab) in consistent) {
        if (selection == null) {
          await box.remove(SHAFI);
        } else {
          await box.write(SHAFI, selection);
        }
        final restored = AdhanState();
        final cache = _dailyCache(madhab: madhab, isHanafi: selection ?? false);

        expect(
          restored.fromJson(cache),
          isTrue,
          reason: 'SHAFI=$selection مع madhab=$madhab كاش متسق فلا يُرفض',
        );
        expect(
          restored.params.madhab,
          madhab == 'hanafi' ? Madhab.hanafi : Madhab.shafi,
        );
      }
    });

    // كاش لمن لم يختر مذهبًا كما كتبه البناء القديم: مذهبه شافعي (صحيح) مع
    // علم «حنفي» هو الافتراضي القديم الخاطئ؛ يُقبل مذهبُه، والعلم من التخزين.
    test(
      'كاش بلا مفتاح SHAFI (madhab=shafi, isHanafi=true) يُقبل وعلمُه false',
      () async {
        await seedStoredLocation();
        final oldNoChoiceCache = _dailyCache(madhab: 'shafi', isHanafi: true);

        final restored = AdhanState();
        expect(restored.fromJson(oldNoChoiceCache), isTrue);
        expect(
          restored.isHanafi,
          isFalse,
          reason: 'العلم يتبع التخزين (لا اختيار = شافعي) لا علم الكاش',
        );
      },
    );

    test('كاش مرفوض يترك الحالة كما كانت قبل النداء', () async {
      await GetStorage().write(SHAFI, true);
      await seedStoredLocation();
      final state = AdhanState();
      expect(
        state.fromJson(_dailyCache(madhab: 'hanafi', isHanafi: true)),
        isTrue,
      );
      final paramsBefore = state.params;
      final coordinatesBefore = state.coordinates;
      final prayerTimesBefore = state.prayerTimes;

      // كاش بموقع آخر ومذهب يخالف الاختيار المخزَّن
      final rejected = {
        ..._dailyCache(madhab: 'shafi', isHanafi: false),
        'latitude': 24.7136,
      };

      expect(state.fromJson(rejected), isFalse);

      expect(identical(state.params, paramsBefore), isTrue);
      expect(identical(state.coordinates, coordinatesBefore), isTrue);
      expect(identical(state.prayerTimes, prayerTimesBefore), isTrue);
      expect(state.isHanafi, isTrue);
    });
  });

  test('الشاشة الرئيسية وقسم المدن تتفقان على مذهب المستخدم', () async {
    await GetStorage().write(SHAFI, true);
    await seedStoredLocation();
    final controller = await hydrateFromStorage();

    const city = SavedCity(
      id: '24.71360,46.67530',
      name: 'Riyadh',
      countryDisplay: 'الرياض',
      countryRaw: 'Saudi Arabia',
      latitude: 24.7136,
      longitude: 46.6753,
      sortOrder: 0,
    );
    final result = await CityPrayerTimesService().getForCity(
      city,
      timeZoneId: 'Asia/Riyadh',
    );

    // المنطقة الزمنية الممرَّرة تُستخدم مباشرة بلا طلب شبكي
    expect(result.timeZoneId, 'Asia/Riyadh');
    expect(result.params.madhab, Madhab.hanafi);
    expect(result.params.madhab, controller.state.params.madhab);
  });

  group('AdhanController.onInit', () {
    // المتحكم الحقيقي (onInit لم يُتجاوز): العلم يُحمّل من التخزين منذ بدء
    // المتحكم وإن لم يكن الموقع مفعّلًا — قبل أي hydrate أو بناء معاملات.
    test('يحمّل اختيار المذهب من التخزين وإن لم يكن الموقع مفعّلًا', () async {
      await GetStorage().write(SHAFI, true);
      Get.put<GeneralController>(_TestGeneralController(), permanent: true);
      Get.find<GeneralController>().state.activeLocation.value = false;

      final controller = AdhanController();
      await controller.onInit();

      expect(controller.state.isHanafi, isTrue);
    });
  });

  // آخر الملف عمدًا: Location مفردٌ على مستوى العملية ولا يُعاد ضبطه،
  // فاستعادته من التخزين هنا لا يتسرّب إلى اختبار لاحق.
  group('initializeStoredAdhan بلا getShared', () {
    late GeolocatorPlatform originalGeolocator;

    setUp(() async {
      // initializeStoredAdhan يقرأ ConnectionController.instance: الخدمة أولًا
      // ثم المتحكم — كما في التطبيق؛ وإلا رمى connectivity_kit.
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(
        const MethodChannel('dev.fluttercommunity.plus/connectivity'),
        (call) async => <String>['wifi'],
      );
      messenger.setMockMethodCallHandler(
        const MethodChannel('dev.fluttercommunity.plus/connectivity_status'),
        (call) async => null,
      );
      await ServicesLocator.registerConnectionService(
        service: ConnectionService(
          options: const ConnectionOptions(enableReachability: false),
        ),
      );
      // تصريف المهام الدقيقة حتى تُحسم حالة الاتصال إلى "متصل"
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);

      // خدمات موقع معطَّلة: لا جلب موقع حيّ
      originalGeolocator = GeolocatorPlatform.instance;
      GeolocatorPlatform.instance = _DisabledServicesGeolocator();
    });

    tearDown(() async {
      GeolocatorPlatform.instance = originalGeolocator;
      await Get.find<ConnectionService>().dispose();
    });

    /// يبذر اختيار الحنفي والموقع المخزَّن، ويسجّل المتحكمين بلا getShared
    /// (onInit معطَّل) ولا hydrate: كإقلاعٌ بلا موقع تلقائي ثم تفعيله داخل
    /// الجلسة.
    Future<AdhanController> registerWithoutGetShared() async {
      await GetStorage().write(SHAFI, true);
      await seedStoredLocation();
      Location.instance.restoreFromStorage();

      final controller = registerControllers();
      Get.find<GeneralController>().state.activeLocation.value = true;
      return controller;
    }

    /// تصريف رد نداء تحديث الويدجت المؤجل (500ms) داخل حدود الاختبار
    Future<void> settle() =>
        Future<void>.delayed(const Duration(milliseconds: 700));

    test(
      'بناء المعاملات بلا getShared يقرأ المذهب من التخزين لا من قيمة الحقل',
      () async {
        final controller = await registerWithoutGetShared();

        await controller.initializeStoredAdhan(forceUpdate: true);
        await settle();

        expect(controller.state.prayerTimes, isNotNull);
        expect(
          controller.state.params.madhab,
          Madhab.hanafi,
          reason: 'SHAFI=true مخزَّن يجب أن يُحسَب به العصر',
        );
        expect(controller.state.isHanafi, isTrue);
      },
    );

    test(
      'كاش يومي من البناء القديم يُرفض ويُعاد حسابه بمذهب المستخدم',
      () async {
        final controller = await registerWithoutGetShared();
        // كاش يومي صالح لليوم كتبه البناء القديم (عصرٌ شافعي لمن اختار الحنفي)
        PrayerCacheManager.savePrayerData(
          _dailyCache(madhab: 'shafi', isHanafi: true),
          _makkah,
        );

        await controller.initializeStoredAdhan();
        await settle();

        expect(controller.state.prayerTimes, isNotNull);
        // العصر المعروض محسوبٌ بالحنفي، لا مستعادٌ من الكاش القديم (معاملات
        // الحالة قد تُعاد بناءها على أي حال، فلا تكفي وحدها دليلًا).
        final params = controller.state.params;
        final coordinates = controller.state.coordinates;
        final dateComponents = controller.state.dateComponents;
        final hanafiAsr = PrayerTimes(coordinates, dateComponents, params).asr;
        params.madhab = Madhab.shafi;
        final shafiAsr = PrayerTimes(coordinates, dateComponents, params).asr;
        params.madhab = Madhab.hanafi;
        expect(
          hanafiAsr,
          isNot(shafiAsr),
          reason: 'الموقع والتاريخ يفرّقان بين المذهبين',
        );
        expect(
          controller.state.prayerTimes!.asr,
          hanafiAsr,
          reason:
              'رفض الكاش القديم يجب أن يقود إلى إعادة حساب لا إلى حالة فارغة',
        );
        // الكاش يُعاد كتابته متسقًا مع الاختيار فلا يُرفض مرة أخرى
        final rewritten =
            jsonDecode(GetStorage().read(PRAYER_TIME) as String)
                as Map<String, dynamic>;
        expect(rewritten['madhab'], 'hanafi');
        expect(AdhanState().fromJson(rewritten), isTrue);
      },
    );
  });
}
