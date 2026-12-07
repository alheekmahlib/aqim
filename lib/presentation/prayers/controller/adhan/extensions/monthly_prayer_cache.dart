// ignore_for_file: constant_identifier_names

part of '../../../prayers.dart';

/// مدير التخزين الشهري لأوقات الصلاة
/// Monthly prayer times cache manager
class MonthlyPrayerCache {
  static const String _tag = 'MonthlyPrayerCache';
  static final GetStorage _storage = GetStorage();

  // مفاتيح التخزين
  // Storage keys
  static const String MONTHLY_PRAYER_DATA = 'MONTHLY_PRAYER_DATA';
  static const String MONTHLY_CACHE_DATE = 'MONTHLY_CACHE_DATE';
  static const String MONTHLY_CACHE_LOCATION = 'MONTHLY_CACHE_LOCATION';
  static const String _monthlyDataByMonth = 'MONTHLY_PRAYER_DATA_BY_MONTH_V2';

  /// «أي دولة الآن» خامًا كما خُزِّن — القارئ الواحد للسياسة، تستعمله لقطة
  /// الإعدادات وcurrentCalculationDefaults معًا: الوضع التلقائي دولة الموقع
  /// المخزَّن (بالقارئ القائم PrayerCacheManager.getStoredCountry)، وإلا الدولة
  /// المختارة. والافتراض 'Saudi Arabia' يتبع getShared: المفتاح لا يُكتب إلا
  /// عند انتقاء دولة، والتطبيق يحسب بهذا الافتراض.
  static String _currentCountryName() {
    final auto = _storage.read<bool>(AUTO_CALCULATION) ?? true;
    if (auto) return PrayerCacheManager.getStoredCountry();
    return _storage.read<String>(PRAYER_CALCULATION_COUNTRY) ?? 'Saudi Arabia';
  }

  static Map<String, dynamic> _settingsSnapshot() {
    final auto = _storage.read(AUTO_CALCULATION) ?? true;
    return {
      'auto': auto,
      'country': _currentCountryName(),
      for (final key in [
        ADJUSTMENT_FAJR, ADJUSTMENT_SUNRISE, ADJUSTMENT_DHUHR,
        ADJUSTMENT_ASR, ADJUSTMENT_MAGHRIB, ADJUSTMENT_ISHA,
        ADJUSTMENT_MIDNIGHT, 'ADJUSTMENT_LAST_THIRD',
      ]) key: _storage.read(key) ?? 0,
    };
  }

  static String _monthKey(DateTime date) =>
      '${date.year}-${date.month.toString().padLeft(2, '0')}';

  static Map<String, dynamic>? dataForMonth(DateTime date) {
    final raw = _storage.read(_monthlyDataByMonth);
    if (raw is Map && raw[_monthKey(date)] is Map) {
      return Map<String, dynamic>.from(raw[_monthKey(date)] as Map);
    }
    final legacy = _storage.read(MONTHLY_PRAYER_DATA);
    if (legacy is Map) {
      final data = Map<String, dynamic>.from(legacy);
      final parsed = MonthlyPrayerData.fromJson(data);
      if (parsed.year == date.year && parsed.month == date.month) return data;
    }
    return null;
  }

  /// حفظ بيانات الصلاة لشهر كامل
  /// Save prayer data for a complete month
  static Future<void> saveMonthlyPrayerData({
    required LatLng location,
    required CalculationParameters params,
    required DateTime month,
  }) async {
    try {
      log(
        'Calculating monthly prayer data for ${month.month}/${month.year}',
        name: _tag,
      );

      // حساب بيانات الشهر الكامل
      final monthlyData = await _calculateMonthlyPrayerTimes(
        location: location,
        params: params,
        month: month,
      );

      // حفظ البيانات
      final existing = _storage.read(_monthlyDataByMonth);
      final months = existing is Map
          ? Map<String, dynamic>.from(existing)
          : <String, dynamic>{};
      final payload = monthlyData.toJson()
        ..['settingsSnapshot'] = _settingsSnapshot();
      months[_monthKey(month)] = payload;
      await _storage.write(_monthlyDataByMonth, months);
      // Keep the legacy current-month key for older consumers.
      final now = DateTime.now();
      if (month.year == now.year && month.month == now.month) {
        await _storage.write(MONTHLY_PRAYER_DATA, payload);
      }
      await _storage.write(
        MONTHLY_CACHE_DATE,
        DateTime.now().toIso8601String(),
      );
      await _storage.write(MONTHLY_CACHE_LOCATION, {
        'latitude': location.latitude,
        'longitude': location.longitude,
      });

      log('Monthly prayer data saved successfully', name: _tag);
    } catch (e) {
      log('Error saving monthly prayer data: $e', name: _tag);
    }
  }

