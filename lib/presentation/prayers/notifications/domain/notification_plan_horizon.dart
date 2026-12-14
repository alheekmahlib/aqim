import '../../../ramadan/domain/fasting_schedule_policy.dart';
import '../../domain/macos_schedule_policy.dart';
import 'android_alarm_budget_policy.dart';
import 'notification_plan_inputs.dart';

/// عدد أيام الخطة لكل منصة.
class NotificationPlanHorizon {
  const NotificationPlanHorizon._();

  /// iOS: الخطة تُحفظ كلها والمطبّق الأصلي يجدول منها الأقرب ضمن الـ64.
  static const int iosDays = 35;

  /// الأفق لمدخلات [inputs] في لحظة [now]. أنواع الصيام لا تُحتسب في
  /// الميزانية إلا إذا وقع يوم من رمضان ضمن أقصى أفق المنصة، فلا يقصر الأفق
  /// بقية السنة.
  static int daysFor(NotificationPlanInputs inputs, {required DateTime now}) {
    switch (inputs.platform) {
      case NotificationPlatform.ios:
        return iosDays;
      case NotificationPlatform.macos:
        return MacOSSchedulePolicy.horizonDays(
          enabledAdhanCount: inputs.enabledAdhanCount,
          iqamaEnabled: inputs.iqamaEnabled,
          remindersEnabled: inputs.reminders.enabled,
          fastingTypesPerDay: _fastingTypes(
            inputs,
            now,
            MacOSSchedulePolicy.maxHorizonDays,
          ),
        );
      case NotificationPlatform.android:
        return AndroidAlarmBudgetPolicy.horizonDays(
          enabledAdhanCount: inputs.enabledAdhanCount,
          adhanWithSoundCount: inputs.adhanWithSoundCount,
          iqamaEnabled: inputs.iqamaEnabled,
          remindersEnabled: inputs.reminders.enabled,
          fastingTypesPerDay: _fastingTypes(
            inputs,
            now,
            AndroidAlarmBudgetPolicy.maxHorizonDays,
          ),
        );
    }
  }

  static int _fastingTypes(
    NotificationPlanInputs inputs,
    DateTime now,
    int maxDays,
  ) {
    final types = inputs.fasting.enabledTypes;
    if (types == 0) return 0;
    final local = now.toLocal();
    return FastingSchedulePolicy.ramadanWithin(
          local,
          maxDays,
          adjustDays: inputs.hijriAdjustDays,
        )
        ? types
        : 0;
  }
}
