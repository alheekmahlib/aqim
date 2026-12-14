import 'dart:convert';

import 'package:adhan/adhan.dart';
import 'package:aqim/core/services/local_notifications_service.dart';
import 'package:aqim/presentation/prayers/domain/macos_schedule_policy.dart';
import 'package:aqim/presentation/prayers/features/domain/prayer_feature_preferences.dart';
import 'package:aqim/presentation/prayers/features/domain/prayer_id.dart';
import 'package:aqim/presentation/prayers/features/domain/prayer_override.dart';
import 'package:aqim/presentation/prayers/notifications/data/notification_plan_native_json.dart';
import 'package:aqim/presentation/prayers/notifications/domain/android_alarm_budget_policy.dart';
import 'package:aqim/presentation/prayers/notifications/domain/notification_plan_builder.dart';
import 'package:aqim/presentation/prayers/notifications/domain/notification_plan_horizon.dart';
import 'package:aqim/presentation/prayers/notifications/domain/notification_plan_inputs.dart';
import 'package:aqim/presentation/prayers/notifications/domain/notification_sound_resolver.dart';
import 'package:aqim/presentation/prayers/notifications/domain/planned_notification.dart';
import 'package:aqim/presentation/prayers/notifications/domain/selected_adhan_sound.dart';
import 'package:aqim/presentation/ramadan/domain/fasting_schedule_policy.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hijri_date/hijri_date.dart';

String fakeTranslate(String key, [Map<String, String>? params]) {
  if (params == null) return '<$key>';
  final args = params.entries.map((e) => '${e.key}=${e.value}').join(',');
  return '<$key|$args>';
}

const builder = NotificationPlanBuilder(translate: fakeTranslate);

final makkah = Coordinates(21.4225, 39.8262);

/// موقع على خط عرض مكة وخط طول يوافق توقيت الجهاز القياسي، فتقع المواقيت في
/// أيامها المحلية (الفجر نحو الخامسة والمغرب نحو السادسة) أيًّا كانت المنطقة
/// الزمنية التي تُشغَّل فيها الاختبارات.
Coordinates localCoordinates() {
  final offset = DateTime(2026, 1, 10).timeZoneOffset.inMinutes / 60;
  return Coordinates(21.4225, (offset * 15).clamp(-179.9, 179.9).toDouble());
}

const allAdhan = {
  PrayerId.fajr: 'sound',
  PrayerId.dhuhr: 'bell',
  PrayerId.asr: 'silent',
  PrayerId.maghrib: 'sound',
  PrayerId.isha: 'bell',
};

const allFasting = FastingNotificationSettings(
  suhoorEnabled: true,
  iftarEnabled: true,
  lastTenNightsEnabled: true,
);

NotificationPlanInputs inputsWith({
  NotificationPlatform platform = NotificationPlatform.ios,
  Coordinates? coordinates,
  CalculationParameters? params,
  Map<PrayerId, String> adhanTypes = allAdhan,
  bool iqamaEnabled = true,
  PrayerFeaturePreferences? reminders,
  FastingNotificationSettings fasting = allFasting,
  int hijriAdjustDays = 0,
  String locale = 'ar',
  SelectedAdhanSound sound = const SelectedAdhanSound(),
  Map<PrayerId, int> iqamaOffsetMinutes =
      NotificationPlanInputs.defaultIqamaOffsetMinutes,
}) {
  return NotificationPlanInputs(
    platform: platform,
    coordinates: coordinates ?? localCoordinates(),
    params: params ?? CalculationMethod.umm_al_qura.getParameters(),
    adhanTypes: adhanTypes,
    iqamaEnabled: iqamaEnabled,
    reminders:
        reminders ?? PrayerFeaturePreferences(enabled: true, minutes: 10),
    fasting: fasting,
    hijriAdjustDays: hijriAdjustDays,
    locale: locale,
    sound: sound,
    iqamaOffsetMinutes: iqamaOffsetMinutes,
  );
}

/// اليوم المدني المقابل لتاريخ هجري بحساب الحزمة نفسها.
DateTime civilOf(int year, int month, int day) =>
    HijriDate().hijriToGregorian(year, month, day);

DateTime dayBefore(DateTime d, int days) =>
    DateTime(d.year, d.month, d.day - days);