  /// التحقق من صحة البيانات الشهرية المخزنة
  /// Check if cached monthly data is valid
  static bool isMonthlyDataValid({required LatLng currentLocation, DateTime? date}) {
    try {
      final requestedDate = date ?? DateTime.now();
      final storedData = dataForMonth(requestedDate);
      final storedDate = _storage.read(MONTHLY_CACHE_DATE);
      final storedLocation = storedData?['location'];

      if (storedData == null || storedDate == null || storedLocation == null) {
        return false;
      }

      // التحقق من الموقع
      if (!_isLocationValid(storedLocation, currentLocation)) {
        return false;
      }

      // التحقق من أن البيانات تغطي الشهر الحالي
      final monthlyData = MonthlyPrayerData.fromJson(storedData);
      if (!monthlyData.containsDate(requestedDate)) {
        return false;
      }

      final snapshot = storedData['settingsSnapshot'];
      final currentSettings = _settingsSnapshot();
      if (snapshot is! Map || currentSettings.entries.any(
        (entry) => snapshot[entry.key] != entry.value,
      )) {
        return false;
      }

      // التحقق من تطابق معاملات الحساب (المذهب وقاعدة خطوط العرض وطريقة الحساب)
      if (!_areParamsValid(monthlyData.params)) {
        log('Monthly cache params mismatch', name: _tag);
        return false;
      }

      return true;
    } catch (e) {
      log('Error validating monthly cache: $e', name: _tag);
      return false;
    }
  }

  /// افتراضات طريقة الحساب المتوقعة الآن — أساس فحص مطابقة الكاش: الوضع
  /// التلقائي يتبع دولة الموقع المخزَّن برمزها أولًا ثم باسمها كما خُزِّن
  /// (الرمز مصدر الحساب: الاسم قد يكون بلغة التطبيق أو 'غير معروف')، واليدوي
  /// يتبع الدولة المختارة برمزها أولًا ثم باسمها كما خُزِّنت (ترحيل بالقراءة:
  /// القيم القديمة المحفوظة بالاسم الإنجليزي تبقى تعمل)، وإلا الاحتياطي (رابطة
  /// العالم الإسلامي).
  static CountryDefaults currentCalculationDefaults() {
    final auto = _storage.read<bool>(AUTO_CALCULATION) ?? true;
    if (!auto) {
      return CountryDefaultsRepository.resolveSelected(
            _currentCountryName(),
          ) ??
          CountryDefaultsRepository.fallback;
    }
    return CountryDefaultsRepository.byCode(
          PrayerCacheManager.getStoredCountryCode(),
        ) ??
        CountryDefaultsRepository.byName(_currentCountryName()) ??
        CountryDefaultsRepository.fallback;
  }

  /// المذهب المتوقع الآن — المصدر الوحيد لقراءة مفتاح المذهب `SHAFI`: اختيار
  /// المستخدم إن وُجد المفتاح (true حنفي، false شافعي)، وإلا افتراض دولة الموقع
  /// المخزَّن برمزها أولًا ثم باسمها كما خُزِّن؛ فإن لم تُعرف دولة الموقع والتحديد
  /// التلقائي معطّل فدولته المختارة؛ وإلا الشافعي. خلافًا لسياسة الطريقة عمدًا:
  /// في الوضع اليدوي تتبع الطريقةُ الدولةَ المختارة، ويبقى المذهبُ تابعًا لبلد
  /// الموقع، فإن لم تُعرف فالمختارة. متزامنة ولا تحمّل شيئًا (بلا مستودع محمَّل:
  /// اختياره اليدوي وإلا الشافعي) — المستدعي المتزامن يضمن التحميل.
  static Madhab expectedMadhabNow() {
    final manual = _storage.read(SHAFI);
    final bool? manualIsHanafi = manual is bool ? manual : null;
    final countryDefault = CountryDefaultsRepository.byCode(
          PrayerCacheManager.getStoredCountryCode(),
        ) ??
        CountryDefaultsRepository.byName(PrayerCacheManager.getStoredCountry());
    final auto = _storage.read<bool>(AUTO_CALCULATION) ?? true;
    final selected = auto
        ? null
        : CountryDefaultsRepository.resolveSelected(_currentCountryName());
    return effectiveMadhab(
      manualIsHanafi: manualIsHanafi,
      countryDefault: (countryDefault ?? selected)?.madhab,
    );
  }

