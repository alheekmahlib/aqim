import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:adhan/adhan.dart';
import 'package:aqim/core/services/background_services.dart';
import 'package:aqim/core/services/location/locations.dart';
import 'package:aqim/core/services/prayer_background_manager.dart';
import 'package:aqim/core/services/services_locator.dart';
import 'package:aqim/core/utils/constants/shared_preferences_constants.dart';
import 'package:aqim/presentation/controllers/general/general_controller.dart';
import 'package:aqim/presentation/prayers/data/country_defaults/country_defaults_repository.dart';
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

/// موقع مكة (السعودية) الذي تُبنى عليه مواقيت الاختبارات.
const _makkah = LatLng(21.4225, 39.8262);

/// صنعاء — موقعٌ رمزه YE، ويُبذر اسمه كما يكتبه مسار الخريطة (لغة التطبيق).
const _sanaa = LatLng(15.3694, 44.1910);

/// مفتاح كاش الترميز العكسي (بلا رفع إصدار: القرار 4).
const _reverseCacheKey = 'NOMINATIM_REVERSE_CACHE_V1';

/// جواب Nominatim العكسي لصنعاء كما يعيده الخادم (country_code بأحرف صغيرة).
const _yemenReverseResponse = <String, dynamic>{
  'address': {'city': 'Sanaa', 'country': 'Yemen', 'country_code': 'ye'},
};

/// موضع جيولوكيتر كما يكتبه كتّاب الموقع.
Position _positionAt(LatLng at) => Position(
  latitude: at.latitude,
  longitude: at.longitude,
  timestamp: DateTime.now(),
  accuracy: 0,
  altitude: 0,
  heading: 0,
  speed: 0,
  speedAccuracy: 0,
  altitudeAccuracy: 0,
  headingAccuracy: 0,
);

/// مفتاح كاش الترميز العكسي كما يبنيه الخدمة (تقريب 4 منازل ثم اللغة).
String _reverseCacheId(LatLng at) {
  double round4(double value) => (value * 10000).round() / 10000;
  return '${round4(at.latitude)},${round4(at.longitude)}:en';
}

/// كاش يومي بالحقول التي يكتبها toJson لمعاملات [params] ويقرأها fromJson.
Map<String, dynamic> _dailyCacheOf(CalculationParameters params) => {
  'latitude': _makkah.latitude,
  'longitude': _makkah.longitude,
  'method': params.method.name,
  'fajrAngle': params.fajrAngle,
  'ishaAngle': params.ishaAngle,
  'ishaInterval': params.ishaInterval,
  'madhab': 'shafi',
  'highLatitudeRule': 'HighLatitudeRule.middle_of_the_night',
  'isHanafi': false,
};

