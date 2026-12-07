import 'dart:io';

import 'package:adhan/adhan.dart';
import 'package:aqim/core/services/background_services.dart';
import 'package:aqim/core/services/prayer_background_manager.dart';
import 'package:aqim/presentation/prayers/data/country_defaults/country_defaults_repository.dart';
import 'package:aqim/presentation/prayers/prayers.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_storage/get_storage.dart';
import 'package:latlong2/latlong.dart';

/// مكة: موقع واحد للكاشين اليومي والشهري.
const _location = LatLng(21.4225, 39.8262);

/// كاش يومي كما يكتبه التطبيق: حالة كاملة تُسلسَّل بـtoJson وتُحفظ لموقع [at]
/// بتاريخ اليوم — الموقع والتاريخ صالحان بحد ذاتهما، والمعاملات ما يمرَّر.
void _saveDailyCache({
  required LatLng at,
  required CalculationParameters params,
}) {
  final state = AdhanState()
    ..coordinates = Coordinates(at.latitude, at.longitude)
    ..dateComponents = DateComponents.from(DateTime.now())
    ..params = params;
  state.prayerTimes = PrayerTimes(
    state.coordinates,
    state.dateComponents,
    params,
  );
  state.sunnahTimes = SunnahTimes(state.prayerTimes!);
  PrayerCacheManager.savePrayerData(state.toJson(), at);
}

/// المعاملات المطابقة للإعدادات الآن: طريقة الدولة المتوقعة ومذهبها المتوقع
/// (المفتاح غير مكتوب = الشافعي) بقاعدة خطوط العرض الافتراضية.
CalculationParameters _matchingParams() {
  final params = MonthlyPrayerCache.currentCalculationDefaults().method
      .getParameters();
  params.madhab = MonthlyPrayerCache.expectedMadhabNow();
  return params;
}

/// كاش شهري للشهر الحالي بمعاملات مطابقة للإعدادات.
Future<void> _saveMatchingMonthlyCache() async {
  final now = DateTime.now();
  await MonthlyPrayerCache.saveMonthlyPrayerData(
    location: _location,
    params: _matchingParams(),
    month: DateTime(now.year, now.month),
  );
}

/// قرار المهمة: كاش صالح = «لا حاجة للتحديث».
bool _hasValidCache() =>
    PrayerBackgroundManager.hasValidPrayerCache(currentLocation: _location);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // مجلد واحد للملف كله: GetStorage يكتب بـflush مؤجَّل قد يقع بعد نهاية الاختبار.
  late Directory tempDir;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp(
      'aqim_background_daily_cache_validity',
    );
  });

  tearDownAll(() async {
    await GetStorage().save();
    // مهلة سماحٍ قبل حذف المجلد المؤقت: get_storage يكتب نسخة مؤجَّلة بلا انتظار.
    await Future<void>.delayed(const Duration(milliseconds: 500));
    try {
      await tempDir.delete(recursive: true);
    } on FileSystemException {
      // تجاهل
    }
  });

  setUp(() async {
    BGServices.isHeadless = true;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async => tempDir.path,
        );
    await GetStorage.init();
    await GetStorage().erase();
    // كما في المهمة: المستودع محمَّل قبل فحص الصلاحية.
    await CountryDefaultsRepository.load();
  });

  tearDown(() async {
    BGServices.isHeadless = false;
    await GetStorage().save();
  });

  group('PrayerBackgroundManager.hasValidPrayerCache', () {
    test(
      '(أ) يومي صالح الموقع والتاريخ بمذهب يخالف المتوقع: تحديث لازم',
      () async {
        // كاشٌ كُتب بمذهب حنفي بينما المتوقع الآن شافعي (المفتاح غير مكتوب)،
        // ولا كاش شهري.
        final staleParams = _matchingParams()..madhab = Madhab.hanafi;
        _saveDailyCache(at: _location, params: staleParams);

        expect(
          PrayerCacheManager.isCacheValid(currentLocation: _location),
          isTrue,
          reason: 'الموقع والتاريخ وحدهما لا يحكمان الصلاحية',
        );
        expect(
          MonthlyPrayerCache.isMonthlyDataValid(currentLocation: _location),
          isFalse,
        );
        expect(MonthlyPrayerCache.dailyCacheMatchesCurrentParams(), isFalse);
        expect(_hasValidCache(), isFalse, reason: 'المذهب القديم يلزم تحديثًا');
      },
    );

    test('(ب) اليومي والشهري مطابقان للإعدادات: لا حاجة للتحديث', () async {
      await _saveMatchingMonthlyCache();
      _saveDailyCache(at: _location, params: _matchingParams());

      expect(
        MonthlyPrayerCache.isMonthlyDataValid(currentLocation: _location),
        isTrue,
      );
      expect(
        PrayerCacheManager.isCacheValid(currentLocation: _location),
        isTrue,
      );
      expect(MonthlyPrayerCache.dailyCacheMatchesCurrentParams(), isTrue);
      expect(_hasValidCache(), isTrue);
    });

    test('(ج) الشهري الصالح وحده يكفي: لا حاجة للتحديث', () async {
      await _saveMatchingMonthlyCache();

      expect(
        PrayerCacheManager.isCacheValid(currentLocation: _location),
        isFalse,
        reason: 'لا كاش يومي',
      );
      expect(_hasValidCache(), isTrue);
    });

    test('(د) اليومي المطابق وحده بلا شهري: لا حاجة للتحديث', () async {
      // اليومي وحده: الشهري غائب، فالقرار من فرع اليومي وحده.
      _saveDailyCache(at: _location, params: _matchingParams());

      expect(
        MonthlyPrayerCache.isMonthlyDataValid(currentLocation: _location),
        isFalse,
      );
      expect(
        PrayerCacheManager.isCacheValid(currentLocation: _location),
        isTrue,
      );
      expect(_hasValidCache(), isTrue, reason: 'اليومي المطابق وحده يكفي');
      expect(MonthlyPrayerCache.dailyCacheMatchesCurrentParams(), isTrue);
    });
  });
}
