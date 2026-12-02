import 'package:aqim/presentation/prayers/domain/menu_bar_panel_data.dart';
import 'package:aqim/presentation/prayers/domain/prayer_icons.dart';
import 'package:flutter/material.dart';
import 'package:gap/gap.dart';

import 'menu_bar_panel_palette.dart';

/// مواقيت اليوم في صف واحد؛ الصلاة القادمة ([nextIndex]) داخل كبسولة تدرّج.
/// بلا نقر: تفاصيل الصلاة شيت كامل يحتاج نافذة التطبيق.
class MenuBarPrayerStrip extends StatelessWidget {
  const MenuBarPrayerStrip({
    super.key,
    required this.prayers,
    required this.nextIndex,
  });

  final List<MenuBarPanelPrayer> prayers;
  final int nextIndex;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < prayers.length; i++)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: MenuBarPrayerCell(
                prayer: prayers[i],
                icon: prayerIconAt(i),
                highlighted: i == nextIndex,
              ),
            ),
          ),
      ],
    );
  }
}

/// صلاة واحدة في الصف: الأيقونة والاسم والوقت، والاسم الكامل في تلميح.
class MenuBarPrayerCell extends StatelessWidget {
  const MenuBarPrayerCell({
    super.key,
    required this.prayer,
    required this.icon,
    required this.highlighted,
  });

  final MenuBarPanelPrayer prayer;
  final IconData icon;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final palette = MenuBarPalette.of(context);
    final ink = highlighted ? palette.onAccent : palette.ink;
    return Tooltip(
      message: '${prayer.name} ${prayer.time}',
      child: Container(
        padding: const EdgeInsets.fromLTRB(2, 7, 2, 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          gradient: highlighted
              ? LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [palette.accentStart, palette.accentEnd],
                )
              : null,
          border: highlighted
              ? Border.all(color: palette.ink.withValues(alpha: .22))
              : null,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 17,
              color: highlighted ? palette.onAccent : palette.sage,
            ),
            const Gap(4),
            Text(
              prayer.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: menuBarText(11, color: ink, weight: FontWeight.w700),
            ),
            // الوقت قد يطول في بعض اللغات: يُقلَّص ليبقى في سطر واحد.
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                prayer.time,
                maxLines: 1,
                style: menuBarText(13, color: ink, weight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// تقدّم اليوم كخانات مبعثرة: كل موقد خانة — ما مضى ممتلئ، والقادمة بارزة،
/// وما بقي خافتًا. [nextIndex] سالب (كما بعد العشاء) يعني أن الكل مضى.
class MenuBarDayDots extends StatelessWidget {
  const MenuBarDayDots({
    super.key,
    required this.count,
    required this.nextIndex,
  });

  final int count, nextIndex;

  @override
  Widget build(BuildContext context) {
    final palette = MenuBarPalette.of(context);
    const gap = 5.0;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = (constraints.maxWidth - gap * (count - 1)) / count;
        return Row(
          children: [
            for (var i = 0; i < count; i++) ...[
              if (i > 0) const Gap(gap),
              if (i == nextIndex)
                Container(
                  width: width,
                  height: 12,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(6),
                    gradient: LinearGradient(
                      colors: [palette.accentStart, palette.accentEnd],
                    ),
                    border: Border.all(
                      color: palette.ink.withValues(alpha: .35),
                    ),
                  ),
                )
              else
                Container(
                  width: width,
                  height: 9,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(5),
                    color: nextIndex < 0 || i < nextIndex
                        ? palette.accentStart.withValues(alpha: .85)
                        : palette.faint,
                  ),
                ),
            ],
          ],
        );
      },
    );
  }
}
