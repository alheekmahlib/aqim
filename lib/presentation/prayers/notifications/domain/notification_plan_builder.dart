import 'package:adhan/adhan.dart';

import '../../../ramadan/domain/fasting_schedule_policy.dart';
import '../../domain/adhan_window_policy.dart';
import '../../features/domain/prayer_id.dart';
import '../../features/domain/prayer_reminder_plan.dart';
import 'notification_plan.dart';
import 'notification_plan_inputs.dart';
import 'notification_sound_resolver.dart';
import 'planned_notification.dart';

/// يترجم مفتاح نص (بمعاملات اختيارية) إلى لغة المستخدم. يحقنه المستدعي
/// (`getxNotificationTranslate` في التطبيق) فيبقى الباني نقيًّا.
typedef NotificationTranslate =
    String Function(String key, [Map<String, String>? params]);

/// مخططات المعرّفات. الخانة [slotFor] مربوطة بتاريخ اليوم نفسه (رقم اليوم منذ
/// 1970 باقي القسمة على [slotCycle]) لا بموقعه من اليوم الحالي، فيبقى معرّف
/// الصلاة نفسها ثابتًا من يوم لآخر، ولا يعيد مطبّق الفروق إلا الأيام الجديدة.
/// النطاقات داخل [managedRanges]، فيُلغى ما جُدول بالمخطط القديم عند أول تطبيق.
abstract final class NotificationIds {
  /// دورة الخانات؛ لا تقل عن أطول أفق ([NotificationPlanBuilder.maxDays]) كي
  /// لا يتصادم يومان في خطة واحدة.
  static const int slotCycle = 50;

  /// الأذان: `20000 + slot*10 + prayerKey`، والإقامة في الخانات 5-9.
  static const int prayerBase = 20000;
  static const int dayStride = 10;
  static const int iqamaSlotOffset = 5;

  /// تذكير «افتح التطبيق»: معرّف واحد.
  static const int openAppReminder = 21000;

  /// تذكير ما قبل الصلاة: `21100 + slot*10 + prayer.index`.
  static const int reminderBase = 21100;

  /// الصيام: `base + slot`.
  static const int suhoorBase = 1000;
  static const int iftarBase = 1050;
  static const int lastTenBase = 1100;

  /// النطاقات التي تملكها الخطة؛ ما خارجها (منشورات الخادم والملاحظات) لا
  /// يمسه أي مطبّق.
  static const List<List<int>> managedRanges = [
    [1000, 1199],
    [20000, 21999],
  ];

  /// خانة اليوم المدني [civilDay] في الدورة.
  static int slotFor(DateTime civilDay) {
    final epochDay =
        DateTime.utc(
          civilDay.year,
          civilDay.month,
          civilDay.day,
        ).millisecondsSinceEpoch ~/
        Duration.millisecondsPerDay;
    return epochDay % slotCycle;
  }

  static int adhan({required int prayerKey, required int slot}) =>
      prayerBase + slot * dayStride + prayerKey;

  static int iqama({required int prayerKey, required int slot}) =>
      prayerBase + slot * dayStride + iqamaSlotOffset + prayerKey;

  static int reminder({required PrayerId prayer, required int slot}) =>
      reminderBase + slot * dayStride + prayer.index;

  static bool isManaged(int id) =>
      managedRanges.any((range) => id >= range[0] && id <= range[1]);
}

/// يبني خطة الإشعارات كاملة من لقطة المدخلات: أذان، وإقامة، وتذكير ما قبل
/// الصلاة، وتنبيهات الصيام، وتذكير «افتح التطبيق» بعد آخر عنصر.
///
/// نقيّ: لا منصة ولا تخزين ولا GetX، فالنتيجة نفسها لكل مدخلات ولحظة.
class NotificationPlanBuilder {
  const NotificationPlanBuilder({
    required this.translate,
    this.soundResolver = const NotificationSoundResolver(),
    this.reminderPlanner = const PrayerReminderPlanner(),
  });

  /// يُرفع مع كل تغيير في منطق البناء، فيتغير التوقيع ويُعاد التطبيق.
  static const int algorithmVersion = 1;

