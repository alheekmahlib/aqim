import 'package:aqim/core/utils/constants/svg_constants.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:gap/gap.dart';

import 'menu_bar_panel_palette.dart';

/// الزر الرئيسي: كبسولة تدرّج التمييز بهالة ناعمة تحتها.
class MenuBarPillButton extends StatelessWidget {
  const MenuBarPillButton({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final palette = MenuBarPalette.of(context);
    final borderRadius = BorderRadius.circular(20);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        boxShadow: [
          BoxShadow(
            color: palette.accentEnd.withValues(alpha: .14),
            blurRadius: 18,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: borderRadius,
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [palette.accentStart, palette.accentEnd],
            ),
          ),
          child: InkWell(
            borderRadius: borderRadius,
            onTap: onPressed,
            child: SizedBox(
              height: 40,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 18, color: palette.onAccent),
                    const Gap(8),
                  ],
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: menuBarText(
                        14,
                        color: palette.onAccent,
                        weight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// زر أيقونة دائري بحجم مريح (الإعدادات).
class MenuBarIconButton extends StatelessWidget {
  const MenuBarIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final palette = MenuBarPalette.of(context);
    const shape = StadiumBorder();
    return Tooltip(
      message: tooltip,
      child: Material(
        color: palette.cardTop,
        shape: shape.copyWith(side: BorderSide(color: palette.cardBorder)),
        child: InkWell(
          customBorder: shape,
          onTap: onPressed,
          child: SizedBox.square(
            dimension: 40,
            child: Icon(icon, size: 21, color: palette.ink),
          ),
        ),
      ),
    );
  }
}

/// زر إيقاف الأذان أثناء تشغيله — دائرة بتدرّج دافئ.
class MenuBarStopButton extends StatelessWidget {
  const MenuBarStopButton({
    super.key,
    required this.label,
    this.onPressed,
    this.size = 40,
  });

  final String label;
  final VoidCallback? onPressed;
  final double size;

  static const _colors = [Color(0xffF17148), Color(0xffCF4B6D)];

  @override
  Widget build(BuildContext context) {
    final shape = CircleBorder(
      side: BorderSide(color: Colors.white.withValues(alpha: .25)),
    );
    return Tooltip(
      message: label,
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: _colors.first.withValues(alpha: .4),
              blurRadius: 16,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: Ink(
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: _colors,
              ),
            ),
            child: InkWell(
              customBorder: shape,
              onTap: onPressed,
              child: SizedBox.square(
                dimension: size,
                child: Icon(
                  Icons.stop_rounded,
                  size: size * .52,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// الشريط السفلي: شعار أقم، «فتح أقم»، الإعدادات — وزر الإيقاف أثناء الأذان.
class MenuBarBottomBar extends StatelessWidget {
  const MenuBarBottomBar({
    super.key,
    required this.openLabel,
    required this.settingsLabel,
    required this.stopLabel,
    this.playing = false,
    this.onOpen,
    this.onSettings,
    this.onStop,
  });

  final String openLabel, settingsLabel, stopLabel;
  final bool playing;
  final VoidCallback? onOpen, onSettings, onStop;

  @override
  Widget build(BuildContext context) {
    final palette = MenuBarPalette.of(context);
    return Row(
      children: [
        SvgPicture.asset(
          SvgPath.svgLogoAqemLogo,
          height: 15,
          colorFilter: ColorFilter.mode(palette.ink, BlendMode.srcIn),
        ),
        const Gap(12),
        Expanded(
          child: MenuBarPillButton(label: openLabel, onPressed: onOpen),
        ),
        const Gap(10),
        if (playing) ...[
          MenuBarStopButton(label: stopLabel, onPressed: onStop),
          const Gap(8),
        ],
        MenuBarIconButton(
          icon: Icons.settings_outlined,
          tooltip: settingsLabel,
          onPressed: onSettings,
        ),
      ],
    );
  }
}
