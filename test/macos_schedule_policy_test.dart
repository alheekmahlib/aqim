import 'package:aqim/presentation/prayers/domain/macos_schedule_policy.dart';
import 'package:aqim/presentation/prayers/prayers.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  // (الأذان، الإقامة، التذكير، أنواع الصيام) ← الأفق المتوقع بالأيام.
  const cases =
      <({int adhan, bool iqama, bool reminders, int fasting, int days})>[
        (adhan: 5, iqama: false, reminders: false, fasting: 0, days: 18),
        (adhan: 5, iqama: true, reminders: false, fasting: 0, days: 9),
        (adhan: 5, iqama: false, reminders: true, fasting: 0, days: 9),
        (adhan: 5, iqama: true, reminders: true, fasting: 0, days: 6),
        (adhan: 5, iqama: true, reminders: true, fasting: 3, days: 5),
        (adhan: 5, iqama: false, reminders: false, fasting: 3, days: 11),
        (adhan: 5, iqama: true, reminders: false, fasting: 3, days: 7),
        (adhan: 0, iqama: true, reminders: true, fasting: 0, days: 9),
        (adhan: 0, iqama: false, reminders: false, fasting: 0, days: 2),
        (adhan: 1, iqama: false, reminders: false, fasting: 0, days: 18),
      ];

  group('MacOSSchedulePolicy.horizonDays', () {
    for (final c in cases) {
      test('adhan ${c.adhan}, iqama ${c.iqama}, reminders ${c.reminders}, '
          'fasting ${c.fasting} → ${c.days} days', () {
        final days = MacOSSchedulePolicy.horizonDays(
          enabledAdhanCount: c.adhan,
          iqamaEnabled: c.iqama,
          remindersEnabled: c.reminders,
          fastingTypesPerDay: c.fasting,
        );

        expect(days, c.days);

        // كل حالة تبقى داخل الخانات المتاحة (100 − 4 محجوزة − 5 تذكير فتح التطبيق).
        final perDay =
            c.adhan + (c.iqama ? 5 : 0) + (c.reminders ? 5 : 0) + c.fasting;
        if (perDay > 0) {
          expect(perDay * days, lessThanOrEqualTo(91));
        }
      });
    }

    test('keeps the macOS slot budget constants', () {
      expect(MacOSSchedulePolicy.pendingNotificationsLimit, 100);
      expect(MacOSSchedulePolicy.maxHorizonDays, 18);
      expect(MacOSSchedulePolicy.minHorizonDays, 2);
      expect(MacOSSchedulePolicy.openAppReminders, 5);
    });
  });

  group('DashboardPresenter.coverageLine', () {
    const presenter = DashboardPresenter();

    setUpAll(() => initializeDateFormatting('en'));

    test('says nothing is scheduled when the record is empty or broken', () {
      expect(presenter.coverageLine(''), 'notificationsNotScheduled');
      expect(presenter.coverageLine('soon'), 'notificationsNotScheduled');
    });

    test('uses the scheduled-until template when a date is recorded', () {
      final line = presenter.coverageLine('2026-12-14T00:00:00.000');

      expect(line, isNot('notificationsNotScheduled'));
      expect(line, contains('notificationsScheduledUntil'));
    });
  });

  group('DashboardPresenter.coverageUntilLabel', () {
    const presenter = DashboardPresenter();

    setUpAll(() => initializeDateFormatting('en'));

    test('says nothing is scheduled when the record is empty or broken', () {
      expect(presenter.coverageUntilLabel(''), 'notificationsNotScheduled');
      expect(presenter.coverageUntilLabel('soon'), 'notificationsNotScheduled');
    });

    test('uses the short template with the day and month only', () {
      final label = presenter.coverageUntilLabel('2026-12-14T00:00:00.000');

      expect(label, isNot(contains('notificationsNotScheduled')));
      expect(label, contains('menuBarCoverageUntil'));
      // البطاقة ضيقة: السنة لا تُذكر فيها، وتُذكر في سطر التغطية الكامل.
      expect(label, isNot(contains('2026')));
    });
  });
}
