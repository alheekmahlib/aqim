import 'dart:io';

import 'package:aqim/core/services/languages/localization_controller.dart';
import 'package:aqim/core/utils/helpers/andalus_tokens.dart';
import 'package:aqim/core/utils/helpers/app_themes.dart';
import 'package:aqim/presentation/prayers/domain/dashboard_data.dart';
import 'package:aqim/presentation/prayers/domain/dashboard_layout.dart';
import 'package:aqim/presentation/prayers/prayers.dart';
import 'package:aqim/presentation/prayers/widgets/andalus/andalus_minaret.dart';
import 'package:aqim/presentation/prayers/widgets/andalus/cordoba_scene.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:intl/date_symbol_data_local.dart';

final _now = DateTime(2026, 12, 22, 16);
final _day = DateTime(2026, 12, 22);

class _Repository implements DashboardDataRepository {
  @override
  DashboardAvailability get availability => DashboardAvailability.ready;
  @override
  Stream<void> get changes => const Stream.empty();
  @override
  Future<void> updateLocation() async {}
  @override
  Future<DashboardData> load(DateTime date, DateTime now) async {
    final times = [
      for (final (i, m) in [338, 421, 740, 919, 1059, 1149, 1420, 1538].indexed)
        PrayerTimeEntry(
          index: i,
          name: 'Fajr',
          at: _day.add(Duration(minutes: m)),
        ),
    ];
    return DashboardData(
      date: date,
      location: 'مكة',
      times: times,
      liveTimes: times,
      showIqama: false,
      calendar: const CalendarData(
        year: 1448,
        month: 7,
        day: 13,
        daysToRamadan: 47,
        inRamadan: false,
      ),
      moon: LunarData(
        phase: LunarPhase.fullMoon,
        illumination: 1,
        age: 14,
        nextFullMoon: _day.add(const Duration(days: 29)),
        nextNewMoon: _day.add(const Duration(days: 15)),
      ),
    );
  }
}

class _Clock implements DashboardClock {
  @override
  DateTime now() => _now;
  @override
  Stream<DateTime> ticks(Duration interval) => const Stream.empty();
}

class _Layout implements DashboardLayoutRepository {
  _Layout(this.counter);
  final AndalusCounter counter;
  @override
  DashboardLayout load() {
    // اللوحات ظاهرة (عدا السجل، فله متحكّمه)، فتطول القائمة حتى يخرج المشهد.
    var layout = DashboardLayout.defaults();
    for (final panel in PrayerPanel.values) {
      layout = layout.toggle(panel, panel != PrayerPanel.prayerLog);
    }
    return layout;
  }

  @override
  Future<void> save(DashboardLayout layout) async {}
  @override
  AndalusCounter loadCounter() => counter;
  @override
  Future<void> saveCounter(AndalusCounter value) async {}
}

/// العودة إلى أعلى الشاشة لا تبني المشهد من جديد: بناؤه يعيد رسمه كاملًا وحركة
/// دخوله أثناء التمرير، فيتقطّع.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final storage = Directory.systemTemp.createTempSync('andalus_scroll');
  tearDownAll(() => storage.deleteSync(recursive: true));

  setUpAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async => storage.path,
        );
    await GetStorage.init();
    await initializeDateFormatting();
  });

  for (final (counter, scene) in [
    (AndalusCounter.arcade, CordobaScene),
    (AndalusCounter.minaret, CordobaMinaret),
  ]) {
    testWidgets('المشهد يبقى حيًّا بعد التمرير (${counter.name})', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      Get.locale = const Locale('ar');
      Get.put(LocalizationController());
      addTearDown(Get.reset);
      final controller = DashboardController(
        PreparePrayerDashboard(_Repository()),
        _Clock(),
      )..onInit();
      addTearDown(controller.onClose);
      final layout = DashboardLayoutController(
        CustomizeDashboard(_Layout(counter)),
      )..onInit();

      await tester.pumpWidget(
        GetMaterialApp(
          theme: andalusTheme(period: AndalusPeriod.isha),
          home: Scaffold(
            body: AndalusPrayerView(
              controller: controller,
              layoutController: layout,
              onCustomize: () {},
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1500));
      final before = tester.element(find.byType(scene));
      final position = tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position;

      position.jumpTo(1400);
      await tester.pump(const Duration(milliseconds: 300));
      // المشهد وما حوله من مساحة التحضير خارج الشاشة.
      expect(position.pixels, greaterThan(844 + 250));
      position.jumpTo(0);
      await tester.pump();

      expect(tester.element(find.byType(scene)), same(before));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }
}
