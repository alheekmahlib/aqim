import 'dart:io';

import 'package:adhan/adhan.dart';
import 'package:aqim/core/services/background_services.dart';
import 'package:aqim/core/services/location/locations.dart';
import 'package:aqim/core/services/services_locator.dart';
import 'package:aqim/core/utils/constants/shared_preferences_constants.dart';
import 'package:aqim/presentation/controllers/general/general_controller.dart';
import 'package:aqim/presentation/prayers/data/country_defaults/country_defaults_repository.dart';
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

/// القاهرة (مصر — شافعية في ملف الدول): اختيار المستخدم الحنفي يعلو عليها.
const _cairo = LatLng(30.0444, 31.2357);

/// لحظة ثابتة تُحسب لها مواقيت المدينة.
final _day = DateTime(2026, 6, 15, 9);

/// تعديلات الدقائق المكتوبة في التخزين: فجر 3، ظهر -2، عشاء 4، والباقي صفر.
const _expectedMinutes = <int>[3, 0, -2, 0, 0, 4];

/// دورات الحياة الثقيلة (مهام خلفية، مؤقتات، جدولة إشعارات، شبكة) معطّلة في
/// الاختبارات: تُستدعى super داخل فرعٍ ثابت لا يتحقق.
const bool _runHeavyLifecycle = false;

/// نسخة اختبارية تخطّي دورة حياة GeneralController الثقيلة.
class _TestGeneralController extends GeneralController {
  @override
  void onInit() {
    if (_runHeavyLifecycle) super.onInit();
  }
}

/// نسخة اختبارية تخطّي دورة حياة AdhanController الثقيلة: متحكم مسجَّل لكن لم
/// يُحسب له شيء.
class _TestAdhanController extends AdhanController {
  @override
  Future<void> onInit() async {
    if (_runHeavyLifecycle) await super.onInit();
  }
}

/// نسخة اختبارية من متحكم الإشعارات تخطّي onInit الثقيل (كتالوج الأصوات عن
/// الشبكة).
class _QuietNotificationsCtrl extends PrayersNotificationsCtrl {
  @override
  Future<void> onInit() async {
    if (_runHeavyLifecycle) await super.onInit();
  }
}

/// تعديلات الدقائق التي تحملها المعاملات: فجر، شروق، ظهر، عصر، مغرب، عشاء.
List<int> _minutesOf(CalculationParameters params) => [
  params.adjustments.fajr,
  params.adjustments.sunrise,
  params.adjustments.dhuhr,
  params.adjustments.asr,
  params.adjustments.maghrib,
  params.adjustments.isha,
];

