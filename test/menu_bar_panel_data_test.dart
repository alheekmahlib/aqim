import 'package:aqim/core/utils/helpers/andalus_tokens.dart';
import 'package:aqim/core/utils/helpers/app_themes.dart';
import 'package:aqim/core/utils/helpers/glass_tokens.dart';
import 'package:aqim/presentation/prayers/domain/menu_bar_panel_data.dart';
import 'package:aqim/presentation/prayers/widgets/menu_bar/menu_bar_panel_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _data = MenuBarPanelData(
  weekday: 'الاثنين',
  gregorianDate: '30 نوفمبر 2026',
  hijriDay: '20',
  hijriMonth: 'جمادى الأولى',
  hijriYear: '1448',
  prayers: [
    MenuBarPanelPrayer('الفجر', '5:21 ص'),
    MenuBarPanelPrayer('الشروق', '6:53 ص'),
  ],
  nextIndex: 1,
  nextTitle: 'الصلاة القادمة',
  nextName: 'الشروق',
  nextTime: '6:53 ص',
  remaining: '01:29:14',
  dayProgressText: '17%',
  coverageLine: 'الإشعارات مُجدولة حتى 8 ديسمبر',
  coverageUntil: 'حتى 8 ديسمبر',
  coverageActive: true,
  locationNeeded: 'افتح أقم لتحديد موقعك',
  timeLeftLabel: 'الوقت المتبقي',
  todayLabel: 'اليوم',
  dayProgressLabel: 'تقدّم اليوم',
  notificationsLabel: 'الإشعارات',
  timesLabel: 'أوقات الصلاة',
  openLabel: 'فتح أقم',
  settingsLabel: 'الإعدادات',
  stopLabel: 'إيقاف',
  adhanPlaying: true,
);

