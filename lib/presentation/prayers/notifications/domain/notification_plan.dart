import 'planned_notification.dart';

/// خطة إشعارات مبنية: العناصر مرتبة بوقت الإطلاق، وآخرها تذكير «افتح
/// التطبيق» إن وُجدت عناصر.
class NotificationPlan {
  NotificationPlan({
    required this.signature,
    required this.planUntil,
    required List<PlannedNotification> notifications,
  }) : notifications = List.unmodifiable(notifications);

  /// توقيع المدخلات ونسخة منطق البناء؛ إن لم يتغير فلا داعي لإعادة البناء.
  final String signature;

  /// نهاية أفق الخطة (منتصف ليل اليوم التالي لآخر يوم فيها، بتوقيت الجهاز).
  final DateTime planUntil;

  final List<PlannedNotification> notifications;

  /// العناصر عدا تذكير «افتح التطبيق».
  Iterable<PlannedNotification> get entries =>
      notifications.where((n) => n.kind != PlannedNotificationKind.openApp);

  /// تذكير «افتح التطبيق» إن وُجد.
  PlannedNotification? get openAppReminder {
    for (final n in notifications) {
      if (n.kind == PlannedNotificationKind.openApp) return n;
    }
    return null;
  }
}
