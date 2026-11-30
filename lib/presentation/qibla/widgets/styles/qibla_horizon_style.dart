part of '../../qibla.dart';

/// Horizon style: a camera-like view in which the Kaaba stands on the
/// horizon. Turning the phone slides it sideways until it meets the reticle
/// in the middle of the view.
class QiblaHorizonStyle extends StatelessWidget {
  const QiblaHorizonStyle({super.key, required this.reading});

  /// What the compass currently reports.
  final QiblaReading reading;

  /// Where the cardinal letters start below the bearing tape's ticks.
  static const double _letterTop = 70;

  @override
  Widget build(BuildContext context) {
    final palette = _QiblaPalette.of(context);
    return context.customOrientation(
      Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _tape(context, palette),
          const Gap(8),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: _viewport(context, palette),
            ),
          ),
          const Gap(12),
          _readout(context),
          const Spacer(),
          // _QiblaAccuracyNotice(reading: reading),
        ],
      ),
      Row(
        children: [
          Expanded(child: _readout(context)),
          Expanded(
            child: Column(
              children: [
                _tape(context, palette),
                const Gap(8),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(24),
                    child: _viewport(context, palette),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Where [bearing] sits on the tape, in degrees to the right of the centre.
  double _tapeOffset(int bearing) =>
      QiblaReading.difference(reading.heading, bearing.toDouble());

  /// A ruler of bearings that slides as the phone turns, with the Qibla pinned.
  Widget _tape(BuildContext context, _QiblaPalette palette) => LayoutBuilder(
    builder: (context, constraints) {
      final pixelsPerDegree =
          (constraints.maxWidth / 2 - 12) / QiblaReading.fieldOfView;
      final markerDx =
          reading.offset
              .clamp(-QiblaReading.fieldOfView, QiblaReading.fieldOfView)
              .toDouble() *
          pixelsPerDegree;
      // The ruler has a fixed height; the letters below it grow with
      // the user's text size.
      final letterHeight = MediaQuery.textScalerOf(context).scale(13) * 1.3;
      return SizedBox(
        height: _letterTop + letterHeight + 2,
        child: Stack(
          alignment: Alignment.topCenter,
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: _QiblaTapePainter(
                  color: palette.foreground,
                  heading: reading.heading,
                  pixelsPerDegree: pixelsPerDegree,
                ),
              ),
            ),
            // Ticks end 66px down; the centre line spans the ruler.
            Positioned(
              top: 22,
              bottom: _letterTop + letterHeight + 2 - 66,
              child: Container(width: 2, color: palette.foreground),
            ),
            for (var i = 0; i < 4; i++)
              if (_tapeOffset(i * 90).abs() <= QiblaReading.fieldOfView)
                Transform.translate(
                  offset: Offset(
                    _tapeOffset(i * 90) * pixelsPerDegree,
                    _letterTop,
                  ),
                  child: Text(
                    _cardinalLabel(i),
                    style: _qiblaTextStyle(context, 13, alpha: .7),
                  ),
                ),
            TweenAnimationBuilder<double>(
              tween: Tween(end: markerDx),
              duration: _qiblaMotion(
                context,
                const Duration(milliseconds: 220),
              ),
              curve: Curves.easeOutCubic,
              builder: (context, dx, child) =>
                  Transform.translate(offset: Offset(dx, 0), child: child),
              child: Icon(
                Icons.arrow_drop_down_rounded,
                size: 30,
                color: palette.accent,
              ),
            ),
          ],
        ),
      );
    },
  );

  Widget _viewport(
    BuildContext context,
    _QiblaPalette palette,
  ) => LayoutBuilder(
    builder: (context, constraints) {
      final width = constraints.maxWidth;
      final height = constraints.maxHeight;
      final horizon = height * .6;
      final kaaba = (height * .2).clamp(44.0, 80.0);
      // Never shorter than a stub, even on a very short view.
      final reticleEnd = math.max(horizon - kaaba - 10, height * .3);
      final reticleStart = math.min(height * .06, reticleEnd - 8);
      final reach = width / 2 - kaaba * .75;
      final turn = reading.turn;
      final foreground = palette.foreground;
      final motion = _qiblaMotion(context, const Duration(milliseconds: 200));
      return Stack(
        fit: StackFit.expand,
        alignment: Alignment.topCenter,
        children: [
          CustomPaint(
            painter: _QiblaHorizonScenePainter(
              lineColor: foreground,
              horizon: horizon,
            ),
          ),
          // The Kaaba slides along the horizon; it stops at the view's edge.
          TweenAnimationBuilder<double>(
            tween: Tween(
              end: (reading.offset / QiblaReading.fieldOfView)
                  .clamp(-1.0, 1.0)
                  .toDouble(),
            ),
            duration: _qiblaMotion(context, const Duration(milliseconds: 220)),
            curve: Curves.easeOutCubic,
            builder: (context, fraction, child) {
              final x = width / 2 + reach * fraction;
              return Stack(
                children: [
                  Positioned(
                    left: x - kaaba * .55,
                    top: horizon - 6,
                    child: Container(
                      width: kaaba * 1.1,
                      height: 12,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: palette.accent.withValues(alpha: .3),
                      ),
                    ),
                  ),
                  Positioned(
                    left: x - kaaba / 2,
                    top: horizon - kaaba - 2,
                    child: child!,
                  ),
                ],
              );
            },
            child: const SizedBox().customSvgWithColor(
              SvgPath.svgHomeKaaba,
              height: kaaba,
              color: palette.accent,
            ),
          ),
          // The reticle stops short of the Kaaba so it never crosses it.
          Positioned(
            top: reticleStart,
            bottom: height - reticleEnd,
            child: Container(
              width: 2,
              color: foreground.withValues(alpha: .95),
            ),
          ),
          // Its dot gives way to the lock brackets once aligned.
          Positioned(
            top: horizon - 6,
            child: AnimatedOpacity(
              opacity: turn == null ? 0 : 1,
              duration: motion,
              child: Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: foreground, width: 2),
                ),
              ),
            ),
          ),
          // Lock brackets close on the Kaaba once it is aligned.
          Positioned(
            top: horizon - kaaba * 1.2 - 2,
            child: AnimatedOpacity(
              opacity: turn == null ? 1 : 0,
              duration: motion,
              child: CustomPaint(
                size: Size.square(kaaba * 1.5),
                painter: _QiblaBracketsPainter(color: foreground),
              ),
            ),
          ),
          // Chevrons at the view's edge show which way to keep turning.
          Positioned(
            top: height * .22,
            right: turn == QiblaTurn.right ? 4 : null,
            left: turn == QiblaTurn.left ? 4 : null,
            child: AnimatedOpacity(
              opacity: turn == null ? 0 : 1,
              duration: motion,
              child: Row(
                textDirection: TextDirection.ltr,
                mainAxisSize: MainAxisSize.min,
                children: switch (turn) {
                  QiblaTurn.right => [_chevron(palette, 1)],
                  _ => [_chevron(palette, 1)],
                },
              ),
            ),
          ),
        ],
      );
    },
  );

  Widget _chevron(_QiblaPalette palette, double alpha) => RotatedBox(
    quarterTurns: reading.turn == QiblaTurn.right ? 0 : 2,
    child: customLottieWithColor(
      LottieConstants.assetsLottieArrow,
      width: 66,
      color: palette.accent.withValues(alpha: alpha),
    ),
  );

  /// Degrees to turn under the view, or the confirmation once aligned.
  Widget _readout(BuildContext context) {
    final turn = reading.turn;
    if (turn == null) {
      return Text(
        'qiblaAligned'.tr,
        textAlign: TextAlign.center,
        style: _qiblaTextStyle(context, 30, weight: FontWeight.w800),
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _QiblaTurnArrow(turn: turn),
            const Gap(12),
            Text(
              _degrees(reading.degreesToTurn),
              style: _qiblaTextStyle(context, 52, weight: FontWeight.w800),
            ),
          ],
        ),
        Text(
          _turnHint(turn, degrees: _degrees(reading.degreesToTurn)),
          textAlign: TextAlign.center,
          style: _qiblaTextStyle(context, 20),
        ),
      ],
    );
  }
}

