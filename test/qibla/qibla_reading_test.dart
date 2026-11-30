import 'package:aqim/presentation/qibla/domain/qibla_reading.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const qiblaWest = 299.3;
  const facingNorthWest = 272.0;

  group('QiblaReading offset', () {
    test('is positive when the Qibla is to the right of the heading', () {
      const reading = QiblaReading(
        bearing: qiblaWest,
        heading: facingNorthWest,
      );

      expect(reading.offset, closeTo(27.3, 1e-9));
    });

    test('is negative when the Qibla is to the left of the heading', () {
      const reading = QiblaReading(
        bearing: facingNorthWest,
        heading: qiblaWest,
      );

      expect(reading.offset, closeTo(-27.3, 1e-9));
    });

    test('wraps across north instead of reporting almost a full turn', () {
      const toTheRight = QiblaReading(bearing: 0.2, heading: 359.9);
      const toTheLeft = QiblaReading(bearing: 359.9, heading: 0.2);

      expect(toTheRight.offset, closeTo(0.3, 1e-9));
      expect(toTheLeft.offset, closeTo(-0.3, 1e-9));
    });

    test('never exceeds half a turn', () {
      const reading = QiblaReading(bearing: 90, heading: 270);

      expect(reading.offset.abs(), lessThanOrEqualTo(180));
    });
  });

  group('QiblaReading difference', () {
    test('is zero for equal angles', () {
      expect(QiblaReading.difference(123.4, 123.4), 0);
    });

    test('stays inside (-180, 180] for angles a full turn apart', () {
      expect(QiblaReading.difference(10, 370), 0);
      expect(QiblaReading.difference(370, 10), 0);
      expect(QiblaReading.difference(-30, 150), 180);
    });
  });

  group('QiblaReading alignment', () {
    test('is aligned on the tolerance edge', () {
      // 0.3 is the same double as the tolerance, so the edge is exact here.
      const reading = QiblaReading(bearing: 0.3, heading: 0);

      expect(reading.isAligned, isTrue);
      expect(reading.turn, isNull);
    });

    test('is not aligned just outside the tolerance', () {
      const reading = QiblaReading(bearing: 0.31, heading: 0);

      expect(reading.isAligned, isFalse);
      expect(reading.turn, QiblaTurn.right);
    });

    test('is aligned across north', () {
      const reading = QiblaReading(bearing: 0.1, heading: 359.95);

      expect(reading.isAligned, isTrue);
    });

    test('turns left when the Qibla is to the left', () {
      const reading = QiblaReading(
        bearing: facingNorthWest,
        heading: qiblaWest,
      );

      expect(reading.turn, QiblaTurn.left);
    });

    test('reports the remaining degrees as a positive distance', () {
      const reading = QiblaReading(
        bearing: facingNorthWest,
        heading: qiblaWest,
      );

      expect(reading.degreesToTurn, closeTo(27.3, 1e-9));
    });
  });

  group('QiblaReading reliability', () {
    test('is reliable when the sensor cannot estimate its error', () {
      const reading = QiblaReading(bearing: 0, heading: 0);

      expect(reading.isReliable, isTrue);
    });

    test('is reliable up to the accuracy limit', () {
      const reading = QiblaReading(
        bearing: 0,
        heading: 0,
        accuracy: QiblaReading.unreliableAccuracy,
      );

      expect(reading.isReliable, isTrue);
    });

    test('is unreliable beyond the accuracy limit', () {
      const reading = QiblaReading(
        bearing: 0,
        heading: 0,
        accuracy: QiblaReading.unreliableAccuracy + 0.1,
      );

      expect(reading.isReliable, isFalse);
    });

    test('is unreliable when the sensor asks for calibration', () {
      const reading = QiblaReading(
        bearing: 0,
        heading: 0,
        shouldCalibrate: true,
      );

      expect(reading.isReliable, isFalse);
    });
  });
}
