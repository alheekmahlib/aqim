part of '../../qibla.dart';

/// Star style: an eight-pointed star (rabʿ al-hizb) frames a world ring,
/// and a ray from the centre carries the Kaaba marker. Bringing the marker
/// to the notch at the top faces the Qibla.
class QiblaStarStyle extends StatelessWidget {
  const QiblaStarStyle({super.key, required this.reading});

  /// What the compass currently reports.
  final QiblaReading reading;

  @override
  /// Needs a bounded height, which the frame's `Expanded` provides.
  @override
  Widget build(BuildContext context) => Column(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      _QiblaStatusBlock(reading: reading),
      const Gap(8),
      // Flexible, so the star gives way to the text on short canvases.
      Flexible(
        child: AspectRatio(
          aspectRatio: 1,
          child: _star(context, _QiblaPalette.of(context)),
        ),
      ),
      // _QiblaAccuracyNotice(reading: reading),
    ],
  );

  Widget _star(BuildContext context, _QiblaPalette palette) => LayoutBuilder(
    builder: (context, constraints) {
      final side = constraints.biggest.shortestSide;
      final foreground = palette.foreground;
      final markerRadius = side * .168;
      // Raw angles keep rotating smoothly across north.
      final worldAngle = _radians(-reading.heading);
      final markerAngle = _radians(reading.bearing - reading.heading);
      final square = Size.square(side);
      final marker = Stack(
        alignment: Alignment.center,
        children: [
          AnimatedOpacity(
            opacity: reading.isAligned ? 1 : 0,
            duration: _qiblaMotion(context, const Duration(milliseconds: 200)),
            child: Container(
              width: side * .17,
              height: side * .17,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: palette.accent.withValues(alpha: .28),
              ),
            ),
          ),
          _QiblaKaabaMarker(size: side * .125, palette: palette),
        ],
      );
      return Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: square,
            painter: _QiblaStarFramePainter(
              lineColor: foreground,
              accentColor: palette.secondaryAccent,
              radius: side * .46,
              tipRadius: side * .435,
              octagonRadius: side * .19,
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
                  painter: _QiblaStarTicksPainter(
                    color: foreground,
                    innerRadius: side * .245,
                    majorRadius: side * .282,
                    minorRadius: side * .268,
                  ),
                ),
                for (var i = 0; i < 4; i++)
                  Transform.translate(
                    offset: _polar((i * 90).toDouble(), side * .215),
                    child: Transform.rotate(
                      angle: -worldAngle,
                      child: Text(
                        _cardinalLabel(i),
                        style:
                            _qiblaTextStyle(
                              context,
                              15,
                              weight: FontWeight.w800,
                            ).copyWith(
                              color: i == 0
                                  ? palette.secondaryAccent
                                  : foreground.withValues(alpha: .75),
                            ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Transform.rotate(
            angle: markerAngle,
            child: SizedBox.square(
              dimension: 2 * markerRadius,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  CustomPaint(
                    size: Size.square(2 * markerRadius),
                    painter: _QiblaStarRayPainter(
                      color: palette.accent,
                      length: markerRadius,
                    ),
                  ),
                  Transform.translate(
                    offset: Offset(0, -markerRadius),
                    child: Transform.rotate(angle: -markerAngle, child: marker),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            top: 0,
            child: Icon(
              Icons.arrow_drop_down_rounded,
              size: side * .09,
              color: foreground,
            ),
          ),
        ],
      );
    },
  );
}

/// Outer rim, the two squares of the star, their radii and the inner octagon.
class _QiblaStarFramePainter extends CustomPainter {
  const _QiblaStarFramePainter({
    required this.lineColor,
    required this.accentColor,
    required this.radius,
    required this.tipRadius,
    required this.octagonRadius,
  });

  final Color lineColor;
  final Color accentColor;
  final double radius;
  final double tipRadius;
  final double octagonRadius;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..color = lineColor.withValues(alpha: .18),
    );

    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = lineColor.withValues(alpha: .42);
    ui.Path square(int firstBearing) {
      final path = ui.Path();
      for (var corner = 0; corner < 4; corner++) {
        final point =
            center + _polar((firstBearing + corner * 90).toDouble(), tipRadius);
        if (corner == 0) {
          path.moveTo(point.dx, point.dy);
        } else {
          path.lineTo(point.dx, point.dy);
        }
      }
      return path..close();
    }

    // One square's fill tints the star; the other only adds its outline.
    canvas.drawPath(
      square(45),
      Paint()..color = lineColor.withValues(alpha: .035),
    );
    canvas.drawPath(square(45), stroke);
    canvas.drawPath(square(0), stroke);

    final radiusPaint = Paint()..color = lineColor.withValues(alpha: .12);
    for (var bearing = 0; bearing < 360; bearing += 45) {
      canvas.drawLine(
        center + _polar(bearing.toDouble(), octagonRadius),
        center + _polar(bearing.toDouble(), tipRadius),
        radiusPaint,
      );
    }

    final octagon = ui.Path();
    for (var vertex = 0; vertex < 8; vertex++) {
      final point = center + _polar((22.5 + vertex * 45), octagonRadius);
      if (vertex == 0) {
        octagon.moveTo(point.dx, point.dy);
      } else {
        octagon.lineTo(point.dx, point.dy);
      }
    }
    canvas.drawPath(
      octagon..close(),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = accentColor.withValues(alpha: .85),
    );
  }

  @override
  bool shouldRepaint(_QiblaStarFramePainter oldDelegate) =>
      oldDelegate.lineColor != lineColor ||
      oldDelegate.accentColor != accentColor ||
      oldDelegate.radius != radius ||
      oldDelegate.tipRadius != tipRadius ||
      oldDelegate.octagonRadius != octagonRadius;
}

/// Degree ticks between the letters and the star; drawn rotated with the world.
class _QiblaStarTicksPainter extends CustomPainter {
  const _QiblaStarTicksPainter({
    required this.color,
    required this.innerRadius,
    required this.majorRadius,
    required this.minorRadius,
  });

  final Color color;
  final double innerRadius;
  final double majorRadius;
  final double minorRadius;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = Paint()
      ..strokeCap = StrokeCap.round
      ..color = color;
    final center = size.center(Offset.zero);
    for (var bearing = 0; bearing < 360; bearing += 15) {
      final isMajor = bearing % 90 == 0;
      canvas.drawLine(
        center + _polar(bearing.toDouble(), innerRadius),
        center +
            _polar(bearing.toDouble(), isMajor ? majorRadius : minorRadius),
        stroke
          ..strokeWidth = isMajor ? 2 : 1.2
          ..color = color.withValues(alpha: isMajor ? .6 : .3),
      );
    }
  }

  @override
  bool shouldRepaint(_QiblaStarTicksPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.innerRadius != innerRadius ||
      oldDelegate.majorRadius != majorRadius ||
      oldDelegate.minorRadius != minorRadius;
}

/// A solid ray from the centre dot up to the Kaaba marker.
class _QiblaStarRayPainter extends CustomPainter {
  const _QiblaStarRayPainter({required this.color, required this.length});

  final Color color;
  final double length;

  @override
  void paint(Canvas canvas, Size size) {
    final origin = size.center(Offset.zero);
    final paint = Paint()..color = color;
    canvas.drawLine(origin, origin - Offset(0, length), paint..strokeWidth = 3);
    canvas.drawCircle(origin, size.width * .035, paint);
  }

  @override
  bool shouldRepaint(_QiblaStarRayPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.length != length;
}
