import 'dart:convert';
import 'dart:developer';

import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:home_widget/home_widget.dart';

import '../../utils/constants/string_constants.dart';
import 'prayer_widget_reload.dart';

/// بيانات ودجت «التاريخ الهجري» ووضع رمضان في ودجت الصلاة. الودجت تحسب التاريخ
/// بنفسها، فلا تحتاج من التطبيق إلا تعديل المستخدم للتاريخ ونصوصها بلغة التطبيق.
class HijriWidgetService {
  HijriWidgetService._();

  /// عقد مع `HijriAdjustment` في HijriCalendar.swift: يسري على كل الودجات.
  static const adjustKey = 'widgetHijriAdjust';

  /// عقد مع `HijriStrings` في HijriCalendar.swift.
  static const stringsKey = 'widgetHijriStrings';

  static const _stringKeys = [
    'widgetToday',
    'widgetTomorrow',
    'widgetNextOccasion',
    'widgetDayOfFormat',
    'widgetDayInFormat',
    'widgetDaysFormat',
    'widgetInFormat',
    'widgetOcc_ramadan',
    'widgetOcc_lastTen',
    'widgetOcc_eidFitr',
    'widgetOcc_dhulHijjahTen',
    'widgetOcc_arafah',
    'widgetOcc_eidAdha',
    'widgetOcc_tashreeq',
    'widgetOcc_newYear',
    'widgetOcc_ashura',
    'widgetOcc_whiteDays',
    // وضع رمضان في ودجت الصلاة (RamadanMode.swift).
    'Maghrib',
    'ramadanMaghribName',
    'widgetSuhoor',
    'widgetUntilFormat',
    'widgetRamadanDayFormat',
    'widgetRamadanNightFormat',
  ];

  /// يكتب التعديل والنصوص؛ يُستدعى مع كل مزامنة لودجت الصلاة وعند تغيير التعديل.
  static Future<void> sync({bool reload = false}) async {
    if (!prayerWidgetsSupported) return;
    try {
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        await HomeWidget.setAppGroupId(StringConstants.groupId);
      }
      final adjust = GetStorage().read<int>('adjustHijriDays') ?? 0;
      await HomeWidget.saveWidgetData<int>(adjustKey, adjust);
      await HomeWidget.saveWidgetData<String>(
        stringsKey,
        jsonEncode({for (final key in _stringKeys) key: key.tr}),
      );
      if (reload) await reloadPrayerWidgets();
    } catch (e) {
      log('Failed to sync Hijri widget: $e', name: 'HijriWidgetService');
    }
  }
}
