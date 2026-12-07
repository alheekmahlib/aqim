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

/// القاهرة (مصر — الهيئة المصرية العامة للمساحة، شافعية في الملف): عشاءُها
/// بزاوية لا بفترة، فتُحسب به القواعد الثلاث كلها. أم القرى عشاءُها 90 دقيقة بلا
/// زاوية، فحزمة adhan ترمي مع «زاوية الشفق» ما لم يقم حارسُ زاوية الشفق
/// (الاختبارات 11-20 آخر هذا الملف) — لذا لا تصلح مكة للاختبارات 1-10.
const _cairo = LatLng(30.0444, 31.2357);

/// خط عرض عالٍ في الشمال (64°ش): في 21 يونيو لا يبلغ الفجر زاويةَ 19.5° فتُطبَّق
/// قاعدة خطوط العرض وتختلف بها الأوقات — بخط القاهرة تتطابق القواعد كلها.
const _highNorth = LatLng(64.0, 20.0);

/// مكة (السعودية — أم القرى في الملف): عشاءُها 90 دقيقة بلا زاوية، فحزمة adhan
/// 2.0.0+1 ترمي FormatException مع «زاوية الشفق» — بها يُثبت عيبُ الحارس.
const _makkah = LatLng(21.4225, 39.8262);

/// نسخة اختبارية تخطّي دورة حياة GeneralController الثقيلة (خدمات خلفية/ويدجت).
class _TestGeneralController extends GeneralController {
  // التجاوز مقصود: onInit الأصلي يسجّل مهام خلفية ويهيّئ الويدجت.
  @override
  // ignore: must_call_super
  void onInit() {}
}

/// نسخة اختبارية تخطّي دورة حياة AdhanController الثقيلة (جدولة إشعارات/مؤقتات).
class _TestAdhanController extends AdhanController {
  // التجاوز مقصود: onInit الأصلي يبدأ مؤقتات وجدولة إشعارات.
  @override
  // ignore: must_call_super
  Future<void> onInit() async {}
}

/// نسخة اختبارية من متحكم الإشعارات تخطّي onInit الثقيل (كتالوج الأصوات عن
/// الشبكة). تُسجَّل مكان الحقيقي في GetX فيجدها instance؛ وإعادة الجدولة نفسها —
/// عضو extension يُرسَل استاتيكيًّا فلا يعترضه بديل مسجَّل — تعمل كما هي فتُرى
/// آثارها في التخزين.
class _QuietNotificationsCtrl extends PrayersNotificationsCtrl {
  // التجاوز مقصود: onInit الأصلي يجلب كتالوج الأصوات عن الشبكة.
  @override
  // ignore: must_call_super
  Future<void> onInit() async {}
}

/// معاملات الحساب المتوقعة الآن للموقع المخزَّن (طريقة دولته ومذهبها) وبالقاعدة
/// [rule] — كما يبنيها التطبيق، فلا يُرفض كاشٌ اختباري لسبب غير المقصود.
CalculationParameters _paramsWith(HighLatitudeRule rule) =>
    MonthlyPrayerCache.currentCalculationDefaults().method.getParameters()
      ..madhab = MonthlyPrayerCache.expectedMadhabNow()
      ..highLatitudeRule = rule;

/// حساب مرجعي بالإحداثيات [at] في [date] وبالقاعدة [rule].
PrayerTimes _referenceTimes(LatLng at, DateTime date, HighLatitudeRule rule) =>
    PrayerTimes(
      Coordinates(at.latitude, at.longitude),
      DateComponents.from(date),
      _paramsWith(rule),
    );

/// كاش يومي بالحقول التي يكتبها toJson ويقرأها fromJson لموقع [at] بالقاعدة
/// [rule] (الأوقات يُعيد حسابها fromJson بنفسه).
Map<String, dynamic> _dailyCacheOf(LatLng at, HighLatitudeRule rule) {
  final params = _paramsWith(rule);
  return {
    'latitude': at.latitude,
    'longitude': at.longitude,
    'method': params.method.name,
    'fajrAngle': params.fajrAngle,
    'ishaAngle': params.ishaAngle,
    'ishaInterval': params.ishaInterval,
    'madhab': params.madhab == Madhab.hanafi ? 'hanafi' : 'shafi',
    'highLatitudeRule': rule.toString(),
    'isHanafi': params.madhab == Madhab.hanafi,
  };
}

/// أثر إعادة الجدولة المرئي بلا تسجيل إضافات الإشعارات: حين الإقامة معطّلة —
/// والاختبار كذلك — آخر ما تفعله إعادة الجدولة هو إلغاء إشعاراتها ثم توثيق «لا
/// إقامة مجدولة» (علم GetStorage `iqama_notifications_scheduled`): غائبٌ قبلها في
/// تخزين نظيف، false بعدها.
bool? _iqamaScheduledFlag() =>
    GetStorage().read<bool>('iqama_notifications_scheduled');

