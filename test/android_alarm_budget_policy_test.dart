import 'package:aqim/presentation/prayers/notifications/domain/android_alarm_budget_policy.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  int horizon({
    int adhan = 0,
    int sound = 0,
    bool iqama = false,
    bool reminders = false,
    int fasting = 0,
  }) => AndroidAlarmBudgetPolicy.horizonDays(
    enabledAdhanCount: adhan,
    adhanWithSoundCount: sound,
    iqamaEnabled: iqama,
    remindersEnabled: reminders,
    fastingTypesPerDay: fasting,
  );

  const available =
      AndroidAlarmBudgetPolicy.alarmBudget -
      AndroidAlarmBudgetPolicy.fixedAlarms;

  test('fixed alarms: open-app, countdown, silence and widget', () {
    expect(AndroidAlarmBudgetPolicy.fixedAlarms, 5 + 1 + 2 + 1);
    expect(available, 441);
  });

  test('nothing enabled → the maximum horizon', () {
    expect(horizon(), AndroidAlarmBudgetPolicy.maxHorizonDays);
  });

  test('five bell adhans fit the maximum horizon', () {
    expect(horizon(adhan: 5), 30);
  });

  test('adhan with full sound counts two alarms', () {
    expect(
      AndroidAlarmBudgetPolicy.alarmsPerDay(
        enabledAdhanCount: 5,
        adhanWithSoundCount: 5,
        iqamaEnabled: false,
        remindersEnabled: false,
      ),
      10,
    );
    expect(horizon(adhan: 5, sound: 5, iqama: true), available ~/ 15);
  });

  test('everything enabled stays within the budget', () {
    final perDay = AndroidAlarmBudgetPolicy.alarmsPerDay(
      enabledAdhanCount: 5,
      adhanWithSoundCount: 5,
      iqamaEnabled: true,
      remindersEnabled: true,
      fastingTypesPerDay: 3,
    );
    expect(perDay, 10 + 5 + 5 + 3);
    final days = horizon(
      adhan: 5,
      sound: 5,
      iqama: true,
      reminders: true,
      fasting: 3,
    );
    expect(days, 19);
    expect(
      days * perDay + AndroidAlarmBudgetPolicy.fixedAlarms,
      lessThanOrEqualTo(AndroidAlarmBudgetPolicy.alarmBudget),
    );
  });

  test('each enabled fasting type costs one alarm a day', () {
    final without = AndroidAlarmBudgetPolicy.alarmsPerDay(
      enabledAdhanCount: 5,
      adhanWithSoundCount: 0,
      iqamaEnabled: true,
      remindersEnabled: true,
    );
    final withTwo = AndroidAlarmBudgetPolicy.alarmsPerDay(
      enabledAdhanCount: 5,
      adhanWithSoundCount: 0,
      iqamaEnabled: true,
      remindersEnabled: true,
      fastingTypesPerDay: 2,
    );
    expect(withTwo - without, 2);
  });

  test('the horizon never drops below the minimum', () {
    // ميزانية مستحيلة نظريًا: الحد الأدنى يبقى 7 أيام.
    expect(horizon(adhan: 200), AndroidAlarmBudgetPolicy.minHorizonDays);
  });

  test('the horizon is monotonic in what is enabled', () {
    final light = horizon(adhan: 5);
    final medium = horizon(adhan: 5, iqama: true);
    final heavy = horizon(adhan: 5, sound: 5, iqama: true, reminders: true);
    expect(light, greaterThanOrEqualTo(medium));
    expect(medium, greaterThanOrEqualTo(heavy));
  });
}
