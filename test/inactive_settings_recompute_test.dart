import 'dart:io';

import 'package:adhan/adhan.dart';
import 'package:aqim/core/services/background_services.dart';
import 'package:aqim/core/services/location/locations.dart';
import 'package:aqim/core/services/services_locator.dart';
import 'package:aqim/core/utils/constants/shared_preferences_constants.dart';
import 'package:aqim/presentation/controllers/general/general_controller.dart';
import 'package:aqim/presentation/prayers/data/country_defaults/country_defaults_repository.dart';
import 'package:aqim/presentation/prayers/prayers.dart';
import 'package:connectivity_kit/connectivity_kit.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:latlong2/latlong.dart';
import 'package:timezone/data/latest.dart' as tz;

/// القاهرة (مصر — الهيئة المصرية العامة للمساحة، شافعية في الملف).
const _cairo = LatLng(30.0444, 31.2357);

/// لندن (المملكة المتحدة — ISNA north_america، حنفية في الملف): تخالف مصر في
/// طريقة الحساب والمذهب معًا، فيظهر اتباعُ الدولة الجديدة في الحالتين.
const _london = LatLng(51.5074, -0.1278);

/// دورات الحياة الثقيلة (مهام خلفية، مؤقتات، جدولة إشعارات، شبكة) معطّلة في
/// الاختبارات. يُستدعى super داخل فرعٍ ثابت لا يتحقق: عقد mustCallSuper مُوفًى
/// بلا تعليمة تجاهل.
const bool _runHeavyLifecycle = false;

/// نسخة اختبارية تخطّي دورة حياة GeneralController الثقيلة.
class _TestGeneralController extends GeneralController {
  @override
  void onInit() {
    if (_runHeavyLifecycle) super.onInit();
  }
}

/// نسخة اختبارية تخطّي دورة حياة AdhanController الثقيلة.
class _TestAdhanController extends AdhanController {
  @override
  Future<void> onInit() async {
    if (_runHeavyLifecycle) await super.onInit();
  }
}

/// نسخة اختبارية من متحكم الإشعارات تخطّي onInit الثقيل (كتالوج الأصوات عن
/// الشبكة). تُسجَّل مكان الحقيقي فيجدها instance؛ وإعادة الجدولة نفسها — عضو
/// extension يُرسَل استاتيكيًّا فلا يعترضه بديل مسجَّل — تعمل كما هي فتُرى
/// آثارها في التخزين.
class _QuietNotificationsCtrl extends PrayersNotificationsCtrl {
  @override
  Future<void> onInit() async {
    if (_runHeavyLifecycle) await super.onInit();
  }
}

/// أثر إعادة الجدولة المرئي بلا تسجيل إضافات الإشعارات: حين الإقامة معطّلة —
/// والاختبار كذلك — آخر ما تفعله إعادة الجدولة هو إلغاء إشعاراتها ثم توثيق «لا
/// إقامة مجدولة» (علم GetStorage `iqama_notifications_scheduled`): غائبٌ قبلها في
/// تخزين نظيف، false بعدها.
bool? _iqamaScheduledFlag() =>
    GetStorage().read<bool>('iqama_notifications_scheduled');

