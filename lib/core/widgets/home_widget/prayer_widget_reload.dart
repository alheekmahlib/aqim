import 'package:flutter/foundation.dart';
import 'package:home_widget/home_widget.dart';

import '../../utils/constants/string_constants.dart';

/// ودجت الصلاة تقرأ مفاتيح المظهر والمحتوى على iOS وأندرويد.
bool get prayerWidgetsSupported =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.android);

/// يطلب إعادة رسم ودجات أقم: `prayerWidget` و`hijriWidget` على iOS، ومزوّدا أندرويد الكبير والصغير.
Future<void> reloadPrayerWidgets() async {
  if (defaultTargetPlatform == TargetPlatform.android) {
    for (final provider in const [
      'com.alheekmah.alheekmahLibrary.PrayerWidget',
      'com.alheekmah.alheekmahLibrary.PrayerWidgetSmall',
    ]) {
      await HomeWidget.updateWidget(
        androidName: StringConstants.androidPrayersWidget,
        qualifiedAndroidName: provider,
      );
    }
  } else {
    await HomeWidget.updateWidget(iOSName: StringConstants.iosPrayersWidget);
    await HomeWidget.updateWidget(iOSName: StringConstants.iosHijriWidget);
  }
}