/// تغيير «قاعدة خطوط العرض العليا» في الإعدادات كان يغيّر أعلام RxBool ويكتب
/// التخزين دون أن ينبّه GetBuilder(id: 'init_athan') (الحالة 1)، ودون أن يعيد
/// حساب المواقيت ولا جدولة الإشعارات (2، 3، 10)، فبقيت الشاشة والإشعارات
/// والكاش اليومي وتصفّح التواريخ بالقاعدة القديمة حتى إقلاع لاحق (4، 4ب، 7).
/// الإصلاح: التحويل فهرس←enum في مسار الحساب نقي بلا أثر جانبي (8)، والأعلام
/// متسقة مع الفهرس عند الإقلاع (9)، واختيار القاعدة يعيد الحساب والجدولة.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // مجلد واحد للملف كله: GetStorage يكتب بـflush مؤجَّل قد يقع بعد نهاية الاختبار.
  late Directory tempDir;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('aqim_high_latitude_rule');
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
    // إعادة الجدولة المؤجَّلة بعد السبلاش تنتظر مهلةً (macOS: نحو 15 ثانية) ثم
    // تكتب علمَ الجدولة نفسه الذي ترصده اختبارات 10؛ البدء بلا رأس (كاستيقاظ
    // خلفية) يمنع إطلاقها أصلًا، فيثبت أن الكاتب الوحيد هو اختيار القاعدة.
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
    // بلا قناة المنطقة الزمنية رجع justTime بسلسلة فارغة (يتخطاه getPrayerTime)
    // فصارت مقارنات أوقات الواجهة فارغةً بلا معنى.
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

  /// بذرة موقع مخزَّن كما يكتبه التطبيق، وإعادة المفرد Location إليه (المفرد لا
  /// يُعاد ضبطه بين الاختبارات).
  Future<void> seedStoredLocation({
    LatLng at = _cairo,
    String city = 'Cairo',
  }) async {
    await GetStorage().write(CURRENT_LOCATION, {
      'latitude': at.latitude,
      'longitude': at.longitude,
      'city': city,
      'country': 'Egypt',
      Location.countryCodeKey: 'EG',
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

  /// تصريف رد نداء تحديث الويدجت المؤجل (500ms) داخل حدود الاختبار.
  Future<void> settle() =>
      Future<void>.delayed(const Duration(milliseconds: 700));

  /// يزرع كاشًا شهريًا لشهر [month] بالقاهرة وبالقاعدة [rule] — بمعاملات الحساب
  /// المتوقعة وبلقطة الإعدادات الجارية، كما يكتبه التطبيق.
  Future<void> saveMonthlyAt(DateTime month, HighLatitudeRule rule) =>
      MonthlyPrayerCache.saveMonthlyPrayerData(
        location: _cairo,
        params: _paramsWith(rule),
        month: month,
      );

  HighLatitudeRule monthlyRuleNow() => MonthlyPrayerData.fromJson(
    MonthlyPrayerCache.dataForMonth(DateTime.now())!,
  ).params.highLatitudeRule;

  test('اختيار قاعدة ينبّه init_athan ويزامن الفهرس والتخزين', () async {
    final controller = registerAll();
    var notified = 0;
    controller.addListenerId('init_athan', () => notified++);

    final rule = await controller.getHighLatitudeRule(1);

    expect(rule, HighLatitudeRule.seventh_of_the_night);
    // لا تخطٍّ عند تكرار الفهرس نفسه: كل اختيار صالح يُنبّه مرةً على الأقل.
    expect(notified, greaterThanOrEqualTo(1));
    expect(controller.state.middleOfTheNight.value, isFalse);
    expect(controller.state.seventhOfTheNight.value, isTrue);
    expect(controller.state.twilightAngle.value, isFalse);
    expect(controller.state.highLatitudeRuleIndex.value, 1);
    expect(controller.state.box.read(HIGH_LATITUDE_RULE), 1);
    expect(controller.state.isLoadingPrayerData.value, isFalse);
  });

  test('فهرس غير صالح لا يغيّر الأعلام ولا ينبّه الواجهة', () async {
    final controller = registerAll();
    var notified = 0;
    controller.addListenerId('init_athan', () => notified++);

    final rule = await controller.getHighLatitudeRule(99);

    expect(rule, HighLatitudeRule.middle_of_the_night);
    expect(notified, 0);
    expect(controller.state.middleOfTheNight.value, isTrue);
    expect(controller.state.highLatitudeRuleIndex.value, 0);
    expect(controller.state.box.read(HIGH_LATITUDE_RULE), isNull);
    expect(controller.state.isLoadingPrayerData.value, isFalse);
  });

  test('2. اختيار قاعدة يُطبَّق على المواقيت فورًا', () async {
    await seedStoredLocation();
    final controller = registerAll();
    setActive(true);
    expect(await controller.hydratePrayerStateFromStorage(), isTrue);
    await settle();
    final before = controller.state.prayerTimes!;
    expect(
      controller.state.params.highLatitudeRule,
      HighLatitudeRule.middle_of_the_night,
    );

    await controller.getHighLatitudeRule(1);
    await settle();

    final state = controller.state;
    expect(
      state.params.highLatitudeRule,
      HighLatitudeRule.seventh_of_the_night,
    );
    expect(state.prayerTimes, isNotNull);
    expect(
      state.prayerTimes!.calculationParameters.highLatitudeRule,
      HighLatitudeRule.seventh_of_the_night,
      reason: 'مواقيت اليوم حُسبت بالقاعدة الجديدة لا القديمة',
    );
    expect(state.prayerTimes, isNot(same(before)));
    expect(state.isLoadingPrayerData.value, isFalse);
    // والكاشان اللذان يُقرأ منهما عند الإقلاع التالي كُتبا بالقاعدة الجديدة.
    expect(
      PrayerCacheManager.getCachedPrayerData()?['highLatitudeRule'],
      'HighLatitudeRule.seventh_of_the_night',
    );
    expect(monthlyRuleNow(), HighLatitudeRule.seventh_of_the_night);
  });

  test('3. الموقع غير نشط: اختيار قاعدة يُطبَّق على المواقيت فورًا', () async {
    await seedStoredLocation();
    final controller = registerAll();
    setActive(false);
    expect(await controller.hydratePrayerStateFromStorage(), isTrue);
    await settle();
    final before = controller.state.prayerTimes!;
    expect(
      controller.state.params.highLatitudeRule,
      HighLatitudeRule.middle_of_the_night,
    );

    await controller.getHighLatitudeRule(1);
    await settle();

    final state = controller.state;
    expect(
      state.params.highLatitudeRule,
      HighLatitudeRule.seventh_of_the_night,
    );
    expect(state.prayerTimes, isNotNull);
    expect(
      state.prayerTimes!.calculationParameters.highLatitudeRule,
      HighLatitudeRule.seventh_of_the_night,
      reason: 'أُعيد الحساب من الموقع المخزَّن بالقاعدة الجديدة',
    );
    expect(state.prayerTimes, isNot(same(before)));
    expect(state.isLoadingPrayerData.value, isFalse);
  });

  test('4. تصفّح تاريخ غد يعكس القاعدة الجديدة', () async {
    await seedStoredLocation();
    // كاش الشهر الجاري محسوب قبل التغيير بالقاعدة 0 (وسط الليل) كما على الجهاز.
    final now = DateTime.now();
    await saveMonthlyAt(
      DateTime(now.year, now.month, 1),
      HighLatitudeRule.middle_of_the_night,
    );
    final controller = registerAll();
    setActive(true);
    expect(await controller.hydratePrayerStateFromStorage(), isTrue);
    await settle();

    await controller.getHighLatitudeRule(2);
    await settle();

    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    await controller.calculatePrayerTimesForDate(tomorrow);

    final reference = _referenceTimes(
      _cairo,
      tomorrow,
      HighLatitudeRule.twilight_angle,
    );
    // الشهر الجاري هو مصدر تصفّح غد (وهو وحده يُعاد توليده): صار بالقاعدة الجديدة.
    expect(
      monthlyRuleNow(),
      HighLatitudeRule.twilight_angle,
      reason: 'كاش الشهر الجاري يُعاد توليده بالقاعدة الجديدة',
    );
    final fajrText = await controller.getPrayerTime(0, reference.fajr);
    expect(fajrText, isNotEmpty, reason: 'تنسيق الأوقات يعمل في الاختبار');
    expect(controller.state.selectedDateFajrTime.value, fajrText);
    expect(
      controller.state.selectedDateIshaTime.value,
      await controller.getPrayerTime(5, reference.isha),
    );
  });

  test(
    '4ج. تصفّح تاريخ في شهر آخر: كاشه الشهري القديم يُتجاوز ويُحسب التاريخ يدويًا',
    () async {
      await seedStoredLocation();
      final now = DateTime.now();
      final nextMonthStart = DateTime(now.year, now.month + 1, 1);
      final nextMonthDay = DateTime(now.year, now.month + 1, 15);
      // كاش الشهر التالي (مهيَّأ مسبقًا) محسوب قبل التغيير بالقاعدة 0، ولا يُعاد
      // توليده بتغيير القاعدة (يُعاد الشهر الجاري وحده).
      await saveMonthlyAt(nextMonthStart, HighLatitudeRule.middle_of_the_night);
      final controller = registerAll();
      setActive(true);
      expect(await controller.hydratePrayerStateFromStorage(), isTrue);
      await settle();
      expect(
        MonthlyPrayerCache.isMonthlyDataValid(
          currentLocation: _cairo,
          date: nextMonthDay,
        ),
        isTrue,
        reason: 'الكاش صالح قبل تغيير القاعدة',
      );

      await controller.getHighLatitudeRule(2);
      await settle();

      await controller.calculatePrayerTimesForDate(nextMonthDay);

      final state = controller.state;
      final reference = _referenceTimes(
        _cairo,
        nextMonthDay,
        HighLatitudeRule.twilight_angle,
      );
      expect(
        state.selectedDatePrayerTimes,
        isNotNull,
        reason: 'يُحسب يدويًا لا يُخدم من الكاش الشهري القديم',
      );
      expect(
        state.selectedDatePrayerTimes!.calculationParameters.highLatitudeRule,
        HighLatitudeRule.twilight_angle,
      );
      expect(state.selectedDatePrayerTimes!.fajr, reference.fajr);
      expect(
        state.selectedDateIshaTime.value,
        await controller.getPrayerTime(5, reference.isha),
      );

      // وكاش الشهر نفسه إن أُعيد توليده بالقاعدة الجديدة يُخدم منه كما كان.
      await saveMonthlyAt(nextMonthStart, HighLatitudeRule.twilight_angle);
      state.selectedDatePrayerTimes = null;
      await controller.calculatePrayerTimesForDate(nextMonthDay);
      expect(
        state.selectedDatePrayerTimes,
        isNull,
        reason: 'الكاش الصالح يُخدم لا يُحسب مكانه يدويًا',
      );
      expect(
        state.selectedDateFajrTime.value,
        await controller.getPrayerTime(0, reference.fajr),
      );
      expect(
        state.selectedDateIshaTime.value,
        await controller.getPrayerTime(5, reference.isha),
      );
    },
  );

  test(
    '4د. القاعدة المختارة تظهر في أوقات التاريخ المتصفَّح حيث تختلف القواعد',
    () async {
      // خط عرض عالٍ (والدولة مصر: عشاء بزاوية) — الموقع هنا إحداثيات فقط.
      await seedStoredLocation(at: _highNorth, city: 'Tromso');
      final controller = registerAll();
      setActive(true);

      await controller.getHighLatitudeRule(1);
      await settle();

      // 21 يونيو: تاريخ ثابت لا يغطيه كاش شهري، فيُحسب يدويًا.
      final midsummer = DateTime(2030, 6, 21);
      await controller.calculatePrayerTimesForDate(midsummer);

      final seventh = _referenceTimes(
        _highNorth,
        midsummer,
        HighLatitudeRule.seventh_of_the_night,
      );
      final middle = _referenceTimes(
        _highNorth,
        midsummer,
        HighLatitudeRule.middle_of_the_night,
      );
      final twilight = _referenceTimes(
        _highNorth,
        midsummer,
        HighLatitudeRule.twilight_angle,
      );
      expect(
        seventh.fajr,
        isNot(middle.fajr),
        reason: 'الموقع والتاريخ يفرّقان بين القواعد',
      );
      expect(seventh.isha, isNot(twilight.isha));
      final selected = controller.state.selectedDatePrayerTimes!;
      expect(
        selected.calculationParameters.highLatitudeRule,
        HighLatitudeRule.seventh_of_the_night,
      );
      expect(selected.fajr, seventh.fajr);
      expect(selected.isha, seventh.isha);
      expect(
        controller.state.selectedDateFajrTime.value,
        await controller.getPrayerTime(0, seventh.fajr),
      );
      expect(
        controller.state.selectedDateIshaTime.value,
        await controller.getPrayerTime(5, seventh.isha),
      );
    },
  );

  test('4ب. غير متصل + موقع نشط + كاش يومي بقاعدة مخالفة', () async {
    await seedStoredLocation();
    // اختيار سابق للفهرس 1، وكاشان شهري ويومي محسوبان بعده بالقاعدة 0.
    await GetStorage().write(HIGH_LATITUDE_RULE, 1);
    final now = DateTime.now();
    await saveMonthlyAt(
      DateTime(now.year, now.month, 1),
      HighLatitudeRule.middle_of_the_night,
    );
    PrayerCacheManager.savePrayerData(
      _dailyCacheOf(_cairo, HighLatitudeRule.middle_of_the_night),
      _cairo,
    );
    final controller = registerAll();
    setActive(true);
    ConnectionController.instance.connectionStatus.value =
        ConnectivityStatus.offline;
    // كما يفعل onInit عند الإقلاع: قراءة الفهرس المخزَّن قبل أي تهيئة.
    controller.getShared;
    expect(controller.state.highLatitudeRuleIndex.value, 1);

    await controller.initializeStoredAdhan();
    await settle();

    final state = controller.state;
    expect(state.prayerTimes, isNotNull);
    expect(
      state.params.highLatitudeRule,
      HighLatitudeRule.seventh_of_the_night,
    );
    expect(
      state.prayerTimes!.calculationParameters.highLatitudeRule,
      HighLatitudeRule.seventh_of_the_night,
      reason: 'مواقيت اليوم بالقاعدة الجديدة لا بالكاش اليومي القديم',
    );
    // الكاش الشهري المخالف محو (منذ 03ب) واليومي كُتب من جديد بالقاعدة الجديدة.
    expect(MonthlyPrayerCache.dataForMonth(now), isNull);
    expect(
      PrayerCacheManager.getCachedPrayerData()?['highLatitudeRule'],
      'HighLatitudeRule.seventh_of_the_night',
    );
  });

  test('6. تكرار الفهرس نفسه لا يرمي ويحافظ على الحالة', () async {
    await GetStorage().write(HIGH_LATITUDE_RULE, 2);
    await seedStoredLocation();
    final controller = registerAll();
    setActive(false);
    expect(await controller.hydratePrayerStateFromStorage(), isTrue);
    await settle();
    final fajrBefore = controller.state.prayerTimes!.fajr;
    var notified = 0;
    controller.addListenerId('init_athan', () => notified++);

    await controller.getHighLatitudeRule(2);
    await settle();
    // التكرار لا يُتخطى (العمل idempotent) ولا يرمي.
    await controller.getHighLatitudeRule(2);
    await settle();

    final state = controller.state;
    expect(state.params.highLatitudeRule, HighLatitudeRule.twilight_angle);
    expect(state.highLatitudeRuleIndex.value, 2);
    expect(state.box.read(HIGH_LATITUDE_RULE), 2);
    expect(state.middleOfTheNight.value, isFalse);
    expect(state.seventhOfTheNight.value, isFalse);
    expect(state.twilightAngle.value, isTrue);
    expect(state.prayerTimes, isNotNull);
    expect(state.prayerTimes!.fajr, fajrBefore);
    expect(notified, greaterThanOrEqualTo(2));
    expect(state.isLoadingPrayerData.value, isFalse);
  });

  test('7. الكاش اليومي بقاعدة مخالفة يُرفض', () async {
    await seedStoredLocation();
    // التخزين فهرس 0 (وسط الليل): كاش بقاعدة أخرى غير صالح.
    await GetStorage().write(HIGH_LATITUDE_RULE, 0);
    final state = AdhanState();

    expect(
      state.fromJson(_dailyCacheOf(_cairo, HighLatitudeRule.twilight_angle)),
      isFalse,
      reason: 'قاعدة الكاش تخالف قاعدة الفهرس المخزَّن',
    );
    expect(state.prayerTimes, isNull, reason: 'كاش مرفوض يترك الحالة كما كانت');

    final restored = AdhanState();
    expect(
      restored.fromJson(
        _dailyCacheOf(_cairo, HighLatitudeRule.middle_of_the_night),
      ),
      isTrue,
      reason: 'الكاش بقاعدة الفهرس نفسه يُقبل',
    );
    expect(
      restored.params.highLatitudeRule,
      HighLatitudeRule.middle_of_the_night,
    );

    // والفهرس 2 (زاوية الشفق) يقبل كاشه بقاعدته وحدها.
    await GetStorage().write(HIGH_LATITUDE_RULE, 2);
    expect(
      AdhanState().fromJson(
        _dailyCacheOf(_cairo, HighLatitudeRule.twilight_angle),
      ),
      isTrue,
    );
    expect(
      AdhanState().fromJson(
        _dailyCacheOf(_cairo, HighLatitudeRule.middle_of_the_night),
      ),
      isFalse,
    );
  });

  test('8. مسار الحساب بلا أثر جانبي', () async {
    await seedStoredLocation();
    final controller = registerAll();
    setActive(true);
    expect(GetStorage().read(HIGH_LATITUDE_RULE), isNull);

    expect(await controller.hydratePrayerStateFromStorage(), isTrue);
    await settle();

    expect(
      GetStorage().read(HIGH_LATITUDE_RULE),
      isNull,
      reason: 'مسار الحساب يقرأ الفهرس ولا يكتبه',
    );
    expect(
      controller.state.params.highLatitudeRule,
      HighLatitudeRule.middle_of_the_night,
    );

    // ومسار حساب تاريخ مختار بلا كاش (يدويًا) كذلك: كان يكتب 0 فيهما.
    final now = DateTime.now();
    // ملء الحالة صار يكتب الكاش الشهري (الإصلاح 13): يُمسح ليُختبر المسار اليدوي.
    await GetStorage().remove('MONTHLY_PRAYER_DATA_BY_MONTH_V2');
    await GetStorage().remove('MONTHLY_PRAYER_DATA');
    await controller.calculatePrayerTimesForDate(
      DateTime(now.year, now.month, now.day + 1),
    );
    expect(GetStorage().read(HIGH_LATITUDE_RULE), isNull);
    expect(
      controller
          .state
          .selectedDatePrayerTimes
          ?.calculationParameters
          .highLatitudeRule,
      HighLatitudeRule.middle_of_the_night,
    );
  });

  test('9. الأعلام متسقة عند الإقلاع', () async {
    await GetStorage().write(HIGH_LATITUDE_RULE, 2);
    final controller = _TestAdhanController();

    controller.getShared;

    expect(controller.state.highLatitudeRuleIndex.value, 2);
    expect(controller.state.twilightAngle.value, isTrue);
    expect(controller.state.middleOfTheNight.value, isFalse);
    expect(controller.state.seventhOfTheNight.value, isFalse);

    // وبغياب المفتاح: الافتراضي 0 (وسط الليل وحده) — منذ إنشاء الحالة قبل أي
    // getShared (كان سُبع الليل مختارًا مع وسط الليل في القيم الابتدائية)،
    // وبعده.
    await GetStorage().remove(HIGH_LATITUDE_RULE);
    final fresh = _TestAdhanController();

    expect(fresh.state.middleOfTheNight.value, isTrue);
    expect(fresh.state.seventhOfTheNight.value, isFalse);
    expect(fresh.state.twilightAngle.value, isFalse);

    fresh.getShared;

    expect(fresh.state.middleOfTheNight.value, isTrue);
    expect(fresh.state.seventhOfTheNight.value, isFalse);
    expect(fresh.state.twilightAngle.value, isFalse);
  });

  test('10. إعادة الجدولة: اختيار قاعدة يعيد جدولة الإشعارات (علم '
      'iqama_notifications_scheduled)', () async {
    await seedStoredLocation();
    final controller = registerAll();
    setActive(true);
    expect(_iqamaScheduledFlag(), isNull);

    await controller.getHighLatitudeRule(1);
    await settle();

    expect(
      _iqamaScheduledFlag(),
      isFalse,
      reason: 'تغيير القاعدة يعيد الحساب فتُعاد جدولة الإشعارات',
    );
  });

  test('10ب. موقع غير نشط: تُعاد الجدولة كذلك بعد نجاح إعادة الحساب', () async {
    await seedStoredLocation();
    final controller = registerAll();
    setActive(false);
    expect(await controller.hydratePrayerStateFromStorage(), isTrue);
    await settle();
    expect(_iqamaScheduledFlag(), isNull);

    await controller.getHighLatitudeRule(1);
    await settle();

    expect(_iqamaScheduledFlag(), isFalse);
  });

  test(
    '10ج. موقع غير نشط وبلا موقع مخزَّن: لا إعادة جدولة ولا مؤشر تحميل عالق',
    () async {
      final controller = registerAll();
      setActive(false);
      expect(_iqamaScheduledFlag(), isNull);

      await controller.getHighLatitudeRule(1);
      await settle();

      expect(controller.state.prayerTimes, isNull);
      expect(controller.state.isLoadingPrayerData.value, isFalse);
      expect(
        _iqamaScheduledFlag(),
        isNull,
        reason: 'بلا إعادة حساب ناجحة لا إعادة جدولة',
      );
      // والاختيار نفسه حُفظ كما ينبغي
      expect(controller.state.box.read(HIGH_LATITUDE_RULE), 1);
    },
  );

  // ── حارس «زاوية الشفق» مع طريقةٍ عشائها مدة (أم القرى): الاختبارات 11-20 ──
  // عيب adhan 2.0.0+1: «زاوية الشفق» مع طريقةٍ عشاءُها مدةٌ لا زاوية ترمي
  // FormatException في كل PrayerTimes. الحارس يحسب المواقيت بـ«وسط الليل»،
  // ويبقى الفهرس واختيار المستخدم 2 كما هو.

  /// بذرة موقع كما يكتبه التطبيق في بلد طريقتها أم القرى (عشاءُها مدة لا زاوية).
  Future<void> seedUmmAlQuraLocation({LatLng at = _makkah}) async {
    await GetStorage().write(CURRENT_LOCATION, {
      'latitude': at.latitude,
      'longitude': at.longitude,
      'city': 'Makkah',
      'country': 'Saudi Arabia',
      Location.countryCodeKey: 'SA',
      'timestamp': DateTime.now().toIso8601String(),
    });
    Location.instance.restoreFromStorage();
  }

  /// الفهرس 2 (زاوية الشفق) في التخزين مباشرةً، بلا إعادة حساب.
  Future<void> selectTwilightAngle() =>
      GetStorage().write(HIGH_LATITUDE_RULE, 2);

  /// كاش شهري لمكة بمعاملات أم القرى وبالقاعدة [rule]، كما يكتبه التطبيق.
  Future<void> saveMakkahMonth(HighLatitudeRule rule) =>
      MonthlyPrayerCache.saveMonthlyPrayerData(
        location: _makkah,
        params: _paramsWith(rule),
        month: DateTime(DateTime.now().year, DateTime.now().month, 1),
      );

  /// الموقع [at] ببلدٍ طريقتها عشاءُها زاوية (كما يبذره seedStoredLocation:
  /// مصر): لا عيب في «زاوية الشفق» فيه، فلا يمسّه الحارس.
  Future<void> expectTwilightKept(LatLng at, String city) async {
    await seedStoredLocation(at: at, city: city);
    await selectTwilightAngle();
    final controller = registerAll();
    setActive(true);
    expect(await controller.hydratePrayerStateFromStorage(), isTrue);
    await settle();

    expect(
      controller.state.params.highLatitudeRule,
      HighLatitudeRule.twilight_angle,
    );
    expect(
      controller.state.prayerTimes?.calculationParameters.highLatitudeRule,
      HighLatitudeRule.twilight_angle,
    );
    expect(monthlyRuleNow(), HighLatitudeRule.twilight_angle);
    expect(MonthlyPrayerCache.isMonthlyDataValid(currentLocation: at), isTrue);
  }

  const middle = HighLatitudeRule.middle_of_the_night;
  const twilight = HighLatitudeRule.twilight_angle;

  test(
    '11. حارس الشفق: أم القرى + الفهرس 2 — الملء لا يرمي والفاعلية وسط الليل',
    () async {
      await seedUmmAlQuraLocation();
      await selectTwilightAngle();
      final controller = registerAll();
      setActive(true);

      expect(await controller.hydratePrayerStateFromStorage(), isTrue);
      await settle();

      final state = controller.state;
      expect(state.params.highLatitudeRule, middle);
      expect(
        state.prayerTimes?.calculationParameters.highLatitudeRule,
        middle,
        reason: 'المواقيت حُسبت بالقاعدة الفعلية لا بالمختارة',
      );
      expect(state.highLatitudeRuleIndex.value, 2, reason: 'الاختيار ثابت');
    },
  );

  test('11ب. حارس الشفق: الانتقال إلى الفهرس 2 يكتب الكاشين بالقاعدة الفعلية '
      'فيُقبلان', () async {
    await seedUmmAlQuraLocation();
    await GetStorage().write(HIGH_LATITUDE_RULE, 1);
    final controller = registerAll();
    setActive(true);
    expect(await controller.hydratePrayerStateFromStorage(), isTrue);
    await settle();

    await controller.getHighLatitudeRule(2);
    await settle();

    // الكاشان يُكتبان بالقاعدة الفعلية فلا يُرفضان في كل مرة.
    expect(controller.state.params.highLatitudeRule, middle);
    expect(
      PrayerCacheManager.getCachedPrayerData()?['highLatitudeRule'],
      'HighLatitudeRule.middle_of_the_night',
    );
    expect(monthlyRuleNow(), middle);
    expect(MonthlyPrayerCache.dailyCacheMatchesCurrentParams(), isTrue);
    expect(
      MonthlyPrayerCache.isMonthlyDataValid(currentLocation: _makkah),
      isTrue,
    );
  });

  test(
    '12. حارس الشفق: أم القرى + الفهرس 2 — حساب تاريخ مختار يدويًا لا يرمي',
    () async {
      await seedUmmAlQuraLocation();
      await GetStorage().write(HIGH_LATITUDE_RULE, 1);
      final controller = registerAll();
      setActive(true);
      expect(await controller.hydratePrayerStateFromStorage(), isTrue);
      await settle();

      // الفهرس 2 بلا إعادة حساب، ويُمسح الكاش الشهري ليُختبر المسار اليدوي وحده
      // (كما في الاختبار 8).
      await selectTwilightAngle();
      controller.state.highLatitudeRuleIndex.value = 2;
      await GetStorage().remove('MONTHLY_PRAYER_DATA_BY_MONTH_V2');
      await GetStorage().remove('MONTHLY_PRAYER_DATA');
      final now = DateTime.now();

      await controller.calculatePrayerTimesForDate(
        DateTime(now.year, now.month, now.day + 1),
      );

      expect(
        controller
            .state
            .selectedDatePrayerTimes
            ?.calculationParameters
            .highLatitudeRule,
        middle,
      );
    },
  );

  test(
    '13. حارس الشفق: الكاش اليومي المكتوب بالقاعدة الفعلية يُقبل ولا يرمي',
    () async {
      await seedUmmAlQuraLocation();
      await selectTwilightAngle();

      final cache = _dailyCacheOf(_makkah, middle);
      expect(
        cache['ishaAngle'],
        isNull,
        reason: 'أم القرى عشاءُها مدة لا زاوية',
      );
      final state = AdhanState();

      expect(
        state.fromJson(cache),
        isTrue,
        reason: 'المتوقع = الحارس مطبَّقًا على معاملات الكاش، لا الفهرس كما هو',
      );
      expect(state.params.highLatitudeRule, middle);
      expect(state.prayerTimes?.calculationParameters.highLatitudeRule, middle);
    },
  );

  test(
    '14. حارس الشفق: كاش يومي قديم بزاوية الشفق يُرفض ويترك الحالة',
    () async {
      await seedUmmAlQuraLocation();
      await selectTwilightAngle();
      final state = AdhanState();

      expect(state.fromJson(_dailyCacheOf(_makkah, twilight)), isFalse);
      expect(state.prayerTimes, isNull);
    },
  );

  test('15. حارس الشفق: الكاش الشهري المكتوب بالقاعدة الفعلية يُقبل', () async {
    await seedUmmAlQuraLocation();
    await selectTwilightAngle();

    await saveMakkahMonth(middle);

    expect(
      MonthlyPrayerCache.isMonthlyDataValid(currentLocation: _makkah),
      isTrue,
    );
  });

  test(
    '16. حارس الشفق: كاش شهري قديم بزاوية الشفق يُرفض ليُعاد حسابه',
    () async {
      await seedUmmAlQuraLocation();
      await selectTwilightAngle();
      await saveMakkahMonth(middle);

      // كما كتبته البُنى القديمة: القاعدة المختارة لا الفعلية.
      final now = DateTime.now();
      final key = '${now.year}-${now.month.toString().padLeft(2, '0')}';
      final months = Map<String, dynamic>.from(
        GetStorage().read('MONTHLY_PRAYER_DATA_BY_MONTH_V2') as Map,
      );
      (months[key]['params'] as Map)['highLatitudeRule'] = twilight.toString();
      await GetStorage().write('MONTHLY_PRAYER_DATA_BY_MONTH_V2', months);

      expect(
        MonthlyPrayerCache.isMonthlyDataValid(currentLocation: _makkah),
        isFalse,
      );
    },
  );

  test('17. حارس الشفق: 64°ش + أم القرى + الفهرس 2 — الاختيار يعيد الحساب '
      'وإعادة الجدولة بلا رمي', () async {
    await seedUmmAlQuraLocation(at: _highNorth);
    final controller = registerAll();
    setActive(true);
    expect(_iqamaScheduledFlag(), isNull);

    await controller.getHighLatitudeRule(2);
    await settle();

    final state = controller.state;
    expect(state.params.highLatitudeRule, middle);
    expect(state.prayerTimes?.calculationParameters.highLatitudeRule, middle);
    expect(state.highLatitudeRuleIndex.value, 2);
    expect(
      PrayerCacheManager.getCachedPrayerData()?['highLatitudeRule'],
      'HighLatitudeRule.middle_of_the_night',
    );
    expect(_iqamaScheduledFlag(), isFalse, reason: 'إعادة الجدولة اكتملت');
  });

  test(
    '18. القاهرة (عشاءُها زاوية): الفهرس 2 يبقى «زاوية الشفق» فعلًا',
    () async {
      await expectTwilightKept(_cairo, 'Cairo');
    },
  );

  test('19. مكة ببلدٍ عشاءُ طريقتها زاوية: الفهرس 2 يبقى فعلًا كذلك', () async {
    await expectTwilightKept(_makkah, 'Makkah');
  });

  test('20. حارس الشفق: أم القرى + الفهرس 2 — مواقيت المدن لا ترمي', () async {
    await seedUmmAlQuraLocation();
    await selectTwilightAngle();
    registerAll();
    final makkahCity = SavedCity(
      id: SavedCity.buildId(_makkah.latitude, _makkah.longitude),
      name: 'Makkah',
      countryDisplay: 'Saudi Arabia',
      countryRaw: 'Saudi Arabia',
      countryCode: 'SA',
      latitude: _makkah.latitude,
      longitude: _makkah.longitude,
      sortOrder: 0,
    );

    final result = await CityPrayerTimesService().getForCity(
      makkahCity,
      date: DateTime.now(),
      timeZoneId: 'Asia/Riyadh',
    );

    expect(result.params.highLatitudeRule, middle);
  });
}
