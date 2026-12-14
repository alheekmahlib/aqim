import 'dart:convert';
import 'dart:io';

import 'package:aqim/core/utils/helpers/app_themes.dart';
import 'package:aqim/presentation/prayers/domain/dashboard_layout.dart';
import 'package:aqim/presentation/prayers/prayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:intl/date_symbol_data_local.dart';

/// البطاقات المعاد تصميمها والجديدة تُرسم ببيانات المعاينة بلا استثناء ولا فيض،
/// في الوضعين وبعرض هاتف، بالعربية من اليمين إلى اليسار.
void main() {
  setUpAll(() async {
    await initializeDateFormatting();
    // نصوص عربية حقيقية: طولها هو ما يكشف الفيض، لا أسماء المفاتيح.
    final ar =
        (jsonDecode(File('assets/locales/ar.json').readAsStringSync())
                as Map<String, dynamic>)
            .map((k, v) => MapEntry(k, '$v'));
    Get.addTranslations({'ar': ar});
    Get.locale = const Locale('ar');
  });

  const panels = [
    PrayerPanel.verticalTimes,
    PrayerPanel.verticalTimeline,
    PrayerPanel.calendar,
    PrayerPanel.nightThirds,
    PrayerPanel.compactNow,
    PrayerPanel.prayerLog,
  ];

  for (final brightness in Brightness.values) {
    for (final panel in panels) {
      testWidgets('${panel.id} يُرسم دون أخطاء (${brightness.name})', (
        tester,
      ) async {
        tester.view.physicalSize = const Size(390, 2400);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final data = DashboardPreviewData.localized();
        await tester.pumpWidget(
          MaterialApp(
            theme: brightness == Brightness.dark ? darkTheme : blueTheme,
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: Scaffold(
                body: SingleChildScrollView(
                  child: dashboardRegistry[panel]!.previewBuilder(data),
                ),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 2500));
        expect(tester.takeException(), isNull);
      });
    }
  }
}