  /// أقصى أفق تسعه مخططات المعرّفات: السحور `1000+day` يجب أن يبقى قبل
  /// الإفطار `1050`.
  static const int maxDays = 50;

  /// تذكير «افتح التطبيق» بعد آخر عنصر في الخطة بهذه المدة.
  static const Duration openAppReminderDelay = Duration(minutes: 5);

  /// العشر الأواخر قبل مغرب العشية بساعة.
  static const Duration lastTenLeadTime = Duration(hours: 1);

  final NotificationTranslate translate;
  final NotificationSoundResolver soundResolver;
  final PrayerReminderPlanner reminderPlanner;

  /// يبني الخطة مع توقيعها ونهاية أفقها.
  NotificationPlan buildPlan(
    NotificationPlanInputs inputs, {
    required DateTime now,
    required int days,
  }) {
    final localNow = now.toLocal();
    return NotificationPlan(
      signature: planSignature(inputs),
      planUntil: DateTime(localNow.year, localNow.month, localNow.day + days),
      notifications: build(inputs, now: now, days: days),
    );
  }

  /// توقيع الخطة: توقيع المدخلات مع نسخة منطق البناء.
  static String planSignature(NotificationPlanInputs inputs) =>
      'v$algorithmVersion-${inputs.signature}';

  /// كل إشعارات [days] يومًا تبدأ من يوم [now]، مرتبة بوقت الإطلاق ثم
  /// بالمعرّف. ما وقته ليس بعد [now] لا يدخل.
  List<PlannedNotification> build(
    NotificationPlanInputs inputs, {
    required DateTime now,
    required int days,
  }) {
    if (days < 0 || days > maxDays) {
      throw RangeError.range(days, 0, maxDays, 'days');
    }
    final localNow = now.toLocal();
    final timesByDay = [
      for (var day = 0; day < days; day++)
        PrayerTimes(
          inputs.coordinates,
          DateComponents.from(AdhanWindowPolicy.addCalendarDays(localNow, day)),
          inputs.params,
        ),
    ];

    final slots = [
      for (var day = 0; day < days; day++)
        NotificationIds.slotFor(
          AdhanWindowPolicy.addCalendarDays(localNow, day),
        ),
    ];

    final entries = <PlannedNotification>[
      ..._adhanAndIqama(inputs, timesByDay, slots, localNow),
      ..._reminders(inputs, timesByDay, slots, localNow),
      ..._fasting(inputs, timesByDay, slots, localNow),
    ]..sort(_byFireAtThenId);

    if (entries.isNotEmpty) {
      entries.add(
        openAppReminder(
          inputs,
          fireAt: entries.last.fireAt.add(openAppReminderDelay),
        ),
      );
    }
    return entries;
  }

  /// تذكير «افتح التطبيق» بوقت إطلاق معيّن. المطبّق الأصلي على iOS يضعه
  /// بعد آخر ما جدوله من النافذة، لا بعد آخر الخطة.
  PlannedNotification openAppReminder(
    NotificationPlanInputs inputs, {
    DateTime? fireAt,
  }) {
    return _entry(
      inputs,
      id: NotificationIds.openAppReminder,
      kind: PlannedNotificationKind.openApp,
      fireAt: fireAt,
      title: translate('reminder'),
      subtitle: translate('openAppReminderTitle'),
      body: translate('openAppReminderBody'),
      soundType: 'bell',
      payload: const {'sound_type': 'bell'},
    );
  }

  static int _byFireAtThenId(PlannedNotification a, PlannedNotification b) {
    final byTime = a.fireAt.compareTo(b.fireAt);
    return byTime != 0 ? byTime : a.id.compareTo(b.id);
  }

  // ─── الأذان والإقامة ───