/// رمز الدولة (ISO-3166 alpha-2) عبر كل المسارات — الإصلاح 03 مرحلة أ.
///
/// كان التطبيق لا يعرف رمز دولة الموقع في أي مسار، فيُختار بالاسم الإنجليزي وحده؛
/// ومسار الخريطة يخزّن الاسم بلغة التطبيق (أو 'غير معروف') فلا يطابق شيئًا ويقع
/// على الاحتياطي. الإصلاح: الرمز مصدر الحساب في كل كتّاب الموقع (الموقع التلقائي،
/// الخريطة، المدن المحفوظة) والاسم للعرض؛ والمواقع القديمة بلا رمز تُرحَّل بلا
/// تدخل: يُعلَّم رمزها من اسمها حين يُعرف، وإلا بترميز عكسي واحد غير حاجب.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // مجلد واحد للملف كله: GetStorage يكتب بـflush مؤجَّل قد يقع بعد نهاية الاختبار.
  late Directory tempDir;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('aqim_country_code_wiring');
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
    // بدء بلا رأس (كاستيقاظ خلفية): يمنع إطلاق إعادة الجدولة المؤجَّلة بعد
    // السبلاش، وهي تنتظر مهلةً (10 ثوانٍ للإطار الأول على macOS + 5 ثوانٍ) ثم
    // تكتب علمَ الجدولة نفسه الذي ترصده 23/23ب، فبدون تعطيلها صار «العلم غائبٌ
    // قبل الترحيل» رهينَ سرعة الآلة (قيس: كُتب عند الثانية 15.3 من بدء الملف
    // بلا نداء صريح، والاختبارات تنتهي عند ~14.5 ث منفردةً).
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
    // صندوق الأصوات: متحكم الإشعارات الحقيقي (يُبنى عند أول instance بعد إعادة
    // الجدولة في الترحيل) يقرأه في onInit، كما يُهيَّأ في إقلاع التطبيق.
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
  /// كليًّا (خريطة قديمة من قبل معرفة الرمز).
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

  /// الخريطة المخزَّنة الحالية لمفتاح الموقع.
  Map<String, dynamic> storedLocationMap() =>
      Map<String, dynamic>.from(GetStorage().read(CURRENT_LOCATION) as Map);

  /// يبذر مدخلًا في كاش الترميز العكسي للغة الافتراضية (en).
  Future<void> seedReverseCache(LatLng at, Map<String, dynamic> entry) =>
      GetStorage().write(_reverseCacheKey, {_reverseCacheId(at): entry});

  /// يسجّل المتحكمين الاختباريين — قبل أي استدعاء لـAdhanController.instance
  /// (يستخدم putOrFind فيبني المتحكم الحقيقي ثقيل onInit إن لم يُجد).
  AdhanController registerControllers() {
    Get.put<GeneralController>(_TestGeneralController(), permanent: true);
    return Get.put<AdhanController>(_TestAdhanController(), permanent: true);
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

  /// يزرع كاش الشهر الحالي لمكة بمعاملات [params] ومذهب شافعي (الافتراضي بلا SHAFI).
  Future<void> saveMonthlyWith(CalculationParameters params) {
    final now = DateTime.now();
    return MonthlyPrayerCache.saveMonthlyPrayerData(
      location: _makkah,
      params: params..madhab = Madhab.shafi,
      month: DateTime(now.year, now.month, 1),
    );
  }

  /// صلاحية كاش الشهر الحالي من موقع مكة (المخزَّن نفسه في الاختبارات).
  bool isMonthlyCacheValid() =>
      MonthlyPrayerCache.isMonthlyDataValid(currentLocation: _makkah);

  group('نقية (بلا تخزين)', () {
    test('1. parseReverseResponse: المدينة والدولة والرمز مكبَّرًا', () {
      final parsed = NominatimReverseGeocodingService.parseReverseResponse({
        'address': {'city': 'Sanaa', 'country': 'Yemen', 'country_code': 'ye'},
      });

      expect(parsed, (city: 'Sanaa', country: 'Yemen', countryCode: 'YE'));
    });

    test('1ب. parseReverseResponse بلا country_code ← رمز فارغ', () {
      final parsed = NominatimReverseGeocodingService.parseReverseResponse({
        'address': {'city': 'Sanaa', 'country': 'Yemen'},
      });

      expect(parsed.city, 'Sanaa');
      expect(parsed.country, 'Yemen');
      expect(parsed.countryCode, '');
    });

    test(
      "1ج. parseReverseResponse بلا address ← ('Unknown', 'Unknown', '')",
      () {
        final parsed = NominatimReverseGeocodingService.parseReverseResponse({
          'place_id': 1,
        });

        expect(parsed, (city: 'Unknown', country: 'Unknown', countryCode: ''));
      },
    );

    test(
      '2. didCountryChange: الرمز أولًا؛ فإن كان الجديد غير معروف فبالاسم',
      () {
        bool changed({
          required String previousName,
          required String previousCode,
          required String name,
          required String code,
        }) => didCountryChange(
          previousName: previousName,
          previousCode: previousCode,
          name: name,
          code: code,
        );

        // رمز جديد مختلف ← true، ولو كان الاسم السابق مجهولًا أو بلغة أخرى
        expect(
          changed(
            previousName: '',
            previousCode: '',
            name: 'اليمن',
            code: 'YE',
          ),
          isTrue,
        );
        expect(
          changed(
            previousName: 'اليمن',
            previousCode: 'YE',
            name: 'السعودية',
            code: 'SA',
          ),
          isTrue,
        );

        // الرمز نفسه ← false، ولو تغيّر الاسم (تغيّر لغة التطبيق لا ينقل المستخدم)
        expect(
          changed(
            previousName: 'Saudi Arabia',
            previousCode: 'SA',
            name: 'السعودية',
            code: 'SA',
          ),
          isFalse,
        );

        // رمز جديد فارغ والاسم تغيّر ← true (كما كان)
        expect(
          changed(
            previousName: 'Yemen',
            previousCode: 'YE',
            name: 'Egypt',
            code: '',
          ),
          isTrue,
        );

        // الاسمان فارغان ← false
        expect(
          changed(previousName: '', previousCode: 'YE', name: '', code: ''),
          isFalse,
        );
        expect(
          changed(previousName: '', previousCode: '', name: '', code: ''),
          isFalse,
        );
      },
    );

    test(
      '3. SavedCity: دورة toJson/fromJson تحفظ countryCode، وcopyWith يبقيه',
      () {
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

        final json =
            jsonDecode(jsonEncode(city.toJson())) as Map<String, dynamic>;
        final restored = SavedCity.fromJson(json);

        expect(json['countryCode'], 'YE');
        expect(restored.countryCode, 'YE');
        expect(restored.countryRaw, 'Yemen');
        expect(city.copyWith(name: 'صنعاء').countryCode, 'YE');
      },
    );

    test("3ب. SavedCity من JSON قديم بلا المفتاح ← countryCode = ''", () {
      final legacy = SavedCity.fromJson({
        'id': '24.71360,46.67530',
        'name': 'Riyadh',
        'countryDisplay': 'الرياض',
        'countryRaw': 'Saudi Arabia',
        'latitude': 24.7136,
        'longitude': 46.6753,
        'sortOrder': 0,
      });

      expect(legacy.countryCode, '');
      // المُنشئ الافتراضي أيضًا
      expect(
        const SavedCity(
          id: 'x',
          name: 'x',
          countryDisplay: 'x',
          countryRaw: 'x',
          latitude: 0,
          longitude: 0,
          sortOrder: 0,
        ).countryCode,
        '',
      );
    });
  });

  group('تخزين', () {
    test(
      '4. updateLocation: بلا countryCode يبقي السابق؛ بـye يخزّن YE؛ وبالفارغ يمحوه',
      () async {
        await seedStoredLocation(countryCode: 'SA');
        Location.instance.restoreFromStorage();
        final riyadh = _positionAt(const LatLng(24.7136, 46.6753));

        // null = لا معلومة جديدة: يبقى آخر رمز معروف
        Location.instance.updateLocation(
          city: 'Riyadh',
          country: 'Saudi Arabia',
          position: riyadh,
        );
        expect(Location.instance.countryCode, 'SA');
        expect(storedLocationMap()['countryCode'], 'SA');

        // قيمة جديدة تُقص وتُكبَّر
        Location.instance.updateLocation(
          city: 'Sanaa',
          country: 'Yemen',
          countryCode: ' ye ',
          position: _positionAt(_sanaa),
        );
        expect(Location.instance.countryCode, 'YE');
        expect(storedLocationMap()['countryCode'], 'YE');

        // '' = مسح صريح
        Location.instance.updateLocation(
          city: 'Sanaa',
          country: 'Yemen',
          countryCode: '',
          position: _positionAt(_sanaa),
        );
        expect(Location.instance.countryCode, '');
        expect(storedLocationMap()['countryCode'], '');
      },
    );

    test(
      "5. restoreFromStorage: خريطة قديمة ← ''؛ خريطة بالرمز ← يُستعاد",
      () async {
        // خريطة قديمة بلا المفتاح
        await seedStoredLocation();
        Location.instance.restoreFromStorage();
        expect(Location.instance.countryCode, '');

        // خريطة بالرمز
        await seedStoredLocation(countryCode: 'YE');
        Location.instance.restoreFromStorage();
        expect(Location.instance.countryCode, 'YE');

        // خريطة بلا إحداثيات صالحة: الرمز يُستعاد أيضًا (قبل العائد المبكر)
        await GetStorage().write(CURRENT_LOCATION, {
          'latitude': 'not-a-number',
          'longitude': null,
          'city': 'صنعاء',
          'country': 'غير معروف',
          Location.countryCodeKey: 'YE',
        });
        Location.instance.restoreFromStorage();
        expect(Location.instance.countryCode, 'YE');
        expect(Location.instance.country, 'غير معروف');
      },
    );

    test('6. updateCoordinates يفرّغ الاسمين ويبقى الرمز', () async {
      await seedStoredLocation(countryCode: 'SA');
      Location.instance.restoreFromStorage();

      Location.instance.updateCoordinates(24.7136, 46.6753);

      expect(Location.instance.city, '');
      expect(Location.instance.country, '');
      expect(Location.instance.countryCode, 'SA');
      expect(storedLocationMap()['countryCode'], 'SA');
    });

    test(
      '7. updateCountryCode: يحفظ بقية المفاتيح؛ وبالفارغ أو بالقيمة نفسها لا يغيّر شيئًا',
      () async {
        // خريطة قديمة بلا المفتاح
        await seedStoredLocation();
        Location.instance.restoreFromStorage();
        final before = storedLocationMap();

        // الفارغ: لا شيء
        Location.instance.updateCountryCode('');
        expect(storedLocationMap(), before);
        expect(Location.instance.countryCode, '');

        // قيمة جديدة: الرمز يُكتب وبقية المفاتيح كما كانت
        Location.instance.updateCountryCode(' SA ');
        final after = storedLocationMap();
        expect(after['countryCode'], 'SA');
        expect(Location.instance.countryCode, 'SA');
        expect({...after}..remove('countryCode'), before);

        // القيمة نفسها (ولو بفرق قصّ أو حالة أحرف): لا شيء
        final writtenAt = after['timestamp'];
        Location.instance.updateCountryCode('sa');
        Location.instance.updateCountryCode('  ');
        expect(storedLocationMap(), after);
        expect(storedLocationMap()['timestamp'], writtenAt);
      },
    );

    test(
      "8. PrayerCacheManager.getStoredCountryCode: 'sa' ← 'SA'؛ وخريطة قديمة ← ''",
      () async {
        // بلا موقع مخزَّن
        expect(PrayerCacheManager.getStoredCountryCode(), '');

        await seedStoredLocation();
        expect(PrayerCacheManager.getStoredCountryCode(), '');

        await seedStoredLocation(countryCode: ' sa ');
        expect(PrayerCacheManager.getStoredCountryCode(), 'SA');
      },
    );

    test("9. كاش الترميز العكسي: سجل قديم ← ''؛ وسجل بـsa ← SA", () async {
      // سجل قديم بلا رمز (بلا رفع لإصدار الكاش)
      await seedReverseCache(_sanaa, {
        'city': 'Sanaa',
        'country': 'Yemen',
        'ts': DateTime.now().toIso8601String(),
      });
      final legacy = await NominatimReverseGeocodingService.instance.reverse(
        latitude: _sanaa.latitude,
        longitude: _sanaa.longitude,
      );
      expect(legacy.city, 'Sanaa');
      expect(legacy.country, 'Yemen');
      expect(legacy.countryCode, '');

      await seedReverseCache(_sanaa, {
        'city': 'Sanaa',
        'country': 'Yemen',
        'countryCode': 'sa',
        'ts': DateTime.now().toIso8601String(),
      });
      final coded = await NominatimReverseGeocodingService.instance.reverse(
        latitude: _sanaa.latitude,
        longitude: _sanaa.longitude,
      );
      expect(coded.countryCode, 'SA');
    });
  });

  group('تكامل — بذر CURRENT_LOCATION ثم hydratePrayerStateFromStorage', () {
    test(
      '10. الاسم الإنجليزي بلا رمز ← أم القرى ويُكتب countryCode = SA في الخريطة',
      () async {
        await seedStoredLocation();
        final seeded = storedLocationMap();
        Location.instance.restoreFromStorage();

        final controller = await hydrateFromStorage();

        expect(controller.state.params.method, CalculationMethod.umm_al_qura);
        expect(
          PrayerCacheManager.getStoredCountryCode(),
          'SA',
          reason: 'تعلّم الرمز من الاسم بلا شبكة',
        );
        expect(Location.instance.countryCode, 'SA');
        // بقية مفاتيح الخريطة المحفوظة كما بُذرت
        final stored = storedLocationMap();
        expect(stored['countryCode'], 'SA');
        for (final key in seeded.keys) {
          expect(stored[key], seeded[key], reason: 'المفتاح $key');
        }
      },
    );

    test(
      '11. الاسم مجهول (غير معروف) والرمز YE ← أم القرى (الرمز أولًا)',
      () async {
        await seedStoredLocation(country: 'غير معروف', countryCode: 'YE');
        Location.instance.restoreFromStorage();

        final controller = await hydrateFromStorage();

        expect(controller.state.params.method, CalculationMethod.umm_al_qura);
        expect(PrayerCacheManager.getStoredCountryCode(), 'YE');
        expect(controller.state.prayerTimes, isNotNull);
      },
    );

    test(
      '18. الكاش يعرف الرمز: موقع رمزه YE واسمه غير معروف — كاش رابطة العالم غير صالح وأم القرى صالح',
      () async {
        await seedStoredLocation(country: 'غير معروف', countryCode: 'YE');
        Location.instance.restoreFromStorage();

        // الحساب بالرمز أولًا
        final controller = await hydrateFromStorage();
        expect(controller.state.params.method, CalculationMethod.umm_al_qura);

        await saveMonthlyWith(
          CalculationMethod.muslim_world_league.getParameters(),
        );
        expect(
          isMonthlyCacheValid(),
          isFalse,
          reason: 'زوايا رابطة العالم تخالف طريقة الدولة (أم القرى)',
        );

        await saveMonthlyWith(CalculationMethod.umm_al_qura.getParameters());
        expect(isMonthlyCacheValid(), isTrue);
      },
    );

    test(
      '19. اسم الطريقة في فحص الصلاحية: turkey وmuslim_world_league زواياهما متطابقة',
      () async {
        // تركيا صارت حنفية في الملف (06-ج): الاختيار اليدوي شافعي يثبّت المذهب
        // المتوقع، فيُختبر اسم الطريقة وحده (turkey مقابل رابطة العالم).
        await GetStorage().write(SHAFI, false);

        final turkey = CalculationMethod.turkey.getParameters();
        final league = CalculationMethod.muslim_world_league.getParameters();
        // فرضية الاختبار: الزوايا وحدها لا تفرّق بين الطريقتين
        expect(turkey.fajrAngle, league.fajrAngle);
        expect(turkey.ishaAngle, league.ishaAngle);
        expect(turkey.ishaInterval, league.ishaInterval);

        // المتوقع رابطة العالم (دولة غير معروفة): كاش turkey غير صالح
        await seedStoredLocation(country: 'غير معروف');
        expect(MonthlyPrayerCache.matchesCurrentCalculation(turkey), isFalse);
        expect(MonthlyPrayerCache.matchesCurrentCalculation(league), isTrue);
        expect(AdhanState().fromJson(_dailyCacheOf(turkey)), isFalse);
        await saveMonthlyWith(turkey);
        expect(isMonthlyCacheValid(), isFalse);

        // والعكس: المتوقع تركيا (بالرمز) — كاش رابطة العالم غير صالح
        await seedStoredLocation(country: 'تركيا', countryCode: 'TR');
        expect(MonthlyPrayerCache.matchesCurrentCalculation(league), isFalse);
        await saveMonthlyWith(league);
        expect(isMonthlyCacheValid(), isFalse);

        // وبالطريقة نفسها ← صالح
        expect(MonthlyPrayerCache.matchesCurrentCalculation(turkey), isTrue);
        expect(AdhanState().fromJson(_dailyCacheOf(turkey)), isTrue);
        await saveMonthlyWith(turkey);
        expect(isMonthlyCacheValid(), isTrue);
      },
    );
  });

  group('المدن المحفوظة', () {
    // الخدمة تقرأ حالة المتحكم الرئيسي (معاملاته ومذهب المستخدم)، وتُملأ من
    // موقع مخزَّن كما في بقية اختبارات التكامل.
    setUp(() async {
      await seedStoredLocation();
      Location.instance.restoreFromStorage();
    });

    test(
      '15. مدينة رمزها YE وcountryRaw فارغ ← أم القرى (الرمز أولًا)',
      () async {
        await hydrateFromStorage();

        const city = SavedCity(
          id: '15.36940,44.19100',
          name: 'Sanaa',
          countryDisplay: 'اليمن',
          countryRaw: '',
          countryCode: 'YE',
          latitude: 15.3694,
          longitude: 44.1910,
          sortOrder: 0,
        );
        final result = await CityPrayerTimesService().getForCity(
          city,
          timeZoneId: 'Asia/Riyadh',
        );

        // المنطقة الزمنية الممرَّرة تُستخدم مباشرة بلا طلب شبكي
        expect(result.timeZoneId, 'Asia/Riyadh');
        expect(result.params.method, CalculationMethod.umm_al_qura);
      },
    );

    test(
      '16. addFromSearchResult بنتيجة فيها countryCode: YE ← المدينة رمزها YE وcountryRaw = Yemen',
      () async {
        await hydrateFromStorage();

        final controller = PrayersOfCitesController();
        await controller.addFromSearchResult({
          'name': 'Sanaa',
          'country': 'اليمن',
          'countryCode': 'YE',
          'latitude': _sanaa.latitude,
          'longitude': _sanaa.longitude,
          'fullAddress': 'Sanaa، اليمن',
        });
        // تصريف التسخين غير المنتظَر (طلب المنطقة الزمنية) داخل حدود الاختبار
        await settle();

        expect(controller.cities, hasLength(1));
        expect(controller.cities.single.countryCode, 'YE');
        expect(
          controller.cities.single.countryRaw,
          'Yemen',
          reason: 'الاسم الإنجليزي من المستودع بلا طلب شبكي',
        );
        // ومكتوبًا كذلك
        final stored = GetStorage().read(SAVED_CITIES) as List;
        expect(stored, hasLength(1));
        expect((stored.single as Map)['countryCode'], 'YE');
        expect((stored.single as Map)['countryRaw'], 'Yemen');
      },
    );

    test(
      '17. load(): قائمة مخزَّنة بلا رمز وcountryRaw = Yemen ← رمزها YE',
      () async {
        await hydrateFromStorage();
        await GetStorage().write(SAVED_CITIES, [
          {
            'id': '15.36940,44.19100',
            'name': 'Sanaa',
            'countryDisplay': 'اليمن',
            'countryRaw': 'Yemen',
            'latitude': _sanaa.latitude,
            'longitude': _sanaa.longitude,
            'sortOrder': 0,
            'fullAddress': null,
          },
        ]);
        // إقلاع بارد: المستودع غير محمَّل بعد
        CountryDefaultsRepository.reset();

        final controller = PrayersOfCitesController();
        final loading = controller.load();

        // القراءة متزامنة كما كانت: المدن ظاهرة قبل أي انتظار
        expect(controller.cities, hasLength(1));
        expect(controller.cities.single.countryCode, '');

        await loading;
        // تصريف التسخين غير المنتظَر داخل حدود الاختبار
        await settle();

        expect(controller.cities.single.countryCode, 'YE');
        expect(controller.cities.single.countryRaw, 'Yemen');
        expect(CountryDefaultsRepository.isLoaded, isTrue);
        // والقائمة المخزَّنة صارت بالرمز
        final stored = GetStorage().read(SAVED_CITIES) as List;
        expect(stored, hasLength(1));
        expect((stored.single as Map)['countryCode'], 'YE');
      },
    );
  });

  group('ترحيل رمز الدولة غير الحاجب (A5)', () {
    /// الحالة 12: موقع قديم بلا رمز واسمه كما يكتبه مسار الخريطة ('غير معروف')،
    /// والكاش العكسي لصنعاء يعرف رمزه. العلم مضاء (الاختبار المعني).
    Future<AdhanController> seedSanaaWithoutCode({
      required bool withReverseCache,
    }) async {
      AdhanController.enableBackgroundCountryCodeMigration = true;
      await seedStoredLocation(at: _sanaa, city: 'صنعاء', country: 'غير معروف');
      if (withReverseCache) {
        await seedReverseCache(_sanaa, {
          'city': 'Sanaa',
          'country': 'Yemen',
          'countryCode': 'ye',
          'ts': DateTime.now().toIso8601String(),
        });
      }
      Location.instance.restoreFromStorage();
      // متحكم إشعارات اختباري بدل بناء الحقيقي عند أول instance: onInit الحقيقي
      // ثقيل (كتالوج الأصوات عن الشبكة ومحاولة تنزيل المقرئ)، وإعادة الجدولة
      // بعد الترحيل تمرّ به. جسم إعادة الجدولة نفسه (extension) يعمل كما هو.
      Get.put<PrayersNotificationsCtrl>(
        _QuietNotificationsCtrl(),
        permanent: true,
      );
      return registerControllers();
    }

    /// يملأ الحالة من المخزَّن دون اتصال (فلا ينطلق الترحيل غير المنتظَر) ثم
    /// يتصل: فيكون النداء الصريح التالي هو الذي يرحَّل، بترتيب محكم.
    Future<void> hydrateOfflineThenGoOnline(AdhanController controller) async {
      ConnectionController.instance.connectionStatus.value =
          ConnectivityStatus.offline;
      expect(await controller.hydratePrayerStateFromStorage(), isTrue);
      await settle();
      expect(PrayerCacheManager.getStoredCountryCode(), '');
      expect(
        controller.state.params.method,
        CalculationMethod.muslim_world_league,
      );
      ConnectionController.instance.connectionStatus.value =
          ConnectivityStatus.wifi;
    }

    test(
      '12. متصل + كاش عكسي يعرف الرمز ← الرمز المخزَّن YE والطريقة أم القرى',
      () async {
        final controller = await seedSanaaWithoutCode(withReverseCache: true);
        Get.find<GeneralController>().state.activeLocation.value = true;

        expect(await controller.hydratePrayerStateFromStorage(), isTrue);
        // أول عرض للمواقيت يطلق الترحيل غير المنتظَر؛ يُصرَّف داخل حدود الاختبار
        await settle();
        await controller.resolveStoredCountryCodeInBackground();

        expect(PrayerCacheManager.getStoredCountryCode(), 'YE');
        expect(controller.state.params.method, CalculationMethod.umm_al_qura);
        expect(controller.state.prayerTimes, isNotNull);
        // الاسم المخزَّن كما كان: الرمز مصدر الحساب والاسم للعرض
        expect(PrayerCacheManager.getStoredCountry(), 'غير معروف');
      },
    );

    test(
      '13. الحالة 12 دون اتصال ← لا تغيير: رابطة العالم والرمز فارغ',
      () async {
        final controller = await seedSanaaWithoutCode(withReverseCache: true);
        Get.find<GeneralController>().state.activeLocation.value = true;
        ConnectionController.instance.connectionStatus.value =
            ConnectivityStatus.offline;

        expect(await controller.hydratePrayerStateFromStorage(), isTrue);
        await settle();
        await controller.resolveStoredCountryCodeInBackground();

        expect(PrayerCacheManager.getStoredCountryCode(), '');
        expect(
          controller.state.params.method,
          CalculationMethod.muslim_world_league,
        );
      },
    );

    test(
      '14. الحالة 12 متصلًا وبلا كاش (فشل الطلب) ← لا يرمي؛ رابطة العالم والرمز فارغ',
      () async {
        final controller = await seedSanaaWithoutCode(withReverseCache: false);
        Get.find<GeneralController>().state.activeLocation.value = true;

        expect(await controller.hydratePrayerStateFromStorage(), isTrue);
        await settle();
        await expectLater(
          controller.resolveStoredCountryCodeInBackground(),
          completes,
        );
        await settle();

        expect(PrayerCacheManager.getStoredCountryCode(), '');
        expect(
          controller.state.params.method,
          CalculationMethod.muslim_world_league,
        );
      },
    );

    test('12ب. النداء الصريح مع موقع غير نشط ← يُعاد الحساب من المخزَّن', () async {
      final controller = await seedSanaaWithoutCode(withReverseCache: true);

      // دون اتصال أثناء التهيئة: الترحيل غير المنتظَر يعود فورًا فلا يغيّر شيئًا
      ConnectionController.instance.connectionStatus.value =
          ConnectivityStatus.offline;
      expect(await controller.hydratePrayerStateFromStorage(), isTrue);
      await settle();
      expect(PrayerCacheManager.getStoredCountryCode(), '');
      expect(
        controller.state.params.method,
        CalculationMethod.muslim_world_league,
      );

      // ثم الاتصال: النداء الصريح هو الذي يرحَّل، والموقع غير نشط فيُعاد الحساب
      // من المخزَّن (لا بـinitializeStoredAdhan)
      ConnectionController.instance.connectionStatus.value =
          ConnectivityStatus.wifi;
      await controller.resolveStoredCountryCodeInBackground();
      await settle();

      expect(PrayerCacheManager.getStoredCountryCode(), 'YE');
      expect(controller.state.params.method, CalculationMethod.umm_al_qura);
      expect(controller.state.prayerTimes, isNotNull);
    });

    group('جولة الإصلاح 1', () {
      // ثقب توقيت (A5): طلب Nominatim العكسي يعلَّق حتى تُفرَج عنه الاستجابة
      // صراحةً، فيكون «ترحيل جارٍ» و«استجابة متأخرة» حتميين لا رهينَي ترتيب
      // المهام الدقيقة. ثقب dart:io قائم، بلا تغيير في كود التطبيق.
      late _HeldNominatimHttp http;

      setUp(() => http = _HeldNominatimHttp());

      tearDown(() {
        // لا يبقى ترحيل معلَّقًا على شبكة وهمية بعد نهاية الاختبار.
        http.abortPending();
      });

      /// أثر إعادة الجدولة المرئي بلا تسجيل إضافة الإشعارات في الاختبار
      /// (بدل GetX لا يعترضها: reschedulePrayers عضو extension يُرسَل
      /// استاتيكيًّا). حين الإقامة معطَّلة — والاختبار كذلك — آخر ما تفعله
      /// إعادة الجدولة هو إلغاء إشعاراتها ثم توثيق «لا إقامة مجدولة» (علم
      /// GetStorage `iqama_notifications_scheduled` في
      /// schedule_daily_extension.dart): غائبٌ قبلها في تخزين نظيف، false
      /// بعدها. لا يختبر به وصولُ الجدولة إلى منصة الإشعارات نفسها.
      bool? iqamaScheduledFlag() =>
          GetStorage().read<bool>('iqama_notifications_scheduled');

      /// ينفّذ [body] في نطاق يمرّر إنشاء HttpClient إلى ثقب التوقيت؛ يتقدّم
      /// على رابط الاختبار (HttpOverrides.current) ولا يمسّ حالته العامة.
      Future<void> withHeldReverse(Future<void> Function() body) =>
          HttpOverrides.runWithHttpOverrides(body, http);

      /// الحالة 12 بلا كاش عكسي: الطلب يذهب للشبكة فيعلّقه ثقب التوقيت.
      Future<AdhanController> heldReverseRequest() async {
        final controller = await seedSanaaWithoutCode(withReverseCache: false);
        await hydrateOfflineThenGoOnline(controller);
        return controller;
      }

      test(
        '21. نداءان متزامنان: المنتظَر لا يعود قبل تمام الترحيل، والرمز مرة واحدة',
        () => withHeldReverse(() async {
          final controller = await heldReverseRequest();

          // غير منتظَر ثم منتظَر، وأول ترحيل معلَّق على استجابة الشبكة.
          final background = controller.resolveStoredCountryCodeInBackground();
          var awaitedReturned = false;
          final awaited = controller
              .resolveStoredCountryCodeInBackground()
              .then((_) => awaitedReturned = true);
          await http.firstRequest;

          expect(
            awaitedReturned,
            isFalse,
            reason: 'النداء المتزامن ينتظر المستقبل الجاري ولا يعود فورًا',
          );
          expect(
            http.reverseRequests,
            hasLength(1),
            reason: 'ترحيل واحد: لا يبدأ النداء الثاني طلبًا عكسيًا ثانيًا',
          );

          http.respondAll(_yemenReverseResponse);
          await awaited;
          await background;

          expect(PrayerCacheManager.getStoredCountryCode(), 'YE');
          expect(
            controller.state.params.method,
            CalculationMethod.umm_al_qura,
            reason: 'المنتظَر لا يعود إلا بعد اكتمال الترحيل وإعادة البناء',
          );
          expect(
            http.reverseRequests,
            hasLength(1),
            reason: 'الرمز كُتب مرة واحدة: طلب عكسي واحد',
          );
        }),
      );

      test(
        '22. استجابة متأخرة لمكان قديم: تغيّرت الإحداثيات أثناء الطلب ← لا رمز ولا إعادة بناء',
        () => withHeldReverse(() async {
          final controller = await heldReverseRequest();
          final paramsBefore = controller.state.params;
          final prayerTimesBefore = controller.state.prayerTimes;

          final migration = controller.resolveStoredCountryCodeInBackground();
          await http.firstRequest;

          // تحرّك المستخدم أثناء الطلب: موقع مخزَّن جديد (مكة) بلا رمز أيضًا.
          await seedStoredLocation(at: _makkah);
          // جواب المكان القديم (صنعاء) يصل متأخرًا.
          http.respondAll(_yemenReverseResponse);
          await migration;

          expect(
            PrayerCacheManager.getStoredCountryCode(),
            '',
            reason: 'لا يُكتب رمز المكان القديم فوق رمز مكان جديد',
          );
          expect(
            controller.state.params,
            same(paramsBefore),
            reason: 'لا إعادة بناء',
          );
          expect(controller.state.prayerTimes, same(prayerTimesBefore));
          expect(
            controller.state.params.method,
            CalculationMethod.muslim_world_league,
          );
        }),
      );

      test(
        '23. بعد ترحيل ناجح (موقع غير نشط) ← تُستدعى إعادة جدولة الإشعارات',
        () => withHeldReverse(() async {
          final controller = await seedSanaaWithoutCode(withReverseCache: true);
          await hydrateOfflineThenGoOnline(controller);
          expect(iqamaScheduledFlag(), isNull);

          await controller.resolveStoredCountryCodeInBackground();

          expect(PrayerCacheManager.getStoredCountryCode(), 'YE');
          expect(controller.state.params.method, CalculationMethod.umm_al_qura);
          expect(
            iqamaScheduledFlag(),
            isFalse,
            reason:
                'الكاش المعاد بناؤه يبدو صالحًا فلا يمرّ مسار الخلفية بالجدولة',
          );
        }),
      );

      test(
        '23ب. بعد ترحيل ناجح (موقع نشط) ← تُستدعى إعادة جدولة الإشعارات',
        () => withHeldReverse(() async {
          final controller = await seedSanaaWithoutCode(withReverseCache: true);
          Get.find<GeneralController>().state.activeLocation.value = true;
          await hydrateOfflineThenGoOnline(controller);
          expect(iqamaScheduledFlag(), isNull);

          await controller.resolveStoredCountryCodeInBackground();

          expect(PrayerCacheManager.getStoredCountryCode(), 'YE');
          expect(controller.state.params.method, CalculationMethod.umm_al_qura);
          expect(controller.state.prayerTimes, isNotNull);
          expect(iqamaScheduledFlag(), isFalse);
        }),
      );
    });
  });

  group('A10 — تحميل المستودع قبل فحص الصلاحية', () {
    late GeolocatorPlatform originalGeolocator;

    setUp(() {
      // بلا موقع مخزَّن، وخدمات الموقع معطَّلة فلا موضع حي
      originalGeolocator = GeolocatorPlatform.instance;
      GeolocatorPlatform.instance = _DisabledServicesGeolocator();
    });

    tearDown(() {
      GeolocatorPlatform.instance = originalGeolocator;
    });

    test(
      '20. بعد reset() ونداء واحد إلى checkAndUpdatePrayerTimes ← isLoaded',
      () async {
        CountryDefaultsRepository.reset();
        expect(CountryDefaultsRepository.isLoaded, isFalse);

        // نداء غير متزامن واحد (بلا موقع مخزَّن: يعود مبكرًا «لا موقع»)
        await PrayerBackgroundManager.checkAndUpdatePrayerTimes();

        expect(
          CountryDefaultsRepository.isLoaded,
          isTrue,
          reason: 'التحميل قبل العوائد المبكرة، لا بعدها',
        );
      },
    );
  });
}

