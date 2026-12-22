import 'dart:io';

import 'package:aqim/core/services/local_notifications_service.dart';
import 'package:aqim/presentation/prayers/domain/android_schedule_policy.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every feature combination stays under the Android alarm limit', () {
    for (var adhan = 0; adhan <= 5; adhan++) {
      for (var full = 0; full <= adhan; full++) {
        for (final iqama in [false, true]) {
          for (final reminders in [false, true]) {
            final days = AndroidSchedulePolicy.horizonDays(
              enabledAdhanCount: adhan,
              fullAdhanCount: full,
              iqamaEnabled: iqama,
              remindersEnabled: reminders,
            );
            final perDay = adhan + full + (iqama ? 5 : 0) + (reminders ? 5 : 0);
            expect(days, inInclusiveRange(1, 30));
            expect(
              perDay * days + AndroidSchedulePolicy.reservedAlarms,
              lessThanOrEqualTo(AndroidSchedulePolicy.alarmsLimit),
            );
          }
        }
      }
    }
  });

  test('horizon is full for adhan alone and shrinks with everything on', () {
    int days({required bool extras}) => AndroidSchedulePolicy.horizonDays(
      enabledAdhanCount: 5,
      fullAdhanCount: 5,
      iqamaEnabled: extras,
      remindersEnabled: extras,
    );
    expect(days(extras: false), 30);
    expect(days(extras: true), 21);
  });

  test('releases missed and out-of-horizon notifications only', () {
    final now = DateTime(2026, 12, 22, 12);
    final ids = AndroidSchedulePolicy.idsToRelease(
      now: now,
      horizonDays: 21,
      baseId: 20000,
      dayStride: 10,
      pending: {
        20000: now.subtract(const Duration(hours: 6)), // فائت
        20001: now.subtract(const Duration(minutes: 5)), // منبّه غير دقيق
        20209: now.add(const Duration(days: 20)), // آخر يوم في الأفق
        20210: now.add(const Duration(days: 21)), // خارج الأفق
        21000: now.add(const Duration(days: 21)), // تذكير فتح التطبيق
        5: null,
      },
    );
    expect(ids, [20000, 20210]);
  });

  test('reads the scheduled time back from the payload', () {
    final time = DateTime(2026, 12, 22, 5, 30);
    final payload = LocalNotificationsService.encodePayload({
      'fired_at': '${time.millisecondsSinceEpoch}',
    });
    expect(LocalNotificationsService.scheduledTimeFromPayload(payload), time);
    expect(LocalNotificationsService.scheduledTimeFromPayload(null), isNull);
  });

  test('manifest declares the receivers scheduled notifications need', () {
    final manifest = File(
      'android/app/src/main/AndroidManifest.xml',
    ).readAsStringSync();
    for (final name in [
      'com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver',
      'com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver',
      '.AdhanRearmReceiver',
    ]) {
      expect(manifest, contains('android:name="$name"'));
    }
  });
}
