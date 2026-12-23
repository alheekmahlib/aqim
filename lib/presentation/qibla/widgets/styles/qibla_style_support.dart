part of '../../qibla.dart';

/// Radians of a clockwise angle given in degrees.
double _radians(double degrees) => degrees * math.pi / 180;

/// The point [distance] away at [bearing] degrees clockwise from the top.
Offset _polar(double bearing, double distance) =>
    Offset.fromDirection(_radians(bearing - 90), distance);

/// An angle for display, as `27°`.
///
/// The isolates keep the degree sign after the digits inside Arabic
/// sentences, where the bidi algorithm would otherwise move it in front.
String _degrees(double value, [int fractionDigits = 0]) =>
    '\u2066${value.toStringAsFixed(fractionDigits)}°\u2069';

/// [_degrees] in the digits of the app's language, as «أندلسي» writes
/// every number.
String _localDegrees(double value, [int fractionDigits = 0]) =>
    _degrees(value, fractionDigits).convertNumbersToCurrentLang();

/// Cairo text in the screen's foreground, as the rest of the Qibla screen.
TextStyle _qiblaTextStyle(
  BuildContext context,
  double size, {
  FontWeight weight = FontWeight.w700,
  double alpha = 1,
}) => TextStyle(
  fontFamily: AppFonts.current,
  fontSize: size,
  height: 1.2,
  fontWeight: weight,
  color: Theme.of(context).colorScheme.inversePrimary.withValues(alpha: alpha),
);

/// [duration], or nothing at all when the user asked for reduced motion.
Duration _qiblaMotion(BuildContext context, Duration duration) =>
    MediaQuery.disableAnimationsOf(context) ? Duration.zero : duration;

/// "Turn right" or "turn left", naming the degrees still to turn when given.
String _turnHint(QiblaTurn turn, {String? degrees}) =>
    (turn == QiblaTurn.right ? 'qiblaTurnRight' : 'qiblaTurnLeft').trParams({
      'degrees': degrees ?? '',
    }).trim();

/// One sentence describing [reading] for screen readers.
String _readingSemantics(QiblaReading reading) => switch (reading.turn) {
  null => 'qiblaSemanticsAligned'.tr,
  QiblaTurn.right => 'qiblaSemanticsRight'.trParams({
    'degrees': reading.degreesToTurn.toStringAsFixed(0),
  }),
  QiblaTurn.left => 'qiblaSemanticsLeft'.trParams({
    'degrees': reading.degreesToTurn.toStringAsFixed(0),
  }),
};

/// The localized name of a cardinal direction; 0 is north, clockwise.
String _cardinalLabel(int index) => const [
  'cardinalNorth',
  'cardinalEast',
  'cardinalSouth',
  'cardinalWest',
][index].tr;

/// Colors the Qibla styles paint with, resolved from the theme's roles only.
class _QiblaPalette {
  const _QiblaPalette({
    required this.foreground,
    required this.onForeground,
    required this.accent,
    required this.secondaryAccent,
    required this.warning,
  });

  /// Text, ticks and the marker disc; [ColorScheme.inversePrimary].
  final Color foreground;

  /// Glyph color on a [foreground] disc.
  final Color onForeground;

  /// Marks the Qibla and the direction to turn.
  final Color accent;

  /// A subdued ornamental color; the copper of the dark themes.
  final Color secondaryAccent;

  /// Marks a compass reading that cannot be trusted.
  final Color warning;

  /// Reads the palette from the active theme.
  factory _QiblaPalette.of(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (context.isAndalus) {
      final p = AndalusPalette.of(context);
      return _QiblaPalette(
        foreground: p.ink,
        onForeground: p.floor,
        accent: p.isDark ? AndalusPalette.coral : p.accent,
        secondaryAccent: AndalusPalette.coral,
        warning: p.accent,
      );
    }
    // The sage `surface` only stands out on a dark container; on the light
    // one the near-black `primary` is the accent that keeps its contrast.
    final onDark = scheme.primaryContainer.computeLuminance() <= .5;
    return _QiblaPalette(
      foreground: scheme.inversePrimary,
      onForeground: onDark ? scheme.primary : scheme.primaryContainer,
      accent: onDark ? scheme.surface : scheme.primary,
      secondaryAccent: onDark ? scheme.inverseSurface : scheme.onSecondary,
      warning: scheme.inverseSurface,
    );
  }
}

/// A straight arrow pointing the way the phone still has to turn.
class _QiblaTurnArrow extends StatelessWidget {
  const _QiblaTurnArrow({required this.turn, this.size = 40});