/// geolocator بخدمات معطَّلة: لا موضع حيّ يُجلب.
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

/// نسخة اختبارية من متحكم الإشعارات تخطّي onInit الثقيل (كتالوج الأصوات عن
/// الشبكة ومحاولة تنزيل المقرئ). تُسجَّل مكان الحقيقي في GetX فيجدها instance؛
/// وإعادة الجدولة نفسها — عضو extension — تعمل كما هي فتُرى آثارها في التخزين.
class _QuietNotificationsCtrl extends PrayersNotificationsCtrl {
  @override
  // ignore: must_call_super
  Future<void> onInit() async {}
}

/// ثقب توقيت لاختبارات الترحيل (A5): يعترض طلب Nominatim العكسي وحده ويعلّقه
/// حتى تُفرَج عنه الاستجابة صراحةً، فتكون «استجابة متأخرة» و«ترحيل جارٍ»
/// حتميين لا يعتمدان على ترتيب المهام الدقيقة. باقي الطلبات تُرفض كما في رابط
/// الاختبار (استجابة 400 فارغة). يُركَّب في نطاق الاختبار وحده
/// (HttpOverrides.runWithHttpOverrides) فلا يمسّ رابط الاختبار.
class _HeldNominatimHttp extends HttpOverrides {
  static const _reverseHost = 'nominatim.openstreetmap.org';

