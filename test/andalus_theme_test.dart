import 'dart:convert';
import 'dart:io';

import 'package:aqim/core/utils/constants/shared_preferences_constants.dart';
import 'package:aqim/core/utils/helpers/andalus_tokens.dart';
import 'package:aqim/core/utils/helpers/app_themes.dart';
import 'package:aqim/presentation/controllers/theme_controller.dart';
import 'package:aqim/presentation/prayers/domain/dashboard_data.dart';
import 'package:aqim/presentation/prayers/domain/dashboard_layout.dart';
import 'package:aqim/presentation/prayers/domain/prayer_log.dart';
import 'package:aqim/presentation/prayers/prayers.dart';
import 'package:aqim/presentation/prayers/widgets/andalus/andalus_minaret.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:intl/date_symbol_data_local.dart';

const _names = ['Fajr', 'Sunrise', 'Dhuhr', 'Asr', 'Maghrib', 'Isha', 'M', 'L'];

/// مواقيت يوم كامل بالدقائق من منتصف الليل.
List<PrayerTimeEntry> _day(DateTime day) => [
  for (final (i, m) in [338, 421, 740, 919, 1059, 1149, 1420, 1538].indexed)
    PrayerTimeEntry(
      index: i,
      name: _names[i],
      at: day.add(Duration(minutes: m)),
    ),
];

class _MemoryLayout implements DashboardLayoutRepository {
  DashboardLayout stored = DashboardLayout.defaults();
  @override
  DashboardLayout load() => stored;
  @override
  Future<void> save(DashboardLayout layout) async => stored = layout;
  AndalusCounter counter = AndalusCounter.arcade;
  @override
  AndalusCounter loadCounter() => counter;
  @override
  Future<void> saveCounter(AndalusCounter value) async => counter = value;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // مجلد خاص: ملفات الاختبار الأخرى تعمل بالتوازي على التخزين نفسه.
  final storage = Directory.systemTemp.createTempSync('andalus_theme');
  tearDownAll(() => storage.deleteSync(recursive: true));

