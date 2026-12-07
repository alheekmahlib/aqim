import 'package:adhan/adhan.dart';

/// افتراضات دولة من ملف madhabV2.json: طريقة الحساب ومذهب العصر.
class CountryDefaults {
  const CountryDefaults({
    required this.code,
    required this.name,
    required this.method,
    required this.methodLabel,
    required this.madhab,
  });

  /// رمز ISO-3166-1 alpha-2 بحروف كبيرة ('YE')؛ '' لمدخلة بلا رمز (Karachi).
  final String code;

  /// الاسم الإنجليزي كما في الملف — مفتاح البحث القديم.
  final String name;
  final CalculationMethod method;

  /// حقل cals — للعرض فقط.
  final String methodLabel;
  final Madhab madhab;
}
