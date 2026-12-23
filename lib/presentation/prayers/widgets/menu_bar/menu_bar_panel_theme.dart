import 'package:aqim/core/utils/helpers/andalus_tokens.dart';
import 'package:aqim/core/utils/helpers/glass_tokens.dart';
import 'package:flutter/material.dart';

/// خط اللوحة الاحتياطي قبل وصول الثيم؛ بعده يُرسَل خط التطبيق المختار مع
/// الثيم فترسم به النصوص والتلميحات.
const kPanelFontFamily = 'cairo';

/// ثيم لوحة شريط القوائم مختزلًا: يُستخرج من ثيم التطبيق في المحرك الرئيسي
/// ويُعاد بناؤه في محرك اللوحة — الألوان والسطوع والخط والاتجاه وثيم الزجاج.
class MenuBarPanelTheme {
  const MenuBarPanelTheme({
    required this.brightness,
    required this.isRtl,
    required this.isGlass,
    required this.fontFamily,
    required this.colors,
    this.isAndalus = false,
  });

  final Brightness brightness;
  final bool isRtl;

  /// ثيم Liquid Glass: يرفق `GlassTokens` كامتداد وتُعرض الخلفية الزجاجية.
  final bool isGlass;

  /// ثيم «أندلسي»: يرفق `AndalusTokens` فيأخذ التمييز لونه المرجاني.
  final bool isAndalus;
  final String? fontFamily;

  /// أسماء حقول `ColorScheme` ← قيم ARGB.
  final Map<String, int> colors;

  /// من ثيم التطبيق؛ [isRtl] حسب لغة الواجهة.
  factory MenuBarPanelTheme.fromThemeData(
    ThemeData theme, {
    required bool isRtl,
  }) {
    final scheme = theme.colorScheme;
    final values = <String, Color>{
      'primary': scheme.primary,
      'onPrimary': scheme.onPrimary,
      'primaryContainer': scheme.primaryContainer,
      'onPrimaryContainer': scheme.onPrimaryContainer,
      'secondary': scheme.secondary,
      'onSecondary': scheme.onSecondary,
      'secondaryContainer': scheme.secondaryContainer,
      'onSecondaryContainer': scheme.onSecondaryContainer,
      'surface': scheme.surface,
      'onSurface': scheme.onSurface,
      'onSurfaceVariant': scheme.onSurfaceVariant,
      'surfaceContainerHighest': scheme.surfaceContainerHighest,
      'outline': scheme.outline,
      'error': scheme.error,
      'onError': scheme.onError,
      // لون نصوص شاشات التطبيق (`dashboardText`) — فاتح فوق الثيمات الداكنة.
      'inversePrimary': scheme.inversePrimary,
    };
    return MenuBarPanelTheme(
      brightness: theme.brightness,
      isRtl: isRtl,
      isGlass: theme.extension<GlassTokens>() != null,
      isAndalus: theme.extension<AndalusTokens>() != null,
      fontFamily: theme.textTheme.bodyMedium?.fontFamily ?? kPanelFontFamily,
      colors: {for (final e in values.entries) e.key: e.value.toARGB32()},
    );
  }

  Map<String, Object?> toMap() => {
    'brightness': brightness.name,
    'isRtl': isRtl,
    'isGlass': isGlass,
    'isAndalus': isAndalus,
    'fontFamily': fontFamily,
    'colors': colors,
  };

  factory MenuBarPanelTheme.fromMap(Map<Object?, Object?> map) {
    final rawColors = map['colors'] as Map<Object?, Object?>? ?? const {};
    return MenuBarPanelTheme(
      brightness: Brightness.values.byName(
        map['brightness'] as String? ?? 'dark',
      ),
      isRtl: map['isRtl'] as bool? ?? true,
      isGlass: map['isGlass'] as bool? ?? false,
      isAndalus: map['isAndalus'] as bool? ?? false,
      fontFamily: map['fontFamily'] as String?,
      colors: {
        for (final name in _colorNames)
          if (rawColors[name] is num) name: (rawColors[name] as num).toInt(),
      },
    );
  }

  static const _colorNames = [
    'primary',
    'onPrimary',
    'primaryContainer',
    'onPrimaryContainer',
    'secondary',
    'onSecondary',
    'secondaryContainer',
    'onSecondaryContainer',
    'surface',
    'onSurface',
    'onSurfaceVariant',
    'surfaceContainerHighest',
    'outline',
    'error',
    'onError',
    'inversePrimary',
  ];

  /// ثيم اللوحة في محركها: الألوان والخط والاتجاه وامتداد الزجاج إن كان مفعّلًا.
  ThemeData toThemeData() {
    final scheme = ColorScheme(
      brightness: brightness,
      primary: _color('primary'),
      onPrimary: _color('onPrimary'),
      primaryContainer: _color('primaryContainer'),
      onPrimaryContainer: _color('onPrimaryContainer'),
      secondary: _color('secondary'),
      onSecondary: _color('onSecondary'),
      secondaryContainer: _color('secondaryContainer'),
      onSecondaryContainer: _color('onSecondaryContainer'),
      surface: _color('surface'),
      onSurface: _color('onSurface'),
      onSurfaceVariant: _color('onSurfaceVariant'),
      surfaceContainerHighest: _color('surfaceContainerHighest'),
      outline: _color('outline'),
      error: _color('error'),
      onError: _color('onError'),
      inversePrimary: _color('inversePrimary'),
    );
    var theme = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      fontFamily: fontFamily,
    );
    // النص الافتراضي بلون حبر التطبيق: ثيم الزجاج داكن الخلفية فاتح الإعدادات
    // (brightness: light)، فلو تُرك للسطوع لرُسم داكنًا يختفي فوق الزجاج.
    if (colors.containsKey('inversePrimary')) {
      theme = theme.copyWith(
        textTheme: theme.textTheme.apply(
          bodyColor: scheme.inversePrimary,
          displayColor: scheme.inversePrimary,
        ),
      );
    }
    if (isGlass) {
      theme = theme.copyWith(extensions: [GlassTokens.defaults]);
    }
    if (isAndalus) {
      theme = theme.copyWith(extensions: const [AndalusTokens()]);
    }
    return theme;
  }

  Color _color(String name) => Color(colors[name] ?? 0xFF000000);
}
