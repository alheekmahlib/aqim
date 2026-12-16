import 'dart:async';
import 'dart:io';

import 'package:adhan/adhan.dart';
import 'package:aqim/core/services/background_services.dart';
import 'package:aqim/core/services/languages/localization_controller.dart';
import 'package:aqim/core/services/location/locations.dart';
import 'package:aqim/core/services/services_locator.dart';
import 'package:aqim/core/utils/constants/shared_preferences_constants.dart';
import 'package:aqim/core/widgets/active_location_button.dart';
import 'package:aqim/presentation/controllers/general/general_controller.dart';
import 'package:aqim/presentation/prayers/data/country_defaults/country_defaults_repository.dart';
import 'package:aqim/presentation/prayers/domain/dashboard_data.dart';
import 'package:aqim/presentation/prayers/domain/dashboard_layout.dart';
import 'package:aqim/presentation/prayers/prayers.dart';
import 'package:aqim/presentation/ramadan/events.dart';
import 'package:connectivity_kit/connectivity_kit.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:latlong2/latlong.dart';
import 'package:timezone/data/latest.dart' as tz;

/// القاهرة (مصر — الهيئة المصرية العامة للمساحة، شافعية في الملف).
const _cairo = LatLng(30.0444, 31.2357);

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

/// نسخة يُفتَح فيها فشلٌ محاكى: رمي الحساب المحلي (في initTimes داخل بناء
/// الحالة)، أو رميٌ واحد قبل بدء الملء (في أول update) فيصل إلى معالج الخطأ
/// العام في initializeStoredAdhan.
/// أو رميٌ واحد بعد بناء الحالة، في الإنهاء (failOnceAfterBuild).
class _FailingAdhanController extends _TestAdhanController {
  bool failCalculation = false;
  bool failOnceBeforeFill = false;

  /// رميٌ واحد في ثاني نداءٍ لـ initTimes بعد التسليح: الأول داخل بناء الحالة
  /// (يمر)، والذي يليه بعد البناء — في الإنهاء — فيصل إلى معالج الخطأ في
  /// _recomputeFromStored.
  bool failOnceAfterBuild = false;
  int _initTimesSinceArmed = 0;

  @override
  Future<void> initTimes() async {
    if (failCalculation) {
      throw StateError('simulated local calculation failure');
    }
    if (failOnceAfterBuild && ++_initTimesSinceArmed >= 2) {
      failOnceAfterBuild = false;
      _initTimesSinceArmed = 0;
      throw StateError('simulated failure in the finalize, after the build');
    }
    return super.initTimes();
  }

