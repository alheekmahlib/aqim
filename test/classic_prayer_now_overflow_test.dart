import 'dart:io';

import 'package:adhan/adhan.dart';
import 'package:aqim/core/utils/helpers/app_themes.dart';
import 'package:aqim/core/services/languages/localization_controller.dart';
import 'package:aqim/presentation/prayers/prayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:intl/date_symbol_data_local.dart';

class _TestAdhanController extends AdhanController {
  @override
  // ignore: must_call_super
  Future<void> onInit() async {}
}

/// عدّاد الشكل الكلاسيكي لا يفيض عن قوسه في أعمدة الآيباد ولا على الهاتف.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final dir = await Directory.systemTemp.createTemp('prayer_now_test');
    addTearDown(() => dir.delete(recursive: true));
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async => dir.path,
        );
    await GetStorage.init();
    await initializeDateFormatting();
    final cairo = FontLoader('cairo');
    for (final weight in ['Regular', 'Bold']) {
      cairo.addFont(rootBundle.load('assets/fonts/Cairo-$weight.ttf'));
    }
    await cairo.load();
  });

  // (الشاشة، عرض البطاقة): الآيباد عرضيًا بأعمدته وطوليًا، والهاتف.
  const cases = <(Size, double)>[
    (Size(1376, 1032), 360),
    (Size(1376, 1032), 372),
    (Size(1376, 1032), 380),
    (Size(1376, 1032), 392),
    (Size(1032, 1376), 480),
    (Size(1180, 820), 372),
    (Size(440, 956), 440),
  ];
  for (final (screen, width) in cases) {
    testWidgets('$screen بعرض $width', (tester) async {
      tester.view.physicalSize = screen;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final ctrl = _TestAdhanController();
      Get.put<AdhanController>(ctrl);
      addTearDown(Get.reset);
      Get.put(LocalizationController());
      Get.locale = const Locale('ar');
      final state = ctrl.state;
      state.params = CalculationMethod.umm_al_qura.getParameters();
      final times = PrayerTimes(
        Coordinates(21.4225, 39.8262),
        DateComponents.from(DateTime.now()),
        state.params,
      );
      state.prayerTimes = times;
      state.sunnahTimes = SunnahTimes(times);

      await tester.pumpWidget(
        ScreenUtilInit(
          designSize: const Size(360, 690),
          minTextAdapt: true,
          splitScreenMode: true,
          builder: (_, _) => GetMaterialApp(
            theme: blueTheme,
            locale: const Locale('ar'),
            home: Scaffold(
              body: SingleChildScrollView(
                child: Center(
                  child: SizedBox(width: width, child: const PrayerNowWidget()),
                ),
              ),
            ),
          ),
        ),
      );
      // قبل نهاية حركة القوس (ثانية): نهايتها تستدعي Get.forceAppUpdate.
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.byType(PrayerNowWidget), findsOneWidget);
      expect(find.byType(SlideCountdownWidget), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      // مؤقّت EventController (20 ثانية) يُستوفى قبل انتهاء الاختبار.
      await tester.pump(const Duration(seconds: 21));
    });
  }
}