/// لمَن أطفأ «تحديد الموقع تلقائيًا» كان آخر فرع في initializeStoredAdhan — الذي
/// تصل إليه كل نداءات forceUpdate — يكتفي بإسقاط علم التحميل: فتعديل الدقائق
/// ومنتقي الدول ومسح الكاش عندهم لم يعيد حسابًا (أ)، ولم تُعَد جدولة الإشعارات
/// بعد تعديل الدقائق (ب). الإصلاح: فرع forceUpdate غير النشط يعيد الحساب من
/// الموقع المخزَّن (ج: وبلا موقع يكتفي بإسقاط العلم)، وadjustPrayerTime يتبع
/// أخويه (hanafiOnTap وswitchAutoCalculation): try/finally وإعادة جدولة بعد نجاح
/// الحساب. والمسار العادي بلا forceUpdate (قرار 6/12/2026) يملأ حالة غير النشط
/// الذي عنده موقع مخزَّن من المخزَّن ولا يُعيد حساب حالةٍ جاهزة لليوم (د).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // مجلد واحد للملف كله: GetStorage يكتب بـflush مؤجَّل قد يقع بعد نهاية الاختبار.
  late Directory tempDir;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp(
      'aqim_inactive_settings_recompute',
    );
    // في التطبيق تُهيَّأ قاعدة المناطق الزمنية في ServicesLocator.init() وبيانات
    // locales عبر flutter_localizations؛ أوقات الصلاة تُنسَّق عبر
    // DateFormatter.justTime (tz + intl).
    tz.initializeTimeZones();
    await initializeDateFormatting();
  });

  tearDownAll(() async {
    await GetStorage().save();
    // save() لا ينتظر الـflush ولا كتابة .bak (get_storage يطلقها بلا انتظار):
    // مهلة سماحٍ قبل الحذف، وإلا رمى الحذفُ المتسابق PathNotFoundException.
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
    // ترحيل رمز الدولة غير الحاجب يطلق من كل تهيئة مواقيت: يُطفأ هنا فلا يرمي بلا
    // خدمة اتصال ولا يحاول طلب شبكة.
    AdhanController.enableBackgroundCountryCodeMigration = false;
    // البدء بلا رأس (كاستيقاظ خلفية) يمنع إطلاق إعادة الجدولة المؤجَّلة بعد
    // السبلاش، فيثبت أن الكاتب الوحيد لعلم الجدولة هو المعالج المُختبر.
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
    // بلا قناة المنطقة الزمنية رجع justTime بسلسلة فارغة (يتخطاه getPrayerTime).
    messenger.setMockMethodCallHandler(
      const MethodChannel('flutter_timezone'),
      (call) async => 'Africa/Cairo',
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
    // تصريف المهام الدقيقة حتى تُحسم حالة الاتصال، ثم الضبط اليدوي.
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    ConnectionController.instance.connectionStatus.value =
        ConnectivityStatus.wifi;

    // الملف الحقيقي محمَّل قبل كل اختبار (idempotent): به تُعرف طريقة كل دولة.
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

  /// بذرة موقع مخزَّن كما يكتبه التطبيق لدولة [country] برمز [countryCode]، وإعادة
  /// المفرد Location إليه (المفرد لا يُعاد ضبطه بين الاختبارات).
  Future<void> seedStoredLocation({
    LatLng at = _cairo,
    String city = 'Cairo',
    String country = 'Egypt',
    String countryCode = 'EG',
  }) async {
    await GetStorage().write(CURRENT_LOCATION, {
      'latitude': at.latitude,
      'longitude': at.longitude,
      'city': city,
      'country': country,
      Location.countryCodeKey: countryCode,
      'timestamp': DateTime.now().toIso8601String(),
    });
    Location.instance.restoreFromStorage();
  }

  /// يسجّل المتحكمات الاختبارية بترتيب التطبيق (الإشعارات، العامة، الأذان) — قبل
  /// أي AdhanController.instance (يستخدم putOrFind فيبني المتحكم الحقيقي ثقيل
  /// onInit إن لم يُجد).
  AdhanController registerAll() {
    Get.put<PrayersNotificationsCtrl>(
      _QuietNotificationsCtrl(),
      permanent: true,
    );
    Get.put<GeneralController>(_TestGeneralController(), permanent: true);
    return Get.put<AdhanController>(_TestAdhanController(), permanent: true);
  }

  void setActive(bool active) =>
      Get.find<GeneralController>().state.activeLocation.value = active;

  /// تصريف الكتابات والردود المؤجلة داخل حدود الاختبار.
  Future<void> settle() =>
      Future<void>.delayed(const Duration(milliseconds: 700));

  test(
    '(أ) غير نشط + موقع مخزَّن: forceUpdate يعيد الحساب فتتبع المعاملات والمذهب '
    'الدولة الجديدة',
    () async {
      await seedStoredLocation();
      final controller = registerAll();
      setActive(false);
      expect(await controller.hydratePrayerStateFromStorage(), isTrue);
      expect(controller.state.params.method, CalculationMethod.egyptian);
      expect(controller.state.params.madhab, Madhab.shafi);

      // المستخدم غيّر دولته: يُخزَّن الاختيار مع الموقع كما يفعل منتقي الدول.
      await seedStoredLocation(
        at: _london,
        city: 'London',
        country: 'United Kingdom',
        countryCode: 'GB',
      );
      await controller.initializeStoredAdhan(forceUpdate: true);

      expect(
        controller.state.params.method,
        CalculationMethod.north_america,
        reason: 'forceUpdate عن غير النشط يعيد الحساب من الموقع المخزَّن',
      );
      expect(controller.state.params.madhab, Madhab.hanafi);
      expect(controller.state.isHanafi, isTrue);
      expect(controller.state.isLoadingPrayerData.value, isFalse);
    },
  );

  test('(ب) غير نشط + موقع مخزَّن: adjustPrayerTime يُعمل التعديل ويعيد جدولة '
      'الإشعارات (علم iqama_notifications_scheduled)', () async {
    await seedStoredLocation();
    final controller = registerAll();
    setActive(false);
    expect(await controller.hydratePrayerStateFromStorage(), isTrue);
    await settle();
    expect(_iqamaScheduledFlag(), isNull);
    expect(controller.prayerNameList[0]['adjustment'], 0);
    final timesBefore = controller.state.prayerTimes;

    await controller.adjustPrayerTime(0, isAdding: true);
    await settle();

    expect(controller.prayerNameList[0]['adjustment'], 1);
    expect(
      controller.state.prayerTimes,
      isNot(same(timesBefore)),
      reason: 'المواقيت تُعاد بالتعديل الجديد في الجلسة نفسها',
    );
    expect(
      _iqamaScheduledFlag(),
      isFalse,
      reason: 'تعديل الدقائق يغيّر مواقيت الإشعارات فتُعاد جدولتها',
    );
    expect(controller.state.isLoadingPrayerData.value, isFalse);
  });

  test(
    '(ج) غير نشط وبلا موقع مخزَّن: forceUpdate لا يرمي ويُسقط علم التحميل',
    () async {
      final controller = registerAll();
      setActive(false);
      expect(_iqamaScheduledFlag(), isNull);

      // بلا موقع أصلًا: يعود مبكرًا.
      await controller.initializeStoredAdhan(forceUpdate: true);
      // وموقعٌ مُمرَّر لا مخزَّن: الفرع غير النشط لا يجد موقعًا يَحسب منه.
      await controller.initializeStoredAdhan(
        currentLocation: _cairo,
        forceUpdate: true,
      );

      expect(controller.state.prayerTimes, isNull);
      expect(controller.state.isLoadingPrayerData.value, isFalse);
      expect(
        _iqamaScheduledFlag(),
        isNull,
        reason: 'بلا إعادة حساب ناجحة لا إعادة جدولة',
      );
    },
  );

  test(
    '(د) غير نشط: المسار العادي (بلا forceUpdate) يملأ من المخزَّن ولا يُعيد '
    'حساب حالةٍ جاهزة لليوم',
    () async {
      await seedStoredLocation();
      final controller = registerAll();
      setActive(false);
      expect(await controller.hydratePrayerStateFromStorage(), isTrue);

      await seedStoredLocation(
        at: _london,
        city: 'London',
        country: 'United Kingdom',
        countryCode: 'GB',
      );
      await controller.initializeStoredAdhan();

      expect(controller.isPrayerStateReadyForToday, isTrue);
      expect(
        controller.state.params.method,
        CalculationMethod.egyptian,
        reason: 'حالةٌ جاهزة لليوم لا يُعاد حسابها بلا forceUpdate',
      );
      expect(controller.state.params.madhab, Madhab.shafi);
      expect(controller.state.isLoadingPrayerData.value, isFalse);
    },
  );
}