  @override
  void update([List<Object>? ids, bool condition = true]) {
    if (failOnceBeforeFill) {
      failOnceBeforeFill = false;
      throw StateError('simulated failure before the fill');
    }
    super.update(ids, condition);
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

/// بدل لـAdhanController: يعدّ نداءات initializeStoredAdhan ولا ينفّذها ولا
/// يشغّل دورة حياته.
class _FillCountingAdhanStub extends _TestAdhanController {
  int fillCalls = 0;

  @override
  Future<void> initializeStoredAdhan({
    LatLng? currentLocation,
    LatLng? newLocation,
    bool forceUpdate = false,
  }) {
    fillCalls++;
    return Future<void>.value();
  }
}

/// يعدّ مرات onInit الحقيقي (جسمه كما هو): به يُلحق تداخلُ onInit إن حدث.
class _CountingGeneralController extends GeneralController {
  static int onInitRuns = 0;

  @override
  void onInit() {
    onInitRuns++;
    super.onInit();
  }
}

/// معاملات القاهرة كما يبنيها التطبيق (الهيئة المصرية) بالمذهب [madhab].
CalculationParameters _cairoParams(Madhab madhab) =>
    CalculationMethod.egyptian.getParameters()..madhab = madhab;

/// يكتب كاش الشهر الجاري على الموقع المخزَّن (القاهرة) بالمعاملات [params].
Future<void> _saveCache(CalculationParameters params) =>
    MonthlyPrayerCache.saveMonthlyPrayerData(
      location: _cairo,
      params: params,
      month: DateTime(DateTime.now().year, DateTime.now().month),
    );

/// قرار 6/12/2026: من أطفأ تحديد الموقع من داخل التطبيق وعنده موقع مخزَّن تُعرض
/// مواقيته محسوبةً على الموقع المخزَّن عند فتح التطبيق — initializeStoredAdhan بلا
/// forceUpdate يملأ الحالة من المخزَّن ويعيد بناء الكاش الشهري إن كان قديمًا
/// (أ، ب) — وشاشة «يرجى تفعيل الموقع» تبقى لمن لا موقع مخزَّن له فقط (ج)،
/// والمستخدم النشط لا يتغير مساره (د). وإقلاعُ غير النشط لا يستعيد موقعًا حيًّا
/// إلى المفرد، فالمسار المُختبر هنا بلا Location.instance.position.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // مجلد واحد للملف كله: GetStorage يكتب بـflush مؤجَّل قد يقع بعد نهاية الاختبار.
  late Directory tempDir;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp(
      'aqim_inactive_stored_location_display',
    );
    // في التطبيق تُهيَّأ قاعدة المناطق الزمنية في ServicesLocator.init() وبيانات
    // locales عبر flutter_localizations؛ أوقات الصلاة تُنسَّق عبر
    // DateFormatter.justTime (tz + intl).
    tz.initializeTimeZones();
    await initializeDateFormatting();
  });

  tearDownAll(() async {
    await GetStorage().save();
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
    // البدء بلا رأس يمنع إطلاق إعادة الجدولة المؤجَّلة بعد السبلاش.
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
    // صندوق الأصوات: تعبّئه مسارات المواقيت كما يُهيَّأ في إقلاع التطبيق.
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

  /// بذرة موقع مخزَّن كما يكتبه التطبيق (القاهرة) — بلا استعادته إلى المفرد:
  /// إقلاع غير النشط لا يستعيد موقعًا حيًّا، وهو المسار المُختبر هنا.
  Future<void> seedStoredLocation() async {
    await GetStorage().write(CURRENT_LOCATION, {
      'latitude': _cairo.latitude,
      'longitude': _cairo.longitude,
      'city': 'Cairo',
      'country': 'Egypt',
      Location.countryCodeKey: 'EG',
      'timestamp': DateTime.now().toIso8601String(),
    });
  }

  /// يسجّل المتحكمات الاختبارية بترتيب التطبيق (الإشعارات، العامة، الأذان) — قبل
  /// أي AdhanController.instance (يستخدم putOrFind فيبني المتحكم الحقيقي ثقيل
  /// onInit إن لم يُجد).
  AdhanController registerAll({AdhanController? adhan}) {
    Get.put<PrayersNotificationsCtrl>(
      _QuietNotificationsCtrl(),
      permanent: true,
    );
    Get.put<GeneralController>(_TestGeneralController(), permanent: true);
    return Get.put<AdhanController>(
      adhan ?? _TestAdhanController(),
      permanent: true,
    );
  }

  void setActive(bool active) =>
      Get.find<GeneralController>().state.activeLocation.value = active;

  /// تصريف الكتابات والردود المؤجلة داخل حدود الاختبار.
  Future<void> settle() =>
      Future<void>.delayed(const Duration(milliseconds: 700));

  /// مستودع اللوحة الحقيقي كما يربطه DashboardBinding (بلا استرجاع اسم موقع).
  AdhanDashboardRepository repositoryFor(AdhanController adhan) =>
      AdhanDashboardRepository(
        adhan,
        Get.find<GeneralController>(),
        EventController(),
        readLocationName: () async => '',
      );

  // (أ) المتصل وغير المتصل: المسار غير المتصل كان ينتهي بلا مواقيت لغير النشط.
  final connections = [
    ('المتصل', ConnectivityStatus.wifi),
    ('غير المتصل', ConnectivityStatus.offline),
  ];
  for (final (label, status) in connections) {
    test('(أ) غير نشط + موقع مخزَّن + كاش شهري صالح ($label): بعد '
        'initializeStoredAdhan() الحالة جاهزة لليوم وavailability جاهزة لا '
        'locationRequired', () async {
      await seedStoredLocation();
      await _saveCache(_cairoParams(Madhab.shafi));
      final controller = registerAll();
      setActive(false);
      ConnectionController.instance.connectionStatus.value = status;
      final repository = repositoryFor(controller);
      expect(
        repository.availability,
        DashboardAvailability.loading,
        reason: 'قبل الملء: تحميل، لا شاشة تفعيل',
      );

      await controller.initializeStoredAdhan();
      await settle();

      expect(controller.isPrayerStateReadyForToday, isTrue);
      expect(controller.state.prayerTimes, isNotNull);
      expect(controller.state.sunnahTimes, isNotNull);
      expect(controller.state.isLoadingPrayerData.value, isFalse);
      expect(
        repository.availability,
        DashboardAvailability.ready,
        reason: 'غير النشط الذي عنده موقع مخزَّن يرى مواقيته',
      );
      expect(
        repository.availability,
        isNot(DashboardAvailability.locationRequired),
      );
      // وقراءة اللوحة نفسها تنجح على الموقع المخزَّن بلا موقع حي.
      final now = DateTime.now();
      final data = await PreparePrayerDashboard(repository).load(now, now);
      expect(data.times, hasLength(8));
      expect(data.location, 'Cairo\nEgypt');
      final expectedAsr = PrayerTimes(
        Coordinates(_cairo.latitude, _cairo.longitude),
        DateComponents.from(now),
        _cairoParams(Madhab.shafi),
      ).asr;
      expect(
        data.times[3].at.isAtSameMomentAs(expectedAsr),
        isTrue,
        reason: 'العصر على الموقع المخزَّن',
      );
    });
  }

  test(
    '(ب) غير نشط + موقع مخزَّن + كاش شهري قديم: يُعاد بناء الشهر الجاري والتالي '
    'عند الإقلاع بمعاملات تطابق الإعدادات، والحالة جاهزة',
    () async {
      await seedStoredLocation();
      // كاش حنفي والمتوقع شافعي (مصر): غير صالح.
      await _saveCache(_cairoParams(Madhab.hanafi));
      final controller = registerAll();
      setActive(false);
      final repository = repositoryFor(controller);
      expect(
        MonthlyPrayerCache.isMonthlyDataValid(currentLocation: _cairo),
        isFalse,
        reason: 'شرط مسبق: كاش قديم',
      );

      await controller.initializeStoredAdhan();
      await settle();

      expect(controller.isPrayerStateReadyForToday, isTrue);
      expect(repository.availability, DashboardAvailability.ready);
      expect(
        MonthlyPrayerCache.isMonthlyDataValid(currentLocation: _cairo),
        isTrue,
        reason: 'الشهر الجاري أُعيد بناؤه',
      );
      final now = DateTime.now();
      final nextMonth = DateTime(now.year, now.month + 1, 1);
      expect(
        MonthlyPrayerCache.isMonthlyDataValid(
          currentLocation: _cairo,
          date: nextMonth,
        ),
        isTrue,
        reason: 'الشهر التالي أُعيد بناؤه',
      );
      expect(
        MonthlyPrayerData.fromJson(
          MonthlyPrayerCache.dataForMonth(now)!,
        ).params.madhab,
        Madhab.shafi,
      );
      final next = MonthlyPrayerData.fromJson(
        MonthlyPrayerCache.dataForMonth(nextMonth)!,
      ).params;
      expect(next.madhab, Madhab.shafi);
      expect(next.method, CalculationMethod.egyptian);
    },
  );

  test(
    '(ب) غير نشط + موقع مخزَّن + كاش شهري مفقود: يُبنى الشهر الجاري والتالي عند '
    'الإقلاع، والحالة جاهزة',
    () async {
      await seedStoredLocation();
      final controller = registerAll();
      setActive(false);
      final repository = repositoryFor(controller);
      expect(
        MonthlyPrayerCache.dataForMonth(DateTime.now()),
        isNull,
        reason: 'شرط مسبق: لا كاش',
      );

      await controller.initializeStoredAdhan();
      await settle();

      expect(controller.isPrayerStateReadyForToday, isTrue);
      expect(repository.availability, DashboardAvailability.ready);
      final now = DateTime.now();
      expect(
        MonthlyPrayerCache.isMonthlyDataValid(currentLocation: _cairo),
        isTrue,
      );
      expect(
        MonthlyPrayerCache.isMonthlyDataValid(
          currentLocation: _cairo,
          date: DateTime(now.year, now.month + 1, 1),
        ),
        isTrue,
      );
    },
  );

  test(
    '(ج) غير نشط بلا موقع مخزَّن: availability == locationRequired، وعلم التحميل '
    'ينتهي false، بلا رمي',
    () async {
      final controller = registerAll();
      setActive(false);
      final repository = repositoryFor(controller);
      expect(repository.availability, DashboardAvailability.locationRequired);

      // بلا موقع أصلًا.
      await expectLater(controller.initializeStoredAdhan(), completes);
      expect(controller.state.isLoadingPrayerData.value, isFalse);
      expect(controller.state.prayerTimes, isNull);
      // وموقعٌ مُمرَّر لا مخزَّن: الملء يفشل فيُسقط العلم.
      await expectLater(
        controller.initializeStoredAdhan(currentLocation: _cairo),
        completes,
      );
      expect(controller.state.isLoadingPrayerData.value, isFalse);
      expect(controller.state.prayerTimes, isNull);
      expect(
        repository.availability,
        DashboardAvailability.locationRequired,
        reason: 'شاشة التفعيل تبقى لمن لا موقع مخزَّن له',
      );
    },
  );

  /// تخطيط الرئيسية لوحَدُّها لوحة المواقيت الحالية (ويدجت الصلاة في الرئيسية،
  /// وهي من اللوحات الافتراضية)، فلا تعتمد الشاشة على بقية اللوحات.
  DashboardLayout onlyCurrentPrayer() {
    var layout = DashboardLayout.defaults();
    for (final panel in PrayerPanel.values) {
      if (panel != PrayerPanel.currentPrayer) {
        layout = layout.toggle(panel, false);
      }
    }
    return layout;
  }

  /// يرسخ شاشة الصلاة بمتحكماتها الحقيقية كما يربطها DashboardBinding. الضخّ داخل
  /// runAsync: تهيئة المتحكم وقراءة اللوحة إدخال/إخراج حقيقي (تخزين)، ومؤقتاتها
  /// الحقيقية لا تُحسب على مؤقتات زمن الاختبار.
  Future<DashboardController> mountPrayerScreen(WidgetTester tester) async {
    // سطح الاختبار بأبعاد تصميم ScreenUtil نفسها وبلا كثافة: امتدادات القياس
    // 1:1، فلا يفيض ويدجت المواقيت في نافذة الاختبار الافتراضية (800x600)
    // التي ليست أبعاد هاتف؛ وليس هذا من كود التطبيق.
    tester.view.physicalSize = const Size(360, 690);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final adhan = Get.find<AdhanController>();
    late DashboardController dashboard;
    await tester.runAsync(() async {
      final localization = Get.put<LocalizationController>(
        LocalizationController(),
        permanent: true,
      );
      // ويدجت العدّ التنازلي يقرأ Get.locale! كما في التطبيق، حيث يضبطه متحكم
      // اللغة بلا نظر إلى تفعيل الموقع: يُضبط هنا من المتحكم المسجَّل نفسه.
      Get.updateLocale(localization.locale);
      final layout = Get.put(
        DashboardLayoutController(
          CustomizeDashboard(StoredDashboardLayout(GetStorage())),
        ),
        permanent: true,
      );
      layout.layout.value = onlyCurrentPrayer();
      dashboard = Get.put(
        DashboardController(
          PreparePrayerDashboard(repositoryFor(adhan)),
          const SystemDashboardClock(),
        ),
        permanent: true,
      );
      // قراءة اللوحة الأولى (reload) تكتمل بزمن حقيقي قبل الضخّ.
      await Future<void>.delayed(const Duration(milliseconds: 300));
      await tester.pumpWidget(
        // ويدجت المواقيت يستعمل امتدادات flutter_screenutil التي يهيّئها التطبيق
        // بـScreenUtilInit فوق GetMaterialApp: يُرسخ الاختبار بالغلاف نفسه.
        ScreenUtilInit(
          designSize: const Size(360, 690),
          builder: (context, _) => GetMaterialApp(
            home: PrayerScreen(controller: dashboard, layoutController: layout),
          ),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    return dashboard;
  }

  testWidgets(
    '(هـ) شاشة الصلاة لغير النشط الذي عنده موقع مخزَّن بعد الملء تعرض المواقيت '
    'لا ActiveLocationButton، وويدجت الرئيسية يعرض المواقيت',
    (tester) async {
      await seedStoredLocation();
      await _saveCache(_cairoParams(Madhab.shafi));
      final controller = registerAll();
      setActive(false);
      await tester.runAsync(() async {
        await controller.initializeStoredAdhan();
        await settle();
      });

      final dashboard = await mountPrayerScreen(tester);

      expect(dashboard.status.value, DashboardStatus.ready);
      expect(
        find.byType(ActiveLocationButton),
        findsNothing,
        reason: 'شاشة التفعيل لمن لا موقع مخزَّن له فقط',
      );
      expect(
        find.byType(PrayerNowWidget),
        findsOneWidget,
        reason: 'ويدجت الصلاة في الرئيسية معروض',
      );
    },
  );

  testWidgets(
    '(هـ-مقابل) غير النشط بلا موقع مخزَّن: شاشة الصلاة تعرض ActiveLocationButton',
    (tester) async {
      registerAll();
      setActive(false);

      final dashboard = await mountPrayerScreen(tester);

      expect(dashboard.status.value, DashboardStatus.locationRequired);
      expect(find.byType(ActiveLocationButton), findsOneWidget);
      expect(find.byType(PrayerNowWidget), findsNothing);
    },
  );

  test('(و) غير نشط + موقع مخزَّن + الحساب المحلي يرمي: availability == '
      'locationRequired لا loading، وعلم التحميل ينتهي false', () async {
    await seedStoredLocation();
    await _saveCache(_cairoParams(Madhab.shafi));
    final failing = _FailingAdhanController();
    final controller = registerAll(adhan: failing);
    setActive(false);
    final repository = repositoryFor(controller);
    failing.failCalculation = true;

    await controller.initializeStoredAdhan();
    await settle();

    expect(controller.state.isLoadingPrayerData.value, isFalse);
    expect(
      repository.availability,
      DashboardAvailability.locationRequired,
      reason: 'فشل بناء الحالة يُظهر شاشة التفعيل لا دائرة تحميل أبدًا',
    );
  });

  test(
    '(ز) بعد فشل الملء: نجاح إعادة الحساب يُسقط علم الفشل ← availability جاهزة',
    () async {
      await seedStoredLocation();
      await _saveCache(_cairoParams(Madhab.shafi));
      final failing = _FailingAdhanController();
      final controller = registerAll(adhan: failing);
      setActive(false);
      final repository = repositoryFor(controller);
      failing.failCalculation = true;
      await controller.initializeStoredAdhan();
      expect(
        repository.availability,
        DashboardAvailability.locationRequired,
        reason: 'شرط مسبق: محاولة فاشلة',
      );

      // المحاولة التالية كعملية جديدة (الحالة فارغة) ينجح فيها الحساب.
      failing.failCalculation = false;
      controller.state.prayerTimes = null;
      controller.state.sunnahTimes = null;
      await controller.initializeStoredAdhan();
      await settle();

      expect(controller.isPrayerStateReadyForToday, isTrue);
      expect(controller.state.isLoadingPrayerData.value, isFalse);
      expect(
        repository.availability,
        DashboardAvailability.ready,
        reason: 'علم الفشل مُسقط بعد نجاح إعادة الحساب',
      );
    },
  );

  test(
    '(ر) غير نشط + موقع مخزَّن + رميٌ قبل بدء الملء: ينتهي إلى locationRequired '
    'لا loading، وعلم التحميل false',
    () async {
      await seedStoredLocation();
      final failing = _FailingAdhanController();
      final controller = registerAll(adhan: failing);
      setActive(false);
      final repository = repositoryFor(controller);

      // لوحةٌ حقيقية تتغذّى من التيار: حالتُها هي ما تراه الشاشة.
      final dashboard = Get.put(
        DashboardController(
          PreparePrayerDashboard(repository),
          const SystemDashboardClock(),
        ),
      );
      addTearDown(() => Get.delete<DashboardController>());
      failing.failOnceBeforeFill = true;

      await controller.initializeStoredAdhan();
      await settle();

      expect(controller.state.isLoadingPrayerData.value, isFalse);
      expect(
        repository.availability,
        DashboardAvailability.locationRequired,
        reason: 'رمى قبل الملء: شاشة التفعيل لا دائرة تحميل أبدًا',
      );
      expect(
        dashboard.status.value,
        DashboardStatus.locationRequired,
        reason:
            'حالة اللوحة المبنية على التيار تتبع العلم بلا انتظار نبض الساعة',
      );
    },
  );

  test(
    '(ط) مُحفّز الإقلاع: غير نشط + موقع مخزَّن ← يملأ من المخزَّن فتصير الحالة '
    'جاهزة وavailability جاهزة',
    () async {
      await seedStoredLocation();
      await _saveCache(_cairoParams(Madhab.shafi));
      final controller = registerAll();
      setActive(false);
      final repository = repositoryFor(controller);

      Get.find<GeneralController>().fillPrayerTimesFromStoredAtStartup(
        locationActive: false,
      );
      for (var i = 0; i < 30 && !controller.isPrayerStateReadyForToday; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
      await settle();

      expect(controller.isPrayerStateReadyForToday, isTrue);
      expect(repository.availability, DashboardAvailability.ready);
    },
  );

  test('(ط-م) مهلة الموقع عند الإقلاع: خدمة الموقع لا تردّ + موقع مخزَّن ← بعد '
      'المهلة تُملأ المواقيت من المخزَّن ويُطفأ علم التحميل', () async {
    await seedStoredLocation();
    await _saveCache(_cairoParams(Madhab.shafi));
    final controller = registerAll();
    final general = Get.find<GeneralController>();
    general.state.isLocationLoading.value = true;
    final never = Completer<void>();

    await general.initLocationAtStartup(
      timeout: const Duration(milliseconds: 50),
      init: () => never.future,
    );
    for (var i = 0; i < 30 && !controller.isPrayerStateReadyForToday; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    await settle();

    expect(controller.isPrayerStateReadyForToday, isTrue);
    expect(general.state.isLocationLoading.value, isFalse);
  });

  test(
    '(ط-م) مهلة الموقع عند الإقلاع: الخدمة تردّ قبل المهلة ← لا ملء من المخزَّن',
    () async {
      await seedStoredLocation();
      await _saveCache(_cairoParams(Madhab.shafi));
      final controller = registerAll();
      final general = Get.find<GeneralController>();
      var initCalls = 0;

      await general.initLocationAtStartup(
        timeout: const Duration(seconds: 5),
        init: () async => initCalls++,
      );
      await settle();

      expect(initCalls, 1);
      expect(
        controller.isPrayerStateReadyForToday,
        isFalse,
        reason: 'التفعيل الذي ردّ في وقته هو من يملأ، لا المهلة',
      );
    },
  );

  test(
    '(ط) مُحفّز الإقلاع: المستخدم النشط، أو غير النشط بلا موقع مخزَّن ← لا يملأ '
    'شيئًا',
    () async {
      await seedStoredLocation();
      await _saveCache(_cairoParams(Madhab.shafi));
      final controller = registerAll();
      final general = Get.find<GeneralController>();

      general.fillPrayerTimesFromStoredAtStartup(locationActive: true);
      await settle();
      expect(
        controller.isPrayerStateReadyForToday,
        isFalse,
        reason: 'النشط مساره initLocation لا الملء من المخزَّن',
      );

      await GetStorage().remove(CURRENT_LOCATION);
      general.fillPrayerTimesFromStoredAtStartup(locationActive: false);
      await settle();
      expect(
        controller.isPrayerStateReadyForToday,
        isFalse,
        reason: 'بلا موقع مخزَّن لا شيء يُملأ',
      );
      expect(controller.state.isLoadingPrayerData.value, isFalse);
    },
  );

  test(
    '(ر-ب) غير نشط + موقع مخزَّن + كاش شهري صالح + رميٌ قبل بدء الملء: محاولةُ '
    'الكاش لا تُنتج حالةً، فتنتهي اللوحة إلى locationRequired لا loading',
    () async {
      await seedStoredLocation();
      await _saveCache(_cairoParams(Madhab.shafi));
      final failing = _FailingAdhanController();
      final controller = registerAll(adhan: failing);
      setActive(false);
      final repository = repositoryFor(controller);
      // لوحةٌ حقيقية تتغذّى من التيار: حالتُها هي ما تراه الشاشة.
      final dashboard = Get.put(
        DashboardController(
          PreparePrayerDashboard(repository),
          const SystemDashboardClock(),
        ),
      );
      addTearDown(() => Get.delete<DashboardController>());
      failing.failOnceBeforeFill = true;

      await controller.initializeStoredAdhan();
      await settle();

      expect(controller.isPrayerStateReadyForToday, isFalse);
      expect(controller.state.isLoadingPrayerData.value, isFalse);
      expect(repository.availability, DashboardAvailability.locationRequired);
      expect(
        dashboard.status.value,
        DashboardStatus.locationRequired,
        reason: 'حالة اللوحة تتبع آخر إشعارٍ للتيار: لا دائرة تحميل بعد الفشل',
      );
    },
  );

  // (س)، (ش) اختبارا ويدجت لا test: فرع الإطفاء ينادي Get.forceAppUpdate()، وهو
  // يطلب إطارًا من رابط الاختبار، ولا يُسمح بذلك خارج testWidgets.
  testWidgets(
    '(س) علمُ فشلٍ قديم + تعافٍ عبر الكاش + إطفاء الموقع وقت التشغيل ← ready لا '
    'locationRequired',
    (tester) async {
      await tester.runAsync(() async {
        await tester.pumpWidget(const GetMaterialApp(home: SizedBox()));
        await seedStoredLocation();
        final failing = _FailingAdhanController();
        final controller = registerAll(adhan: failing);
        final general = Get.find<GeneralController>();
        final repository = repositoryFor(controller);

        // كاشٌ يومي صالح وبلا كاش شهري: التعافي أدناه يمرّ بقراءة الكاش
        // (fromJson) لا ببناء الحالة بالحساب.
        setActive(false);
        await controller.initializeStoredAdhan();
        expect(controller.isPrayerStateReadyForToday, isTrue);
        MonthlyPrayerCache.clearMonthlyCache();
        PrayerCacheManager.savePrayerData(controller.state.toJson(), _cairo);

        // فشلُ ملءٍ في الجلسة يرفع العلم.
        failing.failCalculation = true;
        controller.state.prayerTimes = null;
        controller.state.sunnahTimes = null;
        await controller.initializeStoredAdhan();
        expect(
          repository.availability,
          DashboardAvailability.locationRequired,
          reason: 'شرط مسبق: محاولة فاشلة رفعت العلم',
        );

        // تعافًى عبر الكاش: فعّل المستخدم الموقع فقُرئ الكاش اليومي بلا حساب.
        failing.failCalculation = false;
        controller.state.prayerTimes = null;
        controller.state.sunnahTimes = null;
        setActive(true);
        await controller.initializeStoredAdhan();
        await settle();
        expect(controller.isPrayerStateReadyForToday, isTrue);

        // ثم أطفأ الموقع وقت التشغيل: الحالة جاهزة والموقع المخزَّن موجود.
        await general.toggleLocationService();
        await settle();

        expect(general.state.activeLocation.value, isFalse);
        expect(
          repository.availability,
          DashboardAvailability.ready,
          reason: 'نجاحٌ عبر الكاش يُسقط علمَ الفشل القديم',
        );
      });
      await tester.pump();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    '(ش) إطفاء الموقع وقت التشغيل والحالة غير جاهزة: موقع مخزَّن ← يُملأ من '
    'المخزَّن فتصير ready؛ وبلا موقع مخزَّن ← locationRequired؛ ولا loading دائمة',
    (tester) async {
      await tester.runAsync(() async {
        await tester.pumpWidget(const GetMaterialApp(home: SizedBox()));
        await seedStoredLocation();
        await _saveCache(_cairoParams(Madhab.shafi));
        final controller = registerAll();
        final general = Get.find<GeneralController>();
        final repository = repositoryFor(controller);

        // نشط بلا تهيئة تامة (لا موقع حي بعد): الحالة غير جاهزة والعلم غير مرفوع.
        setActive(true);
        expect(controller.isPrayerStateReadyForToday, isFalse);
        expect(repository.availability, DashboardAvailability.locationRequired);

        await general.toggleLocationService();
        for (var i = 0; i < 30 && !controller.isPrayerStateReadyForToday; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 100));
        }
        await settle();

        expect(general.state.activeLocation.value, isFalse);
        expect(controller.isPrayerStateReadyForToday, isTrue);
        expect(controller.state.isLoadingPrayerData.value, isFalse);
        expect(
          repository.availability,
          DashboardAvailability.ready,
          reason:
              'الإطفاء وقت التشغيل يُعيد التقييم: ملءٌ من المخزَّن لا loading أبدًا',
        );

        // ومن لا موقع مخزَّن له: شاشة التفعيل، لا ملء ولا loading.
        await GetStorage().remove(CURRENT_LOCATION);
        controller.state.prayerTimes = null;
        controller.state.sunnahTimes = null;
        setActive(true);
        await general.toggleLocationService();
        await settle();

        expect(general.state.activeLocation.value, isFalse);
        expect(controller.state.isLoadingPrayerData.value, isFalse);
        expect(
          repository.availability,
          DashboardAvailability.locationRequired,
          reason: 'بلا موقع مخزَّن: شاشة التفعيل بعد الإطفاء',
        );
      });
      await tester.pump();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    '(ص) نشط + موقع مخزَّن + حالة جاهزة + لا كاش صالح + رميٌ بعد البناء وقبل '
    'الملء ← إطفاء الموقع ← ready لا locationRequired',
    (tester) async {
      await tester.runAsync(() async {
        await tester.pumpWidget(const GetMaterialApp(home: SizedBox()));
        await seedStoredLocation();
        final failing = _FailingAdhanController();
        final controller = registerAll(adhan: failing);
        final general = Get.find<GeneralController>();
        final repository = repositoryFor(controller);

        // حالةٌ جاهزة بُنيت في هذه الجلسة (من المخزَّن، ثم قراءةً من الكاش
        // اليومي والنشط)، ثم صار لا كاش صالح: لا شهري ولا يومي.
        setActive(false);
        await controller.initializeStoredAdhan();
        expect(controller.isPrayerStateReadyForToday, isTrue);
        PrayerCacheManager.savePrayerData(controller.state.toJson(), _cairo);
        setActive(true);
        await controller.initializeStoredAdhan();
        await settle();
        expect(controller.isPrayerStateReadyForToday, isTrue);
        MonthlyPrayerCache.clearMonthlyCache();
        PrayerCacheManager.clearCache();
        expect(
          MonthlyPrayerCache.isMonthlyDataValid(currentLocation: _cairo),
          isFalse,
          reason: 'شرط مسبق: لا كاش شهري',
        );
        expect(
          PrayerCacheManager.isCacheValid(currentLocation: _cairo),
          isFalse,
          reason: 'شرط مسبق: لا كاش يومي',
        );
        expect(
          GetStorage().read(CURRENT_LOCATION),
          isNotNull,
          reason: 'شرط مسبق: الموقع المخزَّن باقٍ',
        );

        // محاولةٌ ترمي بعد البناء وقبل الملء: معالج الخطأ العام يرفع العلم، ولا
        // كاش يمرّ بالإنهاء فيُسقطه، وتبقى حالات اليوم كما بُنيت جاهزة.
        failing.failOnceBeforeFill = true;
        await controller.initializeStoredAdhan();
        await settle();
        expect(
          failing.failOnceBeforeFill,
          isFalse,
          reason: 'شرط مسبق: وقع الرمي',
        );
        expect(controller.isPrayerStateReadyForToday, isTrue);
        expect(controller.state.isLoadingPrayerData.value, isFalse);
        expect(
          MonthlyPrayerCache.isMonthlyDataValid(currentLocation: _cairo),
          isFalse,
          reason: 'شرط مسبق: لم يُعد كاش الشهر بين المحاولتين',
        );

        // أطفأ المستخدم الموقع في الجلسة نفسها: الحالة جاهزة والموقع مخزَّن.
        await general.toggleLocationService();
        await settle();

        expect(general.state.activeLocation.value, isFalse);
        expect(controller.isPrayerStateReadyForToday, isTrue);
        expect(
          repository.availability,
          DashboardAvailability.ready,
          reason: 'حالةٌ جاهزة بعد محاولةٍ فاشلة: العلم يُسقط فلا يبقى مرفوعًا',
        );
      });
      await tester.pump();
      expect(tester.takeException(), isNull);
    },
  );

  test(
    '(ض) غير نشط + موقع مخزَّن + بناءٌ ناجح ثم رميٌ في الإنهاء ← availability '
    'ready والعلم مسقط',
    () async {
      await seedStoredLocation();
      final failing = _FailingAdhanController()..failOnceAfterBuild = true;
      final controller = registerAll(adhan: failing);
      final repository = repositoryFor(controller);

      // بلا كاش ولا تهيئةٍ سابقة: الحالة تُبنى هنا من المخزَّن وحده.
      setActive(false);
      await controller.initializeStoredAdhan();
      await settle();

      expect(
        failing.failOnceAfterBuild,
        isFalse,
        reason: 'شرط مسبق: وقع الرمي',
      );
      expect(controller.isPrayerStateReadyForToday, isTrue);
      expect(controller.state.isLoadingPrayerData.value, isFalse);
      expect(
        repository.availability,
        DashboardAvailability.ready,
        reason: 'رميٌ بعد البناء لا يخفي مواقيت جاهزة',
      );
      expect(
        controller.fillFromStoredFailed,
        isFalse,
        reason: 'بُنيت حالات اليوم: لا فشلَ يُذكر',
      );
    },
  );

  test(
    '(ظ) غير نشط + موقع مخزَّن + الحالة اليومية بُنيت لأمس: العودة إلى '
    'التطبيق (resumed) تعيد بناء حالة اليوم من المخزَّن فتصير ready',
    () async {
      await seedStoredLocation();
      await _saveCache(_cairoParams(Madhab.shafi));
      final controller = registerAll();
      final general = Get.find<GeneralController>();
      setActive(false);
      final repository = repositoryFor(controller);

      // كتطبيقٍ بُنيت حالته أمس وبقي في الخلفية حتى بعد منتصف الليل: مواقيت
      // غير فارغة وتاريخها أمس.
      await controller.initializeStoredAdhan();
      expect(controller.isPrayerStateReadyForToday, isTrue);
      final yesterday = DateTime.now().subtract(const Duration(days: 1));
      controller.state.dateComponents = DateComponents.from(yesterday);
      expect(
        controller.isPrayerStateReadyForToday,
        isFalse,
        reason: 'شرط مسبق: الحالة اليومية على أمس',
      );
      expect(controller.state.prayerTimes, isNotNull);
      expect(controller.state.sunnahTimes, isNotNull);

      // فرع iOS/macOS في الاستئناف ينادي ملء نافذة الإشعارات، وهو صامت هنا
      // (لا إشعارات مجدولة): فلا يملأ الحالةَ شيءٌ غير كشف اليوم الجديد.
      general.didChangeAppLifecycleState(AppLifecycleState.resumed);
      for (var i = 0; i < 30 && !controller.isPrayerStateReadyForToday; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
      await settle();

      expect(
        controller.isPrayerStateReadyForToday,
        isTrue,
        reason:
            'كشف اليوم الجديد عند الاستئناف يعيد بناء حالة اليوم لغير النشط',
      );
      expect(repository.availability, DashboardAvailability.ready);
    },
  );

  test('(ع) مُحفّز الإقلاع لا يجري في البادئة المتزامنة لـonInit: يتأجّل '
      'بمهمة صغرى، وonInit مرة واحدة لا متداخلًا', () async {
    await seedStoredLocation();
    await GetStorage().write(ACTIVE_LOCATION, false);
    // ذيل onInit الحقيقي على macOS يضبط مؤقّتات ويدجتٍ حقيقية تتجاوز عمر
    // الاختبار: تُحبس تهيئة خدمة الويدجت على ردٍّ لا يكتمل أبدًا (بلا مؤقّت)
    // فيبقى الذيل معلّقًا، وموضوع الاختبار — المُحفّز — قبله.
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    const channel = MethodChannel('com.alheekmah.aqimApp.prayer-widget');
    messenger.setMockMethodCallHandler(
      channel,
      (call) => Completer<void>().future,
    );
    addTearDown(() {
      messenger.setMockMethodCallHandler(channel, null);
    });
    final stub = _FillCountingAdhanStub();
    Get.put<AdhanController>(stub);
    // إقلاعٌ عادي بلا رأس، وإلا عاد onInit قبل المُحفّز؛ ويُستعاد علمُ الرأس
    // كما ضبطه setUp.
    BGServices.isHeadless = false;
    addTearDown(() => BGServices.isHeadless = true);
    _CountingGeneralController.onInitRuns = 0;

    Get.put<GeneralController>(_CountingGeneralController());

    expect(
      stub.fillCalls,
      0,
      reason: 'لا ملءَ في البادئة المتزامنة لـonInit (قبل أول await)',
    );
    expect(
      _CountingGeneralController.onInitRuns,
      1,
      reason: 'onInit مرة واحدة لا متداخلًا',
    );
    await Future<void>.microtask(() {});
    expect(stub.fillCalls, 1, reason: 'الملء بعد البادئة بمهمة صغرى');
  });

  // (د) آخرًا: يستعيد موقعًا إلى المفرد (ليس له إعادة ضبط)، وما قبله يختبر
  // إقلاع غير النشط بلا موقع حي.
  test(
    '(د) المستخدم النشط: شرط الموقع الحي كما هو، وبعد التهيئة availability جاهزة',
    () async {
      await seedStoredLocation();
      await _saveCache(_cairoParams(Madhab.shafi));
      final controller = registerAll();
      final repository = repositoryFor(controller);
      setActive(true);
      expect(
        repository.availability,
        DashboardAvailability.locationRequired,
        reason: 'نشط بلا موقع حي: شاشة التفعيل كما كان',
      );

      // كما يفعل إقلاع النشط: استعادة الموقع إلى المفرد قبل الحساب.
      Location.instance.restoreFromStorage();
      expect(repository.availability, DashboardAvailability.loading);

      await controller.initializeStoredAdhan();
      await settle();

      expect(controller.isPrayerStateReadyForToday, isTrue);
      expect(repository.availability, DashboardAvailability.ready);
    },
  );
}