  /// هل طريقة [params] تطابق طريقة الحساب المتوقعة لتفضيلات المستخدم الآن:
  /// اسمُها وزواياها (الفجر والعشاء وفترة العشاء)؟ الاسم لازم مع الزوايا: الزوايا
  /// وحدها لا تفرّق بين طريقتين متطابقتين فيها (muslim_world_league وturkey
  /// كلتاهما 18°/17°) وتختلفان بتعديلات دقيقة تبلغ 7 دقائق. بلا أساس للحكم —
  /// المستودع غير محمَّل — لا فحص للطريقة. تشترك فيه صلاحية الكاش الشهري
  /// وتسلسل الكاش اليومي.
  static bool matchesCurrentCalculation(CalculationParameters params) {
    if (!CountryDefaultsRepository.isLoaded) return true;
    final expected = currentCalculationDefaults().method.getParameters();
    return params.method == expected.method &&
        params.fajrAngle == expected.fajrAngle &&
        params.ishaAngle == expected.ishaAngle &&
        params.ishaInterval == expected.ishaInterval;
  }

  /// التحقق من تطابق معاملات الحساب المخزنة مع المتوقع الآن: المذهب من المصدر
  /// الواحد expectedMadhabNow (اختيار المستخدم، وإلا افتراض دولته)، ثم قاعدة
  /// خطوط العرض، ثم طريقة الحساب.
  /// Check if stored calculation params match current user preferences
  static bool _areParamsValid(CalculationParameters storedParams) {
    try {
      final expectedMadhab = MonthlyPrayerCache.expectedMadhabNow();
      if (storedParams.madhab != expectedMadhab) return false;

      // المتوقع بالحارس على معاملات الكاش نفسه (كما في فحص الكاش اليومي).
      final expectedRule = applicableHighLatitudeRule(
        expectedHighLatitudeRuleNow(),
        storedParams,
      );
      if (storedParams.highLatitudeRule != expectedRule) return false;

      // كاشٌ حُسب بطريقة أخرى (كـother في البناء القديم: الفجر وقت الشروق) يبقى
      // «صالحًا» إن لم تُفحص طريقة الحساب: اعتبره غير صالح ليُعاد حسابه.
      if (!matchesCurrentCalculation(storedParams)) return false;

      return true;
    } catch (e) {
      log('Error validating cached calculation params: $e', name: _tag);
      return true; // عند الخطأ نتجاوز فحص المعاملات
    }
  }

  /// القاعدة المتوقعة الآن من فهرس التخزين (والافتراضي 0): تلفّ المحوِّل الخاص
  /// ليُستعمل خارج المكتبة.
  static HighLatitudeRule expectedHighLatitudeRuleNow() =>
      _highLatitudeRuleFromIndex(_storage.read(HIGH_LATITUDE_RULE) ?? 0);

  /// هل الكاش اليومي يطابق معاملات الحساب المتوقعة الآن (المذهب والطريقة
  /// والقاعدة)؟ الفحص نفسه الذي يمرّ به الاستعادة: يُمرَّر على نسخة مؤقتة من
  /// الحالة لا على حالة المتحكم، وكل ما يرمي يعيد false.
  static bool dailyCacheMatchesCurrentParams() {
    try {
      final cached = PrayerCacheManager.getCachedPrayerData();
      if (cached == null) return false;
      return AdhanState().fromJson(cached);
    } catch (e) {
      log('Error validating daily cache params: $e', name: _tag);
      return false;
    }
  }

  static HighLatitudeRule _highLatitudeRuleFromIndex(int index) {
    switch (index) {
      case 0:
        return HighLatitudeRule.middle_of_the_night;
      case 1:
        return HighLatitudeRule.seventh_of_the_night;
      case 2:
        return HighLatitudeRule.twilight_angle;
      default:
        return HighLatitudeRule.middle_of_the_night;
    }
  }

  /// الحصول على أوقات الصلاة ليوم محدد من البيانات المخزنة
  /// Get prayer times for specific date from cached data
  static DayPrayerTimes? getPrayerTimesForDate(DateTime date) {
    try {
      final storedData = dataForMonth(date);
      if (storedData == null) return null;

      final monthlyData = MonthlyPrayerData.fromJson(storedData);
      return monthlyData.getPrayerTimesForDay(date);
    } catch (e) {
      log('Error getting prayer times for date: $e', name: _tag);
      return null;
    }
  }

