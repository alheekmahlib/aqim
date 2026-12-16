import 'package:flutter/foundation.dart';
import 'package:home_widget/home_widget.dart';

import '../../services/macos_widget_service.dart';
import '../../utils/constants/string_constants.dart';

/// ودجت الصلاة تقرأ مفاتيح المظهر والمحتوى على iOS وأندرويد وmacOS.
bool get prayerWidgetsSupported =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.macOS);

/// يطلب إعادة رسم ودجات أقم: `prayerWidget` و`hijriWidget` و`prayerLogWidget` على iOS (وكل ودجات
/// macOS)، ومزوّدو أندرويد الكبير والصغير و`HijriWidget` و`PrayerLogWidget`.
Future<void> reloadPrayerWidgets() async {
  if (defaultTargetPlatform == TargetPlatform.macOS) {
    await MacOSWidgetService.instance.reloadAllTimelines();
  } else if (defaultTargetPlatform == TargetPlatform.android) {
    for (final provider in const [
      'com.alheekmah.alheekmahLibrary.PrayerWidget',
      'com.alheekmah.alheekmahLibrary.PrayerWidgetSmall',
    ]) {
      await HomeWidget.updateWidget(
        androidName: StringConstants.androidPrayersWidget,
        qualifiedAndroidName: provider,
      );
    }
    await HomeWidget.updateWidget(
      androidName: StringConstants.androidHijriWidget,
      qualifiedAndroidName: 'com.alheekmah.alheekmahLibrary.HijriWidget',
    );
    await HomeWidget.updateWidget(
      androidName: StringConstants.androidPrayerLogWidget,
      qualifiedAndroidName: 'com.alheekmah.alheekmahLibrary.PrayerLogWidget',
    );
  } else {
    await HomeWidget.updateWidget(iOSName: StringConstants.iosPrayersWidget);
    await HomeWidget.updateWidget(iOSName: StringConstants.iosHijriWidget);
    await HomeWidget.updateWidget(iOSName: StringConstants.iosPrayerLogWidget);
  }
}