  final _firstRequest = Completer<void>();
  final _pending = <Completer<HttpClientResponse>>[];

  /// عناوين الطلبات العكسية التي وصلت، بترتيب وصولها.
  final List<Uri> reverseRequests = [];

  /// يكتمل حين يصل أول طلب عكسي معلَّق.
  Future<void> get firstRequest => _firstRequest.future;

  /// يجيب عن كل الطلبات المعلَّقة بجسم [data] (JSON، حالة 200).
  void respondAll(Map<String, dynamic> data) {
    final body = Uint8List.fromList(utf8.encode(jsonEncode(data)));
    for (final completer in _pending) {
      if (!completer.isCompleted) {
        completer.complete(_FakeHttpClientResponse(body, statusCode: 200));
      }
    }
  }

  /// ينهي ما علِق بخطأ: لا يبقى ترحيل معلَّقًا بعد نهاية الاختبار.
  void abortPending() {
    for (final completer in _pending) {
      if (!completer.isCompleted) {
        completer.completeError(
          const SocketException('Nominatim request aborted: test ended'),
        );
      }
    }
  }

  Future<HttpClientResponse> _hold(Uri url) {
    reverseRequests.add(url);
    final completer = Completer<HttpClientResponse>();
    _pending.add(completer);
    if (!_firstRequest.isCompleted) _firstRequest.complete();
    return completer.future;
  }

