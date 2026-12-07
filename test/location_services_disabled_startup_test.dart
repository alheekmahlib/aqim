import 'dart:io';

import 'package:adhan/adhan.dart';
import 'package:aqim/core/services/location/locations.dart';
import 'package:aqim/core/services/services_locator.dart';
import 'package:aqim/core/utils/constants/shared_preferences_constants.dart';
import 'package:aqim/presentation/controllers/general/general_controller.dart';
import 'package:aqim/presentation/prayers/prayers.dart';
import 'package:connectivity_kit/connectivity_kit.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geolocator_platform_interface/geolocator_platform_interface.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:latlong2/latlong.dart';

/// geolocator بخدمات معطلة وإذن ممنوح — سيناريو الخطأ الأصلي.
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

/// geolocator بخدمات مفعلة لكن جلب الموقع يفشل (تعطّلت أثناء التشغيل).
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

/// geolocator كما يتصرف على macOS 26 لتطبيق إذنه ممنوح: الفحص المتزامن
/// `authorizationStatus` يعيد NotDetermined (← ‏checkPermission ‏denied) و
/// getCurrentPosition يفحص به قبل بدء التحديث فيرمي PERMISSION_DENIED، بينما
/// مسار getPositionStream (الذي يبلغ الموضع عند الاشتراك) يعمل.
class _SyncPermissionStaleGeolocator extends GeolocatorPlatform {
  _SyncPermissionStaleGeolocator(this.position);

  final Position position;

  @override
  Future<bool> isLocationServiceEnabled() async => true;

  @override
  Future<LocationPermission> checkPermission() async =>
      LocationPermission.denied;

  @override
  Future<LocationPermission> requestPermission() async =>
      LocationPermission.always;

  @override
  Future<Position> getCurrentPosition({LocationSettings? locationSettings}) {
    throw const PermissionDeniedException(
      'User denied permissions to access the device\'s location.',
    );
  }

  @override
  Stream<Position> getPositionStream({LocationSettings? locationSettings}) =>
      Stream<Position>.value(position);
}

/// نسخة اختبارية تخطي دورة حياة التطبيق الثقيلة (خدمات خلفية/ودجت/مراقب).
class _TestGeneralController extends GeneralController {
  @override
  void onInit() async {}
}

/// نسخة اختبارية تخطي جدولة الإشعارات والمؤقتات الدورية.
class _TestAdhanController extends AdhanController {
  @override
  Future<void> onInit() async {}
}

