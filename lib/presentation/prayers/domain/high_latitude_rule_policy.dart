import 'package:adhan/adhan.dart';

/// قاعدة خطوط العرض العليا الفعلية المطبَّقة على [params] حين اختيرت [rule].
///
/// عيبٌ في adhan 2.0.0+1: `HighLatitudeRule.twilight_angle` مع طريقةٍ عشاءُها
/// مدةٌ لا زاوية (`ishaAngle == null`، كأم القرى وقطر) ترمي FormatException في
/// كل `PrayerTimes(...)`. الحارس يحسب المواقيت بـ«وسط الليل» ويُبقي اختيار
/// المستخدم (الفهرس وأعلام الواجهة) كما هو؛ ودالة نقيّة لا تُغيّر [params].
HighLatitudeRule applicableHighLatitudeRule(
  HighLatitudeRule rule,
  CalculationParameters params,
) => rule == HighLatitudeRule.twilight_angle && params.ishaAngle == null
    ? HighLatitudeRule.middle_of_the_night
    : rule;
