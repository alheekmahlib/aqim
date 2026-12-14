part of '../../prayers.dart';

/// «الشريط المدمج»: الصلاة الجارية في حلقة تقدّم، وما بقي على التالية، ومراحل
/// الصلوات الخمس في خط واحد. يعرض اللحظة الحية أيًّا كان اليوم المعروض.
class CompactPrayerCard extends StatelessWidget {
  const CompactPrayerCard({super.key, required this.data});
  final DashboardViewData data;

  @override
  Widget build(BuildContext context) {
    final d = data;
    final now = d.clock;
    final live = LivePrayerState.of(d.today, d.liveNight, now);
    if (live == null) return const SizedBox.shrink();
    final p = DashPalette.of(context);
    const presenter = DashboardPresenter();
    final prayers = [for (final i in LivePrayerState.slots) d.today[i]];
    final current = live.current;
    final nextName = (live.next ?? prayers.first).name;
    final remaining = live.nextAt?.difference(now);

    return DashCard(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              DashRing(
                value: live.progress,
                color: p.accent,
                size: 76,
                child: _Spinning(
                  child: Icon(
                    current?.icon ?? Icons.nightlight_round,
                    color: p.accent,
                    size: 26,
                  ),
                ),
              ),
              const Gap(16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'dashboardCurrentPrayer'.tr,
                      style: dashboardText(context, 12, p.muted),
                    ),
                    Text(
                      current?.name ?? 'Isha'.tr,
                      style: dashboardText(
                        context,
                        24,
                        p.ink,
                      ).copyWith(fontWeight: FontWeight.w800, height: 1.3),
                    ),
                    if (remaining != null)
                      Text(
                        'dashboardRemainingUntil'.trParams({
                          'time': presenter.duration(remaining),
                          'prayer': nextName,
                        }),
                        style: dashboardText(context, 13, p.ink),
                      ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: p.inset,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  children: [
                    Text(
                      presenter.percent(live.progress),
                      style: dashboardText(
                        context,
                        18,
                        p.accent,
                      ).copyWith(fontWeight: FontWeight.w800, height: 1.2),
                    ),
                    Text(
                      'dashboardElapsedShort'.tr,
                      style: dashboardText(context, 11, p.muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const Gap(18),
          _Stepper(prayers: prayers, step: live.step, progress: live.progress),
        ],
      ),
    );
  }
}

class _Stepper extends StatelessWidget {
  const _Stepper({
    required this.prayers,
    required this.step,
    required this.progress,
  });
  final List<PrayerTimeView> prayers;
  final int step;
  final double progress;

  @override
  Widget build(BuildContext context) {
    final p = DashPalette.of(context);
    final count = prayers.length;
    // الخط يصل بين مراكز النقاط: من منتصف أول عمود إلى منتصف آخره.
    final filled = step < 0
        ? 0.0
        : ((step + (step < count - 1 ? progress : 0)) / (count - 1)).clamp(
            0.0,
            1.0,
          );
    return Stack(
      children: [
        Positioned(
          top: 9,
          left: 0,
          right: 0,
          child: FractionallySizedBox(
            widthFactor: (count - 1) / count,
            child: DashProgressBar(
              value: filled,
              color: p.sage,
              height: 2,
              trackColor: p.ink.withValues(alpha: .14),
            ),
          ),
        ),
        Row(
          children: [
            for (var i = 0; i < count; i++)
              Expanded(
                child: Column(
                  children: [
                    if (i == step)
                      SizedBox.square(
                        dimension: 20,
                        child: OverflowBox(
                          maxWidth: 30,
                          maxHeight: 30,
                          child: DashPulseDot(color: p.accent, size: 10),
                        ),
                      )
                    else
                      Container(
                        width: 20,
                        height: 20,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: i < step ? p.sage : p.inset,
                          border: Border.all(
                            color: i < step
                                ? p.sage
                                : p.ink.withValues(alpha: .35),
                            width: 2,
                          ),
                        ),
                        child: i < step
                            ? const Icon(
                                Icons.check_rounded,
                                size: 12,
                                color: Color(0xff001A23),
                              )
                            : null,
                      ),
                    const Gap(6),
                    Text(
                      prayers[i].name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: dashboardText(
                        context,
                        12,
                        i == step
                            ? p.accent
                            : i < step
                            ? p.muted
                            : p.ink,
                      ).copyWith(fontWeight: FontWeight.w700, height: 1.3),
                    ),
                    Text(
                      prayers[i].shortTime,
                      style: dashboardText(
                        context,
                        11,
                        p.muted,
                      ).copyWith(height: 1.3),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// دوران بطيء متصل للأيقونة.
class _Spinning extends StatefulWidget {
  const _Spinning({required this.child});
  final Widget child;

  @override
  State<_Spinning> createState() => _SpinningState();
}

class _SpinningState extends State<_Spinning>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 18),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (dashReduceMotion(context)) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      RotationTransition(turns: _c, child: widget.child);
}
