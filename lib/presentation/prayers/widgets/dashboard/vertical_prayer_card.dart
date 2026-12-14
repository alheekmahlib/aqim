part of '../../prayers.dart';

/// «أعمدة اليوم»: كل صلاة عمود يتناسب طوله مع مدة وقتها، ويمتلئ عمود الصلاة
/// الجارية بقدر ما مضى منها. الضغط على عمود يعرض تفاصيل وقته.
class VerticalPrayerCard extends StatefulWidget {
  const VerticalPrayerCard({
    super.key,
    required this.data,
    required this.navigation,
  });
  final DashboardViewData data;
  final Widget navigation;

  @override
  State<VerticalPrayerCard> createState() => _VerticalPrayerCardState();
}

class _PrayerWindow {
  const _PrayerWindow(this.prayer, this.start, this.end);
  final PrayerTimeView prayer;
  final DateTime? start, end;
  Duration? get length =>
      start == null || end == null ? null : end!.difference(start!);
}

class _VerticalPrayerCardState extends State<VerticalPrayerCard> {
  int? _picked;

  List<_PrayerWindow> _windows() {
    final d = widget.data;
    if (d.prayers.length < 6) return const [];
    DateTime? at(int i) => i < d.prayers.length ? d.prayers[i].at : null;
    final midnight = d.night.isNotEmpty ? d.night.first.at : null;
    return [
      _PrayerWindow(d.prayers[0], at(0), at(1)),
      _PrayerWindow(d.prayers[2], at(2), at(3)),
      _PrayerWindow(d.prayers[3], at(3), at(4)),
      _PrayerWindow(d.prayers[4], at(4), at(5)),
      _PrayerWindow(d.prayers[5], at(5), midnight),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final p = DashPalette.of(context);
    const presenter = DashboardPresenter();
    final d = widget.data;
    final windows = _windows();
    if (windows.isEmpty) return const SizedBox.shrink();
    final now = d.now;

    // حالة كل عمود: -١ لم يبدأ، ١ انقضى، وما بينهما نسبة الجاري.
    final fills = [
      for (final w in windows)
        now == null || w.start == null || w.end == null
            ? (now == null ? 0.0 : -1.0)
            : !now.isAfter(w.start!)
            ? -1.0
            : !now.isBefore(w.end!)
            ? 1.0
            : PreparePrayerDashboard.fraction(w.start!, w.end!, now),
    ];
    final current = fills.indexWhere((f) => f > 0 && f < 1);
    final picked = (_picked ?? (current >= 0 ? current : 0)).clamp(0, 4);
    final longest = windows
        .map((w) => w.length?.inMinutes ?? 0)
        .fold<int>(1, math.max);
    final selected = windows[picked];
    final selFill = fills[picked];

    String note() {
      if (now == null) {
        return selected.length == null
            ? selected.prayer.time
            : presenter.duration(selected.length!);
      }
      if (selFill >= 1) return 'dashboardPrayerEnded'.tr;
      if (selFill < 0) {
        return 'dashboardStartsIn'.trParams({
          'time': presenter.duration(selected.start!.difference(now)),
        });
      }
      return 'dashboardElapsedRemaining'.trParams({
        'percent': presenter.percent(selFill),
        'time': presenter.duration(selected.end!.difference(now)),
      });
    }

    return DashCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DashDayHeader(
            title: '${d.hijriDay} ${d.hijriMonth} ${d.hijriYear}',
            subtitle: '${d.weekday} ${d.gregorianDate}',
            navigation: widget.navigation,
          ),
          if (current >= 0) ...[
            const Gap(14),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Container(
                padding: const EdgeInsetsDirectional.fromSTEB(6, 4, 14, 4),
                decoration: BoxDecoration(
                  color: p.accentSoft,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    DashPulseDot(color: p.accent),
                    Flexible(
                      child: Text(
                        'dashboardNowPrayer'.trParams({
                          'prayer': windows[current].prayer.name,
                        }),
                        style: dashboardText(
                          context,
                          13,
                          p.ink,
                        ).copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          const Gap(16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var i = 0; i < windows.length; i++)
                Expanded(
                  child: _Pillar(
                    window: windows[i],
                    fill: fills[i],
                    heightFactor:
                        (windows[i].length?.inMinutes ?? longest) / longest,
                    selected: i == picked,
                    order: i,
                    percent: fills[i] > 0 && fills[i] < 1
                        ? presenter.percent(fills[i])
                        : null,
                    onTap: () => setState(() => _picked = i),
                  ),
                ),
            ],
          ),
          const Gap(16),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 280),
            transitionBuilder: (child, animation) => FadeTransition(
              opacity: animation,
              child: SizeTransition(
                sizeFactor: animation,
                axisAlignment: -1,
                child: child,
              ),
            ),
            child: Container(
              key: ValueKey(picked),
              padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 6, 14),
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
                        child: Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(
                                text: selected.prayer.name,
                                style: dashboardText(
                                  context,
                                  16,
                                  p.ink,
                                ).copyWith(fontWeight: FontWeight.w800),
                              ),
                              TextSpan(
                                text: selected.end == null
                                    ? '  ${selected.prayer.time}'
                                    : '  ${selected.prayer.time} — '
                                          '${presenter.time(selected.end!)}',
                                style: dashboardText(context, 12, p.muted),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (selected.prayer.legacy['title'] is String)
                        IconButton(
                          tooltip: 'prayerDetails'.tr,
                          color: p.muted,
                          icon: const Icon(Icons.info_outline_rounded),
                          onPressed: () => context.customBottomSheet(
                            textTitle: 'prayerDetails'.tr,
                            containerColor:
                                context.theme.colorScheme.primaryContainer,
                            child: PrayerDetails(
                              prayerName:
                                  selected.prayer.legacy['title'] as String,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const Gap(8),
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 10),
                    child: DashProgressBar(
                      value: selFill.clamp(0.0, 1.0),
                      color: selFill >= 1 ? p.sage : p.accent,
                      striped: selFill > 0 && selFill < 1,
                    ),
                  ),
                  const Gap(8),
                  Text(note(), style: dashboardText(context, 12, p.muted)),
                ],
              ),
            ),
          ),
          if (d.night.isNotEmpty) ...[
            const Gap(12),
            Row(
              children: [
                for (var i = 0; i < d.night.length; i++) ...[
                  if (i > 0) const Gap(8),
                  Expanded(child: _NightChip(time: d.night[i])),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _Pillar extends StatelessWidget {
  const _Pillar({
    required this.window,
    required this.fill,
    required this.heightFactor,
    required this.selected,
    required this.order,
    required this.percent,
    required this.onTap,
  });
  final _PrayerWindow window;
  final double fill, heightFactor;
  final bool selected;
  final int order;
  final String? percent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = DashPalette.of(context);
    final current = fill > 0 && fill < 1;
    final past = fill >= 1;
    final height = 56 + 150 * heightFactor.clamp(0.0, 1.0);
    final reduce = dashReduceMotion(context);
    return Semantics(
      button: true,
      selected: selected,
      label: '${window.prayer.name} ${window.prayer.time}',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                height: 18,
                child: percent == null
                    ? null
                    : Text(
                        percent!,
                        style: dashboardText(
                          context,
                          11,
                          p.accent,
                        ).copyWith(fontWeight: FontWeight.w700, height: 1.2),
                      ),
              ),
              const Gap(4),
              Icon(
                window.prayer.icon,
                size: 22,
                color: current
                    ? p.accent
                    : past
                    ? p.muted
                    : p.ink,
              ),
              const Gap(8),
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: reduce
                    ? Duration.zero
                    : Duration(milliseconds: 1000 + 80 * order),
                curve: Interval(
                  reduce ? 0 : (80 * order) / (1000 + 80 * order),
                  1,
                  curve: Curves.easeOutCubic,
                ),
                builder: (context, grow, _) => AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  width: 46,
                  height: height,
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: p.ink.withValues(alpha: .06),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: selected ? p.accent : Colors.transparent,
                      width: 2,
                    ),
                  ),
                  alignment: Alignment.bottomCenter,
                  child: FractionallySizedBox(
                    heightFactor: fill.clamp(0.0, 1.0) * grow,
                    widthFactor: 1,
                    child: current
                        ? _LiquidFill(color: p.accent)
                        : ColoredBox(
                            color: p.sage.withValues(alpha: past ? .55 : 0),
                          ),
                  ),
                ),
              ),
              const Gap(8),
              Text(
                window.prayer.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: dashboardText(
                  context,
                  13,
                  current ? p.accent : p.ink,
                ).copyWith(fontWeight: FontWeight.w700, height: 1.3),
              ),
              Text(
                window.prayer.shortTime,
                maxLines: 1,
                style: dashboardText(
                  context,
                  11,
                  p.muted,
                ).copyWith(height: 1.3),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// تعبئة ذهبية يمرّ عليها وميض صاعد.
class _LiquidFill extends StatefulWidget {
  const _LiquidFill({required this.color});
  final Color color;

  @override
  State<_LiquidFill> createState() => _LiquidFillState();
}

class _LiquidFillState extends State<_LiquidFill>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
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
  Widget build(BuildContext context) {
    final light = Color.lerp(widget.color, Colors.white, .45)!;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: [Color.lerp(widget.color, Colors.black, .15)!, widget.color],
        ),
      ),
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) => Stack(
          children: [
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              child: Container(height: 3, color: light),
            ),
            Align(
              alignment: Alignment(0, 1.6 - 3.2 * _c.value),
              child: FractionallySizedBox(
                heightFactor: .4,
                widthFactor: 1,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                      colors: [
                        Colors.white.withValues(alpha: 0),
                        Colors.white.withValues(alpha: .3),
                        Colors.white.withValues(alpha: 0),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NightChip extends StatelessWidget {
  const _NightChip({required this.time});
  final PrayerTimeView time;

  @override
  Widget build(BuildContext context) {
    final p = DashPalette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: p.ink.withValues(alpha: .05),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Icon(time.icon, size: 20, color: p.accent),
          const Gap(10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  time.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: dashboardText(context, 11, p.muted),
                ),
                Text(
                  time.time,
                  style: dashboardText(
                    context,
                    14,
                    p.ink,
                  ).copyWith(fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
