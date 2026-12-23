import 'dart:io';

import 'package:aqim/core/widgets/home_widget/widget_appearance_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// `widgetDesign` عقد بين Dart وWidgetSettings.kt وWidgetTheme.swift.
void main() {
  const kotlinDir = 'android/app/src/main/java/com/alheekmah/alheekmahLibrary';
  const swiftDir = 'ios/prayer_widgetExtension';
  String read(String path) => File(path).readAsStringSync();

  test('«مثل التطبيق» يتبع ثيم التطبيق، وغيره ثابت', () {
    for (final app in [true, false]) {
      expect(WidgetDesign.app.isAndalus(appIsAndalus: app), app);
      expect(WidgetDesign.classic.isAndalus(appIsAndalus: app), isFalse);
      expect(WidgetDesign.andalus.isAndalus(appIsAndalus: app), isTrue);
    }
  });

  test('المنصات تقرأ المفتاح نفسه والقيمة نفسها', () {
    final service = read(
      'lib/core/widgets/home_widget/widget_appearance_service.dart',
    );
    final kotlin = read('$kotlinDir/WidgetSettings.kt');
    final swift = read('$swiftDir/WidgetTheme.swift');
    expect(service, contains("'widgetDesign'"));
    expect(service, contains("'andalus'"));
    expect(kotlin, contains('getString("widgetDesign", null) == "andalus"'));
    expect(swift, contains('"widgetDesign"'));
    expect(swift, matches(RegExp(r'case classic, andalus')));
  });

  test('ألوان المنصتين الأندلسية واحدة', () {
    Set<String> hex(String source) => RegExp(
      r'(?:0xFF|")([0-9A-F]{6})\b',
    ).allMatches(source).map((m) => m[1]!).toSet();

    final kotlin = hex(read('$kotlinDir/AndalusWidget.kt'));
    final swift = hex(read('$swiftDir/WidgetTheme.swift'));
    expect(kotlin, hasLength(greaterThan(15)));
    expect(kotlin.difference(swift), isEmpty);
  });
}
