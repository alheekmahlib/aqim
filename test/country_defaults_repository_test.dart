import 'dart:convert';
import 'dart:io';

import 'package:adhan/adhan.dart';
import 'package:aqim/core/services/location/locations.dart';
import 'package:aqim/core/services/services_locator.dart';
import 'package:aqim/core/utils/constants/shared_preferences_constants.dart';
import 'package:aqim/presentation/controllers/general/general_controller.dart';
import 'package:aqim/presentation/prayers/data/country_defaults/country_defaults_repository.dart';
import 'package:aqim/presentation/prayers/domain/country_defaults.dart';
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

/// افتراضات الدول (طريقة الحساب ومذهب العصر) من مصدر واحد محمَّل مرة واحدة هو
/// madhabV2.json عبر رمز ISO-3166-1 alpha-2، وفشل التحديد احتياطيٌّ آمن (رابطة
/// العالم الإسلامي) بدل `CalculationMethod.other` (فجر 0°/عشاء 0°: الفجر وقت
/// الشروق والعشاء وقت الغروب) أو معاملات من كاش شهري قديم.
///
/// ترتيب المجموعات مقصود: الملف الحقيقي أولًا ثم النصوص المحقونة (الحالة الساكنة
/// مشتركة داخل الملف)، والتكامل يعيد ضبطها قبل كل اختبار. ومجموعة `Location` آخر
/// الملف لأن مفرد `Location` لا يُعاد ضبطه على مستوى العملية.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // مجلد واحد للملف كله: GetStorage يكتب بـflush مؤجَّل قد يقع بعد نهاية
  // الاختبار، وحذف مجلد كل اختبار في tearDown كان يرمي PathNotFoundException.
  late Directory tempDir;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('aqim_country_defaults');
    // في التطبيق تُهيَّأ قاعدة المناطق الزمنية في ServicesLocator.init()؛ وقسم
    // المدن يقرأ tz.local ويستدعي getLocation.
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
    // ترحيل رمز الدولة غير الحاجب (03أ) يطلق من كل تهيئة مواقيت: يُطفأ هنا
    // فلا يرمي بلا خدمة اتصال ولا يحاول طلب شبكة.
    AdhanController.enableBackgroundCountryCodeMigration = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async => tempDir.path,
        );
    await GetStorage.init();
    await GetStorage().erase();
  });

  tearDown(() async {
    await GetStorage().save(); // تصريف أي كتابات معلقة قبل إعادة التهيئة
    Get.reset();
  });

  /// يبذر موقعًا مخزَّنًا (مكة) بدولة [country] كما يُحفظ من الترميز العكسي.
  Future<void> seedStoredLocation({String country = 'Saudi Arabia'}) =>
      GetStorage().write(CURRENT_LOCATION, {
        'latitude': _makkah.latitude,
        'longitude': _makkah.longitude,
        'city': 'Makkah',
        'country': country,
        'timestamp': DateTime.now().toIso8601String(),
      });

  /// يسجّل المتحكمين الاختباريين — قبل أي استدعاء لـAdhanController.instance
  /// (يستخدم putOrFind فيبني المتحكم الحقيقي ثقيل onInit إن لم يُجد).
  AdhanController registerControllers() {
    Get.put<GeneralController>(_TestGeneralController(), permanent: true);
    return Get.put<AdhanController>(_TestAdhanController(), permanent: true);
  }

  /// تصريف رد نداء تحديث الويدجت المؤجل (500ms) داخل حدود الاختبار.
  Future<void> settle() =>
      Future<void>.delayed(const Duration(milliseconds: 700));

  /// يملأ الحالة من المخزَّن وحده (بلا موقع حي ولا شبكة) عبر نقطة الدخول نفسها
  /// التي يستخدمها مسار من أطفأ تحديد الموقع.
  Future<AdhanController> hydrateFromStorage() async {
    final controller = registerControllers();
    final hydrated = await controller.hydratePrayerStateFromStorage();
    await settle();
    expect(hydrated, isTrue, reason: 'يجب أن تُملأ الحالة من الموقع المخزَّن');
    return controller;
  }

  /// خريطة الرمز ← عدد المداخل التي تحمله (بلا مداخل بلا رمز).
  Map<String, int> codeCounts(List<CountryDefaults> entries) {
    final counts = <String, int>{};
    for (final entry in entries) {
      if (entry.code.isEmpty) continue;
      counts.update(entry.code, (count) => count + 1, ifAbsent: () => 1);
    }
    return counts;
  }

  /// مدينة الرياض بدولة [countryRaw] — للخدمة بلا طلب شبكي (منطقة زمنية ممرَّرة).
  SavedCity riyadh({String countryRaw = 'Saudi Arabia'}) => SavedCity(
    id: '24.71360,46.67530',
    name: 'Riyadh',
    countryDisplay: 'الرياض',
    countryRaw: countryRaw,
    latitude: 24.7136,
    longitude: 46.6753,
    sortOrder: 0,
  );

  /// يُسكت قناة الأصول وحدها (بلا إجابة = أصل غائب من الحزمة) دون مسح معالجها
  /// المسجَّل — فهو يُثبَّت مرة واحدة ولا يُسترجع — وتُمرَّر بقية القنوات كما
  /// كانت. يعيد دالةً تزيل الاعتراض (زوال سبب الفشل).
  void Function() silenceAssets() {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.allMessagesHandler = (channel, handler, message) async {
      if (channel == 'flutter/assets') return null;
      return handler != null
          ? handler(message)
          : messenger.delegate.send(channel, message);
    };
    return () => messenger.allMessagesHandler = null;
  }

  /// يزرع كاش الشهر الحالي لمكة بمعاملات [params] مذهبها شافعي (الافتراضي).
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

  /// كاش يومي بالحقول التي يكتبها toJson لمعاملات [params] ويقرأها fromJson.
  Map<String, dynamic> dailyCacheOf(CalculationParameters params) => {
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

  group('CountryDefaultsRepository — الملف الحقيقي', () {
    test(
      '1. load() متزامن مرتين: لا يرمي، ويحلّل مرة واحدة، ويعطي 184 مدخلًا برموز سليمة',
      () async {
        CountryDefaultsRepository.reset();
        expect(CountryDefaultsRepository.isLoaded, isFalse);

        final first = CountryDefaultsRepository.load();
        final second = CountryDefaultsRepository.load();
        await Future.wait([first, second]);

        expect(
          identical(first, second),
          isTrue,
          reason: 'النداء المتزامن يجب أن يتشارك عملية تحميل واحدة',
        );
        expect(CountryDefaultsRepository.isLoaded, isTrue);
        expect(CountryDefaultsRepository.all, hasLength(184));

        // كل مدخل له رمز من حرفين بحروف كبيرة إلا «Karachi» (بلا رمز).
        final codePattern = RegExp(r'^[A-Z]{2}$');
        for (final entry in CountryDefaultsRepository.all) {
          if (entry.name == 'Karachi') {
            expect(entry.code, '');
            continue;
          }
          expect(codePattern.hasMatch(entry.code), isTrue, reason: entry.name);
        }
      },
    );

    test('2. الرموز فريدة إلا AE وUS (مدخلان لكل منهما — أولهما يفوز)', () {
      final counts = codeCounts(CountryDefaultsRepository.all);

      final duplicated = counts.entries
          .where((e) => e.value > 1)
          .map((e) => e.key)
          .toSet();
      expect(duplicated, {'AE', 'US'});
      expect(counts['AE'], 2);
      expect(counts['US'], 2);
    });

    test('3. byCode: YE أم القرى شافعي، وly (صغيرة) المصري، وTR التركي', () {
      final yemen = CountryDefaultsRepository.byCode('YE')!;
      expect(yemen.method, CalculationMethod.umm_al_qura);
      expect(yemen.madhab, Madhab.shafi);
      expect(yemen.methodLabel, 'Umm al-Qura, Makkah');

      expect(
        CountryDefaultsRepository.byCode('ly')!.method,
        CalculationMethod.egyptian,
      );
      expect(
        CountryDefaultsRepository.byCode('TR')!.method,
        CalculationMethod.turkey,
      );
    });

    test('4. byName: تطبيع الفراغات وحالة الأحرف، وUSA، وKarachi', () {
      expect(
        CountryDefaultsRepository.byName(' libya ')!.method,
        CalculationMethod.egyptian,
      );
      expect(
        CountryDefaultsRepository.byName('USA')!.method,
        CalculationMethod.north_america,
      );
      final karachi = CountryDefaultsRepository.byName('Karachi')!;
      expect(karachi.method, CalculationMethod.karachi);
      expect(karachi.code, '');
    });

    test('5. غير الموجود: byCode ZZ، وbyName غير معروف', () {
      expect(CountryDefaultsRepository.byCode('ZZ'), isNull);
      expect(CountryDefaultsRepository.byName('غير معروف'), isNull);
    });

    test('6. أول مطابقة تفوز: AE = أم القرى (مدخلا الإمارات متعارضان)', () {
      final uae = CountryDefaultsRepository.byCode('AE')!;
      expect(uae.method, CalculationMethod.umm_al_qura);
      expect(uae.methodLabel, 'Umm al-Qura, Makkah');
    });

    test(
      '7. لا مدخل يعطي CalculationMethod.other، وكل params في الأصل اسم طريقة معروفة',
      () async {
        final known = CalculationMethod.values.map((m) => m.name).toSet();
        for (final entry in CountryDefaultsRepository.all) {
          expect(
            entry.method,
            isNot(CalculationMethod.other),
            reason: entry.name,
          );
        }

        final raw =
            jsonDecode(
                  await rootBundle.loadString(
                    CountryDefaultsRepository.assetPath,
                  ),
                )
                as List<dynamic>;
        for (final item in raw) {
          expect(known.contains(item['params']), isTrue, reason: '$item');
        }
      },
    );

    test('8. fallback = رابطة العالم الإسلامي: فجر 18° وعشاء 17° (لا 0)', () {
      final params = CountryDefaultsRepository.fallback.method.getParameters();
      expect(
        CountryDefaultsRepository.fallback.method,
        CalculationMethod.muslim_world_league,
      );
      expect(params.fajrAngle, 18.0);
      expect(params.ishaAngle, 17.0);
      expect(params.method, isNot(CalculationMethod.other));
    });

    test('المذهب يُقرأ من الملف ويُخزَّن: بريطانيا حنفية واليمن شافعية', () {
      expect(CountryDefaultsRepository.byCode('GB')!.madhab, Madhab.hanafi);
      final hanafi = CountryDefaultsRepository.all.where(
        (d) => d.madhab == Madhab.hanafi,
      );
      expect(hanafi, hasLength(26));
    });

    test(
      'lookup: الرمز أولًا ثم الاسم المطبَّع، وnull للمفاتيح الفارغة أو غير الموجودة',
      () async {
        final byCodeFirst = await CountryDefaultsRepository.lookup(
          code: 'YE',
          name: 'Libya',
        );
        expect(byCodeFirst!.method, CalculationMethod.umm_al_qura);

        final byName = await CountryDefaultsRepository.lookup(
          code: 'ZZ',
          name: ' libya ',
        );
        expect(byName!.method, CalculationMethod.egyptian);

        expect(await CountryDefaultsRepository.lookup(), isNull);
        expect(
          await CountryDefaultsRepository.lookup(code: 'ZZ', name: 'غير معروف'),
          isNull,
        );
        // المفتاح الفارغ «لا رمز» وليس رمزًا: لا يُطابق مدخل «Karachi».
        expect(CountryDefaultsRepository.byCode(''), isNull);
        expect(CountryDefaultsRepository.byCode('  '), isNull);
        expect(CountryDefaultsRepository.byName(''), isNull);
      },
    );

    test(
      'ر1. «United States» معاد: 184 مدخلًا، AE وUS مكرران، وقائمة الدول 183 كما كانت',
      () async {
        final all = CountryDefaultsRepository.all;
        expect(all, hasLength(184));

        final duplicated = codeCounts(
          all,
        ).entries.where((e) => e.value > 1).map((e) => e.key).toSet();
        expect(duplicated, {'AE', 'US'});

        final unitedStates = CountryDefaultsRepository.byName('United States')!;
        expect(unitedStates.method, CalculationMethod.north_america);
        expect(unitedStates.methodLabel, 'north america');
        expect(unitedStates.madhab, Madhab.shafi);
        expect(unitedStates.code, 'US');
        // في موضعه الأصلي: قبل مدخل «United Arab Emirates» الثاني (دبي)
        final index = all.indexOf(unitedStates);
        expect(all[index + 1].name, 'United Arab Emirates');
        expect(all[index + 1].method, CalculationMethod.dubai);

        // أول مطابقة تفوز بالرمز: «USA» تسبق «United States» في الملف
        final byCode = CountryDefaultsRepository.byCode('US')!;
        expect(byCode.name, 'USA');
        expect(byCode.method, CalculationMethod.north_america);

        final countries = await registerControllers().getCountryList();
        expect(countries, hasLength(183));
        expect(
          countries,
          orderedEquals(_oldCountryNames.split('|')),
          reason: 'قائمة منتقي الدول كما كانت قبل المهمة عنصرًا بعنصر',
        );
      },
    );
  });

  group('CountryDefaultsRepository — نصوص محقونة', () {
    test(
      '9. params غير معروف ← fallback.method؛ وHANAFI ← حنفي؛ وبلا code ← ""',
      () {
        CountryDefaultsRepository.loadFromString(
          '['
          '{"country": "Nowhere", "code": "NW", "cals": "Unknown",'
          ' "params": "not_a_method", "madhab": "Shafi"},'
          '{"country": "Somewhere", "code": "SW", "cals": "X",'
          ' "params": "kuwait", "madhab": "HANAFI"},'
          '{"country": "Codeless", "cals": "Y", "params": "qatar",'
          ' "madhab": "Hanafi"}'
          ']',
        );
        expect(CountryDefaultsRepository.isLoaded, isTrue);
        expect(CountryDefaultsRepository.all, hasLength(3));

        final nowhere = CountryDefaultsRepository.byCode('NW')!;
        expect(nowhere.method, CountryDefaultsRepository.fallback.method);
        expect(nowhere.method, CalculationMethod.muslim_world_league);
        expect(nowhere.methodLabel, 'Unknown');
        expect(nowhere.madhab, Madhab.shafi);

        final somewhere = CountryDefaultsRepository.byCode('SW')!;
        expect(somewhere.method, CalculationMethod.kuwait);
        expect(somewhere.madhab, Madhab.hanafi);

        final codeless = CountryDefaultsRepository.byName('Codeless')!;
        expect(codeless.code, '');
        expect(codeless.method, CalculationMethod.qatar);
      },
    );

    test(
      '10. نص فاسد لا يرمي: غير محمَّل، القائمة فارغة، والبحث null — والفشل لا يُثبَّت',
      () async {
        CountryDefaultsRepository.loadFromString('{{{');
        expect(CountryDefaultsRepository.isLoaded, isFalse);
        expect(CountryDefaultsRepository.all, isEmpty);
        expect(CountryDefaultsRepository.byName('Yemen'), isNull);

        // ع-4: الفشل لا يُثبَّت؛ النداء التالي يحاول من جديد فيقرأ الأصل الحقيقي.
        final yemen = await CountryDefaultsRepository.lookup(name: 'Yemen');
        expect(CountryDefaultsRepository.isLoaded, isTrue);
        expect(yemen?.method, CalculationMethod.umm_al_qura);
      },
    );

    test(
      'إضافية: عنصر ليس خريطة أو جذو ليس قائمة ← فشل آمن كما النص الفاسد',
      () {
        CountryDefaultsRepository.loadFromString(
          '[{"country": "A", "code": "AA"}, "ليس خريطة"]',
        );
        expect(CountryDefaultsRepository.isLoaded, isFalse);
        expect(CountryDefaultsRepository.all, isEmpty);

        CountryDefaultsRepository.loadFromString('{"country": "A"}');
        expect(CountryDefaultsRepository.isLoaded, isFalse);
        expect(CountryDefaultsRepository.all, isEmpty);
      },
    );

    test(
      'إضافية: قائمة فارغة محمَّلة، وparams = other لا يعطي other أبدًا',
      () {
        CountryDefaultsRepository.loadFromString('[]');
        expect(CountryDefaultsRepository.isLoaded, isTrue);
        expect(CountryDefaultsRepository.all, isEmpty);

        CountryDefaultsRepository.loadFromString(
          '[{"country": "OtherLand", "code": "OL", "cals": "o",'
          ' "params": "other", "madhab": "Shafi"}]',
        );
        final other = CountryDefaultsRepository.byCode('OL')!;
        expect(other.method, CountryDefaultsRepository.fallback.method);
        expect(other.method, isNot(CalculationMethod.other));
      },
    );

    test(
      'إضافية: غياب الأصل في load() لا يرمي — غير محمَّل والبحث null',
      () async {
        // نُسكت قناة الأصول وحدها (بلا إجابة = أصل غائب من الحزمة). لا نُفرغ
        // كاش rootBundle: قراءة المستودع تصل الأصل في كل محاولة أو لا يعاد
        // التحميل حقًا بعد زوال السبب.
        final restore = silenceAssets();
        try {
          CountryDefaultsRepository.reset();

          await CountryDefaultsRepository.load(); // لا يرمي

          expect(CountryDefaultsRepository.isLoaded, isFalse);
          expect(CountryDefaultsRepository.all, isEmpty);
          expect(
            await CountryDefaultsRepository.lookup(name: 'Yemen'),
            isNull,
            reason: 'المنادي يعيد المحاولة (والأصل غائب) ويقع على الاحتياطي',
          );
        } finally {
          restore();
        }
      },
    );

    test(
      'reset() يعيد الحالة قبل التحميل ثم load() تقرأ الأصل من جديد',
      () async {
        await CountryDefaultsRepository.load();

        CountryDefaultsRepository.reset();
        expect(CountryDefaultsRepository.isLoaded, isFalse);
        expect(CountryDefaultsRepository.all, isEmpty);

        await CountryDefaultsRepository.load();
        expect(CountryDefaultsRepository.isLoaded, isTrue);
        expect(CountryDefaultsRepository.all, hasLength(184));
      },
    );

    test(
      'ر6. بعد فشل load() وزوال سببه: النداء التالي يعيد المحاولة وينجح',
      () async {
        final restore = silenceAssets();
        try {
          CountryDefaultsRepository.reset();
          await CountryDefaultsRepository.load(); // المحاولة الأولى تفشل
          expect(CountryDefaultsRepository.isLoaded, isFalse);
        } finally {
          restore(); // زال سبب الفشل
        }

        await CountryDefaultsRepository.load(); // المحاولة التالية تنجح
        expect(CountryDefaultsRepository.isLoaded, isTrue);
        expect(CountryDefaultsRepository.all, hasLength(184));
      },
    );

    test(
      'فراغات محيطية في قيم المدخل تُقصّ عند التحميل: الطريقة والمذهب والاسم '
      'تُحلّ كما بلا فراغات',
      () {
        CountryDefaultsRepository.loadFromString(
          '[{"country": " Kuwait ", "code": " KW ", "cals": " Umm al-Qura, '
          'Makkah ", "params": " kuwait ", "madhab": " Hanafi "}]',
        );

        final kuwait = CountryDefaultsRepository.byCode('KW')!;
        expect(kuwait.name, 'Kuwait');
        expect(kuwait.method, CalculationMethod.kuwait);
        expect(kuwait.methodLabel, 'Umm al-Qura, Makkah');
        expect(kuwait.madhab, Madhab.hanafi);
        // والاسم المقصوص يُطابق بالبحث بالاسم، ممرَّرًا بفراغاته أو بلاها.
        expect(CountryDefaultsRepository.byName('Kuwait'), same(kuwait));
        expect(CountryDefaultsRepository.byName(' Kuwait'), same(kuwait));
      },
    );
  });

  // الحالة الساكنة مشتركة: قبل كل اختبار تكامل نضمن الملف الحقيقي لا نصًّا محقونًا.
  Future<void> useRealFile() async {
    CountryDefaultsRepository.reset();
    await CountryDefaultsRepository.load();
  }

  group('التكامل — المسار الرئيسي (hydratePrayerStateFromStorage)', () {
    setUp(useRealFile);

    test(
      '11. دولة غير معروفة نصًّا ← رابطة العالم الإسلامي (لا other)',
      () async {
        await seedStoredLocation(country: 'غير معروف');

        final controller = await hydrateFromStorage();

        expect(
          controller.state.params.method,
          CalculationMethod.muslim_world_league,
        );
        expect(controller.state.params.fajrAngle, 18.0);
        expect(controller.state.params.ishaAngle, 17.0);
        expect(controller.state.prayerTimes, isNotNull);
      },
    );

    test('11ب. دولة غير معروفة مع كاش شهري قديم: لا تُعتمد معاملاته', () async {
      // كاش شهر بأي طريقة أخرى: كان يُقرأ احتياطيًّا عند فشل مطابقة الدولة.
      final now = DateTime.now();
      await MonthlyPrayerCache.saveMonthlyPrayerData(
        location: _makkah,
        params: CalculationMethod.karachi.getParameters(),
        month: DateTime(now.year, now.month, 1),
      );
      await seedStoredLocation(country: 'غير معروف');

      final controller = await hydrateFromStorage();

      expect(
        controller.state.params.method,
        CalculationMethod.muslim_world_league,
        reason: 'الاحتياطي رابطة العالم الإسلامي لا كاش الشهر',
      );
      expect(controller.state.params.fajrAngle, 18.0);
    });

    test('12. السعودية ← أم القرى', () async {
      await seedStoredLocation(country: 'Saudi Arabia');

      final controller = await hydrateFromStorage();

      expect(controller.state.params.method, CalculationMethod.umm_al_qura);
      expect(controller.state.params.fajrAngle, 18.5);
      expect(controller.state.prayerTimes, isNotNull);
    });

    test('إضافية: الوضع اليدوي بدولة مختارة غير معروفة ← الاحتياطي', () async {
      await GetStorage().write(AUTO_CALCULATION, false);
      await GetStorage().write(PRAYER_CALCULATION_COUNTRY, 'غير معروف');
      await seedStoredLocation(country: 'Saudi Arabia');

      final controller = await hydrateFromStorage();

      // الوضع اليدوي يحسب بالدولة المختارة لا بدولة الموقع (المعروفة هنا).
      expect(
        controller.state.params.method,
        CalculationMethod.muslim_world_league,
      );
      expect(controller.state.params.fajrAngle, 18.0);
    });

    test(
      'إضافية: الوضع اليدوي باسم بفراغات وحروف صغيرة (libya) ← المصري',
      () async {
        await GetStorage().write(AUTO_CALCULATION, false);
        await GetStorage().write(PRAYER_CALCULATION_COUNTRY, ' libya ');
        await seedStoredLocation();

        final controller = await hydrateFromStorage();

        expect(controller.state.params.method, CalculationMethod.egyptian);
      },
    );
  });

  group('التكامل — خدمة المدن (CityPrayerTimesService)', () {
    setUp(() async {
      await useRealFile();
      await seedStoredLocation();
    });

    test(
      '13. مدينة بدولة غير معروفة ← رابطة العالم الإسلامي (فجر 18°)',
      () async {
        // الخدمة تقرأ حالة المتحكم الرئيسي (معاملاته ومذهب المستخدم): تُملأ أولًا.
        await hydrateFromStorage();

        final result = await CityPrayerTimesService().getForCity(
          riyadh(countryRaw: 'غير معروف'),
          timeZoneId: 'Asia/Riyadh',
        );

        // المنطقة الزمنية الممرَّرة تُستخدم مباشرة بلا طلب شبكي
        expect(result.timeZoneId, 'Asia/Riyadh');
        expect(result.params.method, CalculationMethod.muslim_world_league);
        expect(result.params.fajrAngle, 18.0);
      },
    );

    test(
      'الدولة المعروفة تحتفظ بطريقتها (أم القرى)، والتطبيع يعمل (libya)',
      () async {
        await hydrateFromStorage();

        final saudi = await CityPrayerTimesService().getForCity(
          riyadh(),
          timeZoneId: 'Asia/Riyadh',
        );
        expect(saudi.params.method, CalculationMethod.umm_al_qura);

        final libya = await CityPrayerTimesService().getForCity(
          riyadh(countryRaw: ' libya '),
          timeZoneId: 'Asia/Tripoli',
        );
        expect(libya.params.method, CalculationMethod.egyptian);
      },
    );
  });

  group('جولة الإصلاح 1 — صلاحية الكاش تطابق طريقة الحساب (ع-2)', () {
    setUp(useRealFile);

    test(
      'ر2. كاش شهري بمعاملات other لدولة غير معروفة ← غير صالح؛ وبرابطة العالم ← صالح',
      () async {
        await seedStoredLocation(country: 'غير معروف');

        await saveMonthlyWith(CalculationMethod.other.getParameters());
        expect(
          isMonthlyCacheValid(),
          isFalse,
          reason: 'الفجر وقت الشروق: كاش other لا يبقى «صالحًا»',
        );

        await saveMonthlyWith(
          CalculationMethod.muslim_world_league.getParameters(),
        );
        expect(isMonthlyCacheValid(), isTrue);
      },
    );

    test(
      'ر3. كاش يومي طريقته other: مرفوض حين المستودع محمَّل، ومقبول حين غير محمَّل',
      () async {
        await seedStoredLocation(country: 'غير معروف');
        final stale = dailyCacheOf(CalculationMethod.other.getParameters());

        await CountryDefaultsRepository.load();
        expect(
          AdhanState().fromJson(stale),
          isFalse,
          reason: 'زواياه تخالف طريقة الدولة المتوقعة (رابطة العالم)',
        );

        CountryDefaultsRepository.reset();
        expect(
          AdhanState().fromJson(stale),
          isTrue,
          reason: 'بلا أساس للحكم لا فحص للطريقة',
        );
      },
    );

    test(
      'ر5. مدخل محقون بـparams غير معروف ← كاش بزوايا رابطة العالم صالح له',
      () async {
        CountryDefaultsRepository.loadFromString(
          '[{"country": "Nowhere", "code": "NW", "cals": "Unknown",'
          ' "params": "not_a_method", "madhab": "Shafi"}]',
        );
        await seedStoredLocation(country: 'Nowhere');

        await saveMonthlyWith(
          CalculationMethod.muslim_world_league.getParameters(),
        );
        expect(isMonthlyCacheValid(), isTrue);

        await saveMonthlyWith(CalculationMethod.umm_al_qura.getParameters());
        expect(
          isMonthlyCacheValid(),
          isFalse,
          reason: 'كاشٌ بطريقة أخرى لا يطابق الاحتياطي المتوقع للدولة',
        );
      },
    );

    test(
      'الوضع اليدوي بلا دولة مختارة: المتوقع أم القرى (افتراضي getShared) فلا يُرفض كاشه السليم',
      () async {
        // المفتاح لا يُكتب إلا عند انتقاء دولة؛ والتطبيق يحسب بالافتراضي أم القرى
        await GetStorage().write(AUTO_CALCULATION, false);
        expect(
          MonthlyPrayerCache.currentCalculationDefaults().method,
          CalculationMethod.umm_al_qura,
        );

        await saveMonthlyWith(CalculationMethod.umm_al_qura.getParameters());
        expect(
          isMonthlyCacheValid(),
          isTrue,
          reason: 'من أطفأ الوضع التلقائي بلا دولة مختارة لا يُرفض كاشه السليم',
        );

        await saveMonthlyWith(
          CalculationMethod.muslim_world_league.getParameters(),
        );
        expect(
          isMonthlyCacheValid(),
          isFalse,
          reason: 'المتوقع أم القرى لا الاحتياطي رابطة العالم',
        );
      },
    );

    test(
      'currentCalculationDefaults: التلقائي بدولة الموقع، واليدوي بالمختارة، وغير المعروف ← الاحتياطي',
      () async {
        // تلقائي (الافتراضي): دولة الموقع المخزَّن (والتطبيع يعمل)
        await seedStoredLocation(country: ' libya ');
        expect(
          MonthlyPrayerCache.currentCalculationDefaults().method,
          CalculationMethod.egyptian,
        );

        // دولة غير معروفة نصًّا ← الاحتياطي؛ وبلا موقع مخزَّن ← الاحتياطي نفسه
        await seedStoredLocation(country: 'غير معروف');
        expect(
          MonthlyPrayerCache.currentCalculationDefaults().method,
          CalculationMethod.muslim_world_league,
        );
        await GetStorage().remove(CURRENT_LOCATION);
        expect(
          MonthlyPrayerCache.currentCalculationDefaults(),
          same(CountryDefaultsRepository.fallback),
        );

        // يدوي بدولة مختارة: طريقتها
        await GetStorage().write(AUTO_CALCULATION, false);
        await GetStorage().write(PRAYER_CALCULATION_COUNTRY, 'Yemen');
        expect(
          MonthlyPrayerCache.currentCalculationDefaults().method,
          CalculationMethod.umm_al_qura,
        );

        // وبلا أساس للحكم (المستودع غير محمَّل): أي زوايا «مطابقة»
        CountryDefaultsRepository.reset();
        expect(
          MonthlyPrayerCache.matchesCurrentCalculation(
            CalculationMethod.other.getParameters(),
          ),
          isTrue,
        );
      },
    );
  });

  group('التكامل — AdhanController.getCountryList', () {
    setUp(useRealFile);

    test(
      '14. 183 اسمًا فريدًا مرتبة بـtoLowerCase() وتساوي أسماء المستودع',
      () async {
        final controller = registerControllers();

        final countries = await controller.getCountryList();

        expect(countries, hasLength(183));
        expect(countries.toSet(), hasLength(183), reason: 'بلا تكرار');
        expect(
          countries.any((c) => c.trim().isEmpty),
          isFalse,
          reason: 'بلا فراغات',
        );
        expect(
          countries,
          orderedEquals(
            ([...countries]
              ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()))),
          ),
          reason: 'مرتبة بـtoLowerCase()',
        );
        await CountryDefaultsRepository.load();
        final expected = CountryDefaultsRepository.all
            .map((d) => d.name)
            .toSet();
        expect(countries.toSet(), expected);
        expect(expected, hasLength(183));
      },
    );

    test('ر7. getCountryList() حين يفشل تحميل الأصل ترمي StateError', () async {
      CountryDefaultsRepository.reset();
      final controller = registerControllers();
      final restore = silenceAssets();
      try {
        await expectLater(controller.getCountryList(), throwsStateError);
      } finally {
        restore();
      }
    });

    test('مصدره المستودع: نص محقون يظهر في القائمة فريدًا ومقصوصًا', () async {
      CountryDefaultsRepository.loadFromString(
        '['
        '{"country": " InjectedLand ", "code": "IL", "cals": "a",'
        ' "params": "kuwait", "madhab": "Shafi"},'
        '{"country": "InjectedLand", "code": "IL", "cals": "b",'
        ' "params": "kuwait", "madhab": "Shafi"}'
        ']',
      );
      final controller = registerControllers();

      expect(await controller.getCountryList(), ['InjectedLand']);
    });
  });

  // آخر الملف عمدًا: Location مفردٌ على مستوى العملية ولا يُعاد ضبطه.
  group(
    'التكامل — حساب تاريخ مختار بلا كاش (initializeStoredAdhan بلا getShared)',
    () {
      late GeolocatorPlatform originalGeolocator;

      setUp(() async {
        await useRealFile();

        // initializeStoredAdhan يقرأ ConnectionController.instance: الخدمة أولًا
        // ثم المتحكم — كما في التطبيق؛ وإلا رمى connectivity_kit.
        final messenger =
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
        messenger.setMockMethodCallHandler(
          const MethodChannel('dev.fluttercommunity.plus/connectivity'),
          (call) async => <String>['wifi'],
        );
        messenger.setMockMethodCallHandler(
          const MethodChannel('dev.fluttercommunity.plus/connectivity_status'),
          (call) async => null,
        );
        await ServicesLocator.registerConnectionService(
          service: ConnectionService(
            options: const ConnectionOptions(enableReachability: false),
          ),
        );
        // تصريف المهام الدقيقة حتى تُحسم حالة الاتصال إلى "متصل"
        await Future<void>.delayed(Duration.zero);
        await Future<void>.delayed(Duration.zero);

        // خدمات موقع معطَّلة: لا جلب موقع حيّ
        originalGeolocator = GeolocatorPlatform.instance;
        GeolocatorPlatform.instance = _DisabledServicesGeolocator();

        // الموقع المخزَّن بدولة غير معروفة نصًّا (كما يرجعها الترميز العكسي أحيانًا).
        await seedStoredLocation(country: 'غير معروف');
        Location.instance.restoreFromStorage();
      });

      tearDown(() async {
        GeolocatorPlatform.instance = originalGeolocator;
        await Get.find<ConnectionService>().dispose();
      });

      test(
        'تاريخ بلا كاش شهري ودولة غير معروفة ← رابطة العالم الإسلامي',
        () async {
          final controller = registerControllers();
          Get.find<GeneralController>().state.activeLocation.value = true;

          await controller.initializeStoredAdhan(forceUpdate: true);
          await settle();
          expect(controller.state.prayerTimes, isNotNull);
          expect(Location.instance.country, 'غير معروف');

          // تاريخ خارج الشهر المخزَّن: لا كاش له فيُحسب يدويًا من الموقع المخزَّن.
          final now = DateTime.now();
          await controller.updateSelectedDate(
            DateTime(now.year, now.month + 3, 15),
          );

          expect(controller.state.selectedDatePrayerTimes, isNotNull);
          expect(
            controller.state.params.method,
            CalculationMethod.muslim_world_league,
          );
          expect(controller.state.params.fajrAngle, 18.0);
        },
      );

      test(
        'ر4. كاش شهري قديم بمعاملات other (صالح بالقاعدة القديمة) ← يُعاد حسابه برابطة العالم',
        () async {
          await saveMonthlyWith(CalculationMethod.other.getParameters());
          final controller = registerControllers();
          Get.find<GeneralController>().state.activeLocation.value = true;

          await controller.initializeStoredAdhan();
          await settle();

          expect(controller.state.prayerTimes, isNotNull);
          expect(
            controller.state.params.method,
            CalculationMethod.muslim_world_league,
          );
          // الكاش الشهري نفسه صار بزوايا رابطة العالم لا زوايا other القديمة
          final cached = MonthlyPrayerData.fromJson(
            MonthlyPrayerCache.dataForMonth(DateTime.now())!,
          );
          expect(cached.params.method, CalculationMethod.muslim_world_league);
          expect(cached.params.fajrAngle, 18.0);
          expect(cached.params.ishaAngle, 17.0);
        },
      );
    },
  );
}

