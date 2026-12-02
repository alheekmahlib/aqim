import 'package:aqim/presentation/prayers/domain/menu_bar_panel_data.dart';
import 'package:aqim/presentation/prayers/domain/prayer_icons.dart';
import 'package:flutter/material.dart';
import 'package:gap/gap.dart';

import 'menu_bar_panel_palette.dart';
import 'menu_bar_panel_surface.dart';
import 'menu_bar_prayer_strip.dart';

/// بديل النص الغائب (لا صلاة قادمة ولا عدّ).
const _dash = '—';

/// تخطيط «بنتو» للوحة (340×440): بطاقة الصلاة القادمة الطويلة، وبجانبها تقدّم
/// اليوم وتغطية الإشعارات، ثم صف المواقيت الست العريض، ثم الشريط السفلي.
/// عديم الحالة: نصوص جاهزة من [MenuBarPanelData]، والقطع المشتركة ([coverageCard]
/// و[bottomBar]) يبنيها [MenuBarPanel] كي يشتركها معه حالة «بلا مواقيت».
class MenuBarBento extends StatelessWidget {
  const MenuBarBento({
    super.key,
    required this.data,
    required this.coverageCard,
    required this.bottomBar,
  });

  final MenuBarPanelData data;
  final Widget coverageCard, bottomBar;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(flex: 12, child: _NextPrayerCard(data: data)),
                const Gap(10),
                Expanded(
                  flex: 9,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: _DayProgressCard(data: data)),
                      const Gap(10),
                      Expanded(child: coverageCard),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Gap(10),
          SizedBox(height: 122, child: _TimesCard(data: data)),
          const Gap(12),
          bottomBar,
        ],
      ),
    );
  }
}

/// البطاقة الرئيسية: شارة أيقونة الصلاة القادمة واسمها ووقتها، ثم العدّ
/// التنازلي والتاريخ — عنوان وقيمة أسفله كما في بطاقات المرجع.
class _NextPrayerCard extends StatelessWidget {
  const _NextPrayerCard({required this.data});

  final MenuBarPanelData data;

  @override
  Widget build(BuildContext context) {
    final palette = MenuBarPalette.of(context);
    return MenuBarCard(
      glow: true,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              // بعد العشاء القادمة فجر الغد وليست من مواقيت اليوم: ساعة عامة.
              MenuBarIconBadge(icon: prayerIconAt(data.nextIndex)),
              const Gap(10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    MenuBarLabel(data.nextTitle),
                    const Gap(3),
                    Row(
                      children: [
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: AlignmentDirectional.centerStart,
                            child: Text(
                              data.nextName.isEmpty ? _dash : data.nextName,
                              maxLines: 1,
                              style: menuBarText(
                                17,
                                color: palette.ink,
                                weight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                        if (data.nextTime.isNotEmpty) ...[
                          const Gap(6),
                          Text(
                            data.nextTime,
                            style: menuBarText(13, color: palette.muted(.8)),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          _NextPrayerStat(
            icon: Icons.hourglass_top_rounded,
            label: data.timeLeftLabel,
            value: data.remaining,
            valueSize: 26,
            valueColor: palette.value,
          ),
          _NextPrayerStat(
            icon: Icons.calendar_today_outlined,
            label: data.todayLabel,
            value: data.weekday,
            valueSize: 15,
            sub: '${data.hijriDay} ${data.hijriMonth} ${data.hijriYear}',
          ),
        ],
      ),
    );
  }
}

/// سطر في البطاقة الرئيسية: أيقونة محاذاة مع مركز الشارة، وعنوان وقيمة.
class _NextPrayerStat extends StatelessWidget {
  const _NextPrayerStat({
    required this.icon,
    required this.label,
    required this.value,
    required this.valueSize,
    this.valueColor,
    this.sub,
  });

  final IconData icon;
  final String label, value;
  final double valueSize;
  final Color? valueColor;

  /// سطر ثانوي تحت القيمة (التاريخ الهجري) — قد يطول في اللغات الأجنبية فيلتف.
  final String? sub;

  @override
  Widget build(BuildContext context) {
    final palette = MenuBarPalette.of(context);
    return Row(
      children: [
        SizedBox(
          width: 36,
          child: Center(child: Icon(icon, size: 22, color: palette.sage)),
        ),
        const Gap(10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              MenuBarLabel(label),
              const Gap(3),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  value.isEmpty ? _dash : value,
                  maxLines: 1,
                  style: menuBarText(
                    valueSize,
                    color: valueColor ?? palette.ink,
                    weight: FontWeight.w700,
                  ),
                ),
              ),
              if (sub != null) ...[
                const Gap(2),
                Text(
                  sub!,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: menuBarText(12, color: palette.muted(.75)),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// تقدّم اليوم: نسبة ما مضى من الصلوات، وخانة لكل موقد.
class _DayProgressCard extends StatelessWidget {
  const _DayProgressCard({required this.data});

  final MenuBarPanelData data;

  @override
  Widget build(BuildContext context) {
    final palette = MenuBarPalette.of(context);
    return MenuBarCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MenuBarLabel(data.dayProgressLabel, icon: Icons.timelapse_rounded),
          const Spacer(),
          Text(
            data.dayProgressText.isEmpty ? _dash : data.dayProgressText,
            style: menuBarText(20, color: palette.ink, weight: FontWeight.w700),
          ),
          const Gap(10),
          MenuBarDayDots(count: data.prayers.length, nextIndex: data.nextIndex),
        ],
      ),
    );
  }
}

class _TimesCard extends StatelessWidget {
  const _TimesCard({required this.data});

  final MenuBarPanelData data;

  @override
  Widget build(BuildContext context) {
    return MenuBarCard(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MenuBarLabel(data.timesLabel, icon: Icons.schedule_rounded),
          const Spacer(),
          MenuBarPrayerStrip(prayers: data.prayers, nextIndex: data.nextIndex),
        ],
      ),
    );
  }
}
