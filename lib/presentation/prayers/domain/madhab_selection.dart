import 'package:adhan/adhan.dart';

/// المذهب الفقهي لحساب العصر من علم «حنفي» — المصدر الوحيد لهذا التحويل.
///
/// [isHanafi] علمٌ على المذهب لا اختيارٌ محض: `true` تعني أن المذهب الفعلي
/// حنفي (عصر ظلّين)، و`false` الشافعي — سواء أكان اختيار المستخدم
/// (`manualIsHanafi` في [effectiveMadhab]) أم المذهب الفعلي، فحالة المواقيت
/// يُضبط isHanafi فيها من المذهب المتوقع (اختيار المستخدم أو افتراض دولته).
/// اختيارُ المستخدم يُقرأ من مفتاح GetStorage المسمّى تاريخيًا `SHAFI` في مكان
/// واحد (MonthlyPrayerCache.expectedMadhabNow): غيابُه ليس اختيارًا، فالمذهب
/// حينها افتراض دولته (انظر [effectiveMadhab]).
Madhab madhabFromSelection(bool isHanafi) =>
    isHanafi ? Madhab.hanafi : Madhab.shafi;

/// المذهب الفعلي: اختيار المستخدم إن اختار ([manualIsHanafi] != null)، وإلا
/// افتراض دولته ([countryDefault])، وإلا الشافعي.
Madhab effectiveMadhab({
  required bool? manualIsHanafi,
  required Madhab? countryDefault,
}) => manualIsHanafi != null
    ? madhabFromSelection(manualIsHanafi)
    : (countryDefault ?? Madhab.shafi);