  Iterable<PlannedNotification> _adhanAndIqama(
    NotificationPlanInputs inputs,
    List<PrayerTimes> timesByDay,
    List<int> slots,
    DateTime now,
  ) sync* {
    for (var day = 0; day < timesByDay.length; day++) {
      final times = timesByDay[day];
      for (final prayer in PrayerId.values) {
        final adhanTime = _timeFor(times, prayer);
        final prayerKey = prayer.index;
        final prayerName = translate(prayerLabelKey(prayer));

        final type = inputs.adhanTypeFor(prayer);
        if (type != NotificationPlanInputs.noNotification &&
            adhanTime.isAfter(now)) {
          final body = translate(_adhanBodyKey(prayer));
          yield _entry(
            inputs,
            id: NotificationIds.adhan(prayerKey: prayerKey, slot: slots[day]),
            kind: PlannedNotificationKind.adhan,
            fireAt: adhanTime,
            title: prayerName,
            subtitle: '${translate('timeForPrayer')} $prayerName',
            body: body,
            soundType: type,
            payload: {'sound_type': type},
            adhanAlarm: type == NotificationPlanInputs.adhanSoundType
                ? PlannedAdhanAlarm(
                    filePath: prayer == PrayerId.fajr
                        ? inputs.sound.fajrAdhanAudioPath
                        : inputs.sound.adhanAudioPath,
                    title: prayerName,
                    text: body,
                    stopActionLabel: translate('stopAdhan'),
                  )
                : null,
          );
        }

        if (!inputs.iqamaEnabled) continue;
        final iqamaTime = adhanTime.add(inputs.iqamaOffsetFor(prayer));
        if (!iqamaTime.isAfter(now)) continue;
        yield _entry(
          inputs,
          id: NotificationIds.iqama(prayerKey: prayerKey, slot: slots[day]),
          kind: PlannedNotificationKind.iqama,
          fireAt: iqamaTime,
          title: translate('iqama'),
          subtitle: '${translate('timeForIqama')} $prayerName',
          body: '',
          soundType: 'bell',
          payload: const {'sound_type': 'bell'},
        );
      }
    }
  }

  // ─── تذكير ما قبل الصلاة ───

  Iterable<PlannedNotification> _reminders(
    NotificationPlanInputs inputs,
    List<PrayerTimes> timesByDay,
    List<int> slots,
    DateTime now,
  ) sync* {
    final reminders = reminderPlanner.plan(
      preferences: inputs.reminders,
      prayerTimesByDay: [
        for (final times in timesByDay)
          {
            for (final prayer in PrayerId.values)
              prayer: _timeFor(times, prayer),
          },
      ],
      now: now,
    );
    for (final reminder in reminders) {
      final prayerName = translate(prayerLabelKey(reminder.prayer));
      // معرّف المخطِّط نسبي لليوم؛ يُستخرج منه اليوم ويُحوَّل إلى خانة التاريخ.
      final day =
          (reminder.id - reminderPlanner.baseId) ~/ reminderPlanner.dayStride;
      yield _entry(
        inputs,
        id: NotificationIds.reminder(prayer: reminder.prayer, slot: slots[day]),
        kind: PlannedNotificationKind.reminder,
        fireAt: reminder.time,
        title: translate('prayerReminderTitle'),
        subtitle: prayerName,
        body: translate('prayerReminderBody', {
          'minutes': '${reminder.minutesBeforePrayer}',
          'prayer': prayerName,
        }),
        soundType: 'bell',
        payload: {
          'type': 'prayer_reminder',
          'sound_type': 'bell',
          'prayer': reminder.prayer.name,
        },
      );
    }
  }

  // ─── الصيام ───

  Iterable<PlannedNotification> _fasting(
    NotificationPlanInputs inputs,
    List<PrayerTimes> timesByDay,
    List<int> slots,
    DateTime now,
  ) sync* {
    final fasting = inputs.fasting;
    if (fasting.enabledTypes == 0) return;
    for (var day = 0; day < timesByDay.length; day++) {
      // التاريخ الهجري لهذا اليوم نفسه بتعديل المستخدم: لا سحور في شعبان ولا
      // يوم العيد، وليالي الوتر من عشيتها.
      final hijri = FastingSchedulePolicy.hijriFor(
        AdhanWindowPolicy.addCalendarDays(now, day),
        adjustDays: inputs.hijriAdjustDays,
      );
      final times = timesByDay[day];
      final fastingDay = FastingSchedulePolicy.isFastingDay(hijri);

      if (fasting.suhoorEnabled && fastingDay) {
        yield* _fastingEntry(
          inputs,
          now,
          id: NotificationIds.suhoorBase + slots[day],
          kind: PlannedNotificationKind.suhoor,
          fireAt: times.fajr.subtract(Duration(minutes: fasting.suhoorMinutes)),
          titleKey: 'suhoorReminder',
          bodyKey: 'timeForSuhoor',
        );
      }
      if (fasting.iftarEnabled && fastingDay) {
        yield* _fastingEntry(
          inputs,
          now,
          id: NotificationIds.iftarBase + slots[day],
          kind: PlannedNotificationKind.iftar,
          fireAt: times.maghrib.subtract(
            Duration(minutes: fasting.iftarMinutes),
          ),
          titleKey: 'iftarReminder',
          bodyKey: 'prepareForIftar',
        );
      }
      if (fasting.lastTenNightsEnabled &&
          FastingSchedulePolicy.precedesOddLastTenNight(hijri)) {
        yield* _fastingEntry(
          inputs,
          now,
          id: NotificationIds.lastTenBase + slots[day],
          kind: PlannedNotificationKind.lastTen,
          fireAt: times.maghrib.subtract(lastTenLeadTime),
          titleKey: 'lastTenNights',
          bodyKey: 'laylatAlQadrReminder',
        );
      }
    }
  }

