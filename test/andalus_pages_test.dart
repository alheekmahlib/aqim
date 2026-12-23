import 'dart:convert';
import 'dart:io';

import 'package:aqim/core/utils/helpers/andalus_tokens.dart';
import 'package:aqim/core/utils/helpers/app_themes.dart';
import 'package:aqim/core/widgets/andalus/andalus_ui.dart';
import 'package:aqim/presentation/about_app/about_app_text.dart';
import 'package:aqim/presentation/prayers/prayers.dart';
import 'package:aqim/presentation/ramadan/events.dart';
import 'package:aqim/presentation/teaching_prayer/teaching.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:hijri_date/hijri_date.dart';
import 'package:intl/date_symbol_data_local.dart';

class _EventController extends EventController {
  // The fake avoids initializing unrelated notification and storage services.
  @override
  // ignore: must_call_super
  void onInit() => hijriNow = HijriDate.now();
}

class _RamadanController extends RamadanController {
  @override
  // ignore: must_call_super
  void onInit() => hijriNow = HijriDate.now();
}

/// اللغة والإضاءة والعرض: أضيق هاتف وعاديّه، بالاتجاهين.
const _cases = [
  ('ar', false, 390.0),
  ('ar', true, 320.0),
  ('en', false, 320.0),
  ('en', true, 390.0),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final storage = Directory.systemTemp.createTempSync('andalus_pages');
  tearDownAll(() => storage.deleteSync(recursive: true));

  setUpAll(() async {
    await initializeDateFormatting();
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
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async => storage.path,
        );
    await GetStorage.init();
  });

  tearDown(Get.reset);

  Future<void> show(
    WidgetTester tester,
    Widget child, {
    String lang = 'ar',
    bool dark = false,
    double width = 390,
    ThemeData? theme,
  }) async {
    Get.locale = Locale(lang);
    tester.view.physicalSize = Size(width, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      GetMaterialApp(
        locale: Locale(lang),
        theme:
            theme ??
            andalusTheme(
              lighting: dark ? AndalusLighting.dark : AndalusLighting.light,
            ),
        home: Directionality(
          textDirection: lang == 'en' ? TextDirection.ltr : TextDirection.rtl,
          child: Scaffold(body: child),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 600));
  }

  // التحميل من الأصول يحتاج وقتًا حقيقيًا، وما خُزّن في اختبار سابق لا يكتمل هنا.
  Future<void> loadTopics(WidgetTester tester) async {
    rootBundle.clear();
    await tester.runAsync(() async {
      final ctrl = TeachingPrayerController.instance;
      for (var i = 0; i < 100 && ctrl.isLoading.value; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    });
    expect(TeachingPrayerController.instance.sections, isNotEmpty);
  }

  for (final (lang, dark, width) in _cases) {
    final name = '($lang، ${dark ? 'داكن' : 'فاتح'}، $width)';

    testWidgets('المكونات المشتركة بلا فيض $name', (tester) async {
      const long = 'نص طويل جدًا ليختبر الالتفاف في الشاشات الضيقة بلا فيض';
      await show(
        tester,
        SingleChildScrollView(
          child: Column(
            children: [
              AndalusPageHeader(title: long, onBack: () {}),
              const AndalusSectionTitle(long),
              AndalusRow(
                title: long,
                subtitle: long,
                leading: const AndalusArchIcon(icon: Icons.settings),
                onTap: () {},
              ),
              AndalusRow(title: long, selected: true, onTap: () {}),
              AndalusSegments<int>(
                values: const [0, 1, 2],
                selected: 1,
                label: (i) => const ['تتبع الوقت', 'فاتح', 'داكن'][i],
                onChanged: (_) {},
              ),
              AndalusButton(label: long, icon: Icons.send, onPressed: () {}),
              AndalusButton(label: long, secondary: true, onPressed: () {}),
              const AndalusRing(size: 200, progress: .4),
              const AndalusCard(title: long, child: Text(long)),
            ],
          ),
        ),
        lang: lang,
        dark: dark,
        width: width,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('تعليم الصلاة $name', (tester) async {
      Get.put<EventController>(_EventController());
      await loadTopics(tester);
      await show(
        tester,
        const TeachingPrayerScreen(),
        lang: lang,
        dark: dark,
        width: width,
      );
      expect(find.byType(AndalusCard), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('رمضان $name', (tester) async {
      Get.put<EventController>(_EventController());
      final ctrl = Get.put<RamadanController>(_RamadanController());
      final day = QadaDay(day: 1, month: 9, year: ctrl.hijriNow.hYear);
      ctrl.missedDays.add(day);
      await show(tester, RamadanScreen(), lang: lang, dark: dark, width: width);
      expect(tester.takeException(), isNull);

      ctrl.fastedDays.add(day);
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull);
    });

    testWidgets('أوقات النهي وعن التطبيق $name', (tester) async {
      for (var i = 0; i < 3; i++) {
        await show(
          tester,
          SingleChildScrollView(
            child: Builder(
              builder: (context) =>
                  const ProhibitionWidget().prohibitionDetails(context, i),
            ),
          ),
          lang: lang,
          dark: dark,
          width: width,
        );
        expect(find.byType(AndalusCard), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
      await show(
        tester,
        const SingleChildScrollView(child: AboutAppText()),
        lang: lang,
        dark: dark,
        width: width,
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('الثيمات الأخرى لا تتلقى مكونات الأندلس', (tester) async {
    for (final theme in [blueTheme, darkTheme]) {
      Get.put<EventController>(_EventController());
      await loadTopics(tester);
      await show(tester, const TeachingPrayerScreen(), theme: theme);
      expect(find.byType(AndalusCard), findsNothing);
      await show(
        tester,
        SingleChildScrollView(
          child: Builder(
            builder: (context) {
              final surface = Theme.of(context).colorScheme.surface;
              expect(context.isAndalus, isFalse);
              expect(context.panelColor(.2), surface.withValues(alpha: .2));
              expect(context.panelLine(.7), surface.withValues(alpha: .7));
              return const ProhibitionWidget().prohibitionDetails(context, 0);
            },
          ),
        ),
        theme: theme,
      );
      expect(find.byType(AndalusCard), findsNothing);
      expect(tester.takeException(), isNull);
      Get.reset();
    }
  });

  testWidgets('الصف المختار والمقاطع تستجيب للضغط', (tester) async {
    var taps = 0;
    int? picked;
    await show(
      tester,
      Column(
        children: [
          AndalusRow(title: 'صف', selected: true, onTap: () => taps++),
          AndalusSegments<int>(
            values: const [0, 1],
            selected: 0,
            label: (i) => 'خيار $i',
            onChanged: (i) => picked = i,
          ),
        ],
      ),
    );
    await tester.tap(find.text('صف'));
    await tester.tap(find.text('خيار 1'));
    expect(taps, 1);
    expect(picked, 1);
    final chevron = tester.widget<Icon>(
      find.byIcon(Icons.chevron_right_rounded),
    );
    expect(chevron.color, AndalusPalette.onCoral);
  });
}
