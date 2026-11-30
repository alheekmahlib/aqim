part of '../../qibla.dart';

/// Digital style: no dial at all. A curved arrow, the degrees still to turn
/// and an approach bar say which way to turn, so there is the least to decode.
class QiblaDigitalStyle extends StatelessWidget {
  const QiblaDigitalStyle({super.key, required this.reading});

  /// What the compass currently reports.
  final QiblaReading reading;

  /// Degrees that span each half of the approach bar.
  static const double _barSpan = 90;

  @override
  Widget build(BuildContext context) {
    final motion = _qiblaMotion(context, const Duration(milliseconds: 200));
    return LayoutBuilder(
      builder: (context, constraints) {
        // A short, wide canvas reads better in two columns.
        final sideBySide = constraints.maxWidth > constraints.maxHeight * .85;
        final lead = Column(
          mainAxisSize: MainAxisSize.min,
          children: [_lead(context, motion), _hint(context, motion)],
        );
        final trail = Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _QiblaApproachBar(reading: reading),
            const Gap(14),
            _bearings(context),
            // _QiblaAccuracyNotice(reading: reading, alwaysShown: true),
          ],
        );
        if (sideBySide) {
          return Row(
            children: [
              Expanded(child: Center(child: lead)),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Center(child: trail),
                ),
              ),
            ],
          );
        }
        return Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [lead, const Gap(4), trail],
        );
      },
    );
  }

  /// The curved turn arrow and the degrees to turn, or the confirmation.
  Widget _lead(BuildContext context, Duration motion) {
    final turn = reading.turn;
    if (turn == null) {
      return Text(
        'qiblaAligned'.tr,
        textAlign: TextAlign.center,
        style: _qiblaTextStyle(context, 32, weight: FontWeight.w800),
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedSwitcher(
          duration: motion,
          child: Icon(
            switch (turn) {
              QiblaTurn.right => Icons.turn_slight_right_rounded,
              QiblaTurn.left => Icons.turn_slight_left_rounded,
            },
            key: ValueKey(turn),
            // Directional icons mirror in RTL; the turn side is physical.
            textDirection: TextDirection.ltr,
            size: 88,
            color: _QiblaPalette.of(context).accent,
          ),
        ),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            _degrees(reading.degreesToTurn),
            textAlign: TextAlign.center,
            style: _qiblaTextStyle(
              context,
              96,
              weight: FontWeight.w800,
              alpha: .95,
            ),
          ),
        ),
      ],
    );
  }

  Widget _hint(BuildContext context, Duration motion) {
    final turn = reading.turn;
    return AnimatedSwitcher(
      duration: motion,
      child: turn == null
          ? const SizedBox.shrink(key: ValueKey('aligned'))
          : Padding(
              key: ValueKey(turn),
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                _turnHint(turn),
                textAlign: TextAlign.center,
                style: _qiblaTextStyle(context, 24, alpha: .9),
              ),
            ),
    );
  }

  /// The Qibla bearing next to the phone's heading.
  Widget _bearings(BuildContext context) => Text(
    [
      'qiblaBearingShort'.trParams({'degrees': _degrees(reading.bearing)}),
      'qiblaHeadingNow'.trParams({'degrees': _degrees(reading.heading)}),
    ].join('  ·  '),
    textAlign: TextAlign.center,
    style: _qiblaTextStyle(context, 15, alpha: .65),
  );
}

/// How close the phone is to the Qibla: the marker travels from the centre
/// outward as the phone turns away from it.
class _QiblaApproachBar extends StatelessWidget {
  const _QiblaApproachBar({required this.reading});

  final QiblaReading reading;

  @override
  Widget build(BuildContext context) {
    final palette = _QiblaPalette.of(context);
    return LayoutBuilder(
      builder: (context, constraints) => SizedBox(
        width: math.min(constraints.maxWidth, 280),
        height: 34,
        child: TweenAnimationBuilder<double>(
          tween: Tween(
            end: (reading.offset / QiblaDigitalStyle._barSpan)
                .clamp(-1.0, 1.0)
                .toDouble(),
          ),
          duration: _qiblaMotion(context, const Duration(milliseconds: 220)),
          curve: Curves.easeOutCubic,
          builder: (context, value, _) => CustomPaint(
            painter: _QiblaApproachBarPainter(
              value: value,
              aligned: reading.isAligned,
              foreground: palette.foreground,
              accent: palette.accent,
            ),
          ),
        ),
      ),
    );
  }
}

/// The approach bar: track, centre zone, progress from the centre and marker.
class _QiblaApproachBarPainter extends CustomPainter {
  const _QiblaApproachBarPainter({
    required this.value,
    required this.aligned,
    required this.foreground,
    required this.accent,
  });

  /// Where the marker is: -1 at the left end, 1 at the right end.
  final double value;
  final bool aligned;
  final Color foreground;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: centre, width: size.width, height: 10),
        const Radius.circular(5),
      ),
      Paint()..color = foreground.withValues(alpha: .14),
    );
    if (aligned) {
      canvas.drawCircle(
        centre,
        17,
        Paint()..color = accent.withValues(alpha: .3),
      );
    }
    final markerX = centre.dx + value * size.width / 2;
    final from = math.min(centre.dx, markerX);
    final to = math.max(centre.dx, markerX);
    if (to - from > 1) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(from, centre.dy - 5, to, centre.dy + 5),
          const Radius.circular(5),
        ),
        Paint()..color = accent.withValues(alpha: .45),
      );
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: centre, width: 10, height: 10),
        const Radius.circular(3),
      ),
      Paint()..color = accent,
    );
    final marker = Offset(markerX, centre.dy);
    canvas.drawCircle(marker, 9, Paint()..color = foreground);
    canvas.drawCircle(marker, 4, Paint()..color = accent);
  }

  @override
  bool shouldRepaint(_QiblaApproachBarPainter oldDelegate) =>
      oldDelegate.value != value ||
      oldDelegate.aligned != aligned ||
      oldDelegate.foreground != foreground ||
      oldDelegate.accent != accent;
}
