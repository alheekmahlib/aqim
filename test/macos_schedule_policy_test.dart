import 'dart:io';

import 'package:aqim/presentation/prayers/domain/macos_schedule_policy.dart';
import 'package:aqim/presentation/prayers/prayers.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:intl/date_symbol_data_local.dart';

/// نسخة اختبارية تخطّي دورة حياة AdhanController الثقيلة (مؤقتات/موقع).
class _TestAdhanController extends AdhanController {
  // التجاوز مقصود: يقرأ اختبار الأفق الحالة فقط.
  @override
  // ignore: must_call_super
  Future<void> onInit() async {}
}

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

  // الأفق يُقرأ من التخزين، فلا يُختبر إلا على مضيف macOS.
  group('macOsFastingHorizonDays', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    late Directory tempDir;

    setUpAll(() async {
      tempDir = await Directory.systemTemp.createTemp('macos_horizon');
      // مسار مؤقت لمزوّد المسار؛ يبقى حتى نهاية الملف كي لا يفشل flush المؤجل.
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel('plugins.flutter.io/path_provider'),
            (MethodCall call) async => tempDir.path,
          );
      await GetStorage.init();
      await GetStorage.init('AdhanSounds');
    });

    tearDownAll(() async {
      await Future<void>.delayed(const Duration(milliseconds: 700));
      try {
        await tempDir.delete(recursive: true);
      } catch (_) {}
    });

    setUp(() async {
      await GetStorage('AdhanSounds').erase();
      await GetStorage().erase();
      Get.put<AdhanController>(_TestAdhanController(), permanent: true);
    });

    tearDown(Get.reset);

    Future<void> enableAllAdhans() async {
      final adhan = GetStorage('AdhanSounds');
      for (final name in ['Fajr', 'Dhuhr', 'Asr', 'Maghrib', 'Isha']) {
        await adhan.write('scheduledAdhan_$name', 'sound');
      }
    }

    test('gives the five adhans the full 18-day horizon', () async {
      await enableAllAdhans();

      expect(macOsFastingHorizonDays(), 18);
    });

    test('shrinks to 9 days when iqama joins', () async {
      await enableAllAdhans();
      // الأفق يقرأ حالة المتحكم التي تُملأ من التخزين عند الإقلاع.
      Get.find<AdhanController>().state.iqamaNotificationsEnabled.value = true;

      expect(macOsFastingHorizonDays(), 9);
    });

    test('falls back to the minimum horizon when nothing is enabled', () {
      expect(macOsFastingHorizonDays(), MacOSSchedulePolicy.minHorizonDays);
    });
  }, skip: !Platform.isMacOS);
}
