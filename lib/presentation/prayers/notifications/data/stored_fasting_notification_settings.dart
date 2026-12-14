import 'package:get_storage/get_storage.dart';

import '../domain/notification_plan_inputs.dart';

/// مفاتيح إعدادات تنبيهات الصيام في التخزين؛ يكتبها `RamadanController`
/// ويقرؤها باني الخطة (في الواجهة وفي عزل الخلفية).
abstract final class FastingNotificationStorageKeys {
  static const String suhoor = 'ramadan_suhoor_notification';
  static const String iftar = 'ramadan_iftar_notification';
  static const String lastTenNights = 'ramadan_last_ten_notification';
  static const String suhoorMinutes = 'ramadan_suhoor_minutes';
  static const String iftarMinutes = 'ramadan_iftar_minutes';

  /// تعديل المستخدم للتاريخ الهجري بالأيام.
  static const String hijriAdjustDays = 'adjustHijriDays';
}

/// يقرأ إعدادات تنبيهات الصيام من التخزين مباشرة، دون المتحكم.
FastingNotificationSettings readStoredFastingNotificationSettings(
  GetStorage box,
) {
  return FastingNotificationSettings(
    suhoorEnabled:
        box.read<bool>(FastingNotificationStorageKeys.suhoor) ?? false,
    iftarEnabled: box.read<bool>(FastingNotificationStorageKeys.iftar) ?? false,
    lastTenNightsEnabled:
        box.read<bool>(FastingNotificationStorageKeys.lastTenNights) ?? false,
    suhoorMinutes:
        box.read<int>(FastingNotificationStorageKeys.suhoorMinutes) ?? 60,
    iftarMinutes:
        box.read<int>(FastingNotificationStorageKeys.iftarMinutes) ?? 30,
  );
}
