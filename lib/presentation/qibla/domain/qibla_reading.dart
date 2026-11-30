/// The way the phone still has to turn to face the Qibla.
enum QiblaTurn { left, right }

/// An immutable snapshot of where the Qibla is relative to the phone.
///
/// The UI never reads the compass itself: [QiblaController] builds a reading
/// and the styles only render it, so every angle rule lives here and is
/// testable without widgets.
class QiblaReading {
  const QiblaReading({
    required this.bearing,
    required this.heading,
    this.accuracy = -1,
    this.shouldCalibrate = false,
  });

  /// Bearing of the Qibla from true north, in degrees.
  final double bearing;

  /// Where the top of the phone points, clockwise from true north, in degrees.
  final double heading;

  /// Estimated heading error in degrees; -1 when the sensor cannot tell.
  final double accuracy;

  /// Whether the sensor reports its values as unreliable.
  final bool shouldCalibrate;

  /// Half-width of the window that counts as facing the Qibla, in degrees.
  ///
  /// Mirrors the window the classic needle uses, so both agree on alignment.
  static const double alignmentTolerance = 0.3;

  /// Heading error, in degrees, above which a reading cannot be trusted.
  static const double unreliableAccuracy = 15;

  /// Degrees shown to either side of the top on the arc-based styles.
  static const double arcSweep = 125;

  /// Degrees that span the full width of the horizon view.
  static const double fieldOfView = 60;

  /// Signed shortest angle from the phone's heading to the Qibla.
  ///
  /// Positive means the Qibla is to the right of where the phone points.
  double get offset => difference(heading, bearing);

  /// Whether the phone points at the Qibla within [alignmentTolerance].
  bool get isAligned => offset.abs() <= alignmentTolerance;

  /// The turn still needed to face the Qibla, or `null` once aligned.
  QiblaTurn? get turn {
    if (isAligned) return null;
    return offset > 0 ? QiblaTurn.right : QiblaTurn.left;
  }

  /// How many degrees remain to turn; always between 0 and 180.
  double get degreesToTurn => offset.abs();

  /// Whether the heading is accurate enough to guide by.
  bool get isReliable =>
      !shouldCalibrate && (accuracy < 0 || accuracy <= unreliableAccuracy);

  /// Shortest signed angle from [from] to [to], wrapped into (-180, 180].
  static double difference(double from, double to) {
    var delta = (to - from) % 360;
    if (delta > 180) delta -= 360;
    return delta;
  }
}