  /// حساب أوقات الصلاة لشهر كامل
  /// Calculate prayer times for complete month
  static Future<MonthlyPrayerData> _calculateMonthlyPrayerTimes({
    required LatLng location,
    required CalculationParameters params,
    required DateTime month,
  }) async {
    final coordinates = Coordinates(location.latitude, location.longitude);
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    final dailyTimes = <int, DayPrayerTimes>{};

    for (int day = 1; day <= daysInMonth; day++) {
      final date = DateTime(month.year, month.month, day);
      final dateComponents = DateComponents.from(date);

      final prayerTimes = PrayerTimes(coordinates, dateComponents, params);
      final sunnahTimes = SunnahTimes(prayerTimes);

      dailyTimes[day] = DayPrayerTimes(
        date: date,
        fajr: prayerTimes.fajr,
        sunrise: prayerTimes.sunrise,
        dhuhr: prayerTimes.dhuhr,
        asr: prayerTimes.asr,
        maghrib: prayerTimes.maghrib,
        isha: prayerTimes.isha,
        midnight: sunnahTimes.middleOfTheNight,
        lastThird: sunnahTimes.lastThirdOfTheNight,
      );
    }

    return MonthlyPrayerData(
      year: month.year,
      month: month.month,
      dailyTimes: dailyTimes,
      location: location,
      calculatedAt: DateTime.now(),
      params: params,
    );
  }

  /// التحقق من صحة الموقع
  /// Check if location is valid
  static bool _isLocationValid(dynamic storedLocation, LatLng currentLocation) {
    try {
      if (storedLocation is! Map<String, dynamic>) return false;

      final storedLat = storedLocation['latitude']?.toDouble();
      final storedLng = storedLocation['longitude']?.toDouble();

      if (storedLat == null || storedLng == null) return false;

      // التحقق من المسافة (0.01 درجة تقريباً 1 كم)
      const threshold = 0.01;
      final latDiff = (storedLat - currentLocation.latitude).abs();
      final lngDiff = (storedLng - currentLocation.longitude).abs();

      return latDiff <= threshold && lngDiff <= threshold;
    } catch (e) {
      return false;
    }
  }

  /// مسح البيانات الشهرية المخزنة
  /// Clear cached monthly data
  static void clearMonthlyCache() {
    try {
      _storage.remove(_monthlyDataByMonth);
      _storage.remove(MONTHLY_PRAYER_DATA);
      _storage.remove(MONTHLY_CACHE_DATE);
      _storage.remove(MONTHLY_CACHE_LOCATION);
      log('Monthly cache cleared', name: _tag);
    } catch (e) {
      log('Error clearing monthly cache: $e', name: _tag);
    }
  }
}

/// بيانات الصلاة ليوم واحد
/// Prayer data for single day
class DayPrayerTimes {
  final DateTime date;
  final DateTime fajr;
  final DateTime sunrise;
  final DateTime dhuhr;
  final DateTime asr;
  final DateTime maghrib;
  final DateTime isha;
  final DateTime midnight;
  final DateTime lastThird;

  DayPrayerTimes({
    required this.date,
    required this.fajr,
    required this.sunrise,
    required this.dhuhr,
    required this.asr,
    required this.maghrib,
    required this.isha,
    required this.midnight,
    required this.lastThird,
  });

  Map<String, dynamic> toJson() {
    return {
      'date': date.toIso8601String(),
      'fajr': fajr.toIso8601String(),
      'sunrise': sunrise.toIso8601String(),
      'dhuhr': dhuhr.toIso8601String(),
      'asr': asr.toIso8601String(),
      'maghrib': maghrib.toIso8601String(),
      'isha': isha.toIso8601String(),
      'midnight': midnight.toIso8601String(),
      'lastThird': lastThird.toIso8601String(),
    };
  }

  factory DayPrayerTimes.fromJson(Map<String, dynamic> json) {
    return DayPrayerTimes(
      date: DateTime.parse(json['date']),
      fajr: DateTime.parse(json['fajr']),
      sunrise: DateTime.parse(json['sunrise']),
      dhuhr: DateTime.parse(json['dhuhr']),
      asr: DateTime.parse(json['asr']),
      maghrib: DateTime.parse(json['maghrib']),
      isha: DateTime.parse(json['isha']),
      midnight: DateTime.parse(json['midnight']),
      lastThird: DateTime.parse(json['lastThird']),
    );
  }
}

/// بيانات الصلاة لشهر كامل
/// Prayer data for complete month
class MonthlyPrayerData {
  final int year;
  final int month;
  final Map<int, DayPrayerTimes> dailyTimes;
  final LatLng location;
  final DateTime calculatedAt;
  final CalculationParameters params;

