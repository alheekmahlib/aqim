import 'package:hijri_date/hijri_date.dart';

/// قواعد الأيام التي تُجدول فيها إشعارات الصيام.
///
/// التاريخ الهجري هنا مدني (يتغير عند منتصف الليل)، فمغرب اليوم الهجري N
/// تبدأ بعده الليلة N+1: تذكير ليلة الوتر 21 يقع قبل مغرب اليوم 20.
class FastingSchedulePolicy {
  const FastingSchedulePolicy._();

  static const int ramadanMonth = 9;

  /// التاريخ الهجري لليوم المدني [civilDay] بعد تعديل المستخدم بالأيام
  /// (المفتاح adjustHijriDays): يُزاح اليوم الميلادي ثم يُحوَّل، فيصح
  /// التعديل السالب وعبور حدود الشهر.
  static HijriDate hijriFor(DateTime civilDay, {int adjustDays = 0}) {
    return HijriDate.fromDate(
      DateTime(civilDay.year, civilDay.month, civilDay.day + adjustDays),
    );
  }

  /// يوم صيام: يقع في رمضان. يمنع جدولة السحور والإفطار في شعبان أو يوم العيد.
  static bool isFastingDay(HijriDate day) => day.hMonth == ramadanMonth;

  /// مغرب هذا اليوم تبدأ بعده ليلة وتر من العشر الأواخر (21، 23، … 29).
  static bool precedesOddLastTenNight(HijriDate day) =>
      day.hMonth == ramadanMonth &&
      day.hDay >= 20 &&
      day.hDay <= 28 &&
      day.hDay.isEven;

  /// هل يقع يوم من رمضان ضمن [days] يومًا بدءًا من [today]؟ تبدأ الجدولة
  /// قبل دخول الشهر كي لا يفوت سحور اليوم الأول.
  static bool ramadanWithin(
    DateTime today,
    int days, {
    int adjustDays = 0,
  }) {
    for (var day = 0; day < days; day++) {
      final civil = DateTime(today.year, today.month, today.day + day);
      if (isFastingDay(hijriFor(civil, adjustDays: adjustDays))) return true;
    }
    return false;
  }
}
