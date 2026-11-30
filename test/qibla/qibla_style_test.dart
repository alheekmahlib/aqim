import 'package:aqim/presentation/qibla/domain/qibla_style.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every style persists under a distinct, non-empty id', () {
    final ids = QiblaStyle.values.map((style) => style.id).toList();

    expect(ids.toSet().length, ids.length);
    expect(ids, everyElement(isNotEmpty));
  });

  test('round-trips every style through its persisted id', () {
    for (final style in QiblaStyle.values) {
      expect(QiblaStyle.fromId(style.id), style);
    }
  });

  test('falls back to the default style for an unknown id', () {
    expect(QiblaStyle.fromId('ornate'), QiblaStyle.fallback);
  });

  test('falls back to the default style when nothing was persisted', () {
    expect(QiblaStyle.fromId(null), QiblaStyle.fallback);
  });

  test('the default style is the classic needle', () {
    expect(QiblaStyle.fallback, QiblaStyle.classic);
  });
}
