import 'package:aqim/core/utils/helpers/glass_tokens.dart';
import 'package:flutter/material.dart';

import 'menu_bar_panel_theme.dart';

/// نصوص اللوحة بخط التطبيق — كما `dashboardText` في شاشاته.
TextStyle menuBarText(
  double size, {
  Color? color,
  FontWeight weight = FontWeight.w600,
  double height = 1.25,
}) => TextStyle(
  fontFamily: kPanelFontFamily,
  fontSize: size,
  color: color,
  fontWeight: weight,
  height: height,
  leadingDistribution: TextLeadingDistribution.even,
);

/// ألوان اللوحة من أدوار ثيم التطبيق نفسها التي تقرأها شاشاته، فتتبدل مع الثيم
/// (زجاج داكن / فاتح / داكن) بلا فروع داخل كل ودجت.
class MenuBarPalette {
  MenuBarPalette.of(BuildContext context) : theme = Theme.of(context);

  final ThemeData theme;

  ColorScheme get _scheme => theme.colorScheme;

  /// ثيم Liquid Glass: خلفية متدرّجة وتمييز صاجان ← نعناع.
  bool get isGlass => theme.extension<GlassTokens>() != null;

  /// لون النص (`inversePrimary`): فاتح فوق الداكن، أسود فوق الفاتح.
  Color get ink => _scheme.inversePrimary;

  bool get _onDark => ink.computeLuminance() > .5;

  Color muted([double alpha = .62]) => ink.withValues(alpha: alpha);

  /// الصاجان: لون الأيقونات والتمييز في ثيمات التطبيق الثلاثة.
  Color get sage => _scheme.surface;
  Color get mint => const Color(0xffB3EFB2);

  /// تعبئة البطاقات: أفتح قليلًا من الجسم بحافة ضوئية رقيقة.
  Color get cardTop => isGlass
      ? Colors.white.withValues(alpha: .085)
      : sage.withValues(alpha: .13);
  Color get cardBottom => isGlass
      ? Colors.white.withValues(alpha: .045)
      : sage.withValues(alpha: .07);
  Color get cardBorder => isGlass
      ? Colors.white.withValues(alpha: .13)
      : sage.withValues(alpha: .34);

  /// المسار الخامل لأشرطة التقدّم.
  Color get faint => isGlass
      ? Colors.white.withValues(alpha: .17)
      : sage.withValues(alpha: .28);

  /// تعبئة تمييز الصلاة القادمة والزر الرئيسي، ولون النص فوقها.
  Color get accentStart => isGlass || _onDark ? sage : _scheme.primary;
  Color get accentEnd => isGlass ? mint : accentStart;
  Color get onAccent =>
      isGlass || _onDark ? _scheme.primary : _scheme.secondary;

  /// لون الأرقام الكبيرة (العدّ التنازلي).
  Color get value => isGlass || _onDark ? mint : _scheme.primary;
}
