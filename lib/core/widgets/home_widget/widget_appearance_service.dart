import 'dart:developer';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get_storage/get_storage.dart';
import 'package:home_widget/home_widget.dart';

import '../../utils/constants/string_constants.dart';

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

/// مظهر الودجات كما يختاره المستخدم. `app` يتبع مظهر التطبيق (الداكن ← داكنة،
/// وغيره ← حسب الجهاز)، وهو الافتراضي.
enum WidgetThemeMode {
  app,
  system,
  light,
  dark;

  String get labelKey => 'widgetTheme_$name';
}

/// يحفظ اختيار «مظهر الودجات» ويكتبه في App Group لودجت iOS.
///
/// المفتاحان `widgetAccent` و`widgetTheme` يقرؤهما `WidgetAppearance.load` في
/// WidgetTheme.swift؛ و`widgetTheme` يقبل system | dark | light فقط.
class WidgetAppearanceService {
  WidgetAppearanceService._();

  static const String _accentKey = 'widgetAccent';
  static const String _themeKey = 'widgetTheme';
  static const String _storedAccent = 'WIDGET_ACCENT';
  static const String _storedThemeMode = 'WIDGET_THEME_MODE';

  static final GetStorage _box = GetStorage();

  /// ودجت التطبيق تقرأ هذه المفاتيح على iOS فقط حتى الآن.
  static bool get isSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  static WidgetAccent get accent => WidgetAccent.values.firstWhere(
    (a) => a.name == _box.read<String>(_storedAccent),
    orElse: () => WidgetAccent.sage,
  );

  static WidgetThemeMode get themeMode => WidgetThemeMode.values.firstWhere(
    (m) => m.name == _box.read<String>(_storedThemeMode),
    orElse: () => WidgetThemeMode.app,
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
  }) async {
    await _box.write(_storedAccent, value.name);
    await sync(appIsDark: appIsDark);
  }

  static Future<void> setThemeMode(
    WidgetThemeMode value, {
    required bool appIsDark,
  }) async {
    await _box.write(_storedThemeMode, value.name);
    await sync(appIsDark: appIsDark);
  }

  static Future<void> _pending = Future.value();

  /// يكتب الاختيار الحالي في App Group، ولا يطلب إعادة رسم الودجت إلا إذا تغيّر شيء.
  /// يُستدعى عند تغيير مظهر التطبيق (ومنه التشغيل) وعند كل اختيار في الصفحة.
  /// الاستدعاءات متتابعة: نقرتان سريعتان لا تتداخل كتابتاهما فتبقى القيمة القديمة.
  static Future<void> sync({required bool appIsDark}) {
    if (!isSupported) return Future.value();
    return _pending = _pending.then((_) => _write(appIsDark: appIsDark));
  }

  static Future<void> _write({required bool appIsDark}) async {
    final theme = resolvedTheme(themeMode, appIsDark: appIsDark);
    final accentName = accent.name;
    try {
      await HomeWidget.setAppGroupId(StringConstants.groupId);
      final currentTheme = await HomeWidget.getWidgetData<String>(_themeKey);
      final currentAccent = await HomeWidget.getWidgetData<String>(_accentKey);
      if (currentTheme == theme && currentAccent == accentName) return;
      await HomeWidget.saveWidgetData<String>(_themeKey, theme);
      await HomeWidget.saveWidgetData<String>(_accentKey, accentName);
      await HomeWidget.updateWidget(iOSName: StringConstants.iosPrayersWidget);
    } catch (e) {
      log('Widget appearance sync failed: $e', name: 'WidgetAppearance');
    }
  }
}
