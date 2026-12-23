part of 'locations.dart';

const Map<String, String> _palestineNames = {
  'ar': 'فلسطين',
  'en': 'Palestine',
  'es': 'Palestina',
  'id': 'Palestina',
  'ms': 'Palestin',
  'fil': 'Palestina',
  'tr': 'Filistin',
  'ur': 'فلسطین',
  'ku': 'فەلەستین',
  'bn': 'ফিলিস্তিন',
  'so': 'Falastiin',
};

bool _isInJerusalem(double latitude, double longitude) =>
    latitude >= 31.70 &&
    latitude <= 31.88 &&
    longitude >= 35.13 &&
    longitude <= 35.28;

/// اسم الدولة للعرض: القدس تُنسب إلى فلسطين أيًّا كان ما تعيده خدمة الخرائط،
/// وغيرها يبقى كما ورد. للعرض وحده: رمز الدولة (وبه تُختار طريقة الحساب) لا
/// يتغيّر.
String displayedCountry(
  String country, {
  required double latitude,
  required double longitude,
  String? languageCode,
}) {
  if (!_isInJerusalem(latitude, longitude)) return country;
  final lang = (languageCode ?? Get.locale?.languageCode ?? 'ar').toLowerCase();
  return _palestineNames[lang] ?? _palestineNames['en']!;
}

/// نتيجة بحث باسم الدولة المعروض، في خانة الدولة وفي العنوان الكامل.
Map<String, dynamic> _withDisplayedCountry(Map<String, dynamic> city) {
  final original = (city['country'] ?? '').toString();
  final shown = displayedCountry(
    original,
    latitude: (city['latitude'] as num?)?.toDouble() ?? 0,
    longitude: (city['longitude'] as num?)?.toDouble() ?? 0,
  );
  if (shown == original) return city;
  final address = city['fullAddress']?.toString();
  return {
    ...city,
    'country': shown,
    if (address != null)
      'fullAddress': original.isEmpty
          ? address
          : address.replaceAll(original, shown),
  };
}
