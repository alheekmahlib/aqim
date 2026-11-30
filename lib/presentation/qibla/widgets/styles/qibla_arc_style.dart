part of '../../qibla.dart';

/// Arc style: a Kaaba marker slides along an arc toward the zone at the top,
/// which is where the phone points.
class QiblaArcStyle extends StatelessWidget {
  const QiblaArcStyle({super.key, required this.reading});

  /// What the compass currently reports.
  final QiblaReading reading;

  /// Half-width, in degrees, of the highlighted target zone.
  static const double _zoneHalf = 12;

  @override
  /// Needs a bounded height, which the frame's `Expanded` provides.
  @override
  Widget build(BuildContext context) => Column(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      const SizedBox().customSvgWithColor(
        SvgPath.svgHomeKaaba,
        width: 55,
        color: _QiblaPalette.of(context).accent,
      ),
      const Gap(32),
      // Bounded twice: the group stays centred, and the gauge gives way to
      // its caption on short canvases.
      SizedBox(
        height: 280,
        width: 280,
        child: _gauge(context, _QiblaPalette.of(context)),
      ),
      _caption(context),
      const Spacer(),
      // _QiblaAccuracyNotice(reading: reading),
    ],
  );

  Widget _gauge(BuildContext context, _QiblaPalette palette) => LayoutBuilder(
    builder: (context, constraints) {
      final side = constraints.biggest.shortestSide + 130;
      final radius = side * .32;
      final thickness = side * .066;
      final turn = reading.turn;
      final markerAngle = reading.offset
          .clamp(-QiblaReading.arcSweep, QiblaReading.arcSweep)
          .toDouble();
      return Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: Size.square(side),
            painter: _QiblaArcTrackPainter(
              side: side,
              radius: radius,
              thickness: thickness,
              trackColor: palette.foreground.withValues(alpha: .14),
              zoneColor: palette.accent,
              tickColor: palette.foreground.withValues(alpha: .55),
            ),
          ),
          TweenAnimationBuilder<double>(
            tween: Tween(end: markerAngle),
            duration: _qiblaMotion(context, const Duration(milliseconds: 220)),
            curve: Curves.easeOutCubic,
            builder: (context, angle, child) => Transform.rotate(
              angle: _radians(angle),
              child: Transform.translate(
                offset: Offset(0, -radius),
                child: Transform.rotate(angle: -_radians(angle), child: child),
              ),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                AnimatedOpacity(
                  opacity: turn == null ? 1 : 0,
                  duration: _qiblaMotion(
                    context,
                    const Duration(milliseconds: 200),
                  ),
                  child: Container(
                    width: thickness * 2.6,
                    height: thickness * 2.6,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: palette.accent.withValues(alpha: .28),
                    ),
                  ),
                ),
                _QiblaKaabaMarker(size: thickness * 1.6, palette: palette),
              ],
            ),
          ),
          _readout(context, side, radius - thickness / 2),
        ],
      );
    },
  );

  /// Degrees to turn inside the arc, or the confirmation once aligned.
  Widget _readout(BuildContext context, double side, double innerRadius) {
    final turn = reading.turn;
    if (turn == null) {
      return SizedBox(
        width: innerRadius * 1.8,
        child: Text(
          'qiblaAligned'.tr,
          textAlign: TextAlign.center,
          style: _qiblaTextStyle(context, side * .06, weight: FontWeight.w800),
        ),
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: innerRadius * 1.8,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              _degrees(reading.degreesToTurn),
              style: _qiblaTextStyle(
                context,
                side * .16,
                weight: FontWeight.w800,
              ),
            ),
          ),
        ),
        _QiblaTurnArrow(turn: turn, size: side * .1),
      ],
    );
  }

  /// The turn hint under the arc, above the phone's current heading.
  Widget _caption(BuildContext context) {
    final turn = reading.turn;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedSwitcher(
            duration: _qiblaMotion(context, const Duration(milliseconds: 200)),
            child: turn == null
                ? const SizedBox.shrink(key: ValueKey('aligned'))
                : Text(
                    _turnHint(turn, degrees: _degrees(reading.degreesToTurn)),
                    key: ValueKey(turn),
                    textAlign: TextAlign.center,
                    style: _qiblaTextStyle(context, 20),
                  ),
          ),
          const Gap(4),
          Text(
            'qiblaHeadingNow'.trParams({'degrees': _degrees(reading.heading)}),
            textAlign: TextAlign.center,
            style: _qiblaTextStyle(context, 15, alpha: .65),
          ),
        ],
      ),
    );
  }
}

/// The arc track with its target zone and the degree ticks outside it.
class _QiblaArcTrackPainter extends CustomPainter {
  const _QiblaArcTrackPainter({
    required this.side,
    required this.radius,
    required this.thickness,
    required this.trackColor,
    required this.zoneColor,
    required this.tickColor,
  });

  final double side;
  final double radius;
  final double thickness;
  final Color trackColor;
  final Color zoneColor;
  final Color tickColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final rect = Rect.fromCircle(center: center, radius: radius);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = thickness;
    const sweep = QiblaReading.arcSweep;
    canvas.drawArc(
      rect,
      _radians(-sweep - 90),
      _radians(2 * sweep),
      false,
      stroke
        ..color = trackColor
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawArc(
      rect,
      _radians(-QiblaArcStyle._zoneHalf - 90),
      _radians(2 * QiblaArcStyle._zoneHalf),
      false,
      stroke..color = zoneColor,
    );

    final tick = Paint()
      ..color = tickColor
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round;
    final major = Paint()
      ..color = tickColor
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    final inner = radius + thickness / 2 + 6;
    final outer = side * .4;
    for (var angle = -120; angle <= 120; angle += 10) {
      final isMajor = angle % 90 == 0;
      canvas.drawLine(
        center + _polar(angle.toDouble(), inner),
        center + _polar(angle.toDouble(), isMajor ? outer : outer - 5),
        isMajor ? major : tick,
      );
    }
  }

  @override
  bool shouldRepaint(_QiblaArcTrackPainter oldDelegate) =>
      oldDelegate.side != side ||
      oldDelegate.radius != radius ||
      oldDelegate.thickness != thickness ||
      oldDelegate.trackColor != trackColor ||
      oldDelegate.zoneColor != zoneColor ||
      oldDelegate.tickColor != tickColor;
}
