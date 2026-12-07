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

/// مفتاح الأشهر في تخزين الكاش الشهري كما يكتبه MonthlyPrayerCache — خاصٌّ فيه،
/// فيُذكر حرفيًّا هنا ليُقرأ ويُكتتب في الاختبار وحده (ليس مفتاحًا جديدًا).
const _byMonthKey = 'MONTHLY_PRAYER_DATA_BY_MONTH_V2';

/// علامة مميزة في بيانات اليوم داخل الكاش الشهري المخزَّن: وقت فجرٍ بسنة 1999
/// يبقى قابلًا للقراءة فلا يفسد الصلاحية ولا التحليل. بقاؤها بعد نداءٍ دليلٌ
/// على أن النداء لم يُعد كتابة الشهر، وزوالها دليلٌ على إعادته.
const _marker = '1999-01-01T00:00:00.000';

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
/// الشبكة). تُسجَّل مكان الحقيقي فيجدها instance.
class _QuietNotificationsCtrl extends PrayersNotificationsCtrl {
  @override
  Future<void> onInit() async {
    if (_runHeavyLifecycle) await super.onInit();
  }
}

String _monthKey(DateTime date) =>
    '${date.year}-${date.month.toString().padLeft(2, '0')}';

/// معاملات القاهرة كما يبنيها التطبيق (الهيئة المصرية) بالمذهب [madhab].
CalculationParameters _cairoParams(Madhab madhab) =>
    CalculationMethod.egyptian.getParameters()..madhab = madhab;

bool _isCacheValid() =>
    MonthlyPrayerCache.isMonthlyDataValid(currentLocation: _cairo);

/// يكتب كاش الشهر الجاري على الموقع المخزَّن (القاهرة) بالمعاملات [params].
Future<void> _saveCache(CalculationParameters params) =>
    MonthlyPrayerCache.saveMonthlyPrayerData(
      location: _cairo,
      params: params,
      month: DateTime(DateTime.now().year, DateTime.now().month),
    );

Madhab _cachedMadhab() => MonthlyPrayerData.fromJson(
  MonthlyPrayerCache.dataForMonth(DateTime.now())!,
).params.madhab;

/// يكتب العلامة مكان فجر اليوم في الشهر الجاري المخزَّن.
Future<void> _markTodayInStoredCache() async {
  final now = DateTime.now();
  final months = Map<String, dynamic>.from(
    GetStorage().read(_byMonthKey) as Map,
  );
  final month = Map<String, dynamic>.from(months[_monthKey(now)] as Map);
  final days = Map<String, dynamic>.from(month['dailyTimes'] as Map);
  final today = now.day.toString();
  days[today] = {
    ...Map<String, dynamic>.from(days[today] as Map),
    'fajr': _marker,
  };
  month['dailyTimes'] = days;
  months[_monthKey(now)] = month;
  await GetStorage().write(_byMonthKey, months);
}

/// فجر اليوم كما هو مخزَّن الآن (العلامة إن بقيت).
String? _storedTodayFajr() {
  final now = DateTime.now();
  final months = GetStorage().read(_byMonthKey) as Map?;
  final month = months?[_monthKey(now)] as Map?;
  final days = month?['dailyTimes'] as Map?;
  final today = days?[now.day.toString()] as Map?;
  return today?['fajr'] as String?;
}