/// موقع مكة الذي تُبنى عليه مواقيت الاختبارات.
const _makkah = LatLng(21.4225, 39.8262);

/// أسماء منتقي الدول كما كان يولّدها الكود القديم من madhabV2.json (185
/// مدخلًا، قبل المهمة): أسماء فريدة مقصوصة مرتبة بـtoLowerCase(). حُسبت من
/// لقطة ما-قبل-المهمة بالخوارزمية القديمة نفسها؛ حارس أنّ القائمة لم تتغير
/// عنصرًا بعنصر بعد إعادة «United States» (ع-1).
const String _oldCountryNames =
    'Afghanistan|Albania|Algeria|Angola|Anguilla|'
    'Antigua and Barbuda|Argentina|Armenia|Aruba|Australia|'
    'Austria|Azerbaijan|Bahamas|Bahrain|Bangladesh|'
    'Barbados|Belarus|Belgiums|Belize|Benin|'
    'Bhutan|Bolivia|Bosnia-Herzegovina|Botswana|Brazil|'
    'British Virgin Islands|Bulgaria|Burkina Faso|Burundi|Cambodia|'
    'Cameroon|Canada|Cayman Islands|Central African Republic|Chad|'
    'Chile|China|Colombia|Congo|Costa Rica|'
    'Croatia|Cuba|Cyprus|Czech Republic|Democratic Republic Congo|'
    'Denmark|Djibouti|Dominica|Dominican Republic|Ecuador|'
    'Egypt|El Salvador|Equatorial Guinea|Eritrea|Estonia|'
    'Ethiopia|Falkland Islands|Fiji|Finland|France|'
    'French Guiana|Gabon|Gambia|Georgia|Germany|'
    'Ghana|Gibraltar|Greece|Grenada|Guatemala|'
    'Guinea|Guinea Bissau|Guyana|Haiti|Honduras|'
    'Hong Kong|Hungary|India|Indonesia|Iran|'
    'Iraq|Ireland|Isle Of Man|Italy|Jamaica|'
    'Japan|Jordan|Karachi|Kazakhstan|Kenya|'
    'Kosovo|Kuwait|Kyrgyzstan|Latvia|Lebanon|'
    'Liberia|Libya|Lithuania|Luxembourg|Madagascar|'
    'Malawi|Malaysia|Maldives|Malta|Martinique|'
    'Mauritania|Mauritius|Mexico|Moldova|Monaco|'
    'Montserrat|Morocco|Mozambique|Myanmar|Namibia|'
    'Nepal|Netherlands|New Zealand|Nicaragua|Niger|'
    'Nigeria|North Korea|Norway|Oman|Pakistan|'
    'Panama|Papua New Guinea|Paraguay|Peru|Philippines|'
    'Poland|Portugal|Puerto Rico|Qatar|Romania|'
    'Russia|Rwanda|Saint Lucia|Saint Vincent and the Grenadines|Saudi Arabia|'
    'Senegal|Seychelles|Sierra Leone|Singapore|Slovakia|'
    'Slovenia|Solomon Islands|Somalia|South Africa|South Korea|'
    'South Sudan|Spain|Sri Lanka|Sudan|Suriname|'
    'Swaziland|Sweden|Switzerland|Syria|Taiwan|'
    'Tajikistan|Tanzania|Thailand|Togo|Trinidad And Tobago|'
    'Tunisia|Turkey|Turkmenistan|Turks Caicos Islands|Uganda|'
    'Ukraine|United Arab Emirates|United Kingdom|United States|United States Virgin Islands|'
    'Uruguay|USA|Uzbekistan|Venezuela|Vietnam|'
    'Yemen|Zambia|Zimbabwe';

/// geolocator بخدمات معطَّلة: لا موضع حيّ يُجلب، فيُحسب من الموقع المخزَّن.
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