  @override
  HttpClient createHttpClient(SecurityContext? context) =>
      _GateHttpClient(this);
}

/// HttpClient ثقب التوقيت: طلب Nominatim العكسي يُعلَّق، وغيره يُرفض بـ400.
class _GateHttpClient implements HttpClient {
  _GateHttpClient(this._gate);

  final _HeldNominatimHttp _gate;

  /// يضبطهما Dio بعد إنشاء العميل؛ لا أثر لهما هنا.
  @override
  Duration? connectionTimeout;

  @override
  Duration idleTimeout = const Duration(seconds: 15);

  static Future<HttpClientResponse> _reject() async =>
      _FakeHttpClientResponse(Uint8List(0), statusCode: 400);

  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async {
    final isReverse =
        url.host == _HeldNominatimHttp._reverseHost && url.path == '/reverse';
    return _GateHttpClientRequest(isReverse ? () => _gate._hold(url) : _reject);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('_GateHttpClient.${invocation.memberName}');
}

/// طلب ثقب التوقيت: ينفّذ [onClose] عند إغلاقه، ويتجاهل ما يضبطه Dio عليه.
class _GateHttpClientRequest implements HttpClientRequest {
  _GateHttpClientRequest(this._onClose);

  final Future<HttpClientResponse> Function() _onClose;

