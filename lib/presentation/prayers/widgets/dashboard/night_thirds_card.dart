part of '../../prayers.dart';

/// «أثلاث الليل»: الليلة من المغرب إلى الفجر مقسومة أثلاثًا، بقمر يسير عليها
/// وعدّاد حتى الثلث الأخير (أو حتى الليل نهارًا، أو الفجر في الثلث الأخير).
class NightThirdsCard extends StatelessWidget {
  const NightThirdsCard({
    super.key,
    required this.night,
    required this.now,
    required this.times,
  });

  final NightWindow? night;

  /// الساعة الآن بدقة الثانية.
  final DateTime now;

  /// أوقات الليل المعروضة (منتصف الليل، الثلث الأخير) بأسمائها المترجمة.
  final List<PrayerTimeView> times;

  @override
  Widget build(BuildContext context) {
    final n = night;
    if (n == null) return const SizedBox.shrink();
    final p = DashPalette.of(context);
    const presenter = DashboardPresenter();
    final started = !now.isBefore(n.maghrib);
    final position = started ? n.position(now) : 0.0;
    final (String label, DateTime target) = !started
        ? ('dashboardNightStartsIn'.tr, n.maghrib)
        : now.isBefore(n.lastThird)
        ? ('dashboardLastThirdIn'.tr, n.lastThird)
        : ('dashboardFajrIn'.tr, n.fajr);
    final clock = presenter.countdownClock(target.difference(now));
    String stateOf(DateTime at) => !now.isBefore(at)
        ? 'dashboardPassed'.tr
        : 'dashboardIn'.trParams({
            'time': presenter.duration(at.difference(now)),
          });
    String nameOf(int i, String fallback) =>
        i < times.length ? times[i].name : fallback.tr;
    final rows = [
      (nameOf(0, 'middleOfTheNight'), n.midnight, false),
      (nameOf(1, 'lastThirdOfTheNight'), n.lastThird, true),
      ('Fajr'.tr, n.fajr, false),
    ];
    final dark = p.isDark;
    final ground = dark ? const Color(0xff04121A) : const Color(0xff0B2A33);
    const ink = Color(0xffEFF4FE);
    final muted = ink.withValues(alpha: .7);
    const gold = Color(0xffD6AD61);

    return DashCard(
      color: ground,
      padding: EdgeInsets.zero,
      child: Stack(
        children: [
          const Positioned.fill(child: _Stars()),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'dashboardNightOf'.trParams({
                              'day': presenter.formatDate(n.fajr, 'EEEE'),
                            }),
                            style: dashboardText(context, 12, muted),
                          ),
                          Text(
                            'dashboardPanel_night_thirds'.tr,
                            style: dashboardText(context, 20, ink).copyWith(
                              fontWeight: FontWeight.w800,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.nightlight_round, color: gold, size: 32),
                  ],
                ),
                const Gap(16),
                Text(label, style: dashboardText(context, 13, muted)),
                Semantics(
                  liveRegion: false,
                  label: '$label $clock',
                  excludeSemantics: true,
                  child: Text(
                    clock,
                    textDirection: TextDirection.ltr,
                    textAlign: TextAlign.start,
                    style: dashboardText(context, 38, gold).copyWith(
                      fontWeight: FontWeight.w800,
                      height: 1.25,
                      fontFeatures: const [ui.FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                if (started)
                  Text(
                    'dashboardNightElapsed'.trParams({
                      'percent': presenter.percent(position),
                    }),
                    style: dashboardText(context, 12, muted),
                  ),
                const Gap(18),
                _ThirdsBar(
                  night: n,
                  position: position,
                  showMoon: started,
                  maghrib: presenter.time(n.maghrib),
                  midnight: presenter.time(n.midnight),
                  fajr: presenter.time(n.fajr),
                  midnightLabel: nameOf(0, 'middleOfTheNight'),
                ),
                const Gap(18),
                for (var i = 0; i < rows.length; i++)
                  Padding(
                    padding: EdgeInsets.only(top: i == 0 ? 0 : 8),
                    child: DashRise(
                      order: i,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: rows[i].$3
                              ? gold.withValues(alpha: .13)
                              : ink.withValues(alpha: .05),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 10,
                              height: 10,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: rows[i].$3
                                    ? gold
                                    : i == 2
                                    ? const Color(0xff7A9E7E)
                                    : ink.withValues(alpha: .35),
                              ),
                            ),
                            const Gap(12),
                            Expanded(
                              child: Text(
                                rows[i].$1,
                                style: dashboardText(
                                  context,
                                  14,
                                  ink,
                                ).copyWith(fontWeight: FontWeight.w700),
                              ),
                            ),
                            const Gap(8),
                            Flexible(
                              child: Text(
                                stateOf(rows[i].$2),
                                textAlign: TextAlign.end,
                                maxLines: 2,
                                style: dashboardText(context, 12, muted),
                              ),
                            ),
                            const Gap(10),
                            Text(
                              presenter.time(rows[i].$2),
                              style: dashboardText(
                                context,
                                14,
                                ink,
                              ).copyWith(fontWeight: FontWeight.w700),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ThirdsBar extends StatelessWidget {
  const _ThirdsBar({
    required this.night,
    required this.position,
    required this.showMoon,
    required this.maghrib,
    required this.midnight,
    required this.fajr,
    required this.midnightLabel,
  });
  final NightWindow night;
  final double position;
  final bool showMoon;
  final String maghrib, midnight, fajr, midnightLabel;

  @override
  Widget build(BuildContext context) {
    const ink = Color(0xffEFF4FE);
    const gold = Color(0xffD6AD61);
    final muted = ink.withValues(alpha: .7);
    final mid = night.position(night.midnight);
    final reduce = dashReduceMotion(context);
    final thirds = ['dashboardFirstThird'.tr, 'dashboardSecondThird'.tr];
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final rtl = Directionality.of(context) == TextDirection.rtl;
        // موضع على الشريط من بداية السطر.
        double x(double f) => rtl ? w * (1 - f) : w * f;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                for (var i = 0; i < 3; i++)
                  Expanded(
                    child: Text(
                      i < 2 ? thirds[i] : 'lastThirdOfTheNight'.tr,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: dashboardText(
                        context,
                        11,
                        i == 2 ? gold : muted,
                      ).copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
              ],
            ),
            const Gap(8),
            SizedBox(
              height: 30,
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.centerLeft,
                children: [
                  Positioned.fill(
                    top: 4,
                    bottom: 4,
                    child: Row(
                      children: [
                        for (var i = 0; i < 3; i++) ...[
                          if (i > 0) const Gap(4),
                          Expanded(
                            child: Container(
                              decoration: BoxDecoration(
                                color: i == 2
                                    ? gold.withValues(alpha: .14)
                                    : ink.withValues(alpha: .08),
                                borderRadius: BorderRadius.circular(8),
                                border: i == 2
                                    ? Border.all(
                                        color: gold.withValues(alpha: .5),
                                      )
                                    : null,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  Positioned.fill(
                    top: 4,
                    bottom: 4,
                    child: DashProgressBar(
                      value: position,
                      color: const Color(0xff7A9E7E),
                      height: 22,
                      trackColor: Colors.transparent,
                    ),
                  ),
                  Positioned(
                    left: x(mid) - 1,
                    top: 0,
                    bottom: 0,
                    child: Container(
                      width: 2,
                      color: ink.withValues(alpha: .55),
                    ),
                  ),
                  if (showMoon)
                    TweenAnimationBuilder<double>(
                      tween: Tween(end: position),
                      duration: reduce
                          ? Duration.zero
                          : const Duration(milliseconds: 1100),
                      curve: Curves.easeOutCubic,
                      builder: (context, f, _) => Positioned(
                        left: (x(f) - 14).clamp(-4.0, w - 24),
                        top: 1,
                        child: Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: const Color(0xff04121A),
                            border: Border.all(color: ink, width: 2),
                          ),
                          child: const Icon(
                            Icons.nightlight_round,
                            size: 14,
                            color: ink,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const Gap(6),
            SizedBox(
              height: 36,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  PositionedDirectional(
                    start: 0,
                    child: _Tick(label: 'Maghrib'.tr, time: maghrib),
                  ),
                  Positioned(
                    left: x(mid) - 50,
                    width: 100,
                    child: _Tick(
                      label: midnightLabel,
                      time: midnight,
                      center: true,
                    ),
                  ),
                  PositionedDirectional(
                    end: 0,
                    child: _Tick(label: 'Fajr'.tr, time: fajr, end: true),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _Tick extends StatelessWidget {
  const _Tick({
    required this.label,
    required this.time,
    this.center = false,
    this.end = false,
  });
  final String label, time;
  final bool center, end;

  @override
  Widget build(BuildContext context) {
    const ink = Color(0xffEFF4FE);
    return Column(
      crossAxisAlignment: center
          ? CrossAxisAlignment.center
          : end
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          style: dashboardText(
            context,
            11,
            ink.withValues(alpha: .7),
          ).copyWith(height: 1.3),
        ),
        Text(
          time,
          maxLines: 1,
          style: dashboardText(
            context,
            11,
            ink,
          ).copyWith(fontWeight: FontWeight.w700, height: 1.3),
        ),
      ],
    );
  }
}

/// نجوم ثابتة المواضع تتلألأ بأطوار مختلفة.
class _Stars extends StatefulWidget {
  const _Stars();

  @override
  State<_Stars> createState() => _StarsState();
}

class _StarsState extends State<_Stars> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 6),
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
  Widget build(BuildContext context) => ExcludeSemantics(
    child: RepaintBoundary(
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) => CustomPaint(painter: _StarsPainter(_c.value)),
      ),
    ),
  );
}

class _StarsPainter extends CustomPainter {
  _StarsPainter(this.t);
  final double t;

  static const _stars = [
    (.08, .05),
    (.3, .12),
    (.62, .07),
    (.48, .2),
    (.85, .14),
    (.12, .3),
    (.72, .34),
    (.92, .42),
    (.22, .52),
    (.55, .6),
    (.04, .7),
    (.8, .74),
    (.38, .86),
    (.66, .93),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i < _stars.length; i++) {
      final (fx, fy) = _stars[i];
      final phase = (t * (1 + i % 3) + i * .37) % 1;
      final alpha = .2 + .7 * (0.5 - 0.5 * math.cos(phase * math.pi * 2));
      canvas.drawCircle(
        Offset(size.width * fx, size.height * fy),
        i % 3 == 0 ? 1.2 : .9,
        Paint()..color = const Color(0xffEFF4FE).withValues(alpha: alpha),
      );
    }
  }

  @override
  bool shouldRepaint(_StarsPainter old) => old.t != t;
}
