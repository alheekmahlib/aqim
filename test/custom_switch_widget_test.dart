import 'dart:async';
import 'dart:io';

import 'package:adhan/adhan.dart';
import 'package:aqim/core/services/background_services.dart';
import 'package:aqim/core/services/location/locations.dart';
import 'package:aqim/core/services/services_locator.dart';
import 'package:aqim/core/utils/constants/shared_preferences_constants.dart';
import 'package:aqim/core/widgets/custom_switch_widget.dart';
import 'package:aqim/presentation/controllers/general/general_controller.dart';
import 'package:aqim/presentation/prayers/data/country_defaults/country_defaults_repository.dart';
import 'package:aqim/presentation/prayers/prayers.dart';
import 'package:connectivity_kit/connectivity_kit.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geolocator_platform_interface/geolocator_platform_interface.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:latlong2/latlong.dart';

/// مفاتيح الإعدادات كانت لا تتحدث عند تغييرها (الإصلاح 05): المفتاح يعرض قيمة
/// متفائلة أثناء onChanged ثم يعود إلى قيمة الأب (GetBuilder) التي لا تُعاد
/// بناءً بكتابة Rx أو حقل عادي؛ فإن لم يستدعِ المعالج update أو رمى قبله بقي
/// المفتاح على القيمة القديمة بينما المصدر يحمل الجديدة. الإصلاح: (1) يُعاد
/// بناء الأب GetBuilder بلا معرف (بلا id) من المتحكم في finally قبل إسقاط
/// القيمة المتفائلة — فـupdate() بلا معرفات لا تصل إلى ذوي المعرفات، وهم
/// يعتمدون على (2) كل معالج يستدعي update([ids]) في finally؛ (3) علم الموقع
/// في الذاكرة يتبع التخزين فورًا ولو فشل جلب الموقع، مع استعادة الموقع
/// المخزَّن إلى المفرد كما في الإقلاع البارد.

/// متحكم الاختبار: علم عادي يُقرأ في بناء GetBuilder (كحقول المتحكمات
/// الحقيقية)، وعدّاد للنداءات وعدّاد لاستدعاءات update().
class _SwitchCtrl extends GetxController {
  bool flag = false;
  int calls = 0;
  int updates = 0;

  @override
  void update([List<Object>? ids, bool condition = true]) {
    updates++;
    super.update(ids, condition);
  }
}

