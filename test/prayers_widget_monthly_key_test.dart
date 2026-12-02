import 'package:aqim/core/widgets/home_widget/home_widget.dart';
import 'package:flutter_test/flutter_test.dart';

/// عقد مشترك بين Dart والويدجت الأصلي: PrayerWidget.kt (أندرويد) وProvider.swift
/// (iOS/macOS) يقرآن ملف الشهر من هذا المفتاح — والشهر بلا حشو صفر. خالفه
/// أندرويد قبل 1 ديسمبر 2026 فتجمد الويدجت في أول يوم من كل شهر.
void main() {
  test('مفتاح شهر ديسمبر', () {
    expect(monthlyWidgetStorageKey(2026, 12), 'monthly_prayer_times_2026_12');
  });

  test('مفتاح شهر يناير بلا حشو صفر', () {
    expect(monthlyWidgetStorageKey(2027, 1), 'monthly_prayer_times_2027_1');
  });
}
