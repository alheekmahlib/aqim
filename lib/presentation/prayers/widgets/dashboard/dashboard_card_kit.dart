part of '../../prayers.dart';

/// ألوان البطاقات المتحركة، متكيّفة مع الوضعين الفاتح والداكن.
class DashPalette {
  const DashPalette._({
    required this.ink,
    required this.muted,
    required this.accent,
    required this.sage,
    required this.sageText,
    required this.card,
    required this.inset,
    required this.track,
    required this.border,
    required this.isDark,
  });

  factory DashPalette.of(BuildContext context) {
    if (context.andalusTokens != null) {
      final p = AndalusPalette.of(context);
      return DashPalette._(
        ink: p.ink,
        muted: p.muted,
        accent: p.accent,
        sage: AndalusPalette.coral,
        sageText: p.accent,
        card: p.card,
        inset: p.track.withValues(alpha: .5),
        track: p.track,
        border: Colors.transparent,
        isDark: p.isDark,
      );
    }
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final ink = scheme.inversePrimary;
    return DashPalette._(
      ink: ink,
      muted: ink.withValues(alpha: .72),
      // الذهبي الفاتح لا يبلغ تباين ٤.٥:١ على الخلفية الفاتحة.
      accent: dark ? const Color(0xffD6AD61) : const Color(0xff83601F),
      sage: const Color(0xff7A9E7E),
      sageText: dark ? const Color(0xff9FC2A3) : const Color(0xff2F5E3A),
      card: scheme.surface.withValues(alpha: .13),
      inset: dark
          ? const Color(0xff001A23).withValues(alpha: .45)
          : scheme.surface.withValues(alpha: .12),
      track: ink.withValues(alpha: .1),
      border: ink.withValues(alpha: .08),
      isDark: dark,
    );
  }

  final Color ink, muted, accent, sage, sageText, card, inset, track, border;
  final bool isDark;

  Color get accentSoft => accent.withValues(alpha: .14);
}

/// هل يطلب النظام تقليل الحركة؟
bool dashReduceMotion(BuildContext context) =>
    MediaQuery.maybeDisableAnimationsOf(context) ?? false;

/// غلاف البطاقة: هامش أفقي، زوايا ٢٨، وحدّ رفيع.
class DashCard extends StatelessWidget {
  const DashCard({
    super.key,
    required this.child,
    this.color,
    this.padding = const EdgeInsets.all(20),
  });
  final Widget child;
  final Color? color;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final p = DashPalette.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Container(
        padding: padding,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: color ?? p.card,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: p.border),
        ),
        child: child,
      ),
    );
  }
}

/// ترويسة اليوم: عنوان وسطر فرعي، وزرّا اليوم السابق والتالي (٤٤ نقطة).
class DashDayHeader extends StatelessWidget {
  const DashDayHeader({
    super.key,
    required this.title,
    required this.subtitle,
    required this.navigation,
    this.titleFirst = false,
  });
  final String title, subtitle;
  final Widget navigation;

  /// العنوان فوق السطر الفرعي (وإلا فالفرعي أعلى بخط أصغر).
  final bool titleFirst;

  @override
  Widget build(BuildContext context) {
    final p = DashPalette.of(context);
    final nav = navigation;
    if (nav is! DashboardDateNavigation) return nav;
    final titleText = Text(
      title,
      style: dashboardText(
        context,
        20,
        p.ink,
      ).copyWith(fontWeight: FontWeight.w800, height: 1.3),
    );
    final subtitleText = Text(
      subtitle,
      style: dashboardText(context, 12, p.muted),
    );
    return Row(
      children: [
        Expanded(
          child: Semantics(
            button: true,
            label: 'dashboardToday'.tr,
            child: InkWell(
              onTap: nav.onToday,
              borderRadius: BorderRadius.circular(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: titleFirst
                    ? [titleText, subtitleText]
                    : [subtitleText, titleText],
              ),
            ),
          ),
        ),
        DashCircleButton(
          icon: Icons.chevron_left,
          tooltip: 'dashboardPreviousDay'.tr,
          onPressed: nav.onPrevious,
        ),
        const Gap(6),
        DashCircleButton(
          icon: Icons.chevron_right,
          tooltip: 'dashboardNextDay'.tr,
          onPressed: nav.onNext,
        ),
      ],
    );
  }
}