  @override
  final HttpHeaders headers = _StubHttpHeaders();

  @override
  bool followRedirects = true;

  @override
  int maxRedirects = 5;

  @override
  bool persistentConnection = true;

  @override
  Future<HttpClientResponse> close() => _onClose();

  /// يستدعيها Dio عند انقطاع الطلب بمهلة.
  @override
  void abort([Object? exception, StackTrace? stackTrace]) {}

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('_GateHttpClientRequest.${invocation.memberName}');
}

/// HttpHeaders تتجاهل الكتابة وتعرض [values] للقراءة.
class _StubHttpHeaders implements HttpHeaders {
  _StubHttpHeaders([this._values = const {}]);

  final Map<String, List<String>> _values;

  @override
  void set(String name, Object value, {bool preserveHeaderCase = true}) {}

  @override
  void forEach(void Function(String name, List<String> values) action) =>
      _values.forEach(action);

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('_StubHttpHeaders.${invocation.memberName}');
}

/// استجابة HTTP وهمية: جسم [body] بحالة [statusCode]؛ 200 تحمل JSON، و400
/// فارغة كرفض رابط الاختبار.
class _FakeHttpClientResponse extends Stream<List<int>>
    implements HttpClientResponse {
  _FakeHttpClientResponse(this._body, {required this.statusCode});

  final Uint8List _body;

  @override
  final int statusCode;

  @override
  bool get isRedirect => false;

  @override
  String get reasonPhrase => 'OK';

  @override
  List<RedirectInfo> get redirects => const [];

  @override
  HttpHeaders get headers => _StubHttpHeaders(
    statusCode == 200
        ? const {
            'content-type': ['application/json'],
          }
        : const {},
  );

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) => Stream<List<int>>.value(_body).listen(
    onData,
    onError: onError,
    onDone: onDone,
    cancelOnError: cancelOnError,
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnsupportedError(
    '_FakeHttpClientResponse.${invocation.memberName}',
  );
}