/// يكتب اختيار المستخدم في التخزين: مذهبًا حنفيًّا وتعديلات الدقائق المعلومة.
Future<void> _writeUserSettings() async {
  await GetStorage().write(SHAFI, true);
  await GetStorage().write(ADJUSTMENT_FAJR, 3);
  await GetStorage().write(ADJUSTMENT_DHUHR, -2);
  await GetStorage().write(ADJUSTMENT_ISHA, 4);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // مجلد واحد للملف كله: GetStorage يكتب بـflush مؤجَّل قد يقع بعد نهاية الاختبار.
  late Directory tempDir;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp(
      'aqim_city_prayer_times_user_settings',
    );
    // في التطبيق تُهيَّأ قاعدة المناطق الزمنية في ServicesLocator.init() وبيانات
    // locales عبر flutter_localizations؛ المواقيت تُنسَّق عبر DateFormatter.
    tz.initializeTimeZones();
    await initializeDateFormatting();
  });

  tearDownAll(() async {
    await GetStorage().save();
    // save() لا ينتظر الـflush ولا كتابة .bak (get_storage يطلقها بلا انتظار):
    // مهلة سماحٍ قبل الحذف، وإلا رمى الحذفُ المتسابق PathNotFoundException.
    await Future<void>.delayed(const Duration(milliseconds: 500));
    try {
      await tempDir.delete(recursive: true);
    } on FileSystemException {
      // تجاهل
    }
  });

  setUp(() async {
    // ترحيل رمز الدولة غير الحاجب يطلق من كل تهيئة مواقيت: يُطفأ هنا.
    AdhanController.enableBackgroundCountryCodeMigration = false;
    // البدء بلا رأس (كاستيقاظ خلفية) يمنع إطلاق إعادة الجدولة المؤجَّلة.
    BGServices.isHeadless = true;

    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (call) async => tempDir.path,
    );
    // إنترنت متصل (wifi) بلا أحداث لاحقة — الحالة تُضبط يدويًّا بعد التسجيل.
    messenger.setMockMethodCallHandler(
      const MethodChannel('dev.fluttercommunity.plus/connectivity'),
      (call) async => <String>['wifi'],
    );
    messenger.setMockMethodCallHandler(
      const MethodChannel('dev.fluttercommunity.plus/connectivity_status'),
      (call) async => null,
    );
    messenger.setMockMethodCallHandler(
      const MethodChannel('flutter_timezone'),
      (call) async => 'Africa/Cairo',
    );

    await GetStorage.init();
    await GetStorage().erase();
    // صندوق الأصوات: إعادة الجدولة تقرؤه، كما يُهيَّأ في إقلاع التطبيق.
    await GetStorage.init('AdhanSounds');
    await GetStorage('AdhanSounds').erase();

    // نفس ترتيب ServicesLocator في التطبيق: الخدمة أولًا ثم المتحكم.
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

    // الملف الحقيقي محمَّل قبل كل اختبار: به تُعرف طريقة كل دولة.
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

  /// بذرة موقع مخزَّن كما يكتبه التطبيق (القاهرة)، وإعادة ضبط المفرد Location.
  Future<void> seedStoredLocation() async {
    await GetStorage().write(CURRENT_LOCATION, {
      'latitude': _cairo.latitude,
      'longitude': _cairo.longitude,
      'city': 'Cairo',
      'country': 'Egypt',
      Location.countryCodeKey: 'EG',
      'timestamp': DateTime.now().toIso8601String(),
    });
    Location.instance.restoreFromStorage();
  }

  /// يسجّل المتحكمات الاختبارية بترتيب التطبيق، قبل أي AdhanController.instance
  /// (يستخدم putOrFind فيبني المتحكم الحقيقي ثقيل onInit إن لم يُجد).
  AdhanController registerAll() {
    Get.put<PrayersNotificationsCtrl>(
      _QuietNotificationsCtrl(),
      permanent: true,
    );
    Get.put<GeneralController>(_TestGeneralController(), permanent: true);
    return Get.put<AdhanController>(_TestAdhanController(), permanent: true);
  }

  SavedCity cairoCity() => SavedCity(
    id: SavedCity.buildId(_cairo.latitude, _cairo.longitude),
    name: 'Cairo',
    countryDisplay: 'Egypt',
    countryRaw: 'Egypt',
    countryCode: 'EG',
    latitude: _cairo.latitude,
    longitude: _cairo.longitude,
    sortOrder: 0,
  );

  /// المدخل العام للخدمة؛ منطقة زمنية ممرَّرة فلا طلب شبكة (open-meteo).
  Future<CityPrayerTimesResult> cityTimes() => CityPrayerTimesService()
      .getForCity(cairoCity(), date: _day, timeZoneId: 'Africa/Cairo');

  test(
    '(أ) متحكم لم يُحسب له شيء: معاملات المدينة من مصادر التخزين لا من الحالة',
    () async {
      await _writeUserSettings();
      await GetStorage().write(HIGH_LATITUDE_RULE, 1);

      final controller = registerAll();
      // لم يُحسب له شيء: لا موقع مخزَّن ولا مواقيت، فحقل params غير مسند.
      expect(GetStorage().read(CURRENT_LOCATION), isNull);
      expect(controller.state.prayerTimes, isNull);

      final result = await cityTimes();

      expect(result.params.madhab, Madhab.hanafi);
      expect(
        result.params.highLatitudeRule,
        HighLatitudeRule.seventh_of_the_night,
      );
      expect(_minutesOf(result.params), _expectedMinutes);
    },
  );

  test(
    '(ب) تكافؤ: بعد ملء الحالة من موقع مخزَّن تطابق معاملات المدينة ما تعطيه '
    'الحالة',
    () async {
      await _writeUserSettings();
      await seedStoredLocation();
      final controller = registerAll();
      Get.find<GeneralController>().state.activeLocation.value = false;
      expect(await controller.hydratePrayerStateFromStorage(), isTrue);
      final state = controller.state;

      final result = await cityTimes();

      // ما تعطيه الحالة بعد الملء — قيم صريحة.
      expect(state.params.madhab, Madhab.hanafi);
      expect(state.isHanafi, isTrue);
      expect(
        state.params.highLatitudeRule,
        HighLatitudeRule.middle_of_the_night,
      );
      final stateMinutes = <int>[
        state.adjustments.fajr,
        state.adjustments.sunrise,
        state.adjustments.dhuhr,
        state.adjustments.asr,
        state.adjustments.maghrib,
        state.adjustments.isha,
      ];
      expect(stateMinutes, _expectedMinutes);

      // ومعاملات المدينة تطابقها وتطابق القيم الصريحة نفسها.
      expect(result.params.madhab, state.params.madhab);
      expect(result.params.highLatitudeRule, state.params.highLatitudeRule);
      expect(
        result.params.highLatitudeRule,
        HighLatitudeRule.middle_of_the_night,
      );
      expect(_minutesOf(result.params), stateMinutes);
    },
  );
}