  MonthlyPrayerData({
    required this.year,
    required this.month,
    required this.dailyTimes,
    required this.location,
    required this.calculatedAt,
    required this.params,
  });

  /// التحقق من احتواء تاريخ محدد
  /// Check if contains specific date
  bool containsDate(DateTime date) {
    return date.year == year &&
        date.month == month &&
        dailyTimes.containsKey(date.day);
  }

  /// الحصول على أوقات الصلاة ليوم محدد
  /// Get prayer times for specific day
  DayPrayerTimes? getPrayerTimesForDay(DateTime date) {
    if (!containsDate(date)) return null;
    return dailyTimes[date.day];
  }

  Map<String, dynamic> toJson() {
    final dailyTimesJson = <String, dynamic>{};
    dailyTimes.forEach((day, times) {
      dailyTimesJson[day.toString()] = times.toJson();
    });

    return {
      'year': year,
      'month': month,
      'dailyTimes': dailyTimesJson,
      'location': {
        'latitude': location.latitude,
        'longitude': location.longitude,
      },
      'calculatedAt': calculatedAt.toIso8601String(),
      'params': {
        'method': params.method.name,
        'fajrAngle': params.fajrAngle,
        'ishaAngle': params.ishaAngle,
        'ishaInterval': params.ishaInterval,
        'maghribAngle': params.maghribAngle,
        'methodAdjustments': {
          'fajr': params.methodAdjustments.fajr,
          'sunrise': params.methodAdjustments.sunrise,
          'dhuhr': params.methodAdjustments.dhuhr,
          'asr': params.methodAdjustments.asr,
          'maghrib': params.methodAdjustments.maghrib,
          'isha': params.methodAdjustments.isha,
        },
        'madhab': params.madhab.toString(),
        'highLatitudeRule': params.highLatitudeRule.toString(),
      },
    };
  }

  factory MonthlyPrayerData.fromJson(Map<String, dynamic> json) {
    final dailyTimesJson = json['dailyTimes'] as Map<String, dynamic>;
    final dailyTimes = <int, DayPrayerTimes>{};

    dailyTimesJson.forEach((dayStr, timesJson) {
      final day = int.parse(dayStr);
      dailyTimes[day] = DayPrayerTimes.fromJson(timesJson);
    });

    final locationJson = json['location'] as Map<String, dynamic>;
    final paramsJson = json['params'] as Map<String, dynamic>;

    // إعادة بناء معاملات الحساب
    final method = CalculationMethod.values.firstWhere(
      (value) => value.name == paramsJson['method'],
      orElse: () => CalculationMethod.other,
    );
    final adjustments = paramsJson['methodAdjustments'];
    final params = CalculationParameters(
      method: method,
      fajrAngle: paramsJson['fajrAngle']?.toDouble() ?? 18.0,
      ishaAngle: paramsJson.containsKey('ishaInterval')
          ? paramsJson['ishaAngle']?.toDouble()
          : paramsJson['ishaAngle']?.toDouble() ?? 17.0,
      ishaInterval: paramsJson['ishaInterval'] ?? 0,
      maghribAngle: paramsJson['maghribAngle']?.toDouble(),
      methodAdjustments: adjustments is Map
          ? PrayerAdjustments(
              fajr: adjustments['fajr'] ?? 0,
              sunrise: adjustments['sunrise'] ?? 0,
              dhuhr: adjustments['dhuhr'] ?? 0,
              asr: adjustments['asr'] ?? 0,
              maghrib: adjustments['maghrib'] ?? 0,
              isha: adjustments['isha'] ?? 0,
            )
          : null,
    );

    // تعيين المذهب
    final madhabStr = paramsJson['madhab'] ?? 'Madhab.shafi';
    params.madhab = madhabStr.contains('hanafi') ? Madhab.hanafi : Madhab.shafi;

    // تعيين قاعدة خطوط العرض العليا
    final ruleStr =
        paramsJson['highLatitudeRule'] ??
        'HighLatitudeRule.middle_of_the_night';
    params.highLatitudeRule = HighLatitudeRule.values.firstWhere(
      (rule) => rule.toString() == ruleStr,
      orElse: () => HighLatitudeRule.middle_of_the_night,
    );

    return MonthlyPrayerData(
      year: json['year'],
      month: json['month'],
      dailyTimes: dailyTimes,
      location: LatLng(
        locationJson['latitude']?.toDouble() ?? 0.0,
        locationJson['longitude']?.toDouble() ?? 0.0,
      ),
      calculatedAt: DateTime.parse(json['calculatedAt']),
      params: params,
    );
  }
}