/// لمَن أطفأ «تحديد الموقع تلقائيًا» كان الكاش الشهري لا يُكتب إلا في المسار
/// النشط (كان updateMonthlyDataInBackground مشروطًا بالنشاط): فمن غيّر المذهب
/// أو الطريقة أو القاعدة عنده لم يُعَد بناء كاشه الشهري على موقعه المخزَّن،
/// وبقي قديمًا بعد الإقلاع. الإصلاح: زال شرط النشاط (ج)، ويُنادى التحديث داخل
/// _recomputeFromStored بعد بناء الحالة وقبل قراءة المواقيت منه (أ، ب)، بحارسٍ
/// يمنع الكتابة بمعاملات حالةٍ لا تطابق الإعدادات المتوقعة الآن (د)، وبلا موقع
/// مخزَّن لا يُكتب شيء (هـ)، والكاش الصالح لا يُعاد كتابته (و).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // مجلد واحد للملف كله: GetStorage يكتب بـflush مؤجَّل قد يقع بعد نهاية الاختبار.
  late Directory tempDir;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp(
      'aqim_inactive_monthly_cache_rebuild',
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
    // السبلاش، فيثبت أن الكاتب الوحيد هو المعالج المُختبر.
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
    // connectivity_kit 0.4.1 يرمي ConnectionController() بلا خدمة مسجّلة.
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

  /// بذرة موقع مخزَّن كما يكتبه التطبيق (القاهرة)، وإعادة المفرد Location إليه
  /// (المفرد لا يُعاد ضبطه بين الاختبارات).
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

  /// يسجّل المتحكمات الاختبارية بترتيب التطبيق (الإشعارات، العامة، الأذان) — قبل
  /// أي AdhanController.instance.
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
    '(أ) غير نشط + موقع مخزَّن + كاش شهري صالح بالمذهب الشافعي: hanafiOnTap(true) '
    'يعيد بناء الكاش على الموقع المخزَّن بالمذهب الحنفي',
    () async {
      await seedStoredLocation();
      await _saveCache(_cairoParams(Madhab.shafi));
      final controller = registerAll();
      setActive(false);
      expect(await controller.hydratePrayerStateFromStorage(), isTrue);
      expect(_isCacheValid(), isTrue, reason: 'شرط مسبق: كاش شافعي صالح');

      await controller.hanafiOnTap(true);
      await settle();

      expect(
        _isCacheValid(),
        isTrue,
        reason: 'تغيير المذهب عن غير النشط يعيد بناء الكاش الشهري',
      );
      final now = DateTime.now();
      expect(
        _cachedMadhab(),
        Madhab.hanafi,
        reason: 'معاملات بيانات اليوم (الشهر الجاري) صارت حنفية',
      );
      final shafiAsr = PrayerTimes(
        Coordinates(_cairo.latitude, _cairo.longitude),
        DateComponents.from(now),
        _cairoParams(Madhab.shafi),
      ).asr;
      final cachedToday = MonthlyPrayerCache.getPrayerTimesForDate(now);
      expect(cachedToday, isNotNull);
      expect(
        cachedToday!.asr,
        isNot(shafiAsr),
        reason: 'العصر المخزَّن لليوم حنفي لا شافعي',
      );
    },
  );

  test('(ب) غير نشط + كاش شهري قديم بمذهب يخالف المتوقع: '
      'hydratePrayerStateFromStorage يعيد بناء الكاش فيصير صالحًا', () async {
    await seedStoredLocation();
    await _saveCache(_cairoParams(Madhab.hanafi));
    await _markTodayInStoredCache();
    final controller = registerAll();
    setActive(false);
    expect(
      _isCacheValid(),
      isFalse,
      reason: 'شرط مسبق: كاش حنفي والمتوقع شافعي',
    );

    expect(await controller.hydratePrayerStateFromStorage(), isTrue);

    expect(_isCacheValid(), isTrue);
    expect(
      _storedTodayFajr(),
      isNot(_marker),
      reason: 'أُعيد بناء الشهر فزالت العلامة',
    );
    expect(_cachedMadhab(), Madhab.shafi);
  });

  test(
    '(ج) غير نشط والكاش الشهري غير صالح: updateMonthlyDataInBackground يعيد بناءه',
    () async {
      await seedStoredLocation();
      final controller = registerAll();
      setActive(false);
      expect(await controller.hydratePrayerStateFromStorage(), isTrue);
      // كاش قديم بمذهب يخالف المتوقع (الشافعي) بعد أن صارت الحالة جاهزة.
      await _saveCache(_cairoParams(Madhab.hanafi));
      await _markTodayInStoredCache();
      expect(_isCacheValid(), isFalse, reason: 'شرط مسبق: كاش غير صالح');

      await controller.updateMonthlyDataInBackground();

      expect(_isCacheValid(), isTrue);
      expect(
        _storedTodayFajr(),
        isNot(_marker),
        reason: 'أُعيد بناء الشهر فزالت العلامة',
      );
      expect(_cachedMadhab(), Madhab.shafi);
    },
  );

  test(
    '(د) الحارس: حالة بمذهب حنفي ثم SHAFI = false في التخزين بلا إعادة بناء ← '
    'updateMonthlyDataInBackground لا تكتب',
    () async {
      await seedStoredLocation();
      await GetStorage().write(SHAFI, true);
      final controller = registerAll();
      setActive(false);
      expect(await controller.hydratePrayerStateFromStorage(), isTrue);
      expect(controller.state.params.madhab, Madhab.hanafi);
      await _saveCache(_cairoParams(Madhab.hanafi));
      await _markTodayInStoredCache();

      // المستخدم أعاد اختيار الشافعي، ولم تُعَد حالة المواقيت بناءه بعد.
      await GetStorage().write(SHAFI, false);

      await controller.updateMonthlyDataInBackground();

      expect(
        _storedTodayFajr(),
        _marker,
        reason: 'لم تُكتب الأشهر فبقيت العلامة',
      );
      expect(_isCacheValid(), isFalse, reason: 'الكاش الحنفي لا يطابق المتوقع');
      expect(controller.state.params.madhab, Madhab.hanafi);
    },
  );

  test(
    '(هـ) غير نشط وبلا موقع مخزَّن: مسار _recomputeFromStored يعود بلا رمي ولا '
    'يكتب شيئًا',
    () async {
      final controller = registerAll();
      setActive(false);

      expect(await controller.hydratePrayerStateFromStorage(), isFalse);
      // بلا موقع أصلًا.
      await controller.initializeStoredAdhan(forceUpdate: true);
      // وموقعٌ مُمرَّر لا مخزَّن.
      await controller.initializeStoredAdhan(
        currentLocation: _cairo,
        forceUpdate: true,
      );

      expect(MonthlyPrayerCache.dataForMonth(DateTime.now()), isNull);
      expect(GetStorage().read(MonthlyPrayerCache.MONTHLY_CACHE_DATE), isNull);
    },
  );

  test('(و) الكاش الصالح لا يُعاد كتابته: علامة في بيانات يوم تبقى بعد إعادة '
      'hydratePrayerStateFromStorage', () async {
    await seedStoredLocation();
    await _saveCache(_cairoParams(Madhab.shafi));
    final controller = registerAll();
    setActive(false);
    expect(await controller.hydratePrayerStateFromStorage(), isTrue);
    expect(_isCacheValid(), isTrue, reason: 'شرط مسبق: كاش صالح');
    await _markTodayInStoredCache();
    expect(_isCacheValid(), isTrue, reason: 'العلامة لا تفسد الصلاحية');

    // الحالة لم تعد جاهزة لليوم (كعملية جديدة) فيُعاد الملء من المخزَّن.
    controller.state.prayerTimes = null;
    expect(await controller.hydratePrayerStateFromStorage(), isTrue);

    expect(_storedTodayFajr(), _marker);
  });
}
