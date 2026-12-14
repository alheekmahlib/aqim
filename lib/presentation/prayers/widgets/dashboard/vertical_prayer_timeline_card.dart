part of '../../prayers.dart';

/// «مدار الشمس»: قوس النهار من الشروق إلى الغروب، تُرسم عليه المواقيت، ويُملأ
/// منه ما مضى وتقف الشمس عند موضعها الآن، وتحته عدّاد الأذان القادم.
class VerticalPrayerTimelineCard extends StatelessWidget {
  const VerticalPrayerTimelineCard({
    super.key,
    required this.data,
    required this.navigation,
    this.countdown,
  });

  final DashboardViewData data;
  final Widget navigation;

  /// شريط العدّاد (يُبنى خارج البطاقة ليتحدّث كل ثانية وحده).
  final Widget? countdown;

  @override
  Widget build(BuildContext context) {
    const presenter = DashboardPresenter();
    final d = data;
    final all = [...d.prayers, ...d.night];
    final sunrise = d.prayers.length > 4 ? d.prayers[1].at : null;
    final sunset = d.prayers.length > 4 ? d.prayers[4].at : null;
    final now = d.now;
    final daylight = sunrise != null && sunset != null && now != null
        ? (!now.isBefore(sunrise) && now.isBefore(sunset)
              ? PreparePrayerDashboard.fraction(sunrise, sunset, now)
              : null)
        : null;

    return DashCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DashDayHeader(
            title: d.gregorianDate,
            subtitle: '${d.hijriDay} ${d.hijriMonth} ${d.hijriYear}',
            navigation: navigation,
            titleFirst: true,
          ),
          const Gap(8),
          if (sunrise != null && sunset != null)
            _SunOrbit(
              prayers: d.prayers,
              now: now,
              centerLabel: daylight != null
                  ? 'dashboardDaylightElapsed'.tr
                  : 'dashboardDayLength'.tr,
              centerValue: daylight != null
                  ? presenter.percent(daylight)
                  : presenter.duration(sunset.difference(sunrise)),
            ),
          if (countdown != null && now != null) ...[const Gap(12), countdown!],
          const Gap(14),
          LayoutBuilder(
            builder: (context, constraints) {
              final columns = MediaQuery.textScalerOf(context).scale(13) > 18
                  ? 2
                  : 4;
              const gap = 6.0;
              final width =
                  (constraints.maxWidth - gap * (columns - 1)) / columns;
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  for (var i = 0; i < all.length; i++)
                    DashRise(
                      order: i,
                      child: _OrbitCell(
                        width: width,
                        time: all[i],
                        current: i == d.currentIndex,
                        next: d.currentIndex >= 0 && i == d.currentIndex + 1,
                        past: d.currentIndex >= 0 && i < d.currentIndex,
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

/// شريط «يؤذّن للصلاة بعد» بعدّاد كبير بالثواني.
class DashCountdownStrip extends StatelessWidget {
  const DashCountdownStrip({super.key, required this.countdown});
  final CountdownViewData? countdown;

  @override
  Widget build(BuildContext context) {
    final c = countdown;
    if (c == null) return const SizedBox.shrink();
    final p = DashPalette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: p.accentSoft,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(c.title, style: dashboardText(context, 12, p.ink)),
                Text(c.next, style: dashboardText(context, 12, p.muted)),
              ],
            ),
          ),
          const Gap(8),
          Text(
            c.remaining,
            textDirection: TextDirection.ltr,
            style: dashboardText(context, 28, p.accent).copyWith(
              fontWeight: FontWeight.w800,
              height: 1.2,
              fontFeatures: const [ui.FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _OrbitCell extends StatelessWidget {
  const _OrbitCell({
    required this.width,
    required this.time,
    required this.current,
    required this.next,
    required this.past,
  });
  final double width;
  final PrayerTimeView time;
  final bool current, next, past;

  @override
  Widget build(BuildContext context) {
    final p = DashPalette.of(context);
    final title = time.legacy['title'];
    return SizedBox(
      width: width,
      child: Material(
        color: current ? p.accentSoft : p.ink.withValues(alpha: .05),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: next ? BorderSide(color: p.accent) : BorderSide.none,
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: title is String
              ? () => context.customBottomSheet(
                  textTitle: 'prayerDetails'.tr,
                  containerColor: context.theme.colorScheme.primaryContainer,
                  child: PrayerDetails(prayerName: title),
                )
              : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 8),
            child: Column(
              children: [
                Text(
                  time.name,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: dashboardText(
                    context,
                    11,
                    current
                        ? p.accent
                        : past
                        ? p.muted
                        : p.ink,
                  ).copyWith(fontWeight: FontWeight.w700),
                ),
                Text(
                  time.time,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  style: dashboardText(
                    context,
                    13,
                    p.ink,
                  ).copyWith(fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SunOrbit extends StatefulWidget {
  const _SunOrbit({
    required this.prayers,
    required this.now,
    required this.centerLabel,
    required this.centerValue,
  });
  final List<PrayerTimeView> prayers;
  final DateTime? now;
  final String centerLabel, centerValue;

  @override
  State<_SunOrbit> createState() => _SunOrbitState();
}

class _SunOrbitState extends State<_SunOrbit> with TickerProviderStateMixin {
  late final AnimationController _draw = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  );
  late final AnimationController _glow = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (dashReduceMotion(context)) {
      _draw.value = 1;
      _glow.stop();
    } else {
      if (_draw.value == 0) _draw.forward();
      if (!_glow.isAnimating) _glow.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _draw.dispose();
    _glow.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = DashPalette.of(context);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final geometry = _OrbitGeometry(width, rtl);
        return Semantics(
          label: '${widget.centerLabel} ${widget.centerValue}',
          child: SizedBox(
            width: width,
            height: geometry.height,
            child: Stack(
              children: [
                Positioned.fill(
                  child: AnimatedBuilder(
                    animation: Listenable.merge([_draw, _glow]),
                    builder: (context, _) => CustomPaint(
                      painter: _SunOrbitPainter(
                        geometry: geometry,
                        prayers: widget.prayers,
                        now: widget.now,
                        draw: Curves.easeOutCubic.transform(_draw.value),
                        glow: _glow.value,
                        palette: p,
                        labelStyle: dashboardText(
                          context,
                          11,
                          p.muted,
                        ).copyWith(fontWeight: FontWeight.w700),
                        direction: Directionality.of(context),
                        textScaler: MediaQuery.textScalerOf(context),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  top: geometry.cy - geometry.r * .52,
                  child: Column(
                    children: [
                      Text(
                        widget.centerLabel,
                        style: dashboardText(context, 12, p.muted),
                      ),
                      Text(
                        widget.centerValue,
                        style: dashboardText(
                          context,
                          22,
                          p.ink,
                        ).copyWith(fontWeight: FontWeight.w800, height: 1.2),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _OrbitGeometry {
  _OrbitGeometry(this.width, this.rtl) : r = width * .36, cx = width / 2 {
    cy = r + 26;
    height = cy + r * math.sin(_below) + 30;
  }
  final double width, r, cx;
  final bool rtl;
  late final double cy, height;

  /// أقصى ما يُرسم تحت الأفق (الفجر والعشاء) بالراديان.
  static const _below = .42;

  double angle(DateTime t, DateTime sunrise, DateTime sunset) {
    final span = sunset.difference(sunrise).inMilliseconds;
    if (span <= 0) return 0;
    final a = t.difference(sunrise).inMilliseconds / span * math.pi;
    return a.clamp(-_below, math.pi + _below);
  }

  Offset point(double a, [double extra = 0]) {
    final rr = r + extra;
    // الشروق جهة بداية السطر: يمينًا في العربية ويسارًا في الإنجليزية.
    final x = rtl ? cx + rr * math.cos(a) : cx - rr * math.cos(a);
    return Offset(x, cy - rr * math.sin(a));
  }
}

class _SunOrbitPainter extends CustomPainter {
  _SunOrbitPainter({
    required this.geometry,
    required this.prayers,
    required this.now,
    required this.draw,
    required this.glow,
    required this.palette,
    required this.labelStyle,
    required this.direction,
    required this.textScaler,
  });
  final _OrbitGeometry geometry;
  final List<PrayerTimeView> prayers;
  final DateTime? now;
  final double draw, glow;
  final DashPalette palette;
  final TextStyle labelStyle;
  final TextDirection direction;
  final TextScaler textScaler;

  @override
  void paint(Canvas canvas, Size size) {
    final g = geometry;
    final sunrise = prayers[1].at!, sunset = prayers[4].at!;
    double angleOf(PrayerTimeView v) =>
        v.at == null ? 0 : g.angle(v.at!, sunrise, sunset);
    final start = angleOf(prayers.first);
    final end = angleOf(prayers.last);

    // الأرض تحت الأفق والأفق نفسه.
    canvas.drawRect(
      Rect.fromLTRB(0, g.cy, size.width, size.height),
      Paint()..color = palette.inset,
    );
    canvas.drawLine(
      Offset(0, g.cy),
      Offset(size.width, g.cy),
      Paint()
        ..color = palette.ink.withValues(alpha: .25)
        ..strokeWidth = 1,
    );

    // المسار كاملًا متقطّعًا.
    final dash = Paint()
      ..color = palette.ink.withValues(alpha: .3)
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    const step = .07;
    for (var a = start; a < end; a += step * 2) {
      canvas.drawLine(g.point(a), g.point(math.min(a + step, end)), dash);
    }

    // ما مضى من المسار حتى الآن.
    final nowAngle = now == null ? null : g.angle(now!, sunrise, sunset);
    final reached = nowAngle == null ? null : start + (nowAngle - start) * draw;
    if (reached != null && reached > start) {
      final path = ui.Path()..moveTo(g.point(start).dx, g.point(start).dy);
      for (var a = start; a <= reached; a += .02) {
        final pt = g.point(a);
        path.lineTo(pt.dx, pt.dy);
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = palette.accent
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round,
      );
    }

    // علامات المواقيت وأسماؤها.
    for (final prayer in prayers) {
      final a = angleOf(prayer);
      final done = nowAngle != null && a <= nowAngle;
      final pt = g.point(a);
      canvas.drawCircle(
        pt,
        4,
        Paint()..color = done ? palette.sage : palette.inset,
      );
      if (!done) {
        canvas.drawCircle(
          pt,
          4,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5
            ..color = palette.ink.withValues(alpha: .7),
        );
      }
      final label = TextPainter(
        text: TextSpan(text: prayer.name, style: labelStyle),
        textDirection: direction,
        textScaler: textScaler,
        maxLines: 1,
      )..layout(maxWidth: g.width / 3);
      final anchor = g.point(a, a < 0 || a > math.pi ? -22 : 20);
      final dx = (anchor.dx - label.width / 2).clamp(
        0.0,
        size.width - label.width,
      );
      final dy = (anchor.dy - label.height / 2).clamp(
        0.0,
        size.height - label.height,
      );
      label.paint(canvas, Offset(dx, dy));
      label.dispose();
    }

    // الشمس (أو القمر ليلًا) عند موضعها الآن، بعد اكتمال رسم المسار.
    if (nowAngle != null && draw > .85) {
      final appear = ((draw - .85) / .15).clamp(0.0, 1.0);
      final pt = g.point(nowAngle);
      final day = nowAngle >= 0 && nowAngle <= math.pi;
      if (day) {
        canvas.drawCircle(
          pt,
          (16 + 8 * glow) * appear,
          Paint()..color = palette.accent.withValues(alpha: .35 - .25 * glow),
        );
        canvas.drawCircle(
          pt,
          9 * appear,
          Paint()..color = const Color(0xffF3DDB0),
        );
        canvas.drawCircle(
          pt,
          9 * appear,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3
            ..color = palette.accent,
        );
      } else {
        canvas.drawCircle(
          pt,
          8 * appear,
          Paint()..color = palette.ink.withValues(alpha: .85),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_SunOrbitPainter old) =>
      old.draw != draw ||
      old.glow != glow ||
      old.now != now ||
      old.prayers != prayers ||
      old.palette.ink != palette.ink;
}
