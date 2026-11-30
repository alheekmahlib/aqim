part of '../../qibla.dart';

/// Orbit style: the Kaaba sits at the centre and the user, drawn as a mihrab
/// arch, orbits it. Facing the Qibla means bringing the arch to the bottom of
/// the ring, which is where the phone points.
class QiblaOrbitStyle extends StatelessWidget {
  const QiblaOrbitStyle({super.key, required this.reading});

  /// What the compass currently reports.
  final QiblaReading reading;

  /// Half-width, in degrees, of the highlighted target zone at the bottom.
  static const double _zoneHalf = 14;

  @override
  /// Needs a bounded height, which the frame's `Expanded` provides.
  @override
  Widget build(BuildContext context) => context.customOrientation(
    Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _QiblaStatusBlock(reading: reading),
        const Gap(8),
        // Flexible, so the ring gives way to the text on short canvases.
        AspectRatio(
          aspectRatio: 1,
          child: _orbit(context, _QiblaPalette.of(context)),
        ),
        Text(
          'qiblaOrbitHint'.tr,
          textAlign: TextAlign.center,
          style: _qiblaTextStyle(context, 17, alpha: .7),
        ),
        const Spacer(),
        // _QiblaAccuracyNotice(reading: reading),
      ],
    ),
    Row(
      mainAxisAlignment: MainAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _QiblaStatusBlock(reading: reading),
              const Gap(8),
              Text(
                'qiblaOrbitHint'.tr,
                textAlign: TextAlign.center,
                style: _qiblaTextStyle(context, 17, alpha: .7),
              ),
            ],
          ),
        ),
        // Flexible, so the ring gives way to the text on short canvases.
        AspectRatio(
          aspectRatio: 1,
          child: _orbit(context, _QiblaPalette.of(context)),
        ),
      ],
    ),
  );

  Widget _orbit(BuildContext context, _QiblaPalette palette) => LayoutBuilder(
    builder: (context, constraints) {
      final side = constraints.biggest.shortestSide;
      final ringRadius = side * .46;
      final orbitRadius = side * .325;
      final foreground = palette.foreground;
      // Raw angles keep rotating smoothly across north.
      final worldAngle = _radians(-reading.heading);
      final userAngle = _radians(reading.bearing - reading.heading + 180);
      final square = Size.square(side);
      return Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: square,
            painter: _QiblaOrbitRingPainter(
              ringColor: foreground.withValues(alpha: .28),
              orbitColor: foreground.withValues(alpha: .35),
              zoneColor: palette.accent,
              discColor: palette.accent.withValues(alpha: .16),
              ringRadius: ringRadius,
              orbitRadius: orbitRadius,
              discRadius: side * .17,
            ),
          ),
          // The world rotates with the phone; the letters stay upright.
          Transform.rotate(
            angle: worldAngle,
            child: Stack(
              alignment: Alignment.center,
              children: [
                CustomPaint(
                  size: square,
                  painter: _QiblaOrbitTicksPainter(
                    color: foreground,
                    ringRadius: ringRadius,
                  ),
                ),
                for (var i = 0; i < 4; i++)
                  Transform.translate(
                    offset: _polar((i * 90).toDouble(), side * .39),
                    child: Transform.rotate(
                      angle: -worldAngle,
                      child: Text(
                        _cardinalLabel(i),
                        style: _qiblaTextStyle(context, 16, alpha: .8),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Positioned(
            top: side * .005,
            child: Icon(
              Icons.arrow_drop_down_rounded,
              size: side * .1,
              color: foreground,
            ),
          ),
          // The user, opposite the Qibla's direction, with a sight line.
          Transform.rotate(
            angle: userAngle,
            child: SizedBox.square(
              dimension: 2 * orbitRadius,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  CustomPaint(
                    size: Size.square(2 * orbitRadius),
                    painter: _QiblaSightLinePainter(
                      color: palette.accent.withValues(alpha: .9),
                      length: orbitRadius,
                    ),
                  ),
                  Transform.translate(
                    offset: Offset(0, -orbitRadius),
                    child: Transform.rotate(
                      angle: -userAngle,
                      child: _QiblaYouMarker(
                        size: side * .14,
                        palette: palette,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Container(
            width: side * .34,
            height: side * .34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: palette.accent.withValues(alpha: .16),
            ),
            child: const SizedBox().customSvgWithColor(
              SvgPath.svgHomeKaaba,
              height: side * .15,
              color: palette.accent,
            ),
          ),
        ],
      );
    },
  );
}

/// The fixed parts of the ring: rim, dashed orbit, target zone and disc.
class _QiblaOrbitRingPainter extends CustomPainter {
  const _QiblaOrbitRingPainter({
    required this.ringColor,
    required this.orbitColor,
    required this.zoneColor,
    required this.discColor,
    required this.ringRadius,
    required this.orbitRadius,
    required this.discRadius,
  });

  final Color ringColor;
  final Color orbitColor;
  final Color zoneColor;
  final Color discColor;
  final double ringRadius;
  final double orbitRadius;
  final double discRadius;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    canvas.drawCircle(center, discRadius, Paint()..color = discColor);
    final rim = Rect.fromCircle(center: center, radius: ringRadius);
    canvas.drawCircle(
      center,
      ringRadius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = ringColor,
    );
    canvas.drawArc(
      rim,
      _radians(180 - QiblaOrbitStyle._zoneHalf - 90),
      _radians(2 * QiblaOrbitStyle._zoneHalf),
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 9
        ..strokeCap = StrokeCap.round
        ..color = zoneColor,
    );

    // A dashed circle, as 4px dashes every 11px.
    final orbit = Rect.fromCircle(center: center, radius: orbitRadius);
    final dashPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = orbitColor;
    const pattern = 11.0;
    const dash = 4.0;
    final step = pattern / orbitRadius;
    final count = (2 * math.pi / step).floor();
    for (var i = 0; i < count; i++) {
      canvas.drawArc(orbit, i * step, dash / orbitRadius, false, dashPaint);
    }
  }

  @override
  bool shouldRepaint(_QiblaOrbitRingPainter oldDelegate) =>
      oldDelegate.ringColor != ringColor ||
      oldDelegate.orbitColor != orbitColor ||
      oldDelegate.zoneColor != zoneColor ||
      oldDelegate.discColor != discColor ||
      oldDelegate.ringRadius != ringRadius ||
      oldDelegate.orbitRadius != orbitRadius ||
      oldDelegate.discRadius != discRadius;
}

/// Degree ticks along the rim; drawn rotated with the world.
class _QiblaOrbitTicksPainter extends CustomPainter {
  const _QiblaOrbitTicksPainter({
    required this.color,
    required this.ringRadius,
  });

  final Color color;
  final double ringRadius;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = Paint()
      ..strokeCap = StrokeCap.round
      ..color = color;
    final center = size.center(Offset.zero);
    for (var bearing = 0; bearing < 360; bearing += 15) {
      final isMajor = bearing % 90 == 0;
      canvas.drawLine(
        center + _polar(bearing.toDouble(), ringRadius - (isMajor ? 13 : 7)),
        center + _polar(bearing.toDouble(), ringRadius),
        stroke
          ..strokeWidth = isMajor ? 2 : 1.2
          ..color = color.withValues(alpha: isMajor ? .6 : .3),
      );
    }
  }

  @override
  bool shouldRepaint(_QiblaOrbitTicksPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.ringRadius != ringRadius;
}
