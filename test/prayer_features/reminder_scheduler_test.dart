import 'dart:ui' show Locale;

import 'package:aqim/presentation/prayers/features/data/local_prayer_reminder_scheduler.dart';
import 'package:aqim/presentation/prayers/features/domain/prayer_feature_preferences.dart';
import 'package:aqim/presentation/prayers/features/domain/prayer_id.dart';
import 'package:aqim/presentation/prayers/features/domain/prayer_override.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'feature_test_translations.dart';

class _RecordingSchedulerDeps {
  _RecordingSchedulerDeps({
    this.days = 1,
    this.maxDays = 1,
    this.day0 = const {},
    this.pendingIds,
  });

  final int days;
  final int maxDays;
  final Map<PrayerId, DateTime> day0;
  final Future<Set<int>?> Function()? pendingIds;

  final scheduledIds = <int>[];
  final scheduledPayloads = <Map<String, String?>>[];
  final cancelledIds = <int>[];

  LocalPrayerReminderScheduler build() => LocalPrayerReminderScheduler(
    prayerTimeFor: (prayer, dayOffset) => dayOffset == 0 ? day0[prayer] : null,
    daysToSchedule: () => days,
    maxDaysToCancel: () => maxDays,
    // وقت ثابت قبل مواقيت اليوم الاختبارية بفارق كافٍ.
    now: () => DateTime(2026, 10, 29, 0),
    schedule:
        ({
          required id,
          required time,
          required title,
          required summary,
          required body,
          required payload,
        }) async {
          scheduledIds.add(id);
          scheduledPayloads.add(payload);
        },
    cancel: (id) async => cancelledIds.add(id),
    pendingIds: pendingIds,
  );
}

void main() {
  setUpAll(() async {
    Get.addTranslations(FeatureTestTranslations().keys);
    Get.updateLocale(const Locale('en'));
  });

  final day0 = {
    PrayerId.fajr: DateTime(2026, 10, 29, 5),
    PrayerId.dhuhr: DateTime(2026, 10, 29, 12),
    PrayerId.asr: DateTime(2026, 10, 29, 15),
    PrayerId.maghrib: DateTime(2026, 10, 29, 18),
    PrayerId.isha: DateTime(2026, 10, 29, 20),
  };

  test(
    'synchronize schedules bell notifications typed prayer_reminder',
    () async {
      final deps = _RecordingSchedulerDeps(day0: day0, days: 1, maxDays: 1);
      await deps.build().synchronize(
        PrayerFeaturePreferences(enabled: true, minutes: 10),
      );

      expect(deps.scheduledIds, hasLength(5));
      // ابنِ ثم قلّم: الخطة كاملة داخل النطاق فلا يُلغى شيء.
      expect(deps.cancelledIds, isEmpty);
      for (final payload in deps.scheduledPayloads) {
        expect(payload['type'], 'prayer_reminder');
        expect(payload['sound_type'], 'bell');
        expect(payload['prayer'], isNotNull);
      }
    },
  );

  test('disabled preference only cancels existing reminders', () async {
    final deps = _RecordingSchedulerDeps(day0: day0, days: 1, maxDays: 1);
    await deps.build().synchronize(
      PrayerFeaturePreferences(enabled: false, minutes: 10),
    );

    expect(deps.scheduledIds, isEmpty);
    expect(deps.cancelledIds, isNotEmpty);
  });

  test(
    'enabled preference with no available time keeps pending reminders',
    () async {
      // مواقيت غير محمَّلة بعد (كل الأوقات null): خطة فارغة هنا نقصُ بيانات لا
      // قرارُ مستخدم، فلا تُلغى التذكيرات المؤجَّلة الصالحة.
      final deps = _RecordingSchedulerDeps(days: 2, maxDays: 2);
      await deps.build().synchronize(
        PrayerFeaturePreferences(enabled: true, minutes: 10),
      );

      expect(deps.scheduledIds, isEmpty);
      expect(deps.cancelledIds, isEmpty);
    },
  );

  test('enabled preference with every prayer excluded still prunes', () async {
    // الأوقات متاحة والميزة مفعّلة لكن كل الصلوات مستثناة فرديًا: هذا قرارُ
    // مستخدم فتُلغى التذكيرات القديمة؛ حارس «لا أوقات» لا يشمله.
    final deps = _RecordingSchedulerDeps(day0: day0, days: 1, maxDays: 1);
    await deps.build().synchronize(
      PrayerFeaturePreferences(
        enabled: true,
        minutes: 10,
        overrides: {
          for (final prayer in PrayerId.values)
            prayer: const PrayerOverride(enabled: false),
        },
      ),
    );

    expect(deps.scheduledIds, isEmpty);
    expect(deps.cancelledIds, isNotEmpty);
  });

  test('prunes ids beyond the scheduling window after building', () async {
    final deps = _RecordingSchedulerDeps(day0: day0, days: 1, maxDays: 2);
    await deps.build().synchronize(
      PrayerFeaturePreferences(enabled: true, minutes: 10),
    );

    // يوم واحد مخطط (21100-21104)؛ معرفات اليوم الثاني خارج النافذة
    // تُقلَّم بعد البناء (21110-21114).
    expect(deps.scheduledIds, hasLength(5));
    expect(deps.cancelledIds.toSet(), const {
      21110,
      21111,
      21112,
      21113,
      21114,
    });
  });

  test('prune cancels only out-of-plan ids actually pending', () async {
    // بقراءة المؤجلات: يُلغى فقط ما هو مؤجل فعلاً خارج الخطة.
    final deps = _RecordingSchedulerDeps(
      day0: day0,
      days: 1,
      maxDays: 2,
      pendingIds: () async => const {21112},
    );
    await deps.build().synchronize(
      PrayerFeaturePreferences(enabled: true, minutes: 10),
    );

    expect(deps.scheduledIds, hasLength(5));
    expect(deps.cancelledIds, const [21112]);
  });

  test('reminder ids stay clear of the prayer notification blocks', () async {
    final deps = _RecordingSchedulerDeps(day0: day0, days: 1, maxDays: 1);
    await deps.build().synchronize(
      PrayerFeaturePreferences(enabled: true, minutes: 10),
    );
    for (final id in deps.scheduledIds) {
      expect(
        id < 20000 || id >= 21100,
        isTrue,
        reason: 'reminder id leaked into legacy range: $id',
      );
    }
  });
}