/// خانة اليوم [day] من خطة تبدأ في [now].
int slotAt(DateTime now, int day) =>
    NotificationIds.slotFor(DateTime(now.year, now.month, now.day + day));

/// يوم الخطة (الفهرس) الذي تقابله الخانة [slot] في خطة تبدأ في [now].
int dayOfSlot(int slot, DateTime now) {
  const cycle = NotificationIds.slotCycle;
  return ((slot - slotAt(now, 0)) % cycle + cycle) % cycle;
}

/// يوم الخطة الذي يقابله معرّف صيام.
int dayOfFastingId(int id, int base, DateTime now) => dayOfSlot(id - base, now);

/// يحوّل معرّفًا مكتوبًا بصيغة «اليوم النسبي» (20000 + يوم*10 + خانة، 21100 +
/// يوم*10 + صلاة، أو أساس الصيام + يوم) إلى المعرّف الفعلي المربوط بالتاريخ.
int idAt(DateTime now, int relativeId) {
  if (relativeId >= NotificationIds.prayerBase &&
      relativeId < NotificationIds.openAppReminder) {
    final offset = relativeId - NotificationIds.prayerBase;
    return NotificationIds.prayerBase +
        slotAt(now, offset ~/ 10) * 10 +
        offset % 10;
  }
  if (relativeId >= NotificationIds.reminderBase) {
    final offset = relativeId - NotificationIds.reminderBase;
    return NotificationIds.reminderBase +
        slotAt(now, offset ~/ 10) * 10 +
        offset % 10;
  }
  for (final base in [
    NotificationIds.lastTenBase,
    NotificationIds.iftarBase,
    NotificationIds.suhoorBase,
  ]) {
    if (relativeId >= base) return base + slotAt(now, relativeId - base);
  }
  throw ArgumentError.value(relativeId, 'relativeId');
}

final jan10 = DateTime(2026, 1, 10);

Iterable<PlannedNotification> ofKind(
  List<PlannedNotification> plan,
  PlannedNotificationKind kind,
) => plan.where((n) => n.kind == kind);