  final QiblaTurn turn;
  final double size;

  @override
  Widget build(BuildContext context) {
    // Directional Material icons mirror in RTL; the arrow has to keep
    // pointing at the physical side the phone turns to.
    final arrow = Icon(
      Icons.arrow_right_alt_rounded,
      textDirection: TextDirection.ltr,
      size: size,
      color: _QiblaPalette.of(context).accent,
    );
    return turn == QiblaTurn.right
        ? arrow
        : Transform.flip(flipX: true, child: arrow);
  }
}

/// Says which way to turn, or confirms alignment.
class _QiblaStatusBlock extends StatelessWidget {
  const _QiblaStatusBlock({required this.reading});

  final QiblaReading reading;

  @override
  Widget build(BuildContext context) {
    final turn = reading.turn;
    if (turn == null) {
      return Text(
        'qiblaAligned'.tr,
        textAlign: TextAlign.center,
        style: _qiblaTextStyle(context, 22, weight: FontWeight.w800),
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
        Text(_turnHint(turn), style: _qiblaTextStyle(context, 22, alpha: .85)),
      ],
    );
  }
}

/// The Kaaba inside a disc; marks the Qibla on the arc and star styles.
class _QiblaKaabaMarker extends StatelessWidget {
  const _QiblaKaabaMarker({required this.size, required this.palette});

  final double size;
  final _QiblaPalette palette;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: palette.foreground,
    ),
    child: const SizedBox().customSvgWithColor(
      SvgPath.svgHomeKaaba,
      height: size * .6,
      color: palette.onForeground,
    ),
  );
}

/// The user's place on the orbit: a mihrab arch inside a disc.
class _QiblaYouMarker extends StatelessWidget {
  const _QiblaYouMarker({required this.size, required this.palette});

  final double size;
  final _QiblaPalette palette;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: palette.foreground,
    ),
    child: CustomPaint(
      size: Size.square(size * .46),
      painter: _QiblaArchPainter(color: palette.onForeground),
    ),
  );
}

/// A mihrab arch: a round-topped doorway shape.
class _QiblaArchPainter extends CustomPainter {
  const _QiblaArchPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = size.width / 2;
    final arch = ui.Path()
      ..moveTo(0, size.height)
      ..lineTo(0, radius)
      ..arcToPoint(
        Offset(size.width, radius),
        radius: Radius.circular(radius),
        clockwise: true,
      )
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(arch, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_QiblaArchPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Compass quality; stays hidden while the sensor can be trusted unless
/// [alwaysShown], as on the digital style.
// class _QiblaAccuracyNotice extends StatelessWidget {
//   const _QiblaAccuracyNotice({required this.reading, this.alwaysShown = false});

//   final QiblaReading reading;
//   final bool alwaysShown;

//   @override
//   Widget build(BuildContext context) {
//     final reliable = reading.isReliable;
//     if (reliable && !alwaysShown) return const SizedBox.shrink();
//     final palette = _QiblaPalette.of(context);
//     return Container(
//       margin: const EdgeInsets.only(top: 10),
//       padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
//       decoration: BoxDecoration(
//         color: palette.foreground.withValues(alpha: .07),
//         borderRadius: BorderRadius.circular(20),
//         border: Border.all(color: palette.foreground.withValues(alpha: .18)),
//       ),
//       child: Row(
//         mainAxisSize: MainAxisSize.min,
//         children: [
//           Container(
//             width: 12,
//             height: 12,
//             decoration: BoxDecoration(
//               shape: BoxShape.circle,
//               color: reliable ? palette.accent : palette.warning,
//             ),
//           ),
//           const Gap(8),
//           Flexible(
//             child: Text(
//               reliable ? 'qiblaAccuracyHigh'.tr : 'qiblaAccuracyLow'.tr,
//               textAlign: TextAlign.center,
//               style: _qiblaTextStyle(context, 15, alpha: .85),
//             ),
//           ),
//         ],
//       ),
//     );
//   }
// }

/// A dashed stroke running from the centre upwards for [length].
class _QiblaSightLinePainter extends CustomPainter {
  const _QiblaSightLinePainter({required this.color, required this.length});

  final Color color;
  final double length;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;
    const dash = 5.0;
    const step = 10.0;
    final origin = size.center(Offset.zero);
    final end = origin.dy - length;
    for (var y = origin.dy; y > end; y -= step) {
      canvas.drawLine(
        Offset(origin.dx, y),
        Offset(origin.dx, math.max(y - dash, end)),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_QiblaSightLinePainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.length != length;
}