class DashCircleButton extends StatelessWidget {
  const DashCircleButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });
  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final p = DashPalette.of(context);
    return SizedBox.square(
      dimension: 44,
      child: Material(
        color: p.ink.withValues(alpha: .08),
        shape: const CircleBorder(),
        child: IconButton(
          onPressed: onPressed,
          tooltip: tooltip,
          icon: Icon(icon, size: 20),
          color: p.ink,
          disabledColor: p.ink.withValues(alpha: .3),
        ),
      ),
    );
  }
}

/// دخول متدرّج: ظهور وانزلاق خفيف، يتأخر بحسب [order].
class DashRise extends StatelessWidget {
  const DashRise({super.key, required this.child, this.order = 0});
  final Widget child;
  final int order;

  @override
  Widget build(BuildContext context) {
    if (dashReduceMotion(context)) return child;
    final delay = 60 * order;
    final total = 380 + delay;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: total),
      curve: Interval(delay / total, 1, curve: Curves.easeOutCubic),
      child: child,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, 8 * (1 - t)),
          child: child,
        ),
      ),
    );
  }
}

/// شريط تقدّم يمتلئ بحركة، مع خطوط مائلة متحركة اختيارية.
class DashProgressBar extends StatefulWidget {
  const DashProgressBar({
    super.key,
    required this.value,
    required this.color,
    this.height = 8,
    this.striped = false,
    this.trackColor,
  });
  final double value;
  final Color color;
  final double height;
  final bool striped;
  final Color? trackColor;

  @override
  State<DashProgressBar> createState() => _DashProgressBarState();
}

class _DashProgressBarState extends State<DashProgressBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _stripes = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncStripes();
  }

  @override
  void didUpdateWidget(DashProgressBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncStripes();
  }

  void _syncStripes() {
    final run = widget.striped && !dashReduceMotion(context);
    if (run && !_stripes.isAnimating) {
      _stripes.repeat();
    } else if (!run && _stripes.isAnimating) {
      _stripes.stop();
    }
  }

  @override
  void dispose() {
    _stripes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = DashPalette.of(context);
    final reduce = dashReduceMotion(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(widget.height),
      child: SizedBox(
        height: widget.height,
        child: ColoredBox(
          color: widget.trackColor ?? p.track,
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: widget.value.clamp(0.0, 1.0)),
            duration: reduce
                ? Duration.zero
                : const Duration(milliseconds: 1100),
            curve: Curves.easeOutCubic,
            builder: (context, value, _) => FractionallySizedBox(
              alignment: AlignmentDirectional.centerStart,
              widthFactor: value,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(widget.height),
                child: widget.striped
                    ? AnimatedBuilder(
                        animation: _stripes,
                        builder: (context, _) => CustomPaint(
                          painter: _StripesPainter(
                            widget.color,
                            _stripes.value,
                            Directionality.of(context),
                          ),
                        ),
                      )
                    : ColoredBox(color: widget.color),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StripesPainter extends CustomPainter {
  _StripesPainter(this.color, this.shift, this.direction);
  final Color color;
  final double shift;
  final TextDirection direction;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = color);
    final stripe = Paint()..color = Colors.black.withValues(alpha: .1);
    const gap = 14.0;
    final sign = direction == TextDirection.rtl ? -1 : 1;
    final offset = shift * gap * 2 * sign;
    for (
      var x = -size.height - gap * 2;
      x < size.width + gap * 2;
      x += gap * 2
    ) {
      final start = x + offset;
      canvas.drawPath(
        ui.Path()
          ..moveTo(start, size.height)
          ..lineTo(start + gap, size.height)
          ..lineTo(start + gap + size.height, 0)
          ..lineTo(start + size.height, 0)
          ..close(),
        stripe,
      );
    }
  }

  @override
  bool shouldRepaint(_StripesPainter old) =>
      old.shift != shift || old.color != color;
}

/// نقطة تنبض بحلقة تتسع وتتلاشى.
class DashPulseDot extends StatefulWidget {
  const DashPulseDot({super.key, required this.color, this.size = 8});
  final Color color;
  final double size;

  @override
  State<DashPulseDot> createState() => _DashPulseDotState();
}

class _DashPulseDotState extends State<DashPulseDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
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
  Widget build(BuildContext context) => SizedBox.square(
    dimension: widget.size * 3,
    child: AnimatedBuilder(
      animation: _c,
      builder: (context, _) => Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: widget.size * (1 + 2 * _c.value),
            height: widget.size * (1 + 2 * _c.value),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: widget.color.withValues(alpha: .5 * (1 - _c.value)),
            ),
          ),
          Container(
            width: widget.size,
            height: widget.size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: widget.color,
            ),
          ),
        ],
      ),
    ),
  );
}

