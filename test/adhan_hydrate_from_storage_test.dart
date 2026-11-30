import 'dart:io';

import 'package:adhan/adhan.dart';
import 'package:aqim/core/utils/constants/shared_preferences_constants.dart';
import 'package:aqim/presentation/controllers/general/general_controller.dart';
import 'package:aqim/presentation/prayers/prayers.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

/// نسخة اختبارية تخطّي دورة حياة GeneralController الثقيلة (خدمات خلفية/ودجت/
/// مراقب). تعطيل موقعها هو الافتراضي false — حالة من أطفأ «تحديد الموقع».
class _TestGeneralController extends GeneralController {
  // التجاوز مقصود: onInit الأصلي يسجّل مهام خلفية ويهيّئ الويدجت.
  @override
  // ignore: must_call_super
  void onInit() {}
}

/// اختبارات ملء حالة المواقيت من المخزَّن وحده — لمَن أطفأ تحديد الموقع:
/// كل مسارات التهيئة الأخرى مشروطة بموقع مفعّل، فبدون هذا المسار تبقى الحالة
/// فارغة في عملية جديدة ولا تنفعه استيقاظات الخلفية.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;

  /// بيانات موقع كما لو أن المستخدم فعّل الموقع سابقًا ثم أطفأ المفتاح.
  Future<void> seedStoredLocation() async {
    await GetStorage().write(CURRENT_LOCATION, {
      'latitude': 21.4225,
      'longitude': 39.8262,
      'city': 'Makkah',
      'country': 'Saudi Arabia',
      'timestamp': DateTime.now().toIso8601String(),
    });
    await GetStorage().write(ACTIVE_LOCATION, false);
  }

  /// يسجّل المتحكّلات كما في عملية جديدة لمَن موقعُه مطفأ: بلا مواقيت محمّلة.
  AdhanController registerControllers() {
    Get.put<GeneralController>(_TestGeneralController(), permanent: true);
    final adhanCtrl = Get.put<AdhanController>(
      AdhanController(),
      permanent: true,
    );
    expect(
      adhanCtrl.state.prayerTimes,
      isNull,
      reason: 'الحالة فارغة في عملية جديدة والموقع معطّل',
    );
    expect(
      adhanCtrl.isPrayerStateReadyForToday,
      isFalse,
      reason: 'حالة غير محمّلة ليست جاهزة',
    );
    return adhanCtrl;
  }

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp(
      'aqim_hydrate_from_storage',
    );
    // محاكاة قناة path_provider لتعمل GetStorage داخل بيئة الاختبار. تبقى
    // حتى نهاية الملف: flush المؤجل قد يكتمل بعد انتهاء الاختبار نفسه.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (MethodCall call) async => tempDir.path,
        );
    await GetStorage.init();
    await GetStorage.init('AdhanSounds');
  });

  tearDownAll(() async {
    // ننتظر flush المؤجل قبل الحذف؛ فشل التنظيف لا يُفشل الاختبارات.
    await Future<void>.delayed(const Duration(milliseconds: 700));
    try {
      await tempDir.delete(recursive: true);
    } catch (_) {}
  });

  setUp(() async {
    await GetStorage('AdhanSounds').erase();
    await GetStorage().erase();
  });

  tearDown(Get.reset);

  test('يملأ المواقيت من الموقع المخزَّن مع تحديد الموقع معطّلًا', () async {
    await seedStoredLocation();
    final adhanCtrl = registerControllers();

    expect(await adhanCtrl.hydratePrayerStateFromStorage(), isTrue);

    expect(adhanCtrl.state.prayerTimes, isNotNull);
    expect(adhanCtrl.state.sunnahTimes, isNotNull);
    expect(adhanCtrl.state.coordinates.latitude, 21.4225);
    expect(adhanCtrl.state.coordinates.longitude, 39.8262);
    // دولة السعودية في madhabV2.json ← أم القرى.
    expect(adhanCtrl.state.params.method, CalculationMethod.umm_al_qura);
    expect(adhanCtrl.state.isPrayerTimesInitialized.value, isTrue);
    expect(adhanCtrl.isPrayerStateReadyForToday, isTrue);
  });

  test('يحترم المذهب والتعديلات المخزَّنة', () async {
    await seedStoredLocation();
    await GetStorage().write(SHAFI, false);
    await GetStorage().write(ADJUSTMENT_DHUHR, 3);
    final adhanCtrl = registerControllers();

    expect(await adhanCtrl.hydratePrayerStateFromStorage(), isTrue);

    expect(adhanCtrl.state.isHanafi, isFalse);
    expect(adhanCtrl.state.params.madhab, Madhab.hanafi);
    expect(adhanCtrl.state.params.adjustments.dhuhr, 3);
  });

  test('يعيد false بلا موقع مخزَّن ولا يرمي', () async {
    final adhanCtrl = registerControllers();

    expect(await adhanCtrl.hydratePrayerStateFromStorage(), isFalse);

    expect(adhanCtrl.state.prayerTimes, isNull);
    expect(adhanCtrl.isPrayerStateReadyForToday, isFalse);
  });

  test('لا يستبدل حالة جاهزة لليوم', () async {
    await seedStoredLocation();
    final adhanCtrl = registerControllers();
    expect(await adhanCtrl.hydratePrayerStateFromStorage(), isTrue);
    adhanCtrl.state.coordinates = Coordinates(10, 20);

    expect(await adhanCtrl.hydratePrayerStateFromStorage(), isTrue);

    expect(adhanCtrl.state.coordinates.latitude, 10);
    expect(adhanCtrl.state.coordinates.longitude, 20);
  });

  test('يعيد الملء حين صارت الحالة لأمس', () async {
    await seedStoredLocation();
    final adhanCtrl = registerControllers();
    expect(await adhanCtrl.hydratePrayerStateFromStorage(), isTrue);
    final yesterday = DateTime.now().subtract(const Duration(days: 1));
    adhanCtrl.state.dateComponents = DateComponents.from(yesterday);
    expect(adhanCtrl.isPrayerStateReadyForToday, isFalse);

    expect(await adhanCtrl.hydratePrayerStateFromStorage(), isTrue);

    expect(adhanCtrl.isPrayerStateReadyForToday, isTrue);
    expect(adhanCtrl.state.coordinates.latitude, 21.4225);
  });

  test('الاستدعاءات المتوازية تتشارك عملية ملء واحدة', () async {
    await seedStoredLocation();
    final adhanCtrl = registerControllers();

    final first = adhanCtrl.hydratePrayerStateFromStorage();
    final second = adhanCtrl.hydratePrayerStateFromStorage();

    expect(identical(first, second), isTrue);
    expect(await first, isTrue);
    // انتهت العملية: استدعاء لاحق لا يعيد المستقبل نفسه.
    expect(
      identical(first, adhanCtrl.hydratePrayerStateFromStorage()),
      isFalse,
    );
  });
}