/// The ticks of the bearing tape for the bearings currently in view.
class _QiblaTapePainter extends CustomPainter {
  const _QiblaTapePainter({
    required this.color,
    required this.heading,
    required this.pixelsPerDegree,
  });

  final Color color;
  final double heading;
  final double pixelsPerDegree;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = Paint()
      ..color = color
      ..strokeCap = StrokeCap.round;
    final centre = size.width / 2;
    for (var bearing = 0; bearing < 360; bearing += 15) {
      final offset = QiblaReading.difference(heading, bearing.toDouble());
      if (offset.abs() > QiblaReading.fieldOfView) continue;
      final isMajor = bearing % 90 == 0;
      final x = centre + offset * pixelsPerDegree;
      canvas.drawLine(
        Offset(x, isMajor ? 36 : 46),
        Offset(x, 66),
        stroke
          ..strokeWidth = isMajor ? 2 : 1.2
          ..color = color.withValues(alpha: isMajor ? .6 : .3),
      );
    }
  }

  @override
  bool shouldRepaint(_QiblaTapePainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.heading != heading ||
      oldDelegate.pixelsPerDegree != pixelsPerDegree;
}

/// Sky, ground with a receding grid, and the horizon between them.
class _QiblaHorizonScenePainter extends CustomPainter {
  const _QiblaHorizonScenePainter({
    required this.lineColor,
    required this.horizon,
  });

