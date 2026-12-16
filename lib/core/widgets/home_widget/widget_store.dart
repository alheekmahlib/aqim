import 'package:flutter/foundation.dart';
import 'package:home_widget/home_widget.dart';

import '../../services/macos_widget_service.dart';
import '../../utils/constants/string_constants.dart';

/// مخزن الودجات المشترك بمفاتيح واحدة في المنصات الثلاث: HomeWidget في iOS وأندرويد،
/// وقناة [MacOSWidgetService] في macOS لأن HomeWidget لا يدعمه.
class WidgetStore {
  WidgetStore._();

  static bool get _isMacOS =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.macOS;

  /// يُستدعى قبل القراءة والكتابة.
  static Future<void> prepare() async {
    if (!_isMacOS) await HomeWidget.setAppGroupId(StringConstants.groupId);
  }

  static Future<T?> read<T>(String key) => _isMacOS
      ? MacOSWidgetService.instance.getWidgetData<T>(key)
      : HomeWidget.getWidgetData<T>(key);

  static Future<void> save<T>(String key, T? value) async {
    if (_isMacOS) {
      await MacOSWidgetService.instance.saveWidgetData({key: value});
    } else {
      await HomeWidget.saveWidgetData<T>(key, value);
    }
  }
}
