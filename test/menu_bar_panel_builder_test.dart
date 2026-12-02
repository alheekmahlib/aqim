import 'dart:convert';
import 'dart:io';

import 'package:aqim/presentation/prayers/domain/menu_bar_panel_data.dart';
import 'package:aqim/presentation/prayers/prayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'prayer_dashboard/fixtures.dart';

class _Translations extends Translations {
  @override
  Map<String, Map<String, String>> get keys => {
    for (final lang in ['ar', 'en'])
      lang:
          (jsonDecode(File('assets/locales/$lang.json').readAsStringSync())
                  as Map<String, dynamic>)
              .map((key, value) => MapEntry(key, value.toString())),
  };
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() => initializeDateFormatting());

  // ‏Get.reset يمسح الترجمات أيضًا، فتُضاف قبل كل اختبار لا مرة واحدة.
  setUp(() {
    Get.addTranslations(_Translations().keys);
    Get.locale = const Locale('en');
  });
  tearDown(Get.reset);

  /// مواقيت التجهيعة (٢٦ أكتوبر): الفجر ٥، الشروق ٦، الظهر ١٢، العصر ١٥،
  /// المغرب ١٨، العشاء ٢٠؛ والعدّ يمتد إلى فجر اليوم التالي.
  MenuBarPanelData build({
    required DateTime now,
    bool withToday = true,
    String scheduledUntilIso = '',
  }) => buildMenuBarPanelData(
    today: withToday ? dashboardFixture(DateTime(2026, 10, 26)) : null,
    loading: false,
    adhanPlaying: false,
    scheduledUntilIso: scheduledUntilIso,
    now: now,
  );

  group('buildMenuBarPanelData', () {
    test('highlights the next prayer, not the last one that passed', () {
      // ١٣:٣٠: مضى الفجر والشروق والظهر — القادمة هي العصر (الرابعة).
      final data = build(now: DateTime(2026, 10, 26, 13, 30));

      expect(data.prayers.map((p) => p.name), [
        'Fajr',
        'Sunrise',
        'Dhuhr',
        'Asr',
        'Maghrib',
        'Isha',
      ]);
      expect(data.nextIndex, 3);
      expect(data.nextName, 'Asr');
      expect(data.nextTime, '3:00 PM');
      expect(data.remaining, '01:30:00');
    });

    test('before the first prayer it is next, with a countdown', () {
      final data = build(now: DateTime(2026, 10, 26, 3));

      expect(data.nextIndex, 0);
      expect(data.nextName, 'Fajr');
      expect(data.remaining, '02:00:00');
    });

    test('after the last prayer the countdown goes on to tomorrow’s Fajr', () {
      final data = build(now: DateTime(2026, 10, 26, 20, 30));

      // فجر الغد ليس من مواقيت اليوم: لا تمييز في صف اليوم.
      expect(data.nextIndex, -1);
      expect(data.nextName, 'Fajr');
      expect(data.remaining, '08:30:00');
    });

    test('reports how much of the day passed as a percent', () {
      expect(build(now: DateTime(2026, 10, 26, 3)).dayProgressText, '0%');
      expect(build(now: DateTime(2026, 10, 26, 13, 30)).dayProgressText, '50%');
      expect(
        build(now: DateTime(2026, 10, 26, 20, 30)).dayProgressText,
        '100%',
      );
    });

    test('carries the translated labels and both coverage texts', () {
      final data = build(
        now: DateTime(2026, 10, 26, 13, 30),
        scheduledUntilIso: '2026-12-14T00:00:00.000',
      );

      expect(data.nextTitle, 'Next Prayer');
      expect(data.timeLeftLabel, 'Time left');
      expect(data.todayLabel, 'Today');
      expect(data.dayProgressLabel, 'Day progress');
      expect(data.notificationsLabel, 'Notifications');
      expect(data.timesLabel, 'Prayer times');
      // صيغة التاريخ كما يخرجها intl للإنجليزية (يوم قبل الشهر).
      expect(
        data.coverageLine,
        'Notifications are scheduled until 14 Dec 2026',
      );
      expect(data.coverageUntil, 'Until 14 Dec');
      expect(data.coverageActive, isTrue);
    });

    test('says nothing is scheduled when no window is recorded', () {
      final data = build(now: DateTime(2026, 10, 26, 13, 30));

      expect(data.coverageLine, 'No prayer notifications are scheduled');
      expect(data.coverageUntil, 'No prayer notifications are scheduled');
      expect(data.coverageActive, isFalse);
    });

    test('converts digits to the current language', () {
      Get.locale = const Locale('ar');
      final data = build(now: DateTime(2026, 10, 26, 13, 30));

      expect(data.remaining, '٠١:٣٠:٠٠');
      expect(data.dayProgressText, '٥٠%');
    });

    test('without today data: an empty snapshot that keeps the labels', () {
      final data = build(now: DateTime(2026, 10, 26, 13, 30), withToday: false);

      expect(data.prayers, isEmpty);
      expect(data.nextIndex, -1);
      expect(data.dayProgressText, isEmpty);
      expect(data.locationNeeded, 'Open Aqim to set your location');
      expect(data.coverageUntil, 'No prayer notifications are scheduled');
      expect(data.coverageActive, isFalse);
      expect(data.notificationsLabel, 'Notifications');
      expect(data.openLabel, 'Open Aqim');
      expect(data.settingsLabel, 'Settings');
      expect(data.stopLabel, 'Stop');
    });
  });
}
