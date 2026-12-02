import 'package:aqim/presentation/prayers/domain/dashboard_data.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures.dart';

/// مواقيت التجهيعة: الفجر ٥، الشروق ٦، الظهر ١٢، العصر ١٥، المغرب ١٨، العشاء ٢٠.
void main() {
  final entries = dashboardFixture(DateTime(2026, 11, 30)).times;

  group('PreparePrayerDashboard.dayProgress', () {
    test('is zero before the first prayer', () {
      expect(
        PreparePrayerDashboard.dayProgress(entries, DateTime(2026, 11, 30, 3)),
        0,
      );
    });

    test('is one after the last prayer', () {
      expect(
        PreparePrayerDashboard.dayProgress(
          entries,
          DateTime(2026, 11, 30, 20, 30),
        ),
        1,
      );
    });

    test(
      'counts the passed prayers plus the progress of the current interval',
      () {
        // ١٣:٣٠: الفجر والظهر مضيا، ونصف الفترة إلى العصر (١٢←١٥) ⇒ (٢ + ٠٫٥) / ٥.
        expect(
          PreparePrayerDashboard.dayProgress(
            entries,
            DateTime(2026, 11, 30, 13, 30),
          ),
          closeTo(0.5, 1e-9),
        );
      },
    );

    test('counts prayers only: sunrise advances nothing by itself', () {
      // ٠٦:٣٠: صلاة واحدة مضت (الفجر) و١٫٥ ساعة من فترته إلى الظهر (٧ ساعات).
      expect(
        PreparePrayerDashboard.dayProgress(
          entries,
          DateTime(2026, 11, 30, 6, 30),
        ),
        closeTo((1 + 1.5 / 7) / 5, 1e-9),
      );
    });

    test('is zero without entries', () {
      expect(PreparePrayerDashboard.dayProgress(const [], DateTime(2026)), 0);
    });
  });

  group('PreparePrayerDashboard.nextPrayer', () {
    test('is the first prayer before it passes', () {
      final next = PreparePrayerDashboard.nextPrayer(
        entries,
        DateTime(2026, 11, 30, 3),
      );

      expect(next?.name, 'Fajr');
    });

    test('is the coming prayer in the middle of the day', () {
      final next = PreparePrayerDashboard.nextPrayer(
        entries,
        DateTime(2026, 11, 30, 13, 30),
      );

      expect(next?.name, 'Asr');
    });

    test('skips sunrise: it is a time, not a prayer', () {
      final next = PreparePrayerDashboard.nextPrayer(
        entries,
        DateTime(2026, 11, 30, 6, 30),
      );

      expect(next?.name, 'Dhuhr');
    });

    test('is none after the last prayer', () {
      expect(
        PreparePrayerDashboard.nextPrayer(
          entries,
          DateTime(2026, 11, 30, 20, 30),
        ),
        isNull,
      );
    });
  });
}