  Iterable<PlannedNotification> _fastingEntry(
    NotificationPlanInputs inputs,
    DateTime now, {
    required int id,
    required PlannedNotificationKind kind,
    required DateTime fireAt,
    required String titleKey,
    required String bodyKey,
  }) sync* {
    if (!fireAt.isAfter(now)) return;
    yield _entry(
      inputs,
      id: id,
      kind: kind,
      fireAt: fireAt,
      title: translate(titleKey),
      subtitle: translate('fastingReminder'),
      body: translate(bodyKey),
      soundType: 'bell',
      payload: const {'sound_type': 'bell'},
    );
  }

  // ─── مشترك ───

  /// يبني الإشعار بالحمولة التي يحقنها `NotifyHelper.scheduledNotification`:
  /// مفاتيح الحمولة أولًا، ثم title وsummary وfired_at.
  PlannedNotification _entry(
    NotificationPlanInputs inputs, {
    required int id,
    required PlannedNotificationKind kind,
    DateTime? fireAt,
    required String title,
    required String subtitle,
    required String body,
    required String soundType,
    required Map<String, String?> payload,
    PlannedAdhanAlarm? adhanAlarm,
  }) {
    final sound = soundResolver.resolve(
      soundType: soundType,
      payload: payload,
      isMacOS: inputs.platform == NotificationPlatform.macos,
      adhanSound: inputs.sound,
    );
    final at = fireAt ?? DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
    return PlannedNotification(
      id: id,
      fireAt: at,
      kind: kind,
      title: title,
      subtitle: subtitle,
      body: body,
      darwinSound: inputs.platform == NotificationPlatform.macos
          ? sound.macOSSound
          : sound.iosSound,
      androidSoundType: soundType,
      payload: {
        ...payload,
        'title': title,
        'summary': subtitle,
        if (fireAt != null) 'fired_at': '${fireAt.millisecondsSinceEpoch}',
      },
      adhanAlarm: adhanAlarm,
    );
  }

  static DateTime _timeFor(PrayerTimes times, PrayerId prayer) =>
      switch (prayer) {
        PrayerId.fajr => times.fajr,
        PrayerId.dhuhr => times.dhuhr,
        PrayerId.asr => times.asr,
        PrayerId.maghrib => times.maghrib,
        PrayerId.isha => times.isha,
      };

  /// مفاتيح ترجمة أسماء الصلوات، مطابقة لمفاتيح التطبيق القائمة.
  static String prayerLabelKey(PrayerId prayer) => switch (prayer) {
    PrayerId.fajr => 'Fajr',
    PrayerId.dhuhr => 'Dhuhr',
    PrayerId.asr => 'Asr',
    PrayerId.maghrib => 'Maghrib',
    PrayerId.isha => 'Isha',
  };

  static String _adhanBodyKey(PrayerId prayer) => switch (prayer) {
    PrayerId.fajr => 'fajrBody',
    PrayerId.dhuhr => 'dhuhrBody',
    PrayerId.asr => 'asrBody',
    PrayerId.maghrib => 'maghribBody',
    PrayerId.isha => 'ishaBody',
  };
}
