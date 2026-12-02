import 'package:aqim/presentation/prayers/domain/adhan_window_policy.dart';
import 'package:aqim/presentation/prayers/prayers.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final scheduledOn = DateTime(2026, 11, 29, 18, 42);

  group('AdhanWindowPolicy.lastCoveredDay', () {
    test('covers today plus the horizon minus one, at midnight', () {
      expect(
        AdhanWindowPolicy.lastCoveredDay(now: scheduledOn, horizonDays: 10),
        DateTime(2026, 12, 8),
      );
    });
  });

  group('AdhanWindowPolicy.addCalendarDays', () {
    test('counts calendar days across month and year ends', () {
      // تواريخ UTC: النتيجة مستقلة عن منطقة الزمن التي يعمل فيها الاختبار.
      expect(
        AdhanWindowPolicy.addCalendarDays(DateTime.utc(2026, 12, 31, 5, 6), 1),
        DateTime.utc(2027, 1, 1, 5, 6),
      );
      expect(
        AdhanWindowPolicy.addCalendarDays(DateTime.utc(2026, 3, 1), -1),
        DateTime.utc(2026, 2, 28),
      );
      expect(
        AdhanWindowPolicy.addCalendarDays(
          DateTime.utc(2026, 11, 29, 18, 42),
          10,
        ),
        DateTime.utc(2026, 12, 9, 18, 42),
      );
    });

    test('lands on the next calendar day with the same clock time', () {
      // يوم 25 أكتوبر 2026 هو يوم التحويل الشتوي في مناطق كثيرة: جمع 24 ساعة
      // في ساعته الأولى يبقي التاريخ نفسه، وجمع أيام التقويم لا يخطئ.
      final next = AdhanWindowPolicy.addCalendarDays(
        DateTime(2026, 10, 25, 0, 1, 30),
        1,
      );

      expect(next.isUtc, isFalse);
      expect(next, DateTime(2026, 10, 26, 0, 1, 30));
    });
  });

  group('AdhanWindowPolicy.needsRefill', () {
    final until = DateTime(2026, 12, 8);

    test('refills when nothing was ever scheduled', () {
      expect(
        AdhanWindowPolicy.needsRefill(
          now: scheduledOn,
          horizonDays: 10,
          scheduledUntil: null,
        ),
        isTrue,
      );
    });

    test('does not refill right after filling a full window', () {
      expect(
        AdhanWindowPolicy.needsRefill(
          now: scheduledOn,
          horizonDays: 10,
          scheduledUntil: until,
        ),
        isFalse,
      );
    });

    test('refills once less than half the horizon remains', () {
      // 4 Dec: متبقٍ 5 أيام (4..8) = نصف الأفق → لا ملء.
      expect(
        AdhanWindowPolicy.needsRefill(
          now: DateTime(2026, 12, 4, 23, 59),
          horizonDays: 10,
          scheduledUntil: until,
        ),
        isFalse,
      );
      // 5 Dec: متبقٍ 4 أيام < 5 → ملء.
      expect(
        AdhanWindowPolicy.needsRefill(
          now: DateTime(2026, 12, 5, 0, 1),
          horizonDays: 10,
          scheduledUntil: until,
        ),
        isTrue,
      );
    });

    test('ignores the time of day on both sides', () {
      expect(
        AdhanWindowPolicy.needsRefill(
          now: DateTime(2026, 12, 5, 0, 0, 1),
          horizonDays: 10,
          scheduledUntil: DateTime(2026, 12, 8, 23, 59),
        ),
        isTrue,
      );
    });

    test('never refills when there is no horizon', () {
      expect(
        AdhanWindowPolicy.needsRefill(
          now: scheduledOn,
          horizonDays: 0,
          scheduledUntil: null,
        ),
        isFalse,
      );
    });

    test('a shorter horizon tightens the threshold', () {
      // أفق 6 أيام: العتبة 3 → يُملأ حين يتبقى يومان.
      expect(
        AdhanWindowPolicy.needsRefill(
          now: DateTime(2026, 12, 3),
          horizonDays: 6,
          scheduledUntil: DateTime(2026, 12, 5),
        ),
        isFalse,
      );
      expect(
        AdhanWindowPolicy.needsRefill(
          now: DateTime(2026, 12, 4),
          horizonDays: 6,
          scheduledUntil: DateTime(2026, 12, 5),
        ),
        isTrue,
      );
    });

    test('keeps two covered days at refill for the smallest adhan horizon', () {
      // أفق 4 أيام (رمضان + إقامة + تذكير + الأذان الخمسة): يُملأ حين يبقى
      // يومان مغطيان لا يوم واحد، فلو لم يوقظ iOS أقم في اليوم التالي تبقى
      // إشعارات. بنصف الأفق وحده كانت العتبة 2، فلا ملء إلا بعد أن يتبقى
      // يوم واحد.
      final until = DateTime(2026, 12, 3);
      expect(
        AdhanWindowPolicy.needsRefill(
          now: DateTime(2026, 12, 1),
          horizonDays: 4,
          scheduledUntil: until,
        ),
        isFalse,
      );
      expect(
        AdhanWindowPolicy.needsRefill(
          now: DateTime(2026, 12, 2),
          horizonDays: 4,
          scheduledUntil: until,
        ),
        isTrue,
      );
    });

    test(
      'the floor outranks a two-day horizon; callers without adhan guard it',
      () {
        // الأفق 2 لا يظهر في iOS إلا بلا أذان مفعّل، وrefillAdhanWindowIfNeeded
        // يتخطى تلك الحالة؛ هنا نثبت أن الأرضية تطغى على الأفق الصغير.
        expect(
          AdhanWindowPolicy.needsRefill(
            now: DateTime(2026, 12, 1),
            horizonDays: 2,
            scheduledUntil: DateTime(2026, 12, 2),
          ),
          isTrue,
        );
      },
    );

    test('counts calendar days across a DST change', () {
      // 6→10 مارس 2026 يعبر بداية التوقيت الصيفي (8 مارس) في مناطق كثيرة:
      // المتبقي 5 أيام تقويمية لا «5 أيام ناقص ساعة» = 4، فلا ملء مبكر.
      expect(
        AdhanWindowPolicy.needsRefill(
          now: DateTime(2026, 3, 6),
          horizonDays: 10,
          scheduledUntil: DateTime(2026, 3, 10),
        ),
        isFalse,
      );
    });
  });

  group('AdhanWindowPolicy.parseScheduledUntil', () {
    test('parses ISO-8601 and rejects garbage', () {
      expect(
        AdhanWindowPolicy.parseScheduledUntil('2026-12-08T00:00:00.000'),
        DateTime(2026, 12, 8),
      );
      expect(AdhanWindowPolicy.parseScheduledUntil(null), isNull);
      expect(AdhanWindowPolicy.parseScheduledUntil(''), isNull);
      expect(AdhanWindowPolicy.parseScheduledUntil('soon'), isNull);
    });
  });

  group('AdhanWindowPolicy.shouldRunBackgroundTasks', () {
    test('supported platform: on when any prayer notification is enabled', () {
      expect(
        AdhanWindowPolicy.shouldRunBackgroundTasks(
          supported: true,
          enabledNotificationCount: 1,
          locationActive: true,
          hasStoredLocation: false,
        ),
        isTrue,
      );
    });

    test('supported platform: off when nothing is enabled', () {
      expect(
        AdhanWindowPolicy.shouldRunBackgroundTasks(
          supported: true,
          enabledNotificationCount: 0,
          locationActive: true,
          hasStoredLocation: true,
        ),
        isFalse,
      );
    });

    test(
      'supported platform: stays on with location off once a location is stored',
      () {
        // من أطفأ الموقع بعد أن فعّله: مواقيته تُملأ من المخزَّن في عملية
        // جديدة، فتنفعه استيقاظات الخلفية.
        expect(
          AdhanWindowPolicy.shouldRunBackgroundTasks(
            supported: true,
            enabledNotificationCount: 3,
            locationActive: false,
            hasStoredLocation: true,
          ),
          isTrue,
        );
      },
    );

    test(
      'supported platform: off with location off and no stored location',
      () {
        // لم يفعّل الموقع قط: لا موقع مخزَّن تُملأ منه المواقيت، فلا فائدة من
        // استيقاظات الخلفية.
        expect(
          AdhanWindowPolicy.shouldRunBackgroundTasks(
            supported: true,
            enabledNotificationCount: 3,
            locationActive: false,
            hasStoredLocation: false,
          ),
          isFalse,
        );
      },
    );

    test('other platforms never ask', () {
      expect(
        AdhanWindowPolicy.shouldRunBackgroundTasks(
          supported: false,
          enabledNotificationCount: 5,
          locationActive: true,
          hasStoredLocation: true,
        ),
        isFalse,
      );
    });
  });

  group('AdhanWindowPolicy.shouldHydrateFromStorage', () {
    test('supported platform with location off and state not ready', () {
      expect(
        AdhanWindowPolicy.shouldHydrateFromStorage(
          supported: true,
          locationActive: false,
          stateReady: false,
        ),
        isTrue,
      );
    });

    test('never overrides a live-location state', () {
      expect(
        AdhanWindowPolicy.shouldHydrateFromStorage(
          supported: true,
          locationActive: true,
          stateReady: false,
        ),
        isFalse,
      );
    });

    test('skips a state already ready for today', () {
      expect(
        AdhanWindowPolicy.shouldHydrateFromStorage(
          supported: true,
          locationActive: false,
          stateReady: true,
        ),
        isFalse,
      );
    });

    test('other platforms never fill from storage', () {
      expect(
        AdhanWindowPolicy.shouldHydrateFromStorage(
          supported: false,
          locationActive: false,
          stateReady: false,
        ),
        isFalse,
      );
    });
  });

  group('AdhanWindowPolicy.keepNewest', () {
    test('keeps the highest ids whatever the list order', () {
      // لا نفترض أن جواب الخادم مرتّب: الأحدث وحدها تُشغل الخانات المحجوزة.
      expect(
        AdhanWindowPolicy.keepNewest([5, 12, 3, 9, 20, 7], 4, (id) => id),
        [7, 9, 12, 20],
      );
    });

    test('keeps every item when there is room', () {
      expect(AdhanWindowPolicy.keepNewest([9, 2, 4], 4, (id) => id), [2, 4, 9]);
      expect(AdhanWindowPolicy.keepNewest<int>([], 4, (id) => id), isEmpty);
    });
  });

  test('reserved post slots stay in sync with the iOS slot budget', () {
    expect(
      AdhanWindowPolicy.reservedPostSlots,
      IqamaSchedulePolicy.reservedSlots,
    );
  });
}