/// اختبار الانحدار للخطأ الأصلي:
/// تعطيل خدمات الموقع ثم فتح التطبيق كان يرمي Null check operator، لأن
/// استثناء Geolocator.getCurrentPosition كان يقفز فوق initializeStoredAdhan
/// (تحميل كاش الـ 30 يومًا). الإصلاح: تجاهل فشل الجلب والاكتفاء بالموقع المخزّن.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late GeolocatorPlatform originalGeolocator;

  /// تهيئة التخزين والاتصال (متصل — وهو مسار الخطأ الأصلي) وتسجيل الكونترولرات.
  /// [reverseCache]: مدخل كاش ترميز عكسي إضافي (الموضع الحي في الاختبار).
  Future<GeneralController> seedAndRegister({
    Map<String, Object?> reverseCache = const {},
  }) async {
    final box = GetStorage();

    // بيانات موقع مخزنة كما لو أن المستخدم فعّل الموقع سابقًا
    await box.write(CURRENT_LOCATION, {
      'latitude': 21.4225,
      'longitude': 39.8262,
      'city': 'Makkah',
      'country': 'Saudi Arabia',
      'timestamp': DateTime.now().toIso8601String(),
    });
    await box.write(ACTIVE_LOCATION, true);
    // كاش reverse geocoding حتى لا يلمس الاختبار الشبكة إطلاقًا
    const geo = {'city': 'Makkah', 'country': 'Saudi Arabia'};
    await box.write('NOMINATIM_REVERSE_CACHE_V1', {
      '21.4225,39.8262:en': geo,
      '21.4225,39.8262:ar': geo,
      ...reverseCache,
    });
    Location.instance.restoreFromStorage();

    // كاش شهري صالح لليوم الحالي (شافعي = الافتراضي عند غياب SHAFI)
    final params = CalculationMethod.umm_al_qura.getParameters()
      ..madhab = Madhab.shafi;
    final now = DateTime.now();
    await MonthlyPrayerCache.saveMonthlyPrayerData(
      location: const LatLng(21.4225, 39.8262),
      params: params,
      month: DateTime(now.year, now.month, 1),
    );

    final generalCtrl = Get.put<GeneralController>(
      _TestGeneralController(),
      permanent: true,
    );
    Get.put<AdhanController>(_TestAdhanController(), permanent: true);
    generalCtrl.state.activeLocation.value = true;
    return generalCtrl;
  }

  // مجلد واحد للملف كله: GetStorage يكتب بـflush مؤجَّل قد يقع بعد نهاية
  // الاختبار، وحذف مجلد كل اختبار في tearDown كان يرمي PathNotFoundException
  // (GetStorage.bak) في الاختبار التالي.
  late Directory tempDir;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('almasjid_loc_disabled');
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
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (call) async => tempDir.path,
    );
    // إنترنت متصل + بلا أحداث اتصال لاحقة — السيناريو الذي كان ينفجر
    messenger.setMockMethodCallHandler(
      const MethodChannel('dev.fluttercommunity.plus/connectivity'),
      (call) async => <String>['wifi'],
    );
    messenger.setMockMethodCallHandler(
      const MethodChannel('dev.fluttercommunity.plus/connectivity_status'),
      (call) async => null,
    );

    await GetStorage.init();

    originalGeolocator = GeolocatorPlatform.instance;

    // نفس ترتيب ServicesLocator في التطبيق: الخدمة أولًا ثم المتحكم — منذ
    // connectivity_kit 0.4.1 يرمي ConnectionController() بلا خدمة مسجَّلة. المصدر
    // الافتراضي يقرأ قناتي connectivity_plus المُحاكاتين أعلاه (متصل).
    await ServicesLocator.registerConnectionService(
      service: ConnectionService(
        options: const ConnectionOptions(enableReachability: false),
      ),
    );
    // تصريف المهام الدقيقة حتى تُحسم حالة الاتصال إلى "متصل"
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
  });

  tearDown(() async {
    GeolocatorPlatform.instance = originalGeolocator;
    await Get.find<ConnectionService>().dispose();
    await GetStorage().save(); // تصريف أي كتابات معلقة قبل إعادة التهيئة
    Get.reset();
  });

  test(
    'initLocation مع خدمات موقع معطلة (متصل بالإنترنت) يحمّل كاش الصلاة ولا يرمي',
    () async {
      GeolocatorPlatform.instance = _DisabledServicesGeolocator();
      final generalCtrl = await seedAndRegister();

      await generalCtrl.initLocation(isOpenSettings: false, refreshUI: false);

      // تصريف رد نداء تحديث الويدجت المؤجل (500ms) داخل حدود الاختبار
      await Future<void>.delayed(const Duration(milliseconds: 700));

      final adhanCtrl = Get.find<AdhanController>();
      expect(
        adhanCtrl.state.prayerTimes,
        isNotNull,
        reason: 'يجب تحميل كاش الـ 30 يومًا رغم تعطل خدمات الموقع',
      );
      expect(adhanCtrl.state.sunnahTimes, isNotNull);
    },
  );

  test(
    'فشل جلب الموقع أثناء التشغيل لا يوقف تحميل الكاش (تحصين إضافي)',
    () async {
      GeolocatorPlatform.instance = _FailingFetchGeolocator();
      final generalCtrl = await seedAndRegister();

      await generalCtrl.initLocation(isOpenSettings: false, refreshUI: false);

      await Future<void>.delayed(const Duration(milliseconds: 700));

      final adhanCtrl = Get.find<AdhanController>();
      expect(
        adhanCtrl.state.prayerTimes,
        isNotNull,
        reason:
            'استثناء getPositionDetails يجب أن يُبتلع ويُستخدم الموقع المخزّن',
      );
    },
  );

  test('getPositionDetails لا يرمي استثناءً عند تعطل خدمات الموقع', () async {
    GeolocatorPlatform.instance = _DisabledServicesGeolocator();
    await seedAndRegister();

    await expectLater(LocationHelper.instance.getPositionDetails(), completes);
  });

  // انحدار 1/12/2026: على macOS لم يكن التطبيق يجلب موضعًا حيًا أبدًا (الفحص
  // المتزامن يعيد denied لمستخدم مُخوَّل فيسقط كل جلب) ويكتفي بالموقع المخزَّن.
  test(
    'تفعيل الموقع على macOS يعتمد الموضع الحي من مسار التحديثات رغم الفحص المتزامن',
    () async {
      GeolocatorPlatform.instance = _SyncPermissionStaleGeolocator(
        Position(
          longitude: 39.2,
          latitude: 24.5,
          timestamp: DateTime.now(),
          accuracy: 5,
          altitude: 0,
          altitudeAccuracy: 0,
          heading: 0,
          headingAccuracy: 0,
          speed: 0,
          speedAccuracy: 0,
        ),
      );
      final generalCtrl = await seedAndRegister(
        reverseCache: {
          '24.5,39.2:en': {'city': 'Madinah', 'country': 'Saudi Arabia'},
          '24.5,39.2:ar': {'city': 'المدينة', 'country': 'السعودية'},
        },
      );

      await generalCtrl.initLocation(isOpenSettings: false, refreshUI: false);
      await Future<void>.delayed(const Duration(milliseconds: 700));

      expect(
        Location.instance.position?.latitude,
        24.5,
        reason: 'الموضع الحي يُعتمد لا المخزَّن (مكة 21.4225)',
      );
      expect(Location.instance.city, 'Madinah');
    },
    skip: !Platform.isMacOS ? 'مسار macOS' : false,
  );
}
