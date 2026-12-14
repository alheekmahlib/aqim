/// أفق خطة الإشعارات على أندرويد ضمن ميزانية المنبّهات.
///
/// كل إشعار مجدول عبر `flutter_local_notifications` منبّه في AlarmManager،
/// وأندرويد يرفض ما يتجاوز نحو 500 منبّه للتطبيق الواحد. فيُحسب الأفق من
/// عدد المنبّهات اليومية لما فعّله المستخدم، ضمن ميزانية أقل من الحد بهامش.
class AndroidAlarmBudgetPolicy {
  const AndroidAlarmBudgetPolicy._();

  /// الميزانية الكلية: أقل من حد النظام (نحو 500) بهامش للمكتبات الأخرى.
  static const int alarmBudget = 450;

  /// تذكيرات «افتح التطبيق» (يُحتسب أقصى عدد استُعمل تاريخيًا).
  static const int openAppReminders = 5;

  /// منبّه العدّ التنازلي في الإشعار الدائم (`PrayerCountdownNotifier`).
  static const int countdownAlarms = 1;

  /// منبّها بداية التصميت ونهايته (`PrayerSilenceManager`).
  static const int silenceAlarms = 2;

  /// منبّه تحديث الودجت (`PrayerWidget`).
  static const int widgetAlarms = 1;

  static const int fixedAlarms =
      openAppReminders + countdownAlarms + silenceAlarms + widgetAlarms;

  /// منبّهات يومية لكل ميزة من خمس صلوات.
  static const int iqamaAlarmsPerDay = 5;
  static const int reminderAlarmsPerDay = 5;

  static const int minHorizonDays = 7;
  static const int maxHorizonDays = 30;

  /// عدد المنبّهات اليومية: الأذان واحد لكل صلاة مفعّلة، ومعه منبّه ثانٍ
  /// للأذان بالصوت الكامل (منبّه خدمة التشغيل)، والإقامة 5، والتذكير 5،
  /// وواحد لكل نوع صيام مفعّل.
  static int alarmsPerDay({
    required int enabledAdhanCount,
    required int adhanWithSoundCount,
    required bool iqamaEnabled,
    required bool remindersEnabled,
    int fastingTypesPerDay = 0,
  }) =>
      enabledAdhanCount +
      adhanWithSoundCount +
      (iqamaEnabled ? iqamaAlarmsPerDay : 0) +
      (remindersEnabled ? reminderAlarmsPerDay : 0) +
      fastingTypesPerDay;

  /// الأفق بالأيام لما هو مفعّل الآن، بين [minHorizonDays] و[maxHorizonDays].
  static int horizonDays({
    required int enabledAdhanCount,
    required int adhanWithSoundCount,
    required bool iqamaEnabled,
    required bool remindersEnabled,
    int fastingTypesPerDay = 0,
  }) {
    final perDay = alarmsPerDay(
      enabledAdhanCount: enabledAdhanCount,
      adhanWithSoundCount: adhanWithSoundCount,
      iqamaEnabled: iqamaEnabled,
      remindersEnabled: remindersEnabled,
      fastingTypesPerDay: fastingTypesPerDay,
    );
    if (perDay <= 0) return maxHorizonDays;
    const available = alarmBudget - fixedAlarms;
    return (available ~/ perDay).clamp(minHorizonDays, maxHorizonDays);
  }
}
