import 'package:aqim/presentation/prayers/domain/dashboard_data.dart';
import 'package:aqim/presentation/prayers/domain/prayer_log.dart';
import 'package:flutter_test/flutter_test.dart';

/// ثمانية أوقات ليوم [day]: الفجر ٥:١٠ … الثلث الأخير ١:١٥ من الغد.
List<PrayerTimeEntry> _day(DateTime day) {
  const minutes = [310, 392, 718, 900, 1044, 1134, 1397, 1515];
  return [
    for (var i = 0; i < minutes.length; i++)
      PrayerTimeEntry(
        index: i,
        name: 'p$i',
        at: day.add(Duration(minutes: minutes[i])),
      ),
  ];
}

void main() {
  final today = DateTime(2026, 12, 13);
  final live = [
    for (final offset in [-1, 0, 1, 2])
      ..._day(PreparePrayerDashboard.shiftDay(today, offset)),
  ];

  group('PreparePrayerDashboard.night', () {
    test('نهارًا: الليلة القادمة من مغرب اليوم إلى فجر الغد', () {
      final night = PreparePrayerDashboard.night(
        live,
        today.add(const Duration(hours: 14)),
      )!;
      expect(night.maghrib, today.add(const Duration(minutes: 1044)));
      expect(night.fajr, DateTime(2026, 12, 14, 5, 10));
      expect(night.position(today.add(const Duration(hours: 14))), 0);
    });

    test('بعد منتصف الليل: الليلة الجارية التي بدأت أمس', () {
      final at = DateTime(2026, 12, 13, 0, 40);
      final night = PreparePrayerDashboard.night(live, at)!;
      expect(night.maghrib, DateTime(2026, 12, 12, 17, 24));
      expect(night.fajr, DateTime(2026, 12, 13, 5, 10));
      expect(night.position(at), closeTo(436 / 706, .001));
    });

    test('بعد الفجر يتحول إلى ليلة اليوم', () {
      final night = PreparePrayerDashboard.night(
        live,
        DateTime(2026, 12, 13, 5, 11),
      )!;
      expect(night.maghrib, DateTime(2026, 12, 13, 17, 24));
    });

    test('بلا فجر تالٍ لا ليلة', () {
      expect(PreparePrayerDashboard.night(_day(today), today), isNull);
    });
  });

  test('dayOf يعيد أوقات اليوم الذي فجره في تاريخ اللحظة', () {
    final day = PreparePrayerDashboard.dayOf(live, DateTime(2026, 12, 13, 23));
    expect(day, hasLength(8));
    expect(day.first.at, DateTime(2026, 12, 13, 5, 10));
    expect(PreparePrayerDashboard.dayOf(live, DateTime(2027)), isEmpty);
  });

  test('fraction تُقصر على ٠–١ وتعيد صفرًا لفترة فارغة', () {
    final a = DateTime(2026), b = DateTime(2026, 1, 1, 1);
    expect(PreparePrayerDashboard.fraction(a, b, a), 0);
    expect(
      PreparePrayerDashboard.fraction(a, b, b.add(const Duration(hours: 1))),
      1,
    );
    expect(PreparePrayerDashboard.fraction(b, a, a), 0);
  });

  group('PrayerLog', () {
    test('toggle يقلب الصلاة ويحذف اليوم إن فرغ', () {
      var log = PrayerLog().toggle(today, 0).toggle(today, 4);
      expect(log.isDone(today, 0), isTrue);
      expect(log.count(today), 2);
      log = log.toggle(today, 0).toggle(today, 4);
      expect(log.days, isEmpty);
    });

    test('يرفض رقم صلاة خارج الخمس', () {
      final log = PrayerLog();
      expect(identical(log.toggle(today, 5), log), isTrue);
      expect(identical(log.toggle(today, -1), log), isTrue);
    });

    test('السلسلة لا تنقطع بيوم لم يكتمل بعد', () {
      final log = PrayerLog({
        for (var i = 1; i <= 3; i++)
          PrayerLog.key(PreparePrayerDashboard.shiftDay(today, -i)):
              PrayerLog.fullMask,
        PrayerLog.key(today): 0x3,
      });
      expect(log.streak(today), 3);
      final full = PrayerLog({
        ...log.days,
        PrayerLog.key(today): PrayerLog.fullMask,
      });
      expect(full.streak(today), 4);
    });

    test('يحذف الأيام الأقدم من مدة الحفظ عند التعديل', () {
      final old = PreparePrayerDashboard.shiftDay(
        today,
        -PrayerLog.keepDays - 1,
      );
      final log = PrayerLog({
        PrayerLog.key(old): PrayerLog.fullMask,
      }).toggle(today, 1);
      expect(log.days.keys, [PrayerLog.key(today)]);
    });
  });
}
