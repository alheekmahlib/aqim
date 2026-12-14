import 'package:aqim/presentation/ramadan/domain/fasting_schedule_policy.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hijri_date/hijri_date.dart';

void main() {
  const year = 1447;
  // الأيام المدنية المقابلة لأيام رمضان بحساب الحزمة نفسها، لا بتواريخ ثابتة.
  DateTime civilOf(int month, int day) =>
      HijriDate().hijriToGregorian(year, month, day);
  final ramadanLength = HijriDate().getDaysInMonth(year, 9);

  HijriDate hijriOf(DateTime civil, {int adjustDays = 0}) =>
      FastingSchedulePolicy.hijriFor(civil, adjustDays: adjustDays);

  group('isFastingDay', () {
    test('last day of Shaban is not a fasting day', () {
      final firstRamadan = civilOf(9, 1);
      final lastShaban = DateTime(
        firstRamadan.year,
        firstRamadan.month,
        firstRamadan.day - 1,
      );
      expect(FastingSchedulePolicy.isFastingDay(hijriOf(lastShaban)), isFalse);
      expect(
        FastingSchedulePolicy.isFastingDay(hijriOf(firstRamadan)),
        isTrue,
      );
    });

    test('Eid day is not a fasting day, the last day of Ramadan is', () {
      final lastRamadan = civilOf(9, ramadanLength);
      final eid = civilOf(10, 1);
      expect(FastingSchedulePolicy.isFastingDay(hijriOf(lastRamadan)), isTrue);
      expect(FastingSchedulePolicy.isFastingDay(hijriOf(eid)), isFalse);
    });

    test('user hijri adjustment shifts the fasting days', () {
      final firstRamadan = civilOf(9, 1);
      final lastShaban = DateTime(
        firstRamadan.year,
        firstRamadan.month,
        firstRamadan.day - 1,
      );
      expect(
        FastingSchedulePolicy.isFastingDay(hijriOf(lastShaban, adjustDays: 1)),
        isTrue,
      );
      expect(
        FastingSchedulePolicy.isFastingDay(
          hijriOf(firstRamadan, adjustDays: -1),
        ),
        isFalse,
      );
    });
  });

  group('precedesOddLastTenNight', () {
    test('fires on the eves of nights 21, 23, 25, 27 and 29', () {
      final eves = <int>[];
      for (var day = 1; day <= ramadanLength; day++) {
        if (FastingSchedulePolicy.precedesOddLastTenNight(
          hijriOf(civilOf(9, day)),
        )) {
          eves.add(day);
        }
      }
      expect(eves, [20, 22, 24, 26, 28]);
    });

    test('never fires outside Ramadan', () {
      final day20Shawwal = hijriOf(civilOf(10, 20));
      expect(
        FastingSchedulePolicy.precedesOddLastTenNight(day20Shawwal),
        isFalse,
      );
    });
  });

  group('ramadanWithin', () {
    test('includes Ramadan starting inside the horizon', () {
      final firstRamadan = civilOf(9, 1);
      final twoDaysBefore = DateTime(
        firstRamadan.year,
        firstRamadan.month,
        firstRamadan.day - 2,
      );
      expect(FastingSchedulePolicy.ramadanWithin(twoDaysBefore, 3), isTrue);
      expect(FastingSchedulePolicy.ramadanWithin(twoDaysBefore, 2), isFalse);
    });

    test('is false on Eid day', () {
      expect(FastingSchedulePolicy.ramadanWithin(civilOf(10, 1), 5), isFalse);
    });
  });
}