  setUpAll(() async {
    await initializeDateFormatting();
    // خط التطبيق الحقيقي: عرض خط الاختبار الافتراضي لا يمثل النص المعروض.
    final cairo = FontLoader('cairo');
    for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
      cairo.addFont(rootBundle.load('assets/fonts/Cairo-$weight.ttf'));
    }
    await cairo.load();
    for (final code in ['ar', 'en']) {
      Get.addTranslations({
        code:
            (jsonDecode(File('assets/locales/$code.json').readAsStringSync())
                    as Map<String, dynamic>)
                .map((k, v) => MapEntry(k, '$v')),
      });
    }
  });

  setUp(() {
    Get.locale = const Locale('ar');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async => storage.path,
        );
  });

  group('الثيم والإضاءة', () {
    late ThemeController ctrl;

    // المتحكم يُبنى مباشرة: تغيير الثيم العام يحتاج تطبيقًا مرسخًا.
    Future<void> build({AppTheme theme = AppTheme.andalus}) async {
      await GetStorage.init();
      await GetStorage().write(SET_THEME, theme.toString());
      ctrl = ThemeController();
      await ctrl.loadThemePreference();
    }

    test('يُستعاد الثيم المحفوظ برموزه', () async {
      await build();
      expect(ctrl.initialTheme, AppTheme.andalus);
      ctrl.checkTheme();
      expect(ctrl.initialThemeData!.extension<AndalusTokens>(), isNotNull);
    });

    test('الثيمات الأخرى بلا رموزه', () {
      for (final theme in [blueTheme, darkTheme, liquidGlassTheme]) {
        expect(theme.extension<AndalusTokens>(), isNull);
      }
    });

    test('سطوع الثيم يتبع الإضاءة', () {
      expect(andalusTheme().brightness, Brightness.light);
      expect(
        andalusTheme(period: AndalusPeriod.isha).brightness,
        Brightness.dark,
      );
    });

    test('ألوان الشاشة حسب الإضاءة والفترة', () {
      AndalusPalette of(AndalusLighting l, AndalusPeriod p) =>
          AndalusTokens(lighting: l).paletteFor(p);
      for (final p in AndalusPeriod.values) {
        expect(of(AndalusLighting.time, p), AndalusPalette.byPeriod[p]);
        expect(of(AndalusLighting.light, p).isDark, isFalse);
        expect(of(AndalusLighting.dark, p).isDark, isTrue);
      }
    });

    testWidgets('الاختيار والإضاءة والفترة تغيّر الثيم المعروض وتُحفظ', (
      tester,
    ) async {
      await tester.runAsync(() => build(theme: AppTheme.blue));
      // changeTheme يترك الثيم في متحكم GetX العام فيغلب ثيم الاختبارات التالية.
      addTearDown(() {
        Get.rootController.theme = null;
        Get.rootController.darkTheme = null;
      });
      Get.put(ctrl);
      await tester.pumpWidget(
        GetBuilder<ThemeController>(
          builder: (c) =>
              GetMaterialApp(theme: c.currentThemeData, home: const SizedBox()),
        ),
      );
      // onInit غير متزامن ويعيد الثيم المحفوظ؛ ننتظره قبل التبديل.
      await tester.pump(const Duration(milliseconds: 300));
      Future<void> settle() async {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump(const Duration(milliseconds: 300));
      }

      await ctrl.setTheme(AppTheme.andalus);
      await settle();
      expect(ctrl.isAndalus, isTrue);
      ctrl.setAndalusPeriod(AndalusPeriod.maghrib);
      await settle();
      expect(ctrl.isDarkMode, isFalse);
      ctrl.setAndalusPeriod(AndalusPeriod.isha);
      await settle();
      expect(ctrl.isDarkMode, isTrue);
      expect(ctrl.currentThemeData.brightness, Brightness.dark);
      ctrl.setAndalusLighting(AndalusLighting.light);
      await settle();
      expect(ctrl.isDarkMode, isFalse);
      expect(GetStorage().read(ANDALUS_LIGHTING), 'light');

      // العودة إلى ثيم سابق لا تتأثر بالإضاءة.
      ctrl.setAndalusLighting(AndalusLighting.dark);
      await ctrl.setTheme(AppTheme.blue);
      await settle();
      expect(ctrl.isDarkMode, isFalse);
      expect(ctrl.currentThemeData, blueTheme);
      Get.delete<ThemeController>(force: true);
    });
  });

  group('الفترة الجارية', () {
    final day = DateTime(2026, 12, 22);
    final entries = [
      ..._day(day.subtract(const Duration(days: 1))),
      ..._day(day),
      ..._day(day.add(const Duration(days: 1))),
    ];
    PrayerCountdown at(int minutes) => PreparePrayerDashboard.period(
      entries,
      day.add(Duration(minutes: minutes)),
    )!;

    test('الشروق فترة مستقلة', () {
      expect(at(400).next.name, 'Sunrise');
      expect(at(500).previous.name, 'Sunrise');
      expect(at(500).next.name, 'Dhuhr');
      // والعدّاد المعتاد يبقى على حاله: الشروق وقت لا صلاة.
      final usual = PreparePrayerDashboard.countdown(
        entries,
        day.add(const Duration(minutes: 500)),
      )!;
      expect(usual.previous.name, 'Fajr');
    });

    test('العشاء تمتد إلى فجر الغد ولا تقطعها أوقات الليل', () {
      expect(at(1430).previous.name, 'Isha');
      expect(at(1430).next.name, 'Fajr');
      expect(at(60).previous.name, 'Isha');
    });

    test('المتبقي يُقرَّب إلى أعلى', () {
      expect(
        AndalusSceneHero.clock(
          const Duration(hours: 1, minutes: 23, seconds: 1),
        ),
        '١:٢٤',
      );
      expect(AndalusSceneHero.clock(const Duration(seconds: 20)), '٠:٠١');
      expect(AndalusSceneHero.clock(Duration.zero), '٠:٠٠');
    });
  });

  group('ترتيب اللوحات', () {
    const pinned = PrayerPanel.inAndalusScene;

    test('المثبتة تبقى في مواضعها المحفوظة والبقية تُرتَّب', () {
      final before = DashboardLayout.defaults();
      final free = before.without(pinned).map((p) => p.panel).toList();
      final after = before.reorderExcept(pinned, 5, 0);
      for (final p in pinned) {
        int at(DashboardLayout l) => l.panels.indexWhere((x) => x.panel == p);
        expect(at(after), at(before));
      }
      expect(after.without(pinned).map((p) => p.panel), [
        free[5],
        ...free.take(5),
        ...free.skip(6),
      ]);
      expect(after.panels.toSet().length, PrayerPanel.values.length);
    });

    test('بلا مثبتات يطابق الترتيب المعتاد', () {
      final l = DashboardLayout.defaults();
      List<PrayerPanel> ids(DashboardLayout x) =>
          x.panels.map((p) => p.panel).toList();
      expect(ids(l.reorderExcept(const {}, 2, 7)), ids(l.reorder(2, 7)));
    });

    test('فهرس خارج المدى لا يغيّر شيئًا', () {
      final l = DashboardLayout.defaults();
      expect(
        l.reorderExcept(pinned, -1, 2).panels.map((p) => p.panel),
        l.panels.map((p) => p.panel),
      );
    });
  });

  Widget host(Widget child, {bool dark = false, bool ltr = false}) =>
      GetMaterialApp(
        locale: Get.locale,
        theme: andalusTheme(
          period: dark ? AndalusPeriod.isha : AndalusPeriod.asr,
        ),
        home: Directionality(
          textDirection: ltr ? TextDirection.ltr : TextDirection.rtl,
          child: Scaffold(body: child),
        ),
      );

  void screen(WidgetTester tester, Size size) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  test('كل لوحة لها عرض أندلسي، ولوحات المشهد وحدها بلا بطاقة', () {
    expect(andalusRegistry.keys.toSet(), PrayerPanel.values.toSet());
    for (final panel in PrayerPanel.values) {
      expect(
        andalusRegistry[panel]!.builder == null,
        PrayerPanel.inAndalusScene.contains(panel),
        reason: panel.id,
      );
    }
  });

  for (final (lang, dark, width) in [
    ('ar', false, 390.0),
    ('ar', true, 320.0),
    ('en', false, 320.0),
  ]) {
    for (final panel in PrayerPanel.values) {
      testWidgets('${panel.id} يُرسم بلا فيض ($lang، $width)', (tester) async {
        Get.locale = Locale(lang);
        screen(tester, Size(width, 1400));
        await tester.pumpWidget(
          host(
            SingleChildScrollView(
              child: andalusRegistry[panel]!.previewBuilder(
                DashboardPreviewData.localized(),
              ),
            ),
            dark: dark,
            ltr: lang == 'en',
          ),
        );
        await tester.pump(const Duration(milliseconds: 1500));
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('المشهد يتكيّف مع الهاتف الصغير والعادي والعرض الكبير', (
    tester,
  ) async {
    final now = DateTime(2026, 12, 22, 16);
    final day = DateTime(2026, 12, 22);
    final period = PreparePrayerDashboard.period(_day(day), now)!;
    for (final (size, inset) in [
      (const Size(320, 568), 20.0),
      (const Size(390, 844), 47.0),
      (const Size(560, 1000), 0.0),
    ]) {
      screen(tester, size);
      await tester.pumpWidget(
        host(
          AndalusSceneHero(
            data: DashboardPreviewData.localized().card,
            period: period,
            height: size.height - 78,
            topInset: inset,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 1500));
      expect(tester.takeException(), isNull, reason: '$size');
      expect(find.byType(AndalusTimer), findsOneWidget);
      // العدّاد كاملًا داخل الشاشة.
      expect(
        tester.getRect(find.byType(AndalusTimer)).right,
        lessThanOrEqualTo(size.width),
      );
    }
  });

  for (final lang in ['ar', 'en']) {
    testWidgets('المنارة تتّسع في كل المقاسات ($lang)', (tester) async {
      Get.locale = Locale(lang);
      final day = DateTime(2026, 12, 22);
      final period = PreparePrayerDashboard.period(
        _day(day),
        day.add(const Duration(hours: 16)),
      )!;
      for (final (size, inset, showTimes) in [
        (const Size(320, 568), 20.0, true),
        (const Size(390, 844), 47.0, true),
        (const Size(390, 844), 47.0, false),
        (const Size(700, 1000), 0.0, true),
      ]) {
        screen(tester, size);
        await tester.pumpWidget(
          host(
            AndalusMinaretHero(
              data: DashboardPreviewData.localized().card,
              period: period,
              height: size.height - 78,
              topInset: inset,
              showTimes: showTimes,
            ),
            ltr: lang == 'en',
          ),
        );
        await tester.pump(const Duration(milliseconds: 1500));
        expect(tester.takeException(), isNull, reason: '$size');
        final scene = tester.widget<CordobaMinaret>(
          find.byType(CordobaMinaret),
        );
        final reach = CordobaMinaret.towerHalfWidth * scene.scale;
        // رأس المنارة تحت أزرار الشاشة، وجسمها داخل العرض.
        expect(
          scene.ground - CordobaMinaret.towerHeight * scene.scale,
          greaterThanOrEqualTo(inset + 56),
        );
        expect(scene.towerCenter - reach, greaterThanOrEqualTo(0));
        // الأرقام لا تركب المنارة.
        final clock = tester.getRect(find.byType(AndalusTimer));
        final tower = scene.towerCenter + reach;
        lang == 'en'
            ? expect(clock.right, lessThanOrEqualTo(size.width - tower))
            : expect(clock.left, greaterThanOrEqualTo(tower));
        expect(
          find.byType(AndalusTimesStrip),
          showTimes ? findsOneWidget : findsNothing,
        );
        if (showTimes) {
          expect(
            tester.getRect(find.byType(AndalusTimesStrip)).top,
            greaterThanOrEqualTo(scene.ground),
          );
        }
      }
    });
  }

  testWidgets('المتبقي تايمر ينقص كل ثانية بلا اهتزاز', (tester) async {
    screen(tester, const Size(390, 844));
    final now = DateTime(2026, 12, 22, 16);
    final tick = now.obs;
    final period = PreparePrayerDashboard.period(
      _day(DateTime(2026, 12, 22)),
      now,
    )!;
    await tester.pumpWidget(
      host(
        Center(
          child: AndalusTimer(period: period, tick: tick, fontSize: 60),
        ),
      ),
    );
    String shown() => tester
        .widgetList<Text>(
          find.descendant(
            of: find.byType(AndalusTimer),
            matching: find.byType(Text),
          ),
        )
        .map((t) => t.data)
        .join();
    // المغرب ١٧:٣٩.
    expect(shown(), '٠١:٣٩:٠٠');
    final before = tester.getRect(find.byType(AndalusTimer));
    tick.value = now.add(const Duration(seconds: 1));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(shown(), '٠١:٣٨:٥٩');
    expect(tester.getRect(find.byType(AndalusTimer)), before);
    tick.value = now.add(const Duration(hours: 3));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(shown(), '٠٠:٠٠:٠٠');
    expect(tester.takeException(), isNull);
  });

  testWidgets('بعد منتصف الليل تُميَّز العشاء والتالية الفجر', (tester) async {
    screen(tester, const Size(390, 844));
    final day = DateTime(2026, 12, 22);
    final period = PreparePrayerDashboard.period([
      ..._day(day.subtract(const Duration(days: 1))),
      ..._day(day),
    ], day.add(const Duration(hours: 1)))!;
    await tester.pumpWidget(
      host(
        AndalusTimesStrip(
          data: DashboardPreviewData.localized().card,
          currentIndex: period.previous.index,
        ),
        dark: true,
      ),
    );
    final palette = AndalusPalette.byPeriod[AndalusPeriod.isha]!;
    Color? of(String name) => tester.widget<Text>(find.text(name)).style?.color;
    expect(of('العشاء'), palette.accent);
    expect(of('الفجر'), palette.ink);
    expect(of('الظهر'), palette.muted);
  });

  testWidgets('في العمود الطويل تبقى المواقيت فوق شريط التنقل', (tester) async {
    screen(tester, const Size(367, 1194));
    await tester.pumpWidget(
      host(
        AndalusSceneHero(
          data: DashboardPreviewData.localized().card,
          period: null,
          height: 1194,
          topInset: 24,
          bottomInset: 98,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 1500));
    expect(tester.takeException(), isNull);
    expect(
      tester.getRect(find.byType(AndalusTimesStrip)).bottom,
      lessThanOrEqualTo(1194 - 98),
    );
  });

  testWidgets('السحب الأفقي يحرّك المشهد ثم يعود بلا خطأ', (tester) async {
    screen(tester, const Size(390, 844));
    await tester.pumpWidget(
      host(
        AndalusSceneHero(
          data: DashboardPreviewData.localized().card,
          period: null,
          height: 766,
          topInset: 47,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 1500));
    await tester.drag(find.byType(AndalusSceneHero), const Offset(300, 0));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('نافذة التخصيص تثبّت لوحات المشهد وتبدّل الإظهار', (
    tester,
  ) async {
    screen(tester, const Size(390, 1600));
    final repository = _MemoryLayout();
    final controller = DashboardLayoutController(
      CustomizeDashboard(repository),
    );
    await tester.pumpWidget(
      host(DashboardCustomizationSheet(controller: controller)),
    );
    // الشبكة تُظهر عناصرها على أكثر من إطار.
    for (var i = 0; i < 16; i++) {
      await tester.pump(const Duration(milliseconds: 400));
    }
    expect(tester.takeException(), isNull);
    expect(find.text('andalusPinned'.tr), findsNWidgets(3));
    await controller.toggle(PrayerPanel.moon, true);
    await tester.pump(const Duration(milliseconds: 500));
    expect(
      repository.stored.panels
          .firstWhere((p) => p.panel == PrayerPanel.moon)
          .visible,
      isTrue,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('شكل العدّاد يُختار من نافذة التخصيص ويُحفظ', (tester) async {
    screen(tester, const Size(390, 1600));
    final repository = _MemoryLayout();
    final controller = DashboardLayoutController(
      CustomizeDashboard(repository),
    );
    await tester.pumpWidget(
      host(DashboardCustomizationSheet(controller: controller)),
    );
    for (var i = 0; i < 16; i++) {
      await tester.pump(const Duration(milliseconds: 400));
    }
    // المصغّرة وحدها ترسم المنارة قبل الاختيار، ثم معها بطاقة العدّاد.
    expect(find.byType(CordobaMinaret), findsOneWidget);
    await tester.tap(find.text('andalusCounter_minaret'.tr));
    await tester.pump(const Duration(milliseconds: 500));
    expect(controller.andalusCounter.value, AndalusCounter.minaret);
    expect(repository.counter, AndalusCounter.minaret);
    expect(find.byType(CordobaMinaret), findsNWidgets(2));
    expect(tester.takeException(), isNull);

    controller.reset();
    await tester.pump(const Duration(milliseconds: 500));
    expect(repository.counter, AndalusCounter.arcade);
    expect(tester.takeException(), isNull);
  });

  testWidgets('تسجيل الصلاة يعمل لما دخل وقته فقط', (tester) async {
    screen(tester, const Size(390, 844));
    final taps = <int>[];
    final data = DashboardPreviewData.localized();
    await tester.pumpWidget(
      host(
        AndalusPrayerLogCard(
          data: data.card,
          log: PrayerLog(),
          onToggle: (_, i) => taps.add(i),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('العصر'));
    await tester.tap(find.text('العشاء'));
    expect(taps, [2]);
  });
}