void main() {
  const hijriYear = 1448;
  final firstRamadan = civilOf(hijriYear, 9, 1);
  final ramadanLength = HijriDate().getDaysInMonth(hijriYear, 9);
  final eid = civilOf(hijriYear, 10, 1);

  group('ids and ordering', () {
    test('every id is unique and the list is sorted by fireAt', () {
      // يبدأ الأفق قبل رمضان بأيام فتجتمع كل الأنواع.
      final now = dayBefore(firstRamadan, 3);
      final plan = builder.build(inputsWith(), now: now, days: 35);

      final ids = plan.map((n) => n.id).toList();
      expect(ids.toSet().length, ids.length);
      for (var i = 1; i < plan.length; i++) {
        expect(
          plan[i].fireAt.isBefore(plan[i - 1].fireAt),
          isFalse,
          reason: 'entry $i is out of order',
        );
      }
      expect(plan.every((n) => n.fireAt.isUtc), isTrue);
      expect(plan.every((n) => NotificationIds.isManaged(n.id)), isTrue);
      for (final kind in PlannedNotificationKind.values) {
        expect(ofKind(plan, kind), isNotEmpty, reason: '$kind missing');
      }
    });

    test('ids are bound to the calendar day in the existing ranges', () {
      final now = DateTime(2026, 1, 10);
      final plan = builder.build(
        inputsWith(fasting: const FastingNotificationSettings()),
        now: now,
        days: 3,
      );
      final ids = plan.map((n) => n.id).toSet();
      // اليوم 2: الفجر 20020، والعشاء 20024، وإقامة الفجر 20025.
      expect(
        ids,
        containsAll([20020, 20024, 20025, 20029].map((r) => idAt(now, r))),
      );
      // التذكير: 21100 + day*10 + prayer.index.
      expect(
        ids,
        containsAll([21100, 21104, 21120, 21124].map((r) => idAt(now, r))),
      );
      expect(plan.last.id, NotificationIds.openAppReminder);
      expect(plan.last.kind, PlannedNotificationKind.openApp);
    });

    test('the same prayer keeps its id when the plan starts a day later', () {
      final today = builder.build(inputsWith(), now: jan10, days: 5);
      final tomorrow = builder.build(
        inputsWith(),
        now: DateTime(2026, 1, 11),
        days: 5,
      );
      final todayHashes = {for (final n in today) n.id: n.contentHash};
      final shared = tomorrow
          .where((n) => n.kind != PlannedNotificationKind.openApp)
          .where((n) => n.fireAt.isBefore(today[today.length - 2].fireAt));
      expect(shared, isNotEmpty);
      for (final n in shared) {
        expect(todayHashes[n.id], n.contentHash, reason: '$n changed');
      }
    });

    test('rejects a horizon the id schemes cannot hold', () {
      expect(
        () => builder.build(inputsWith(), now: DateTime(2026), days: 51),
        throwsRangeError,
      );
    });
  });

  group('times', () {
    test('past times are skipped', () {
      // بعد ظهر اليوم الأول بدقيقة: فات الفجر والظهر، ولم يفت المغرب.
      final now = PrayerTimes(
        localCoordinates(),
        DateComponents(2026, 1, 10),
        CalculationMethod.umm_al_qura.getParameters(),
      ).dhuhr.add(const Duration(minutes: 1));
      final plan = builder.build(
        inputsWith(fasting: const FastingNotificationSettings()),
        now: now,
        days: 2,
      );
      expect(plan.every((n) => n.fireAt.isAfter(now.toUtc())), isTrue);
      final ids = plan.map((n) => n.id).toSet();
      expect(ids, isNot(contains(idAt(now, 20000)))); // فجر اليوم الأول
      expect(ids, isNot(contains(idAt(now, 20001)))); // ظهر اليوم الأول
      expect(ids, contains(idAt(now, 20006))); // إقامة الظهر بعد 15 دقيقة
      expect(ids, contains(idAt(now, 20003))); // مغرب اليوم الأول
      expect(ids, contains(idAt(now, 20010))); // فجر الغد
    });

    test('iqama fires at adhan plus the per-prayer offset', () {
      final plan = builder.build(
        inputsWith(
          iqamaOffsetMinutes: const {
            PrayerId.fajr: 30,
            PrayerId.dhuhr: 15,
            PrayerId.asr: 15,
            PrayerId.maghrib: 5,
            PrayerId.isha: 20,
          },
          fasting: const FastingNotificationSettings(),
        ),
        now: jan10,
        days: 1,
      );
      final byId = {for (final n in plan) n.id: n};
      expect(
        byId[idAt(jan10, 20005)]!.fireAt.difference(
          byId[idAt(jan10, 20000)]!.fireAt,
        ),
        const Duration(minutes: 30),
      );
      expect(
        byId[idAt(jan10, 20008)]!.fireAt.difference(
          byId[idAt(jan10, 20003)]!.fireAt,
        ),
        const Duration(minutes: 5),
      );
    });

    test('open-app reminder fires 5 minutes after the last entry', () {
      final plan = builder.build(inputsWith(), now: dayBefore(eid, 2), days: 6);
      final openApp = plan.last;
      expect(openApp.kind, PlannedNotificationKind.openApp);
      expect(ofKind(plan, PlannedNotificationKind.openApp), hasLength(1));
      expect(
        openApp.fireAt.difference(plan[plan.length - 2].fireAt),
        const Duration(minutes: 5),
      );
    });

    test('DST: one fajr per calendar day, no day skipped or doubled', () {
      // من 1 مارس 35 يومًا يعبر تغيّر التوقيت الأمريكي (8 مارس) والأوروبي
      // (29 مارس). شغّل بـ TZ=America/New_York لتمرين العبور فعليًا.
      final now = DateTime(2026, 3, 1);
      final plan = builder.build(
        inputsWith(
          adhanTypes: const {PrayerId.fajr: 'bell'},
          iqamaEnabled: false,
          reminders: PrayerFeaturePreferences(),
          fasting: const FastingNotificationSettings(),
        ),
        now: now,
        days: 35,
      );
      final fajrs = ofKind(plan, PlannedNotificationKind.adhan).toList();
      expect(fajrs, hasLength(35));
      for (final fajr in fajrs) {
        final day = dayOfSlot(
          (fajr.id - NotificationIds.prayerBase) ~/ 10,
          now,
        );
        final local = fajr.fireAt.toLocal();
        final expected = DateTime(now.year, now.month, now.day + day);
        expect(
          [local.year, local.month, local.day],
          [expected.year, expected.month, expected.day],
          reason: 'fajr of day $day landed on another date',
        );
      }
      for (var i = 1; i < fajrs.length; i++) {
        // الفجر يتحرك دقائق يوميًا بالتوقيت العالمي، وإن قفز الوقت المحلي
        // ساعة عند تغيّر التوقيت.
        final gap = fajrs[i].fireAt.difference(fajrs[i - 1].fireAt);
        expect((gap - const Duration(days: 1)).inMinutes.abs(), lessThan(10));
      }
    });
  });

  group('disabled features', () {
    test('nothing enabled → empty plan without an open-app reminder', () {
      final plan = builder.build(
        inputsWith(
          adhanTypes: const {},
          iqamaEnabled: false,
          reminders: PrayerFeaturePreferences(),
          fasting: const FastingNotificationSettings(),
        ),
        now: dayBefore(firstRamadan, 1),
        days: 10,
      );
      expect(plan, isEmpty);
    });

    test('a prayer set to nothing gets no adhan, other features stay', () {
      final plan = builder.build(
        inputsWith(
          adhanTypes: const {PrayerId.fajr: 'nothing', PrayerId.dhuhr: 'bell'},
          fasting: const FastingNotificationSettings(),
        ),
        now: DateTime(2026, 1, 10),
        days: 3,
      );
      final adhan = ofKind(plan, PlannedNotificationKind.adhan).toList();
      expect(adhan.map((n) => (n.id - 20000) % 10).toSet(), {1});
      // الإقامة لكل الصلوات بصرف النظر عن الأذان، كما في السلوك القائم.
      expect(ofKind(plan, PlannedNotificationKind.iqama), hasLength(15));
    });

    test('reminders respect per-prayer overrides', () {
      final plan = builder.build(
        inputsWith(
          adhanTypes: const {},
          iqamaEnabled: false,
          fasting: const FastingNotificationSettings(),
          reminders: PrayerFeaturePreferences(
            enabled: true,
            minutes: 10,
            overrides: const {
              PrayerId.asr: PrayerOverride(enabled: false),
              PrayerId.isha: PrayerOverride(minutes: 20),
            },
          ),
        ),
        now: DateTime(2026, 1, 10),
        days: 2,
      );
      final reminders = ofKind(plan, PlannedNotificationKind.reminder).toList();
      expect(reminders.map((n) => n.payload['prayer']).toSet(), {
        'fajr',
        'dhuhr',
        'maghrib',
        'isha',
      });
      final isha = reminders.firstWhere((n) => n.payload['prayer'] == 'isha');
      expect(isha.body, '<prayerReminderBody|minutes=20,prayer=<Isha>>');
      expect(isha.payload['type'], 'prayer_reminder');
    });

    test('fasting outside Ramadan produces nothing', () {
      final plan = builder.build(
        inputsWith(
          adhanTypes: const {},
          iqamaEnabled: false,
          reminders: PrayerFeaturePreferences(),
        ),
        now: civilOf(hijriYear, 11, 1),
        days: 20,
      );
      expect(plan, isEmpty);
    });
  });

  group('Ramadan', () {
    List<PlannedNotification> fastingPlan(
      DateTime now,
      int days, {
      int adj = 0,
    }) => builder.build(
      inputsWith(
        adhanTypes: const {},
        iqamaEnabled: false,
        reminders: PrayerFeaturePreferences(),
        hijriAdjustDays: adj,
      ),
      now: now,
      days: days,
    );

    HijriDate hijriOfPlanDay(DateTime now, int day, {int adj = 0}) =>
        FastingSchedulePolicy.hijriFor(
          DateTime(now.year, now.month, now.day + day),
          adjustDays: adj,
        );

    test('first day: suhoor starts on 1 Ramadan, not in Shaban', () {
      final now = dayBefore(firstRamadan, 3);
      final plan = fastingPlan(now, 6);
      final suhoorDays = ofKind(plan, PlannedNotificationKind.suhoor)
          .map((n) => dayOfFastingId(n.id, NotificationIds.suhoorBase, now))
          .toList();
      expect(suhoorDays, [3, 4, 5]);
      final iftarDays = ofKind(plan, PlannedNotificationKind.iftar)
          .map((n) => dayOfFastingId(n.id, NotificationIds.iftarBase, now))
          .toList();
      expect(iftarDays, [3, 4, 5]);
    });

    test('last day and Eid: suhoor on the last day, none on Eid or after', () {
      final now = dayBefore(eid, 2);
      final plan = fastingPlan(now, 5);
      final suhoorDays = ofKind(plan, PlannedNotificationKind.suhoor)
          .map((n) => dayOfFastingId(n.id, NotificationIds.suhoorBase, now))
          .toList();
      // اليوم 0 = اليوم قبل الأخير، اليوم 1 = آخر رمضان، اليوم 2 = العيد.
      expect(suhoorDays, [0, 1]);
      expect(hijriOfPlanDay(now, 1).hDay, ramadanLength);
      expect(hijriOfPlanDay(now, 2).hMonth, 10);
    });

    test('lastTen fires on the eves of odd nights only (20/22/…/28)', () {
      final now = civilOf(hijriYear, 9, 18);
      final plan = fastingPlan(now, 14);
      final lastTen = ofKind(plan, PlannedNotificationKind.lastTen).toList();
      final eves = [
        for (final n in lastTen)
          hijriOfPlanDay(
            now,
            dayOfFastingId(n.id, NotificationIds.lastTenBase, now),
          ).hDay,
      ];
      expect(eves, [20, 22, 24, 26, 28]);
      // قبل مغرب العشية بساعة.
      for (final n in lastTen) {
        final day = dayOfFastingId(n.id, NotificationIds.lastTenBase, now);
        final iftar = plan.firstWhere(
          (e) => e.id == idAt(now, NotificationIds.iftarBase + day),
        );
        // الإفطار قبل المغرب بـ30 دقيقة افتراضيًا، والعشر قبله بساعة.
        expect(iftar.fireAt.difference(n.fireAt), const Duration(minutes: 30));
      }
    });

    test('the user hijri adjustment shifts the fasting days', () {
      final now = dayBefore(firstRamadan, 3);
      final shifted = fastingPlan(now, 6, adj: 1);
      final suhoorDays = ofKind(shifted, PlannedNotificationKind.suhoor)
          .map((n) => dayOfFastingId(n.id, NotificationIds.suhoorBase, now))
          .toList();
      expect(suhoorDays, [2, 3, 4, 5]);
    });

    test('suhoor fires the configured minutes before fajr', () {
      final now = firstRamadan;
      final plan = builder.build(
        inputsWith(
          adhanTypes: const {PrayerId.fajr: 'bell'},
          iqamaEnabled: false,
          reminders: PrayerFeaturePreferences(),
          fasting: const FastingNotificationSettings(
            suhoorEnabled: true,
            suhoorMinutes: 45,
          ),
        ),
        now: now,
        days: 2,
      );
      final byId = {for (final n in plan) n.id: n};
      expect(
        byId[idAt(now, 20010)]!.fireAt.difference(
          byId[idAt(now, 1001)]!.fireAt,
        ),
        const Duration(minutes: 45),
      );
      expect(byId[idAt(now, 1001)]!.subtitle, '<fastingReminder>');
      expect(byId[idAt(now, 1001)]!.title, '<suhoorReminder>');
    });
  });

  group('content', () {
    test('adhan text, payload and sounds follow the existing scheduler', () {
      final plan = builder.build(
        inputsWith(
          sound: const SelectedAdhanSound(
            downloadedSegmentName: 'saqqaf_athan.aiff',
            adhanAudioPath: '/a/adhan.mp3',
            fajrAdhanAudioPath: '/a/fajr.mp3',
          ),
          fasting: const FastingNotificationSettings(),
        ),
        now: jan10,
        days: 1,
      );
      final byId = {for (final n in plan) n.id: n};

      final fajr = byId[idAt(jan10, 20000)]!;
      expect(fajr.title, '<Fajr>');
      expect(fajr.subtitle, '<timeForPrayer> <Fajr>');
      expect(fajr.body, '<fajrBody>');
      expect(fajr.androidSoundType, 'sound');
      expect(fajr.darwinSound, 'saqqaf_athan.aiff');
      expect(fajr.payload, {
        'sound_type': 'sound',
        'title': '<Fajr>',
        'summary': '<timeForPrayer> <Fajr>',
        'fired_at': '${fajr.fireAt.millisecondsSinceEpoch}',
      });
      expect(fajr.adhanAlarm!.filePath, '/a/fajr.mp3');
      expect(fajr.adhanAlarm!.stopActionLabel, '<stopAdhan>');
      expect(byId[idAt(jan10, 20003)]!.adhanAlarm!.filePath, '/a/adhan.mp3');

      // الجرس والصامت لا منبّه أذان لهما.
      expect(byId[idAt(jan10, 20001)]!.adhanAlarm, isNull);
      expect(byId[idAt(jan10, 20001)]!.darwinSound, 'notification.aiff');
      expect(byId[idAt(jan10, 20002)]!.darwinSound, isNull);
      expect(byId[idAt(jan10, 20002)]!.androidSoundType, 'silent');

      final iqama = byId[idAt(jan10, 20005)]!;
      expect(iqama.title, '<iqama>');
      expect(iqama.subtitle, '<timeForIqama> <Fajr>');
      expect(iqama.body, '');

      final reminder = byId[idAt(jan10, 21100)]!;
      expect(reminder.darwinSound, 'prayer_reminder_fajr.aiff');
      expect(reminder.payload.keys.toList(), [
        'type',
        'sound_type',
        'prayer',
        'title',
        'summary',
        'fired_at',
      ]);
    });

    test('macOS plans use extensionless bundled sounds', () {
      final plan = builder.build(
        inputsWith(
          platform: NotificationPlatform.macos,
          sound: const SelectedAdhanSound(selectedIndex: '3'),
          fasting: const FastingNotificationSettings(),
        ),
        now: jan10,
        days: 1,
      );
      final byId = {for (final n in plan) n.id: n};
      expect(byId[idAt(jan10, 20000)]!.darwinSound, 'baset_athan');
      expect(byId[idAt(jan10, 20001)]!.darwinSound, 'notification');
      expect(byId[idAt(jan10, 21100)]!.darwinSound, 'prayer_reminder_fajr');
    });

    test('content hash is stable and tracks visible changes', () {
      final now = DateTime(2026, 1, 10);
      final a = builder.build(inputsWith(), now: now, days: 2);
      final b = builder.build(inputsWith(), now: now, days: 2);
      expect(
        a.map((n) => n.contentHash).toList(),
        b.map((n) => n.contentHash).toList(),
      );

      final retitled = NotificationPlanBuilder(
        translate: (key, [params]) =>
            key == 'fajrBody' ? 'changed' : fakeTranslate(key, params),
      ).build(inputsWith(), now: now, days: 2);
      final hashA = {for (final n in a) n.id: n.contentHash};
      final hashB = {for (final n in retitled) n.id: n.contentHash};
      expect(hashB[idAt(now, 20010)], isNot(hashA[idAt(now, 20010)]));
      expect(hashB[idAt(now, 20011)], hashA[idAt(now, 20011)]);
    });
  });

  group('signature', () {
    test('is stable for equal inputs and ignores location jitter', () {
      expect(inputsWith().signature, inputsWith().signature);
      expect(
        inputsWith(coordinates: Coordinates(21.42251, 39.82621)).signature,
        inputsWith(coordinates: makkah).signature,
      );
    });

    test('changes with anything that changes the plan', () {
      final base = inputsWith().signature;
      final adjusted = CalculationMethod.umm_al_qura.getParameters()
        ..adjustments.isha = 3;
      final variants = [
        inputsWith(coordinates: Coordinates(24.7136, 46.6753)),
        inputsWith(params: adjusted),
        inputsWith(adhanTypes: const {PrayerId.fajr: 'bell'}),
        inputsWith(iqamaEnabled: false),
        inputsWith(
          reminders: PrayerFeaturePreferences(enabled: true, minutes: 15),
        ),
        inputsWith(
          fasting: const FastingNotificationSettings(suhoorEnabled: true),
        ),
        inputsWith(hijriAdjustDays: 1),
        inputsWith(locale: 'en'),
        inputsWith(sound: const SelectedAdhanSound(selectedIndex: '2')),
        inputsWith(platform: NotificationPlatform.android),
        inputsWith(
          iqamaOffsetMinutes: {
            ...NotificationPlanInputs.defaultIqamaOffsetMinutes,
            PrayerId.fajr: 20,
          },
        ),
      ];
      for (final variant in variants) {
        expect(variant.signature, isNot(base));
      }
      expect(
        variants.map((v) => v.signature).toSet(),
        hasLength(variants.length),
      );
    });

    test('snapshots the calculation parameters', () {
      final params = CalculationMethod.umm_al_qura.getParameters();
      final inputs = inputsWith(params: params);
      final before = inputs.signature;
      params.adjustments.fajr = 7;
      expect(inputs.params.adjustments.fajr, 0);
      expect(inputsWith(params: params).signature, isNot(before));
    });
  });

  group('horizon', () {
    test('iOS plans 35 days', () {
      expect(
        NotificationPlanHorizon.daysFor(inputsWith(), now: DateTime(2026)),
        NotificationPlanHorizon.iosDays,
      );
    });

    test('macOS uses MacOSSchedulePolicy', () {
      final inputs = inputsWith(platform: NotificationPlatform.macos);
      // خارج رمضان: الصيام لا يُحتسب.
      final now = civilOf(hijriYear, 11, 1);
      expect(
        NotificationPlanHorizon.daysFor(inputs, now: now),
        MacOSSchedulePolicy.horizonDays(
          enabledAdhanCount: 5,
          iqamaEnabled: true,
          remindersEnabled: true,
        ),
      );
      expect(
        NotificationPlanHorizon.daysFor(
          inputs,
          now: dayBefore(firstRamadan, 3),
        ),
        MacOSSchedulePolicy.horizonDays(
          enabledAdhanCount: 5,
          iqamaEnabled: true,
          remindersEnabled: true,
          fastingTypesPerDay: 3,
        ),
      );
    });

    test('Android uses the alarm budget', () {
      final inputs = inputsWith(platform: NotificationPlatform.android);
      expect(
        NotificationPlanHorizon.daysFor(
          inputs,
          now: dayBefore(firstRamadan, 3),
        ),
        AndroidAlarmBudgetPolicy.horizonDays(
          enabledAdhanCount: 5,
          adhanWithSoundCount: 2,
          iqamaEnabled: true,
          remindersEnabled: true,
          fastingTypesPerDay: 3,
        ),
      );
    });
  });

  group('native JSON contract', () {
    test('has exactly the agreed shape', () {
      final now = dayBefore(firstRamadan, 3);
      final plan = builder.buildPlan(inputsWith(), now: now, days: 35);
      final json =
          jsonDecode(plan.toNativeJsonString()) as Map<String, dynamic>;

      expect(json.keys.toList(), [
        'version',
        'signature',
        'planUntil',
        'capacity',
        'managedIdRanges',
        'openAppReminder',
        'entries',
      ]);
      expect(json['version'], 1);
      expect(json['signature'], plan.signature);
      expect(
        json['signature'],
        startsWith('v${NotificationPlanBuilder.algorithmVersion}-'),
      );
      expect(
        json['planUntil'],
        DateTime(now.year, now.month, now.day + 35).millisecondsSinceEpoch,
      );
      expect(json['capacity'], 60);
      expect(json['managedIdRanges'], [
        [1000, 1199],
        [20000, 21999],
      ]);

      final openApp = json['openAppReminder'] as Map<String, dynamic>;
      expect(openApp.keys.toList(), [
        'id',
        'title',
        'subtitle',
        'body',
        'sound',
        'payload',
      ]);
      expect(openApp['id'], 21000);
      expect(openApp['title'], '<reminder>');
      expect(openApp['subtitle'], '<openAppReminderTitle>');
      expect(openApp['body'], '<openAppReminderBody>');
      expect(openApp['sound'], 'notification.aiff');
      expect(openApp['payload'], isA<String>());

      final entries = (json['entries'] as List).cast<Map<String, dynamic>>();
      expect(entries, hasLength(plan.notifications.length - 1));
      expect(entries.any((e) => e['kind'] == 'openApp'), isFalse);
      final kinds = entries.map((e) => e['kind']).toSet();
      expect(kinds, {
        'adhan',
        'iqama',
        'reminder',
        'suhoor',
        'iftar',
        'lastTen',
      });

      int? previous;
      for (final entry in entries) {
        expect(entry.keys.toList(), [
          'id',
          'fireAt',
          'kind',
          'title',
          'subtitle',
          'body',
          'sound',
          'payload',
          'hash',
        ]);
        expect(entry['id'], isA<int>());
        expect(entry['fireAt'], isA<int>());
        expect(entry['hash'], matches(RegExp(r'^[0-9a-f]{16}$')));
        final sound = entry['sound'];
        expect(sound == null || (sound as String).endsWith('.aiff'), isTrue);
        if (previous != null) {
          expect(entry['fireAt'] as int, greaterThanOrEqualTo(previous));
        }
        previous = entry['fireAt'] as int;

        final payload = LocalNotificationsService.decodePayload(
          entry['payload'] as String,
        );
        expect(payload['title'], entry['title']);
        expect(payload['summary'], entry['subtitle']);
        expect(payload['fired_at'], '${entry['fireAt']}');
        expect(payload['sound_type'], isNotNull);
      }

      // الحمولة نفس نص LocalNotificationsService.encodePayload.
      for (final n in plan.entries) {
        expect(
          n.encodedPayload,
          LocalNotificationsService.encodePayload(n.payload),
        );
      }
    });

    test('an empty plan still carries the open-app reminder', () {
      final inputs = inputsWith(
        adhanTypes: const {},
        iqamaEnabled: false,
        reminders: PrayerFeaturePreferences(),
        fasting: const FastingNotificationSettings(),
      );
      final plan = builder.buildPlan(inputs, now: DateTime(2026), days: 35);
      expect(() => plan.toNativeJson(), throwsStateError);
      final json = plan.toNativeJson(
        openAppFallback: builder.openAppReminder(inputs),
      );
      expect(json['entries'], isEmpty);
      expect((json['openAppReminder'] as Map)['id'], 21000);
    });
  });

  group('NotificationSoundResolver', () {
    const resolver = NotificationSoundResolver();

    test('matches the previous channel and sound choices', () {
      final adhan = resolver.resolve(
        soundType: 'sound',
        payload: const {'sound_type': 'sound'},
        isMacOS: false,
      );
      expect(adhan.androidChannelId, 'prayers_silent');
      expect(adhan.androidPlaySound, isFalse);
      expect(adhan.androidSoundResource, isNull);
      expect(adhan.androidFullScreenIntent, isTrue);
      expect(adhan.iosSound, 'aqsa_athan.aiff');
      expect(adhan.macOSSound, 'aqsa_athan');

      final bell = resolver.resolve(
        soundType: 'bell',
        payload: const {'sound_type': 'bell'},
        isMacOS: false,
      );
      expect(bell.androidChannelId, 'prayers_bell');
      expect(bell.androidChannelName, 'تنبيهات التطبيق');
      expect(bell.androidPlaySound, isTrue);
      expect(bell.androidSoundResource, 'notification');
      expect(bell.iosSound, 'notification.aiff');
      expect(bell.macOSSound, 'notification');

      final silent = resolver.resolve(
        soundType: 'silent',
        payload: const {},
        isMacOS: false,
      );
      expect(silent.androidChannelId, 'prayers_silent');
      expect(silent.androidPlaySound, isFalse);
      expect(silent.iosSound, isNull);
      expect(silent.macOSSound, isNull);

      final reminder = resolver.resolve(
        soundType: 'bell',
        payload: const {'type': 'prayer_reminder', 'prayer': 'asr'},
        isMacOS: false,
      );
      expect(reminder.androidChannelId, 'prayer_reminder_asr_v1');
      expect(reminder.androidSoundResource, 'prayer_reminder_asr');
      expect(reminder.iosSound, 'prayer_reminder_asr.aiff');
      expect(reminder.macOSSound, 'prayer_reminder_asr');

      final mac = resolver.resolve(
        soundType: 'sound',
        payload: const {},
        isMacOS: true,
        adhanSound: const SelectedAdhanSound(storedPath: '/x/qatami/a.mp3'),
      );
      expect(mac.macOSSound, 'qatami_athan');
    });

    test('LocalNotificationsService keeps its static helpers', () {
      expect(LocalNotificationsService.bellChannelId, 'prayers_bell');
      expect(LocalNotificationsService.silentChannelId, 'prayers_silent');
      expect(
        LocalNotificationsService.macBundledReciterSoundFile(
          selectedIndex: '1',
        ),
        'saqqaf_athan.aiff',
      );
    });
  });
}
