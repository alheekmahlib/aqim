import 'package:adhan/adhan.dart';
import 'package:aqim/presentation/prayers/domain/high_latitude_rule_policy.dart';
import 'package:flutter_test/flutter_test.dart';

/// حارس «زاوية الشفق»: عيبٌ في adhan 2.0.0+1 يجعل القاعدة «زاوية الشفق» ترمي
/// FormatException حين عشاءُ الطريقة مدةٌ لا زاوية (أم القرى، قطر)، فالحارس
/// يحسب المواقيت بـ«وسط الليل» ويُبقي اختيار المستخدم كما هو.
void main() {
  final ummAlQura = CalculationMethod.umm_al_qura.getParameters();
  final qatar = CalculationMethod.qatar.getParameters();
  final egyptian = CalculationMethod.egyptian.getParameters();

  test('عشاء الطريقة مدة: «زاوية الشفق» تصير «وسط الليل»', () {
    for (final params in [ummAlQura, qatar]) {
      expect(params.ishaAngle, isNull, reason: 'عشاء الطريقة مدة لا زاوية');
      expect(
        applicableHighLatitudeRule(HighLatitudeRule.twilight_angle, params),
        HighLatitudeRule.middle_of_the_night,
      );
    }
  });

  test('عشاء الطريقة زاوية: القاعدة كما اختار المستخدم', () {
    expect(egyptian.ishaAngle, isNotNull);
    expect(
      applicableHighLatitudeRule(HighLatitudeRule.twilight_angle, egyptian),
      HighLatitudeRule.twilight_angle,
    );
  });

  test('غير «زاوية الشفق» يُعاد كما هو أيًّا كان العشاء', () {
    for (final rule in [
      HighLatitudeRule.middle_of_the_night,
      HighLatitudeRule.seventh_of_the_night,
    ]) {
      expect(applicableHighLatitudeRule(rule, ummAlQura), rule);
      expect(applicableHighLatitudeRule(rule, egyptian), rule);
    }
  });

  test('الدالة نقيّة: لا تُغيّر معاملات المستخدم', () {
    final params = CalculationMethod.umm_al_qura.getParameters();
    final ruleBefore = params.highLatitudeRule;
    final intervalBefore = params.ishaInterval;

    applicableHighLatitudeRule(HighLatitudeRule.twilight_angle, params);

    expect(params.highLatitudeRule, ruleBefore);
    expect(params.ishaInterval, intervalBefore);
  });
}
