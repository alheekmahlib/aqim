import 'dart:developer';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get_storage/get_storage.dart';

import 'prayer_widget_reload.dart';
import 'widget_store.dart';

/// لون التمييز في الودجات. القيم عقد مع `WidgetAppearance.Accent` في WidgetTheme.swift.
enum WidgetAccent {
  sage(dark: Color(0xFF9CC5A1), light: Color(0xFF2F6B4F)),
  sand(dark: Color(0xFFD8C08A), light: Color(0xFF7A5A12)),
  sky(dark: Color(0xFF9DBFE0), light: Color(0xFF2D5E8E)),
  rose(dark: Color(0xFFE3A9A0), light: Color(0xFF9A3F36));

  const WidgetAccent({required this.dark, required this.light});

  final Color dark;
  final Color light;

  String get labelKey => 'widgetAccent_$name';
}

/// أرضية ودجات أندرويد. القيم عقد مع `BackgroundStyle` في WidgetSettings.kt:
/// صلبة، وزجاجية (نصف شفافة بلمعة وحافة)، وشفافة تماماً.
enum WidgetBackground {
  solid,
  glass,
  transparent;

  String get labelKey => 'widgetBackground_$name';

  /// شفافية الأرضية، كما في `BackgroundStyle.alpha`.
  double get alpha => switch (this) {
    WidgetBackground.solid => 1,
    WidgetBackground.glass => .42,
    WidgetBackground.transparent => 0,
  };
}

/// مظهر الودجات كما يختاره المستخدم. `app` يتبع مظهر التطبيق (الداكن ← داكنة،
/// وغيره ← حسب الجهاز)، وهو الافتراضي.
enum WidgetThemeMode {
  app,
  system,
  light,
  dark;

  String get labelKey => 'widgetTheme_$name';
}

/// شكل الودجات. `app` يتبع ثيم التطبيق («أندلسي» ← أندلسية، وغيره ← كلاسيكية)
/// وهو الافتراضي، فلا يتغيّر شيء لمن لم يختر الثيم الأندلسي.
enum WidgetDesign {
  app('widgetTheme_app'),
  classic('widgetDesign_classic'),
  andalus('andalusMode');

  const WidgetDesign(this.labelKey);

  final String labelKey;

  /// هل تُرسم الودجات بالشكل الأندلسي؟
  bool isAndalus({required bool appIsAndalus}) => switch (this) {
    app => appIsAndalus,
    classic => false,
    andalus => true,
  };
}

/// حجم خط الودجات في كل المنصات. القيمة حدّ أعلى: تنزل كل ودجت إلى أكبر حجم يتسع له
/// محتواها (WidgetFont.kt وWidgetFont.swift)، والحدود 0.8–1.4 عقد معهما.
enum WidgetFontSize {
  small(.9),
  normal(1),
  large(1.2),
  largest(1.4);

  const WidgetFontSize(this.scale);

  final double scale;

  String get labelKey => 'widgetFont_$name';
}

/// يحفظ اختيار «مظهر الودجات» ويكتبه في مخزن الودجت المشترك.
///
/// المفتاحان `widgetAccent` و`widgetTheme` يقرؤهما `WidgetAppearance.load` في
/// WidgetTheme.swift و`WidgetPalette` في أندرويد؛ و`widgetTheme` يقبل system | dark | light فقط.
/// `widgetDesign` (classic | andalus) لكل المنصات، بعد حلّ «مثل التطبيق».
/// `widgetFontScale` رقم نصي («1.2») لكل المنصات.
/// `widgetBackground` (solid | glass | transparent) لأندرويد وحده: iOS يتحكم في شفافية الودجت بنفسه.
class WidgetAppearanceService {
  WidgetAppearanceService._();

  static const String _accentKey = 'widgetAccent';
  static const String _themeKey = 'widgetTheme';
  static const String _storedAccent = 'WIDGET_ACCENT';
  static const String _storedThemeMode = 'WIDGET_THEME_MODE';
  static const String _backgroundKey = 'widgetBackground';
  static const String _storedClearBackground = 'WIDGET_CLEAR_BACKGROUND';
  static const String _storedBackground = 'WIDGET_BACKGROUND_STYLE';

  static const String _designKey = 'widgetDesign';
  static const String _storedDesign = 'WIDGET_DESIGN';
  static const String _fontScaleKey = 'widgetFontScale';
  static const String _storedFontSize = 'WIDGET_FONT_SIZE';

  static final GetStorage _box = GetStorage();

  static bool get isSupported => prayerWidgetsSupported;

