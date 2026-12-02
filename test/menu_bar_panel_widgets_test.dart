import 'package:aqim/presentation/prayers/domain/menu_bar_panel_data.dart';
import 'package:aqim/presentation/prayers/widgets/menu_bar/menu_bar_panel_actions.dart';
import 'package:aqim/presentation/prayers/widgets/menu_bar/menu_bar_panel_app.dart';
import 'package:aqim/presentation/prayers/widgets/menu_bar/menu_bar_panel_theme.dart';
import 'package:aqim/presentation/prayers/widgets/menu_bar/menu_bar_prayer_strip.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// ألوان ثيم الزجاج الداكن كاملة كما تصل من المحرك الرئيسي. لاحظ أن سطوعه في
/// الإعدادات «فاتح» بينما خلفيته داكنة ونصوصه فاتحة — وهذا ما يجب ألا يضيع.
const _colors = <String, int>{
  'primary': 0xFF001A23,
  'onPrimary': 0xFF000000,
  'primaryContainer': 0x66001A23,
  'onPrimaryContainer': 0xFFEFF4FE,
  'secondary': 0xFFEFF4FE,
  'onSecondary': 0xFF373737,
  'secondaryContainer': 0x661E1E1E,
  'onSecondaryContainer': 0xFFEFF4FE,
  'surface': 0xFF7A9E7E,
  'onSurface': 0xFF001A23,
  'onSurfaceVariant': 0xFFB3EFB2,
  'surfaceContainerHighest': 0xFF1E1E1E,
  'outline': 0xFF373737,
  'error': 0xFF001A23,
  'onError': 0xFF001A23,
  'inversePrimary': 0xFFEFF4FE,
};

const _ink = Color(0xFFEFF4FE);

const _glassTheme = MenuBarPanelTheme(
  brightness: Brightness.light,
  isRtl: true,
  isGlass: true,
  fontFamily: kPanelFontFamily,
  colors: _colors,
);

const _classicTheme = MenuBarPanelTheme(
  brightness: Brightness.light,
  isRtl: true,
  isGlass: false,
  fontFamily: kPanelFontFamily,
  colors: _colors,
);

const _prayers = [
  MenuBarPanelPrayer('الفجر', '٥:٢١ ص'),
  MenuBarPanelPrayer('الشروق', '٦:٥٣ ص'),
  MenuBarPanelPrayer('الظهر', '١٢:٠٩ م'),
  MenuBarPanelPrayer('العصر', '٣:٢٩ م'),
  MenuBarPanelPrayer('المغرب', '٥:٤٩ م'),
  MenuBarPanelPrayer('العشاء', '٧:١٩ م'),
];

const _data = MenuBarPanelData(
  weekday: 'الاثنين',
  gregorianDate: '٣٠ نوفمبر ٢٠٢٦',
  hijriDay: '٢٠',
  hijriMonth: 'جمادى الأولى',
  hijriYear: '١٤٤٨',
  prayers: _prayers,
  nextIndex: 3,
  nextTitle: 'الصلاة القادمة',
  nextName: 'العصر',
  nextTime: '٣:٢٩ م',
  remaining: '٠١:٢٩:١٤',
  dayProgressText: '٥٥٪',
  coverageLine: 'الإشعارات مُجدولة حتى ٨ ديسمبر ٢٠٢٦',
  coverageUntil: 'حتى ٨ ديسمبر',
  coverageActive: true,
  locationNeeded: 'افتح أقم لتحديد موقعك',
  timeLeftLabel: 'الوقت المتبقي',
  todayLabel: 'اليوم',
  dayProgressLabel: 'تقدّم اليوم',
  notificationsLabel: 'الإشعارات',
  timesLabel: 'أوقات اليوم',
  openLabel: 'فتح أقم',
  settingsLabel: 'الإعدادات',
  stopLabel: 'إيقاف',
);

MenuBarPanelData _copy({int nextIndex = 3, bool playing = false}) =>
    MenuBarPanelData(
      weekday: _data.weekday,
      gregorianDate: _data.gregorianDate,
      hijriDay: _data.hijriDay,
      hijriMonth: _data.hijriMonth,
      hijriYear: _data.hijriYear,
      prayers: _prayers,
      nextIndex: nextIndex,
      nextTitle: _data.nextTitle,
      nextName: _data.nextName,
      nextTime: _data.nextTime,
      remaining: _data.remaining,
      dayProgressText: _data.dayProgressText,
      coverageLine: _data.coverageLine,
      coverageUntil: _data.coverageUntil,
      coverageActive: _data.coverageActive,
      locationNeeded: _data.locationNeeded,
      timeLeftLabel: _data.timeLeftLabel,
      todayLabel: _data.todayLabel,
      dayProgressLabel: _data.dayProgressLabel,
      notificationsLabel: _data.notificationsLabel,
      timesLabel: _data.timesLabel,
      openLabel: _data.openLabel,
      settingsLabel: _data.settingsLabel,
      stopLabel: _data.stopLabel,
      adhanPlaying: playing,
    );

