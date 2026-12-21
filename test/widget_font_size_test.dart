import 'dart:io';

import 'package:aqim/core/widgets/home_widget/widget_appearance_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// `widgetFontScale` عقد بين Dart وWidgetFont.kt وWidgetFont.swift.
void main() {
  test('أحجام الخط متصاعدة وضمن حدود المنصتين', () {
    final scales = WidgetFontSize.values.map((f) => f.scale).toList();
    expect(scales, [...scales]..sort());
    expect(WidgetFontSize.normal.scale, 1);
    expect(scales.first, greaterThanOrEqualTo(.8));
    expect(scales.last, lessThanOrEqualTo(1.4));
  });

  test('المنصتان تقرآن المفتاح نفسه بالحدود نفسها', () {
    final kotlin = File(
      'android/app/src/main/java/com/alheekmah/alheekmahLibrary/WidgetFont.kt',
    ).readAsStringSync();
    final swift = File(
      'ios/prayer_widgetExtension/WidgetFont.swift',
    ).readAsStringSync();
    expect(kotlin, contains('"widgetFontScale"'));
    expect(kotlin, contains('MIN = 0.8f'));
    expect(kotlin, contains('MAX = 1.4f'));
    expect(swift, contains('"widgetFontScale"'));
    expect(swift, contains('0.8...1.4'));
  });
}
