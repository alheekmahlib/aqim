import 'package:aqim/core/widgets/glass/glass_background.dart';
import 'package:flutter/material.dart';
import 'package:gap/gap.dart';

import 'menu_bar_panel_palette.dart';

/// نصف قطر زوايا اللوحة؛ النافذة نفسها شفافة بلا إطار من جهة Swift.
const kMenuBarPanelRadius = 24.0;

/// جسم اللوحة: خلفية الثيم (تدرّج الزجاج أو لون سطح التطبيق) داخل زواياها.
class MenuBarSurface extends StatelessWidget {
  const MenuBarSurface({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final palette = MenuBarPalette.of(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(kMenuBarPanelRadius),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (palette.isGlass)
            const GlassBackground()
          else
            ColoredBox(color: palette.theme.colorScheme.primaryContainer),
          child,
        ],
      ),
    );
  }
}

/// بطاقة اللوحة: تعبئة أفتح قليلًا من الجسم بحافة ضوئية رقيقة.
class MenuBarCard extends StatelessWidget {
  const MenuBarCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.radius = 18,
    this.glow = false,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;

  /// هالة صاجانية ناعمة في زاوية البطاقة (لمسة الزجاج).
  final bool glow;

  @override
  Widget build(BuildContext context) {
    final palette = MenuBarPalette.of(context);
    final borderRadius = BorderRadius.circular(radius);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [palette.cardTop, palette.cardBottom],
        ),
        border: Border.all(color: palette.cardBorder),
      ),
      child: ClipRRect(
        borderRadius: borderRadius.subtract(
          const BorderRadius.all(Radius.circular(1)),
        ),
        child: Stack(
          children: [
            if (glow)
              PositionedDirectional(
                top: -70,
                start: -60,
                child: IgnorePointer(
                  child: Container(
                    width: 190,
                    height: 190,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          palette.sage.withValues(alpha: .22),
                          palette.sage.withValues(alpha: 0),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            Padding(padding: padding, child: child),
          ],
        ),
      ),
    );
  }
}

/// عنوان صغير بلون خافت، مع أيقونة اختيارية — عنوان كل بطاقة.
class MenuBarLabel extends StatelessWidget {
  const MenuBarLabel(this.text, {super.key, this.icon, this.color});

  final String text;
  final IconData? icon;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final palette = MenuBarPalette.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          Icon(icon, size: 16, color: color ?? palette.sage),
          const Gap(6),
        ],
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: menuBarText(
              12,
              color: color ?? palette.muted(.66),
              weight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}

/// شارة دائرية بتدرّج التمييز تحمل أيقونة الصلاة القادمة.
class MenuBarIconBadge extends StatelessWidget {
  const MenuBarIconBadge({super.key, required this.icon, this.size = 36});

  final IconData icon;
  final double size;

  @override
  Widget build(BuildContext context) {
    final palette = MenuBarPalette.of(context);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [palette.accentStart, palette.accentEnd],
        ),
        border: Border.all(color: palette.ink.withValues(alpha: .22)),
        boxShadow: [
          BoxShadow(
            color: palette.accentEnd.withValues(alpha: .25),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Icon(icon, size: size * .5, color: palette.onAccent),
    );
  }
}
