import 'package:aqim/core/services/location/locations.dart';
import 'package:aqim/presentation/prayers_of_cites/cites.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  String shown(String country, double lat, double lng, [String lang = 'ar']) =>
      displayedCountry(
        country,
        latitude: lat,
        longitude: lng,
        languageCode: lang,
      );

  test('القدس تُعرض تحت فلسطين بلغة التطبيق', () {
    expect(shown('إسرائيل', 31.7780, 35.2354), 'فلسطين');
    expect(shown('Israel', 31.7683, 35.2137, 'en'), 'Palestine');
    expect(shown('İsrail', 31.7780, 35.2354, 'tr'), 'Filistin');
    // لغة بلا ترجمة: الإنجليزية.
    expect(shown('Israel', 31.7780, 35.2354, 'xx'), 'Palestine');
  });

  test('غير القدس يبقى كما ورد', () {
    expect(shown('السعودية', 21.4225, 39.8262), 'السعودية');
    expect(shown('الأردن', 31.9539, 35.9106), 'الأردن');
    expect(shown('مصر', 30.0444, 31.2357), 'مصر');
  });

  test('مدينة محفوظة من قبل: الاسم المعروض وحده يتغيّر', () {
    final city = SavedCity.fromJson(const {
      'id': 'a',
      'name': 'القدس',
      'countryDisplay': 'إسرائيل',
      'countryRaw': 'Israel',
      'countryCode': 'IL',
      'latitude': 31.7780,
      'longitude': 35.2354,
    });
    expect(city.countryDisplay, 'فلسطين');
    expect(city.countryRaw, 'Israel');
    expect(city.countryCode, 'IL');
  });
}
