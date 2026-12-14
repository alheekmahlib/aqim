part of '../../prayers.dart';

/// «صلواتي اليوم»: يسجّل المستخدم الصلاة بعد أدائها، فتمتلئ الحلقة، ويُعرض
/// الأسبوع وعدد الأيام المكتملة المتتالية. لا تُسجَّل صلاة لم يدخل وقتها.
class PrayerLogCard extends StatelessWidget {
  const PrayerLogCard({
    super.key,
    required this.data,
    required this.log,
    required this.onToggle,
  });
  final DashboardViewData data;
  final PrayerLog log;
  final void Function(DateTime day, int prayer)? onToggle;

  @override
  Widget build(BuildContext context) {
    final d = data;
    if (d.today.length < 6) return const SizedBox.shrink();
    final p = DashPalette.of(context);
    const presenter = DashboardPresenter();
    final now = d.clock;
    final today = PreparePrayerDashboard.day(now);
    final prayers = [for (final i in LivePrayerState.slots) d.today[i]];
    final live = LivePrayerState.of(d.today, d.liveNight, now);
    final count = log.count(today);
    final streak = log.streak(today);
    final week = [
      for (var i = 6; i >= 0; i--) PreparePrayerDashboard.shiftDay(today, -i),
    ];

    return DashCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              DashRing(
                value: count / PrayerLog.prayerCount,
                color: p.sage,
                size: 72,
                child: Text(
                  '${presenter.number(count)}/${presenter.number(PrayerLog.prayerCount)}',
                  style: dashboardText(
                    context,
                    18,
                    p.ink,
                  ).copyWith(fontWeight: FontWeight.w800),
                ),
              ),
              const Gap(16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'dashboardPanel_prayer_log'.tr,
                      style: dashboardText(
                        context,
                        20,
                        p.ink,
                      ).copyWith(fontWeight: FontWeight.w800, height: 1.4),
                    ),
                    Text(
                      'dashboardPrayerLogHint'.tr,
                      style: dashboardText(context, 13, p.muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const Gap(16),
          for (var i = 0; i < prayers.length; i++)
            Padding(
              padding: EdgeInsets.only(top: i == 0 ? 0 : 8),
              child: DashRise(
                order: i,
                child: _LogRow(
                  prayer: prayers[i],
                  done: log.isDone(today, i),
                  locked: prayers[i].at?.isAfter(now) ?? true,
                  current: live?.step == i,
                  onTap: onToggle == null ? null : () => onToggle!(today, i),
                ),
              ),
            ),
          const Gap(16),
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
            decoration: BoxDecoration(
              color: p.inset,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'dashboardThisWeek'.tr,
                        style: dashboardText(
                          context,
                          13,
                          p.ink,
                        ).copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                    if (streak > 0) ...[
                      _Flicker(
                        child: Icon(
                          Icons.local_fire_department_rounded,
                          size: 18,
                          color: p.accent,
                        ),
                      ),
                      const Gap(4),
                      Flexible(
                        child: Text(
                          'dashboardStreak'.trParams({
                            'days': presenter.number(streak),
                          }),
                          textAlign: TextAlign.end,
                          style: dashboardText(
                            context,
                            13,
                            p.accent,
                          ).copyWith(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ],
                ),
                const Gap(10),
                Row(
                  children: [
                    for (final day in week)
                      Expanded(
                        child: _WeekDay(
                          label: presenter.formatDate(day, 'EEEEE'),
                          count: log.count(day),
                          isToday: day == today,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LogRow extends StatelessWidget {
  const _LogRow({
    required this.prayer,
    required this.done,
    required this.locked,
    required this.current,
    required this.onTap,
  });
  final PrayerTimeView prayer;
  final bool done, locked, current;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = DashPalette.of(context);
    final state = done
        ? 'dashboardPrayed'.tr
        : locked
        ? 'dashboardNotYet'.tr
        : current
        ? 'dashboardPrayerNow'.tr
        : 'dashboardNotLogged'.tr;
    return Semantics(
      button: true,
      toggled: done,
      enabled: !locked,
      label: '${prayer.name} ${prayer.time}، $state',
      excludeSemantics: true,
      child: Opacity(
        opacity: locked ? .6 : 1,
        child: Material(
          color: done
              ? p.sage.withValues(alpha: .22)
              : current
              ? p.accentSoft
              : p.ink.withValues(alpha: .05),
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            onTap: locked ? null : onTap,
            borderRadius: BorderRadius.circular(16),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 52),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      width: 26,
                      height: 26,
                      decoration: BoxDecoration(
                        color: done ? p.sage : Colors.transparent,
                        borderRadius: BorderRadius.circular(9),
                        border: Border.all(
                          color: done
                              ? p.sage
                              : current
                              ? p.accent
                              : p.ink.withValues(alpha: .4),
                          width: 2,
                        ),
                      ),
                      child: AnimatedScale(
                        scale: done ? 1 : 0,
                        duration: dashReduceMotion(context)
                            ? Duration.zero
                            : const Duration(milliseconds: 320),
                        curve: Curves.easeOutBack,
                        child: const Icon(
                          Icons.check_rounded,
                          size: 16,
                          color: Color(0xff001A23),
                        ),
                      ),
                    ),
                    const Gap(12),
                    Expanded(
                      child: Text(
                        prayer.name,
                        style: dashboardText(
                          context,
                          15,
                          p.ink,
                        ).copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                    const Gap(8),
                    Flexible(
                      child: Text(
                        state,
                        textAlign: TextAlign.end,
                        maxLines: 2,
                        style: dashboardText(
                          context,
                          12,
                          done
                              ? p.sageText
                              : current
                              ? p.accent
                              : p.muted,
                        ),
                      ),
                    ),
                    const Gap(10),
                    Text(
                      prayer.time,
                      style: dashboardText(
                        context,
                        13,
                        p.muted,
                      ).copyWith(fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _WeekDay extends StatelessWidget {
  const _WeekDay({
    required this.label,
    required this.count,
    required this.isToday,
  });
  final String label;
  final int count;
  final bool isToday;

  @override
  Widget build(BuildContext context) {
    final p = DashPalette.of(context);
    const presenter = DashboardPresenter();
    final full = count == PrayerLog.prayerCount;
    return Column(
      children: [
        Text(label, style: dashboardText(context, 11, p.muted)),
        const Gap(4),
        Container(
          width: 32,
          height: 32,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: full
                ? p.sage
                : isToday
                ? p.accentSoft
                : p.ink.withValues(alpha: .06),
            borderRadius: BorderRadius.circular(10),
            border: isToday && !full ? Border.all(color: p.accent) : null,
          ),
          child: Text(
            presenter.number(count),
            style: dashboardText(
              context,
              12,
              full
                  ? const Color(0xff001A23)
                  : isToday
                  ? p.accent
                  : p.muted,
            ).copyWith(fontWeight: FontWeight.w800),
          ),
        ),
      ],
    );
  }
}

class _Flicker extends StatefulWidget {
  const _Flicker({required this.child});
  final Widget child;

  @override
  State<_Flicker> createState() => _FlickerState();
}

class _FlickerState extends State<_Flicker>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (dashReduceMotion(context)) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ScaleTransition(
    scale: Tween(begin: .92, end: 1.12).animate(_c),
    child: widget.child,
  );
}