/// geolocator بخدمات مفعلة لكن جلب الموقع يفشل (تعطّلت أثناء التشغيل) — كما في
/// test/location_services_disabled_startup_test.dart.
class _FailingFetchGeolocator extends GeolocatorPlatform {
  @override
  Future<bool> isLocationServiceEnabled() async => true;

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

/// نسخة اختبارية من متحكم الإشعارات تخطّي onInit الثقيل. تُسجَّل مكان الحقيقي
/// فيجدها instance؛ وإعادة الجدولة نفسها — عضو extension يُرسَل استاتيكيًّا فلا
/// يعترضه بديل مسجَّل — تعمل كما هي فتُرى آثارها في التخزين.
class _QuietNotificationsCtrl extends PrayersNotificationsCtrl {
  @override
  // ignore: must_call_super
  Future<void> onInit() async {}
}

/// مكة: الموقع الذي تُبنى عليه بذور الاختبارات.
const _makkah = LatLng(21.4225, 39.8262);

/// صنعاء — اليمن (umm_al_qura في الملف): بلدٌ يخالف الدولة المختارة يدويًّا
/// (India ← muslim_world_league)، فتُميَّز به الطريقة قبل التبديل وبعده.
const _sanaa = LatLng(15.3694, 44.1910);

/// أثر إعادة الجدولة المرئي بلا تسجيل إضافة الإشعارات: حين الإقامة معطّلة —
/// والاختبار كذلك — آخر ما تفعله إعادة الجدولة هو إلغاء إشعاراتها ثم توثيق «لا
/// إقامة مجدولة» (علم GetStorage): غائبٌ قبلها في تخزين نظيف، false بعدها.
bool? _iqamaScheduledFlag() =>
    GetStorage().read<bool>('iqama_notifications_scheduled');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // مجلد واحد للملف كله: GetStorage يكتب بـflush مؤجَّل قد يقع بعد نهاية الاختبار.
  late Directory tempDir;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('aqim_custom_switch');
    // محاكاة path_provider على مستوى الملف ولا تُزال في tearDown: التصريف المؤجَّل
    // لـGetStorage قد يقع بعده فيرمي MissingPluginException عشوائيًا.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (_) async => tempDir.path,
        );
  });

  tearDownAll(() async {
    await GetStorage().save();
    // save() لا ينتظر الـflush ولا كتابة .bak (get_storage يطلقها بلا انتظار):
    // مهلة سماح قبل الحذف.
    await Future<void>.delayed(const Duration(milliseconds: 500));
    // GetStorage قد يكتب نسخة مؤجلة أثناء الحذف، وفشل حذف مجلد مؤقت ليس فشل
    // اختبار.
    try {
      await tempDir.delete(recursive: true);
    } on FileSystemException {
      // تجاهل
    }
  });

  group('CustomSwitchWidget: المفتاح يعرض قيمة المصدر بعد اكتمال المعالج', () {
    setUp(() => Get.reset());

    /// يضخ صفحة بمفتاح واحد أبوه GetBuilder بلا معرف (كأب «detectLocation»)
    /// وvalue فيه حقل عادي يُقرأ وقت البناء؛ ويعيد متحكم الاختبار.
    Future<_SwitchCtrl> pumpSwitch(
      WidgetTester tester,
      FutureOr<void> Function(_SwitchCtrl ctrl, bool next) onChanged,
    ) async {
      final ctrl = Get.put<_SwitchCtrl>(_SwitchCtrl());
      await tester.pumpWidget(
        GetMaterialApp(
          home: GetBuilder<_SwitchCtrl>(
            builder: (c) => CustomSwitchWidget<_SwitchCtrl>(
              controller: c,
              title: 'switchTitle',
              value: c.flag,
              onChanged: (next) => onChanged(c, next),
            ),
          ),
        ),
      );
      return ctrl;
    }

    CustomSwitch theSwitch(WidgetTester tester) =>
        tester.widget<CustomSwitch>(find.byType(CustomSwitch));

    testWidgets(
      '1. الإعادة الأساسية: معالج يقلب flag بلا update — المفتاح يعرض قيمة المصدر',
      (tester) async {
        final ctrl = await pumpSwitch(tester, (c, _) {
          c.calls++;
          c.flag = !c.flag;
        });
        expect(theSwitch(tester).value, isFalse);

        await tester.tap(find.byType(CustomSwitch));
        await tester.pumpAndSettle();

        expect(
          theSwitch(tester).value,
          isTrue,
          reason: 'المفتاح يعرض قيمة المصدر لا قيمة الأب وقت آخر بناء',
        );
        expect(
          ctrl.updates,
          greaterThanOrEqualTo(1),
          reason: 'الأب يُعاد بناؤه من المتحكم بعد كل اكتمال',
        );
      },
    );

    testWidgets('1ب. المتحكم يُغلق قبل اكتمال onChanged: لا رمي ولا استثناء', (
      tester,
    ) async {
      // بلا GetBuilder سامع للمتحكم، ويُغلق المتحكم أثناء المعالج (كحذف
      // شاشته قبل اكتمال عمله): فلا يُستدعى update() على متحكم مُغلق.
      final ctrl = Get.put<_SwitchCtrl>(_SwitchCtrl());
      await tester.pumpWidget(
        GetMaterialApp(
          home: CustomSwitchWidget<_SwitchCtrl>(
            controller: ctrl,
            title: 'switchTitle',
            value: false,
            onChanged: (_) => Get.delete<_SwitchCtrl>(force: true),
          ),
        ),
      );

      await tester.tap(find.byType(CustomSwitch));
      await tester.pumpAndSettle();

      expect(ctrl.isClosed, isTrue);
      expect(tester.takeException(), isNull);
      expect(
        theSwitch(tester).busy,
        isFalse,
        reason: 'القيمة المتفائلة تُسقط مهما كان حال المتحكم',
      );
    });

    testWidgets(
      '2. معالج يقلب flag ثم يرمي: الاختبار لا يرمي والمفتاح يعرض true',
      (tester) async {
        // المعالج لا يستدعي update بنفسه: حارس هذا الاختبار هو الإصلاح المركزي
        // وحده (رمي المعالج قبل أي update).
        await pumpSwitch(tester, (c, _) async {
          c.calls++;
          c.flag = !c.flag;
          // نداء المنصة يرمي
          throw StateError('platform call failed');
        });

        await tester.tap(find.byType(CustomSwitch));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(theSwitch(tester).value, isTrue);
      },
    );

    testWidgets(
      '3. معالج يعيد Future لم يكتمل: النقر الثاني لا يبدأ عملًا ثانيًا وبعد '
      'الإكمال تظهر القيمة الجديدة',
      (tester) async {
        final pending = Completer<void>();
        final ctrl = await pumpSwitch(tester, (c, _) {
          c.calls++;
          c.flag = !c.flag;
          return pending.future.whenComplete(c.update);
        });

        await tester.tap(find.byType(CustomSwitch));
        // المؤشر يدور أثناء الانتظار، فلا pumpAndSettle هنا
        await tester.pump();
        expect(theSwitch(tester).busy, isTrue);

        // نقر ثانٍ على المفتاح نفسه ثم على الصف: كلاهما محجوب
        await tester.tap(find.byType(CustomSwitch));
        await tester.tap(find.byType(CustomSwitchWidget<_SwitchCtrl>));
        await tester.pump();
        expect(ctrl.calls, 1, reason: 'لا عمل ثانٍ أثناء انتظار الأول');

        pending.complete();
        await tester.pumpAndSettle();

        expect(ctrl.calls, 1);
        expect(theSwitch(tester).busy, isFalse);
        expect(theSwitch(tester).value, isTrue);
      },
    );

    // الاكتمال العادي بلا update من المعالج يغطيه الاختبار 1 نفسه (updates >= 1).
    testWidgets(
      '4. ctrl.updates >= 1 بعد اكتمال برمي والمعالج لا يستدعي update',
      (tester) async {
        final ctrl = await pumpSwitch(tester, (c, _) {
          c.flag = !c.flag;
          throw StateError('platform call failed');
        });

        await tester.tap(find.byType(CustomSwitch));
        await tester.pumpAndSettle();

        expect(ctrl.updates, greaterThanOrEqualTo(1));
        expect(
          theSwitch(tester).value,
          isTrue,
          reason: 'قيمة المصدر تظهر بعد الرمي أيضًا',
        );
      },
    );

    testWidgets(
      '4. ctrl.updates >= 1 بعد اكتمال مؤجل والمعالج لا يستدعي update',
      (tester) async {
        final pending = Completer<void>();
        final ctrl = await pumpSwitch(tester, (c, _) {
          c.flag = !c.flag;
          return pending.future;
        });

        await tester.tap(find.byType(CustomSwitch));
        await tester.pump();
        expect(ctrl.updates, 0, reason: 'لم يكتمل المعالج بعد');

        pending.complete();
        await tester.pumpAndSettle();

        expect(ctrl.updates, greaterThanOrEqualTo(1));
      },
    );
  });

  group('معالجات AdhanController وGeneralController', () {
    late GeolocatorPlatform originalGeolocator;

    setUp(() async {
      // ترحيل رمز الدولة غير الحاجب (03أ) يطلق من كل تهيئة مواقيت: يُطفأ هنا فلا
      // يرمي بلا خدمة اتصال ولا يحاول طلب شبكة.
      AdhanController.enableBackgroundCountryCodeMigration = false;
      // إعادة الجدولة المؤجَّلة بعد السبلاش تنتظر مهلة ثم تكتب علم الجدولة نفسه
      // الذي ترصده هذه الاختبارات وتبني متحكم الإشعارات الحقيقي. البدء بلا رأس
      // (كاستيقاظ خلفية) هو ما يمنع إطلاقها أصلًا — كما في ملفات 03.
      BGServices.isHeadless = true;
      originalGeolocator = GeolocatorPlatform.instance;

      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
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
      GeolocatorPlatform.instance = originalGeolocator;
      AdhanController.enableBackgroundCountryCodeMigration = true;
      if (Get.isRegistered<ConnectionService>()) {
        await Get.find<ConnectionService>().dispose();
      }
      // Get.reset() لا يستدعي onClose(): بدون هذا يبقى _currentPrayerTimer
      // (ومؤقت الحالة وrefillTicker) حيًّا بزمن حقيقي بعد الاختبار — كما في
      // test/country_default_madhab_test.dart.
      await Get.delete<AdhanController>(force: true);
      await GetStorage().save(); // تصريف أي كتابات معلقة قبل إعادة التهيئة
      Get.reset();
    });

    /// يسجّل المتحكمين الاختباريين — قبل أي استدعاء لـAdhanController.instance
    /// (يستخدم putOrFind فيبني المتحكم الحقيقي ثقيل onInit إن لم يُجد).
    _TestAdhanController registerControllers() {
      Get.put<GeneralController>(_TestGeneralController(), permanent: true);
      final controller = _TestAdhanController();
      Get.put<AdhanController>(controller, permanent: true);
      return controller;
    }

    /// تصريف رد نداء تحديث الويدجت المؤجل (500ms) داخل حدود الاختبار.
    Future<void> settle() =>
        Future<void>.delayed(const Duration(milliseconds: 700));

    /// يبذر الموقع المخزَّن كما يكتبه التطبيق. [restoreSingleton] = false يكتب
    /// التخزين وحده: للمفرد Location واجهة إملاء لا تصفير (حقوله خاصة)، فلا
    /// يبدأ الاختبار بموقعٍ فارغٍ في المفرد إلا إن لم يملأه اختبارٌ سابق.
    Future<void> seedStoredLocation({
      LatLng at = _makkah,
      String city = 'Makkah',
      String country = 'Saudi Arabia',
      String? countryCode,
      bool restoreSingleton = true,
    }) async {
      await GetStorage().write(CURRENT_LOCATION, {
        'latitude': at.latitude,
        'longitude': at.longitude,
        'city': city,
        'country': country,
        if (countryCode != null) Location.countryCodeKey: countryCode,
        'timestamp': DateTime.now().toIso8601String(),
      });
      if (restoreSingleton) Location.instance.restoreFromStorage();
    }

    /// كاش الترميز العكسي لمكة كي لا يلمس localizedLocation الشبكة إطلاقًا.
    Future<void> seedReverseGeocodeCache() async {
      const geo = {'city': 'Makkah', 'country': 'Saudi Arabia'};
      await GetStorage().write('NOMINATIM_REVERSE_CACHE_V1', {
        '21.4225,39.8262:en': geo,
        '21.4225,39.8262:ar': geo,
      });
    }

    /// يزرع كاش الشهر الحالي لمكة بالمذهب الشافعي (الافتراضي عند غياب SHAFI).
    Future<void> saveShafiMonthlyCache() {
      final now = DateTime.now();
      return MonthlyPrayerCache.saveMonthlyPrayerData(
        location: _makkah,
        params: CalculationMethod.umm_al_qura.getParameters()
          ..madhab = Madhab.shafi,
        month: DateTime(now.year, now.month, 1),
      );
    }

    // أول اختبار في المجموعة وأول من يمسّ المفرد Location: لا واجهة تُفرِّغ
    // المفرد (حقوله خاصة في location.dart) والتفعيل نفسه يملؤه، فلا يبدأ بموقعٍ
    // فارغٍ إلا اختبارٌ واحد في الملف — لذا اجتمع السيناريوهان 5ب و5ج هنا.
    testWidgets(
      '5ب/5ج. جلسة غير نشطة (المفرد بلا موقع) + فشل الجلب: التفعيل يستعيد '
      'الموقع المخزَّن ويحسب المواقيت، ثم hanafiOnTap يعيد الحساب فعلًا',
      (tester) async {
        GeolocatorPlatform.instance = _FailingFetchGeolocator();
        // نهاية _activateLocation تستدعي Get.forceAppUpdate (إعادة تجميع الشجرة)
        // وتحتاج شجرة قابلة للرسم.
        await tester.pumpWidget(const GetMaterialApp(home: SizedBox.shrink()));
        // إعادة الجدولة بعد hanafiOnTap تعمل كما هي: بديل هادئ يتفادى onInit.
        Get.put<PrayersNotificationsCtrl>(
          _QuietNotificationsCtrl(),
          permanent: true,
        );

        // GetStorage والاتصال والموقع تعمل بزمن حقيقي (ملفات وقنوات): داخل runAsync.
        late _TestAdhanController controller;
        await tester.runAsync(() async {
          // موقع مخزَّن (مكة) في التخزين وحده — بلا استعادة إلى المفرد: كما في
          // جلسة بدأت والموقع غير نشط (onInit لا يستعيد المفرد حينئذ).
          await seedStoredLocation(restoreSingleton: false);
          await seedReverseGeocodeCache();
          // بلا كاش شهري: يُجبر الحساب من الموقع المخزَّن بدل تحميل كاش جاهز.
          // الضمان: المفرد فارغ فعلًا قبل التفعيل.
          expect(Location.instance.position, isNull);
          controller = registerControllers();

          await GeneralController.instance.toggleLocationService();
          // تصريف رد نداء تحديث الويدجت المؤجل (500ms) داخل حدود الاختبار
          await settle();
        });
        await tester.pump();

        expect(tester.takeException(), isNull);
        expect(
          Location.instance.position,
          isNotNull,
          reason: 'التفعيل يستعيد آخر موقع معروف إلى المفرد كالإقلاع البارد',
        );
        expect(
          controller.state.prayerTimes,
          isNotNull,
          reason: 'حُسبت المواقيت من الموقع المخزَّن رغم فشل الجلب',
        );
        expect(
          GeneralController.instance.state.activeLocation.value,
          isTrue,
          reason: 'العلم في الذاكرة يتبع التخزين المكتوب ولو فشل جلب الموقع',
        );
        expect(GetStorage().read(ACTIVE_LOCATION), isTrue);

        // 5ج (ارتجاج المراجعة): بعد التفعيل صار الموقع نشطًا في الجلسة، فزر
        // المذهب يأخذ الفرع النشط — ولا يعيد الحساب إلا إن كان للمفرد موقع.
        await tester.runAsync(() async {
          await controller.hanafiOnTap(true);
          await settle();
        });
        expect(
          controller.state.params.madhab,
          Madhab.hanafi,
          reason: 'hanafiOnTap يعيد الحساب فعلًا من الموقع المستعاد',
        );
      },
    );

    group('switchAutoCalculation', () {
      test(
        '7. موقع غير نشط وموقع مخزَّن: التبديل إلى التلقائي يعيد الحساب من '
        'المخزَّن (الطريقة تتغير فعلًا) وينبّه init_athan ويعيد الجدولة',
        () async {
          // إعادة الجدولة تعمل كما هي: بديل هادئ يتفادى onInit الثقيل بشبكة.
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
          // التحديد التلقائي معطّل ودولة مختارة يدويًّا تخالف بلد الموقع: فقبل
          // التبديل طريقة India، وبعده (تلقائي) طريقة اليمن.
          await GetStorage().write(AUTO_CALCULATION, false);
          await GetStorage().write(PRAYER_CALCULATION_COUNTRY, 'India');
          final controller = registerControllers();
          expect(await controller.hydratePrayerStateFromStorage(), isTrue);
          await settle();
          // المستمع بعد الملء: لا يُحسب تنبيهُ الملء للتبديل.
          var notified = 0;
          controller.addListenerId('init_athan', () => notified++);
          expect(
            controller.state.params.method,
            CalculationMethod.muslim_world_league,
            reason: 'قبل التبديل: الطريقة كالدولة المختارة يدويًّا',
          );
          expect(_iqamaScheduledFlag(), isNull);

          await controller.switchAutoCalculation(true);
          await settle();

          expect(
            notified,
            greaterThanOrEqualTo(1),
            reason: 'GetBuilder(id: init_athan) أب المفتاح يُعاد بناؤه',
          );
          expect(
            controller.state.prayerTimes,
            isNotNull,
            reason: 'تُعاد المعاملات والمواقيت من المخزَّن بلا إعادة تشغيل',
          );
          expect(
            controller.state.params.method,
            CalculationMethod.umm_al_qura,
            reason: 'بعد التبديل إلى التلقائي: الطريقة كبلد الموقع المخزَّن',
          );
          expect(controller.state.isLoadingPrayerData.value, isFalse);
          expect(GetStorage().read(AUTO_CALCULATION), isTrue);
          expect(
            _iqamaScheduledFlag(),
            isFalse,
            reason: 'تبديل طريقة الحساب يغيّر المواقيت فتُعاد جدولة الإشعارات',
          );
        },
      );

      test(
        '7ب. موقع غير نشط وبلا موقع مخزَّن: يسقط علم التحميل وينبّه init_athan '
        'ولا يعيد الجدولة',
        () async {
          Get.put<PrayersNotificationsCtrl>(
            _QuietNotificationsCtrl(),
            permanent: true,
          );
          final controller = registerControllers();
          var notified = 0;
          controller.addListenerId('init_athan', () => notified++);

          await controller.switchAutoCalculation(false);

          expect(controller.state.prayerTimes, isNull);
          expect(
            controller.state.isLoadingPrayerData.value,
            isFalse,
            reason: 'لا يبقى مؤشر التحميل دائرًا',
          );
          expect(notified, greaterThanOrEqualTo(1));
          expect(
            _iqamaScheduledFlag(),
            isNull,
            reason: 'لا إعادة جدولة في غير النشط إلا بعد نجاح إعادة الحساب',
          );
        },
      );

      test('7ج. موقع نشط: تبديل طريقة الحساب يعيد الحساب فعلًا ويعيد جدولة '
          'الإشعارات', () async {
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
        // تلقائي (الافتراضي) ودولة مختارة يدويًّا تخالف بلد الموقع: فقبل
        // التبديل طريقة اليمن، وبعده (يدوي) طريقة India.
        await GetStorage().write(PRAYER_CALCULATION_COUNTRY, 'India');
        final controller = registerControllers();
        Get.find<GeneralController>().state.activeLocation.value = true;
        expect(await controller.hydratePrayerStateFromStorage(), isTrue);
        await settle();
        expect(controller.state.prayerTimes, isNotNull);
        expect(
          controller.state.params.method,
          CalculationMethod.umm_al_qura,
          reason: 'قبل التبديل: طريقة بلد الموقع (تلقائي)',
        );
        expect(_iqamaScheduledFlag(), isNull);

        await controller.switchAutoCalculation(false);
        await settle();

        expect(controller.state.prayerTimes, isNotNull);
        expect(
          controller.state.params.method,
          CalculationMethod.muslim_world_league,
          reason: 'بعد إيقاف التلقائي: طريقة الدولة المختارة يدويًّا',
        );
        expect(
          _iqamaScheduledFlag(),
          isFalse,
          reason: 'تبديل طريقة الحساب يعيد الجدولة كما بعد منتقي الدول',
        );
      });
    });

    // هذا الاختبار يبدأ والمفرد Location فيه موقع (بذرته تستعيده): يغطي مسار فشل
    // الجلب في جلسة كان الموقع فيها نشطًا ثم أُطفئ؛ أما الجلسة غير النشطة التي
    // لم يُستعاد فيها المفرد (موقع فارغ) فالاختبار 5ب/5ج أعلاه.
    testWidgets('5. toggleLocationService مع فشل جلب الموقع وموقع مخزَّن: العلم '
        'والتخزين true معًا', (tester) async {
      GeolocatorPlatform.instance = _FailingFetchGeolocator();
      // نهاية _activateLocation تستدعي Get.forceAppUpdate (إعادة تجميع الشجرة)
      // وتحتاج شجرة قابلة للرسم.
      await tester.pumpWidget(const GetMaterialApp(home: SizedBox.shrink()));

      // GetStorage والاتصال والموقع تعمل بزمن حقيقي (ملفات وقنوات): داخل runAsync.
      await tester.runAsync(() async {
        // موقع مخزَّن (مكة) كما لو أن المستخدم فعّل الموقع سابقًا ثم أطفأه:
        // المفرد ما زال يحمل الموقع والعلم false
        await seedStoredLocation();
        expect(
          Location.instance.position,
          isNotNull,
          reason: 'هذا الاختبار يمرّ بمسار position != null (مفرد مستعاد)',
        );
        await seedReverseGeocodeCache();
        await saveShafiMonthlyCache();
        // الموقع غير مفعّل في الجلسة (تخزين نظيف والعلم الافتراضي false):
        // مفتاح «تحديد الموقع تلقائيًا» مطفأ
        registerControllers();

        await GeneralController.instance.toggleLocationService();
        // تصريف رد نداء تحديث الويدجت المؤجل (500ms) داخل حدود الاختبار
        await settle();
      });
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(
        GeneralController.instance.state.activeLocation.value,
        isTrue,
        reason: 'العلم في الذاكرة يتبع التخزين المكتوب ولو فشل جلب الموقع',
      );
      expect(GetStorage().read(ACTIVE_LOCATION), isTrue);
    });

    // آخر الملف عمدًا: تسجيل تنفيذ macOS للمكوّن والمنصة الافتراضية حالتان على
    // مستوى العملية (كما يهيّئهما مسجّل الإضافات في التطبيق) فلا تتأثر بهما
    // الاختبارات السابقة.
    test(
      '6. togglePrayerCountdownNotification: update([init_athan]) يُستدعى رغم '
      'رمي نداء المنصة',
      () async {
        // تنفيذ macOS مسجَّل كي يصل طلب الإذن إلى القناة، والقناة ترمي: هذا هو
        // البديلُ الرامي لخدمة الإشعارات.
        MacOSFlutterLocalNotificationsPlugin.registerWith();
        debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
        addTearDown(() => debugDefaultTargetPlatformOverride = null);
        const channel = MethodChannel(
          'dexterous.com/flutter/local_notifications',
        );
        final messenger =
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
        messenger.setMockMethodCallHandler(channel, (call) async {
          throw PlatformException(
            code: 'unavailable',
            message: 'notifications unavailable in test',
          );
        });
        addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

        final controller = registerControllers();
        var notified = 0;
        controller.addListenerId('init_athan', () => notified++);

        await expectLater(
          controller.togglePrayerCountdownNotification(true),
          throwsA(isA<PlatformException>()),
        );

        expect(
          controller.state.prayerCountdownEnabled.value,
          isTrue,
          reason: 'Rx والتخزين يُكتبان قبل نداء المنصة',
        );
        expect(
          GetStorage().read(PRAYER_COUNTDOWN_NOTIFICATION_ENABLED),
          isTrue,
        );
        expect(
          notified,
          1,
          reason: 'finally يستدعي update([init_athan]) رغم رمي النداء',
        );
      },
    );
  });
}
