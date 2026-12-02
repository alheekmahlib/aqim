import 'adhan_window_policy.dart';

/// أفق موحّد (بالأيام) لكل أنواع إشعارات الصلاة على macOS ضمن حدّ 100 خانة
/// محجوزة، فلا ينهار نوع قبل نوع: كل ما فعّله المستخدم يستمر المدة نفسها.
///
/// 5 خانات يومية لكل من الأذان والإقامة والتذكير، وخانة يومية لكل نوع صيام.
class MacOSSchedulePolicy {
  const MacOSSchedulePolicy._();

  /// حدّ macOS للإشعارات المحجوزة لكل تطبيق؛ عند تجاوزه يحذف النظام عشوائيًا.
  static const int pendingNotificationsLimit = 100;

  /// أقصى أفق: 91 خانة متاحة ÷ 5 أذان.
  static const int maxHorizonDays = 18;

  /// الأفق الأدنى حين لا يُحسب شيء من الإعدادات.
  static const int minHorizonDays = 2;

  /// خانات «تذكير فتح التطبيق» (واحدة لكل صلاة مفعّلة، لا تتكرر يوميًا).
  static const int openAppReminders = 5;

  /// الأفق بالأيام لما هو مفعّل الآن.
  ///
  /// [fastingTypesPerDay]: عدد أنواع إشعارات الصيام المفعّلة (0–3)؛ إشعار
  /// العشر الأواخر يُحسب خانة كاملة احتياطًا وإن كان على ليالٍ متفرقة.
  static int horizonDays({
    required int enabledAdhanCount,
    required bool iqamaEnabled,
    required bool remindersEnabled,
    int fastingTypesPerDay = 0,
  }) {
    final perDay =
        enabledAdhanCount +
        (iqamaEnabled ? 5 : 0) +
        (remindersEnabled ? 5 : 0) +
        fastingTypesPerDay;
    if (perDay <= 0) return minHorizonDays;
    const available =
        pendingNotificationsLimit -
        AdhanWindowPolicy.reservedPostSlots -
        openAppReminders;
    return (available ~/ perDay).clamp(minHorizonDays, maxHorizonDays);
  }
}