  final Color lineColor;
  final double horizon;

  @override
  void paint(Canvas canvas, Size size) {
    final sky = Rect.fromLTWH(0, 0, size.width, horizon);
    canvas.drawRect(
      sky,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            lineColor.withValues(alpha: .12),
            lineColor.withValues(alpha: 0),
          ],
        ).createShader(sky),
    );
    final ground = Rect.fromLTRB(0, horizon, size.width, size.height);
    canvas.drawRect(ground, Paint()..color = lineColor.withValues(alpha: .07));

    final grid = Paint()
      ..strokeWidth = 1
      ..color = lineColor.withValues(alpha: .16);
    final vanishing = Offset(size.width / 2, horizon);
    for (final spread in [-1.4, -.8, -.25, .25, .8, 1.4]) {
      canvas.drawLine(
        vanishing,
        Offset(size.width / 2 + spread * size.width, size.height),
        grid,
      );
    }
    final rows = [.06, .13, .23, .36];
    for (final (row, fraction) in rows.indexed) {
      final y = horizon + (size.height - horizon) * fraction;
      canvas.drawLine(
        Offset(0, y),
        Offset(size.width, y),
        Paint()..color = lineColor.withValues(alpha: .14 + row * .03),
      );
    }
    canvas.drawLine(
      Offset(0, horizon),
      Offset(size.width, horizon),
      Paint()
        ..strokeWidth = 1.5
        ..color = lineColor.withValues(alpha: .55),
    );
  }

  @override
  bool shouldRepaint(_QiblaHorizonScenePainter oldDelegate) =>
      oldDelegate.lineColor != lineColor || oldDelegate.horizon != horizon;
}

/// Four corner brackets framing a square.
class _QiblaBracketsPainter extends CustomPainter {
  const _QiblaBracketsPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..color = color;
    final arm = size.width * .24;
    final end = size.width;
    void corner(double x, double y, double towardsX, double towardsY) {
      canvas.drawPath(
        ui.Path()
          ..moveTo(x + towardsX * arm, y)
          ..lineTo(x, y)
          ..lineTo(x, y + towardsY * arm),
        paint,
      );
    }

    corner(0, 0, 1, 1);
    corner(end, 0, -1, 1);
    corner(0, end, 1, -1);
    corner(end, end, -1, -1);
  }

  @override
  bool shouldRepaint(_QiblaBracketsPainter oldDelegate) =>
      oldDelegate.color != color;
}
