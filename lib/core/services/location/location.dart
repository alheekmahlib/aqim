part of 'locations.dart';

/// هل تغيّرت الدولة؟ الرمز أولًا؛ فإن كان الجديد غير معروف فبالاسم كما كان.
bool didCountryChange({
  required String previousName,
  required String previousCode,
  required String name,
  required String code,
}) {
  if (code.trim().isNotEmpty) return code.trim() != previousCode.trim();
  return name.isNotEmpty && name != previousName;
}

class Location {
  static final Location instance = Location._();

  /// مفتاح رمز الدولة (ISO-3166 alpha-2) داخل خريطة الموقع المخزَّنة — وليس مفتاح
  /// GetStorage، ولا علاقة له بمنطقة لغة الواجهة (AppConstants.COUNTRY_CODE).
  static const String countryCodeKey = 'countryCode';

  String _city = '';
  String _country = '';
  String _countryCode = '';
  Position? _position;
  static final GetStorage _storage = GetStorage();

  factory Location() {
    return instance;
  }

  Location._();

  /// Update the coordinates without assigning the previous place's address.
  void updateCoordinates(double latitude, double longitude) {
    // بلا countryCode (null): الاسمان يُفرَّغان أثناء الحركة في الخلفية ويبقى
    // آخر رمز معروف حتى يحدّثه الترميز العكسي اللاحق (القرار 6).
    updateLocation(
      city: '',
      country: '',
      position: Position(
        latitude: latitude,
        longitude: longitude,
        timestamp: DateTime.now(),
        accuracy: 0,
        altitude: 0,
        heading: 0,
        speed: 0,
        speedAccuracy: 0,
        altitudeAccuracy: 0,
        headingAccuracy: 0,
      ),
    );
  }

  /// تحديث الموقع وحفظه في التخزين
  /// Update location and save to storage
  ///
  /// [countryCode]: `null` = لا معلومة جديدة فيبقى آخر رمز معروف (كالحركة في
  /// الخلفية)؛ `''` = مسح صريح؛ وغير ذلك يُقص ويُكبَّر. الرمز مصدر الحساب،
  /// والاسم للعرض وللترحيل كما خُزِّن.
  void updateLocation({
    required String city,
    required String country,
    required Position position,
    String? countryCode,
  }) {
    _city = city;
    _country = country;
    if (countryCode != null) _countryCode = _normalizeCountryCode(countryCode);
    _position = position;

    // حفظ البيانات في التخزين
    // Save data in storage
    _storage.write(CURRENT_LOCATION, {
      'latitude': position.latitude,
      'longitude': position.longitude,
      'city': city,
      'country': country,
      countryCodeKey: _countryCode,
      'timestamp': DateTime.now().toIso8601String(),
    });

    log('Location updated: $city, $country (${position.latitude}, ${position.longitude})',
        name: 'Location');
  }

  /// يحدّث رمز الدولة وحده ويحفظه مع بقية مفاتيح الخريطة المخزَّنة. الرمز الفارغ
  /// أو المساوي للحالي لا يغيّر شيئًا.
  void updateCountryCode(String code) {
    final normalized = _normalizeCountryCode(code);
    if (normalized.isEmpty || normalized == _countryCode) return;
    _countryCode = normalized;

    final storedLocation = _storage.read(CURRENT_LOCATION);
    final merged = (storedLocation is Map)
        ? Map<String, dynamic>.from(storedLocation)
        : <String, dynamic>{};
    merged[countryCodeKey] = normalized;
    _storage.write(CURRENT_LOCATION, merged);
  }

  /// استرداد الموقع من التخزين عند بدء التطبيق
  /// Restore location from storage on app start
  void restoreFromStorage() {
    try {
      final storedLocation = _storage.read(CURRENT_LOCATION);
      if (storedLocation is Map) {
        final locationMap = Map<String, dynamic>.from(storedLocation);

        _city = (locationMap['city'] ?? '').toString();
        _country = (locationMap['country'] ?? '').toString();
        // الرمز مع الاسمين وقبل أي عائد مبكر: يُستعاد للخرائط بلا إحداثيات
        // صالحة أيضاً. الخرائط القديمة بلا المفتاح ← ''.
        _countryCode = _normalizeCountryCode(
          (locationMap[countryCodeKey] ?? '').toString(),
        );

        // استرداد Position إذا كانت البيانات متوفرة
        // Restore Position if data is available
        final lat = locationMap['latitude'];
        final lng = locationMap['longitude'];
        if (lat != null && lng != null) {
          final latDouble =
              lat is num ? lat.toDouble() : double.tryParse('$lat');
          final lngDouble =
              lng is num ? lng.toDouble() : double.tryParse('$lng');
          if (latDouble == null || lngDouble == null) return;

          _position = Position(
            latitude: latDouble,
            longitude: lngDouble,
            timestamp: DateTime.now(),
            accuracy: 0,
            altitude: 0,
            heading: 0,
            speed: 0,
            speedAccuracy: 0,
            altitudeAccuracy: 0,
            headingAccuracy: 0,
          );
        }
      }
    } catch (e) {
      log('Error restoring location from storage: $e', name: 'Location');
    }
  }

  String get city => _city;
  String get country => _country;

  /// رمز ISO-3166 alpha-2 بحروف كبيرة ('YE')؛ '' حين لا يُعرف.
  String get countryCode => _countryCode;
  Position? get position => _position;

  static String _normalizeCountryCode(String code) => code.trim().toUpperCase();
}
