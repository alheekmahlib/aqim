import 'package:aqim/core/services/prayer_refill_ticker.dart';
import 'package:aqim/presentation/prayers/domain/refill_tick_policy.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('RefillTickPolicy', () {
    test('checks once an hour', () {
      expect(RefillTickPolicy.interval, const Duration(hours: 1));
    });

    test('the same zone is not a change', () {
      final now = DateTime(2026, 11, 30, 12);

      expect(
        RefillTickPolicy.timeZoneChanged(
          previousName: now.timeZoneName,
          previousOffset: now.timeZoneOffset,
          now: now,
        ),
        isFalse,
      );
    });

    test('a different name or offset is a change', () {
      final now = DateTime(2026, 11, 30, 12);

      expect(
        RefillTickPolicy.timeZoneChanged(
          previousName: 'Elsewhere/Zone',
          previousOffset: now.timeZoneOffset,
          now: now,
        ),
        isTrue,
      );
      expect(
        RefillTickPolicy.timeZoneChanged(
          previousName: now.timeZoneName,
          previousOffset: const Duration(hours: 99),
          now: now,
        ),
        isTrue,
      );
    });
  });

  // اختبارات المؤقت داخل الساعة الوهمية لـtestWidgets: pump يقدّم الوقت وتنطلق
  // المؤقتات المستحقة.
  group('PrayerRefillTicker', () {
    late List<String> calls;
    late DateTime zone;
    late PrayerRefillTicker ticker;

    setUp(() {
      calls = [];
      zone = DateTime(2026, 11, 30, 12);
      ticker = PrayerRefillTicker(
        onTick: () async => calls.add('tick'),
        onTimeZoneChanged: () async => calls.add('zone'),
        now: () => zone,
      );
    });

    testWidgets('does nothing before it is started', (tester) async {
      await tester.pump(const Duration(hours: 3));

      expect(calls, isEmpty);
    });

    testWidgets('ticks once per interval and stops for good', (tester) async {
      ticker.start();
      await tester.pump(const Duration(hours: 2, minutes: 30));

      expect(calls, ['tick', 'tick']);

      ticker.stop();
      await tester.pump(const Duration(hours: 5));

      expect(calls, ['tick', 'tick']);
      expect(ticker.isRunning, isFalse);
    });

    testWidgets('starting twice keeps a single timer', (tester) async {
      ticker.start();
      ticker.start();
      await tester.pump(const Duration(hours: 1));

      expect(calls, ['tick']);

      ticker.stop();
    });

    testWidgets('checkNow runs a check immediately', (tester) async {
      await ticker.checkNow();

      expect(calls, ['tick']);
    });

    testWidgets('reschedules the whole window after a zone change', (
      tester,
    ) async {
      // مضيف UTC لا يرى فرقًا بين utc والمحلي، فلا يُختبر هذا السلوك هناك.
      final utc = DateTime.utc(2026, 1, 1);
      final local = DateTime(2026, 1, 1);
      final zoneDiffers =
          utc.timeZoneName != local.timeZoneName ||
          utc.timeZoneOffset != local.timeZoneOffset;

      ticker.start();
      // سفر: تغيّرت المنطقة قبل حلول دورة المؤقت.
      zone = zone.toUtc();
      await tester.pump(const Duration(hours: 1));

      expect(calls, [zoneDiffers ? 'zone' : 'tick']);

      ticker.stop();
    });
  });
}