/// حلقة تقدّم دائرية تمتلئ بحركة وتدور مع اتجاه اللغة.
class DashRing extends StatelessWidget {
  const DashRing({
    super.key,
    required this.value,
    required this.color,
    this.size = 72,
    this.stroke = 7,
    this.child,
  });
  final double value;
  final Color color;
  final double size, stroke;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final p = DashPalette.of(context);
    return SizedBox.square(
      dimension: size,
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: value.clamp(0.0, 1.0)),
        duration: dashReduceMotion(context)
            ? Duration.zero
            : const Duration(milliseconds: 1200),
        curve: Curves.easeOutCubic,
        child: Center(child: child),
        builder: (context, v, child) => CustomPaint(
          painter: _RingPainter(
            v,
            color,
            p.track,
            stroke,
            Directionality.of(context) == TextDirection.rtl,
          ),
          child: child,
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.value, this.color, this.track, this.stroke, this.rtl);
  final double value, stroke;
  final Color color, track;
  final bool rtl;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(stroke / 2);
    final base = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = track;
    canvas.drawArc(rect, 0, math.pi * 2, false, base);
    if (value <= 0) return;
    final sweep = math.pi * 2 * value * (rtl ? -1 : 1);
    canvas.drawArc(
      rect,
      -math.pi / 2,
      sweep,
      false,
      base
        ..color = color
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.value != value || old.color != color || old.track != track;
}

/// حالة اللحظة الحية على الصلوات الخمس: الصلاة الجارية والقادمة ونسبة ما مضى.
class LivePrayerState {
  const LivePrayerState._({
    required this.step,
    required this.current,
    required this.next,
    required this.nextAt,
    required this.progress,
  });

  /// ترتيب الصلاة الجارية بين الخمس (٠ الفجر … ٤ العشاء)، و-١ قبل فجر اليوم.
  final int step;
  final PrayerTimeView? current, next;
  final DateTime? nextAt;
  final double progress;

  /// مواقع الصلوات الخمس في قائمة الأوقات الثمانية (الشروق مستبعد).
  static const slots = [0, 2, 3, 4, 5];

  static LivePrayerState? of(
    List<PrayerTimeView> day,
    NightWindow? night,
    DateTime now,
  ) {
    if (day.length < 6 || slots.any((i) => day[i].at == null)) return null;
    final prayers = [for (final i in slots) day[i]];
    var step = -1;
    for (var i = 0; i < prayers.length; i++) {
      if (!prayers[i].at!.isAfter(now)) step = i;
    }
    if (step == -1) {
      // بعد منتصف الليل وقبل الفجر: الليلة السابقة من العشاء إلى الفجر.
      return LivePrayerState._(
        step: -1,
        current: null,
        next: prayers.first,
        nextAt: prayers.first.at,
        progress: night == null
            ? 0
            : PreparePrayerDashboard.fraction(night.isha, night.fajr, now),
      );
    }
    final start = prayers[step].at!;
    final hasNext = step + 1 < prayers.length;
    final end = hasNext ? prayers[step + 1].at! : night?.fajr;
    return LivePrayerState._(
      step: step,
      current: prayers[step],
      next: hasNext ? prayers[step + 1] : null,
      nextAt: end,
      progress: end == null
          ? 0
          : PreparePrayerDashboard.fraction(start, end, now),
    );
  }
}