/// مقاس نافذة اللوحة: 340×440 نقطة على شاشة 2x.
Future<void> _usePanelSize(WidgetTester tester) async {
  tester.view.physicalSize = const Size(340 * 2, 440 * 2);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
}

Future<void> _loadFonts() async {
  for (final file in [
    'Cairo-Regular.ttf',
    'Cairo-Medium.ttf',
    'Cairo-SemiBold.ttf',
    'Cairo-Bold.ttf',
  ]) {
    final loader = FontLoader(kPanelFontFamily)
      ..addFont(rootBundle.load('assets/fonts/$file'));
    await loader.load();
  }
  final icons = FontLoader('MaterialIcons')
    ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
  await icons.load();
  final solar = FontLoader('packages/solar_icons/SolarIcons')
    ..addFont(rootBundle.load('packages/solar_icons/fonts/SolarIcons.ttf'));
  await solar.load();
}

Iterable<String> _highlightedNames(WidgetTester tester) => tester
    .widgetList<MenuBarPrayerCell>(find.byType(MenuBarPrayerCell))
    .where((cell) => cell.highlighted)
    .map((cell) => cell.prayer.name);

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  late List<String> nativeCalls;

  setUpAll(_loadFonts);

  setUp(() {
    nativeCalls = [];
    // قناة محرك اللوحة: نسجّل ما يصل Swift بدل محاكاته.
    binding.defaultBinaryMessenger.setMockMethodCallHandler(
      MenuBarPanelBridge.channel,
      (call) async {
        nativeCalls.add(call.method);
        return null;
      },
    );
    MenuBarPanelBridge.theme.value = _glassTheme;
    MenuBarPanelBridge.data.value = null;
  });

  testWidgets('shows every card of the panel without overflow', (tester) async {
    await _usePanelSize(tester);
    MenuBarPanelBridge.data.value = _data;

    await tester.pumpWidget(const MenuBarPanelApp());
    // الشعار يُحمَّل من الأصول.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    // البطاقة الرئيسية: الصلاة القادمة، العدّ، والتاريخان.
    expect(find.text('الصلاة القادمة'), findsOneWidget);
    expect(find.text('٠١:٢٩:١٤'), findsOneWidget);
    expect(find.text('الوقت المتبقي'), findsOneWidget);
    expect(find.text('اليوم'), findsOneWidget);
    expect(find.text('الاثنين'), findsOneWidget);
    expect(find.text('٢٠ جمادى الأولى ١٤٤٨'), findsOneWidget);
    // تقدّم اليوم.
    expect(find.text('تقدّم اليوم'), findsOneWidget);
    expect(find.text('٥٥٪'), findsOneWidget);
    // بطاقة التغطية.
    expect(find.text('الإشعارات'), findsOneWidget);
    expect(find.text('حتى ٨ ديسمبر'), findsOneWidget);
    // صف المواقيت الست.
    expect(find.text('أوقات اليوم'), findsOneWidget);
    expect(find.byType(MenuBarPrayerCell), findsNWidgets(6));
    // اسم القادمة ووقتها يظهران في البطاقة الرئيسية وفي الصف.
    expect(find.text('العصر'), findsNWidgets(2));
    expect(find.text('٣:٢٩ م'), findsNWidgets(2));
    for (final prayer in _prayers.take(3)) {
      expect(find.text(prayer.name), findsOneWidget);
      expect(find.text(prayer.time), findsOneWidget);
    }
    // الشريط السفلي.
    expect(find.text('فتح أقم'), findsOneWidget);
    expect(find.byIcon(Icons.settings_outlined), findsOneWidget);
    // بلا أذان يعمل: لا زر إيقاف.
    expect(find.byType(MenuBarStopButton), findsNothing);
    // لا استثناء تخطيط ولا غياب Overlay (تلميحات الأزرار).
    expect(tester.takeException(), isNull);
  });

  testWidgets('paints text with the theme ink, not the brightness default', (
    tester,
  ) async {
    await _usePanelSize(tester);
    MenuBarPanelBridge.data.value = _data;

    await tester.pumpWidget(const MenuBarPanelApp());

    final value = tester.widget<Text>(find.text('٥٥٪'));
    expect(value.style?.color, _ink);
    final label = tester.widget<Text>(find.text('الوقت المتبقي'));
    // العنوان خافت لكنه من الحبر الفاتح نفسه، لا أسود يختفي فوق الزجاج.
    expect(label.style?.color?.withValues(alpha: 1), _ink);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the buttons reach Swift', (tester) async {
    await _usePanelSize(tester);
    MenuBarPanelBridge.data.value = _data;

    await tester.pumpWidget(const MenuBarPanelApp());

    await tester.tap(find.text('فتح أقم'));
    await tester.pump();
    expect(nativeCalls, contains('openApp'));

    await tester.tap(find.byIcon(Icons.settings_outlined));
    await tester.pump();
    expect(nativeCalls, contains('openSettings'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('the stop button shows only while the adhan plays', (
    tester,
  ) async {
    await _usePanelSize(tester);
    MenuBarPanelBridge.data.value = _data;

    await tester.pumpWidget(const MenuBarPanelApp());
    await tester.pump();
    expect(find.byType(MenuBarStopButton), findsNothing);

    MenuBarPanelBridge.data.value = _copy(playing: true);
    await tester.pump();
    expect(find.byType(MenuBarStopButton), findsOneWidget);

    await tester.tap(find.byType(MenuBarStopButton));
    await tester.pump();
    expect(nativeCalls, contains('stopAdhan'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Escape asks Swift to hide the panel', (tester) async {
    await _usePanelSize(tester);
    MenuBarPanelBridge.data.value = _data;

    await tester.pumpWidget(const MenuBarPanelApp());
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();

    expect(nativeCalls, contains('hide'));
  });

  testWidgets('before data: a spinner, then the location hint', (tester) async {
    await _usePanelSize(tester);
    MenuBarPanelBridge.data.value = null;

    await tester.pumpWidget(const MenuBarPanelApp());

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('افتح أقم لتحديد موقعك'), findsNothing);

    MenuBarPanelBridge.data.value = const MenuBarPanelData.empty(
      nextTitle: 'الصلاة القادمة',
      coverageLine: 'لا توجد إشعارات صلاة مجدولة',
      coverageUntil: 'لا توجد إشعارات صلاة مجدولة',
      coverageActive: false,
      notificationsLabel: 'الإشعارات',
      locationNeeded: 'افتح أقم لتحديد موقعك',
      openLabel: 'فتح أقم',
      settingsLabel: 'الإعدادات',
      stopLabel: 'إيقاف',
      loading: false,
    );
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('افتح أقم لتحديد موقعك'), findsOneWidget);
    // بطاقة التغطية تبقى بلا مواقيت: تخبر أن شيئًا غير مجدول.
    expect(find.text('الإشعارات'), findsOneWidget);
    expect(find.text('لا توجد إشعارات صلاة مجدولة'), findsOneWidget);
    expect(find.text('فتح أقم'), findsOneWidget);
    expect(find.byType(MenuBarPrayerCell), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('highlights the next prayer only', (tester) async {
    await _usePanelSize(tester);
    MenuBarPanelBridge.data.value = _data;

    await tester.pumpWidget(const MenuBarPanelApp());
    expect(_highlightedNames(tester), ['العصر']);

    // بعد العشاء القادمة فجر الغد: لا تمييز في مواقيت اليوم.
    MenuBarPanelBridge.data.value = _copy(nextIndex: -1);
    await tester.pump();
    expect(_highlightedNames(tester), isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('renders with a classic theme too', (tester) async {
    await _usePanelSize(tester);
    MenuBarPanelBridge.theme.value = _classicTheme;
    MenuBarPanelBridge.data.value = _data;

    await tester.pumpWidget(const MenuBarPanelApp());

    expect(find.text('٠١:٢٩:١٤'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('long Latin text stays inside the panel', (tester) async {
    await _usePanelSize(tester);
    MenuBarPanelBridge.theme.value = const MenuBarPanelTheme(
      brightness: Brightness.light,
      isRtl: false,
      isGlass: true,
      fontFamily: kPanelFontFamily,
      colors: _colors,
    );
    MenuBarPanelBridge.data.value = const MenuBarPanelData(
      weekday: 'Wednesday',
      gregorianDate: '30 November 2026',
      hijriDay: '20',
      hijriMonth: 'Jumada al-Ula',
      hijriYear: '1448 AH',
      prayers: [
        MenuBarPanelPrayer('Fajr', '5:21 AM'),
        MenuBarPanelPrayer('Sunrise', '6:53 AM'),
        MenuBarPanelPrayer('Dhuhr', '12:09 PM'),
        MenuBarPanelPrayer('Asr', '3:29 PM'),
        MenuBarPanelPrayer('Maghrib', '5:49 PM'),
        MenuBarPanelPrayer('Isha', '7:19 PM'),
      ],
      nextIndex: 3,
      nextTitle: 'Next prayer',
      nextName: 'Afternoon (Asr)',
      nextTime: '3:29 PM',
      remaining: '01:29:14',
      dayProgressText: '55%',
      coverageLine: 'Notifications are scheduled until 14 December 2026',
      coverageUntil: 'Until 14 December',
      coverageActive: true,
      locationNeeded: 'Open Aqim to set your location',
      timeLeftLabel: 'Time remaining',
      todayLabel: 'Today',
      dayProgressLabel: 'Day progress',
      notificationsLabel: 'Notifications',
      timesLabel: "Today's prayer times",
      openLabel: 'Open Aqim',
      settingsLabel: 'Settings',
      stopLabel: 'Stop adhan',
    );

    await tester.pumpWidget(const MenuBarPanelApp());
    await tester.pump();

    expect(find.text('Open Aqim'), findsOneWidget);
    expect(find.text('01:29:14'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