  /// الخلفية الشفافة متاحة في أندرويد فقط.
  static bool get supportsClearBackground =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// «خلفية شفافة» القديمة (مفتاح منطقي) كانت أرضية بشفافية ٦٠٪، فتُقرأ زجاجية.
  static WidgetBackground get background {
    if (!supportsClearBackground) return WidgetBackground.solid;
    final stored = _box.read<String>(_storedBackground);
    if (stored != null) {
      return WidgetBackground.values.firstWhere(
        (b) => b.name == stored,
        orElse: () => WidgetBackground.solid,
      );
    }
    return (_box.read<bool>(_storedClearBackground) ?? false)
        ? WidgetBackground.glass
        : WidgetBackground.solid;
  }

  static WidgetAccent get accent => WidgetAccent.values.firstWhere(
    (a) => a.name == _box.read<String>(_storedAccent),
    orElse: () => WidgetAccent.sage,
  );

  static WidgetThemeMode get themeMode => WidgetThemeMode.values.firstWhere(
    (m) => m.name == _box.read<String>(_storedThemeMode),
    orElse: () => WidgetThemeMode.app,
  );

  static WidgetDesign get design => WidgetDesign.values.firstWhere(
    (d) => d.name == _box.read<String>(_storedDesign),
    orElse: () => WidgetDesign.app,
  );

  static WidgetFontSize get fontSize => WidgetFontSize.values.firstWhere(
    (f) => f.name == _box.read<String>(_storedFontSize),
    orElse: () => WidgetFontSize.normal,
  );

  /// القيمة التي تفهمها الودجت بعد حلّ «مثل التطبيق».
  static String resolvedTheme(WidgetThemeMode mode, {required bool appIsDark}) {
    switch (mode) {
      case WidgetThemeMode.app:
        return appIsDark ? 'dark' : 'system';
      case WidgetThemeMode.system:
        return 'system';
      case WidgetThemeMode.light:
        return 'light';
      case WidgetThemeMode.dark:
        return 'dark';
    }
  }

  static Future<void> setAccent(
    WidgetAccent value, {
    required bool appIsDark,
    required bool appIsAndalus,
  }) async {
    await _box.write(_storedAccent, value.name);
    await sync(appIsDark: appIsDark, appIsAndalus: appIsAndalus);
  }

  static Future<void> setThemeMode(
    WidgetThemeMode value, {
    required bool appIsDark,
    required bool appIsAndalus,
  }) async {
    await _box.write(_storedThemeMode, value.name);
    await sync(appIsDark: appIsDark, appIsAndalus: appIsAndalus);
  }

  static Future<void> setBackground(
    WidgetBackground value, {
    required bool appIsDark,
    required bool appIsAndalus,
  }) async {
    await _box.write(_storedBackground, value.name);
    await sync(appIsDark: appIsDark, appIsAndalus: appIsAndalus);
  }

  static Future<void> setFontSize(
    WidgetFontSize value, {
    required bool appIsDark,
    required bool appIsAndalus,
  }) async {
    await _box.write(_storedFontSize, value.name);
    await sync(appIsDark: appIsDark, appIsAndalus: appIsAndalus);
  }

  static Future<void> setDesign(
    WidgetDesign value, {
    required bool appIsDark,
    required bool appIsAndalus,
  }) async {
    await _box.write(_storedDesign, value.name);
    await sync(appIsDark: appIsDark, appIsAndalus: appIsAndalus);
  }

  static Future<void> _pending = Future.value();

  /// يكتب الاختيار الحالي في App Group، ولا يطلب إعادة رسم الودجت إلا إذا تغيّر شيء.
  /// يُستدعى عند تغيير مظهر التطبيق (ومنه التشغيل) وعند كل اختيار في الصفحة.
  /// الاستدعاءات متتابعة: نقرتان سريعتان لا تتداخل كتابتاهما فتبقى القيمة القديمة.
  static Future<void> sync({
    required bool appIsDark,
    required bool appIsAndalus,
  }) {
    if (!isSupported) return Future.value();
    return _pending = _pending.then(
      (_) => _write(appIsDark: appIsDark, appIsAndalus: appIsAndalus),
    );
  }

  static Future<void> _write({
    required bool appIsDark,
    required bool appIsAndalus,
  }) async {
    final theme = resolvedTheme(themeMode, appIsDark: appIsDark);
    final values = <String, String>{
      _themeKey: theme,
      _designKey: design.isAndalus(appIsAndalus: appIsAndalus)
          ? 'andalus'
          : 'classic',
      _accentKey: accent.name,
      _fontScaleKey: '${fontSize.scale}',
      if (supportsClearBackground) _backgroundKey: background.name,
    };
    try {
      await WidgetStore.prepare();
      var changed = false;
      for (final entry in values.entries) {
        if (await WidgetStore.read<String>(entry.key) == entry.value) {
          continue;
        }
        await WidgetStore.save<String>(entry.key, entry.value);
        changed = true;
      }
      if (changed) await reloadPrayerWidgets();
    } catch (e) {
      log('Widget appearance sync failed: $e', name: 'WidgetAppearance');
    }
  }
}