void main() {
  group('MenuBarPanelData', () {
    test('survives the trip to the panel engine as JSON', () {
      // القناة تعطي Map<Object?, Object?> كما تُفك من Swift.
      final restored = MenuBarPanelData.fromMap(_data.toMap());

      expect(restored.toMap(), _data.toMap());
      expect(restored.prayers.map((p) => p.name), ['الفجر', 'الشروق']);
      expect(restored.adhanPlaying, isTrue);
      expect(restored.loading, isFalse);
    });

    test('keeps the next prayer position and the card texts', () {
      final restored = MenuBarPanelData.fromMap(_data.toMap());

      expect(restored.nextIndex, 1);
      expect(restored.nextName, 'الشروق');
      expect(restored.nextTime, '6:53 ص');
      expect(restored.dayProgressText, '17%');
      expect(restored.coverageUntil, 'حتى 8 ديسمبر');
      expect(restored.coverageActive, isTrue);
      expect(restored.timeLeftLabel, 'الوقت المتبقي');
      expect(restored.todayLabel, 'اليوم');
      expect(restored.dayProgressLabel, 'تقدّم اليوم');
      expect(restored.notificationsLabel, 'الإشعارات');
      expect(restored.timesLabel, 'أوقات الصلاة');
    });

    test('an empty snapshot keeps the labels and says it is loading', () {
      const empty = MenuBarPanelData.empty(
        nextTitle: 'الصلاة القادمة',
        coverageLine: 'لا توجد إشعارات',
        coverageUntil: 'لا توجد إشعارات',
        coverageActive: false,
        notificationsLabel: 'الإشعارات',
        locationNeeded: 'افتح أقم لتحديد موقعك',
        openLabel: 'فتح أقم',
        settingsLabel: 'الإعدادات',
        stopLabel: 'إيقاف',
      );

      final restored = MenuBarPanelData.fromMap(empty.toMap());

      expect(restored.prayers, isEmpty);
      expect(restored.loading, isTrue);
      expect(restored.nextIndex, -1);
      expect(restored.dayProgressText, isEmpty);
      expect(restored.openLabel, 'فتح أقم');
      expect(restored.coverageLine, 'لا توجد إشعارات');
      // بطاقة التغطية تُعرض بلا مواقيت أيضًا.
      expect(restored.coverageUntil, 'لا توجد إشعارات');
      expect(restored.notificationsLabel, 'الإشعارات');
    });

    test('a map without optional fields falls back safely', () {
      final restored = MenuBarPanelData.fromMap(const {});

      expect(restored.loading, isFalse);
      expect(restored.adhanPlaying, isFalse);
      expect(restored.nextIndex, -1);
      expect(restored.nextName, isEmpty);
      expect(restored.dayProgressText, isEmpty);
      expect(restored.coverageActive, isFalse);
      expect(restored.openLabel, isEmpty);
    });
  });

  group('MenuBarPanelTheme', () {
    test('round-trips brightness, direction and colors', () {
      const theme = MenuBarPanelTheme(
        brightness: Brightness.light,
        isRtl: false,
        isGlass: true,
        fontFamily: 'cairo',
        colors: {'primary': 0xFF112233, 'surface': 0xFFFDFDFD},
      );

      final restored = MenuBarPanelTheme.fromMap(theme.toMap());
      final themeData = restored.toThemeData();

      expect(restored.brightness, Brightness.light);
      expect(restored.isRtl, isFalse);
      expect(restored.isGlass, isTrue);
      expect(restored.fontFamily, 'cairo');
      expect(themeData.brightness, Brightness.light);
      expect(themeData.colorScheme.primary, const Color(0xFF112233));
      expect(themeData.colorScheme.surface, const Color(0xFFFDFDFD));
      // ثيم الزجاج يرفق امتداده فتعمل خلفيته وحاوياته في محرك اللوحة.
      expect(themeData.extension<GlassTokens>(), isNotNull);
    });

    test('is extracted from the app theme', () {
      final appTheme = ThemeData.dark().copyWith(
        colorScheme: const ColorScheme.dark(primary: Color(0xFFABCDEF)),
      );

      final extracted = MenuBarPanelTheme.fromThemeData(appTheme, isRtl: true);
      final restored = MenuBarPanelTheme.fromMap(extracted.toMap());

      expect(restored.isRtl, isTrue);
      expect(restored.brightness, Brightness.dark);
      expect(
        restored.toThemeData().colorScheme.primary,
        const Color(0xFFABCDEF),
      );
      expect(restored.isGlass, isFalse);
    });

    test('carries the text ink and paints default text with it', () {
      // ثيم الزجاج: خلفية داكنة وإعدادات سطوع فاتحة — النص يجب أن يبقى فاتحًا.
      final restored = MenuBarPanelTheme.fromMap(
        MenuBarPanelTheme.fromThemeData(liquidGlassTheme, isRtl: true).toMap(),
      );
      final ink = liquidGlassTheme.colorScheme.inversePrimary;
      final themeData = restored.toThemeData();

      expect(restored.colors['inversePrimary'], ink.toARGB32());
      expect(themeData.colorScheme.inversePrimary, ink);
      expect(themeData.textTheme.bodyMedium?.color, ink);
      expect(themeData.textTheme.labelLarge?.color, ink);
    });

    test('carries the Andalus theme so the panel accents turn coral', () {
      final restored = MenuBarPanelTheme.fromMap(
        MenuBarPanelTheme.fromThemeData(andalusTheme(), isRtl: true).toMap(),
      );

      expect(restored.toThemeData().extension<AndalusTokens>(), isNotNull);
      for (final other in [blueTheme, darkTheme, liquidGlassTheme]) {
        final map = MenuBarPanelTheme.fromThemeData(other, isRtl: true).toMap();
        expect(MenuBarPanelTheme.fromMap(map).isAndalus, isFalse);
      }
    });

    test('uses the app font: the app sets no font family in its theme', () {
      final restored = MenuBarPanelTheme.fromMap(
        MenuBarPanelTheme.fromThemeData(blueTheme, isRtl: true).toMap(),
      );

      expect(restored.fontFamily, 'cairo');
      expect(restored.toThemeData().textTheme.bodyMedium?.fontFamily, 'cairo');
    });
  });
}
