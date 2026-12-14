import 'notification_plan_inputs.dart';

/// متى تُبنى الخطة وتُطبَّق من جديد، ومتى يكفي ما طُبّق.
abstract final class NotificationSyncPolicy {
  /// iOS: المطبّق الأصلي يملأ الخانات من الخطة المحفوظة وحده، فلا تُبنى من
  /// جديد إلا حين يبقى منها أقل من هذا.
  static const int iosRebuildBelowDays = 14;

  /// هل تُبنى الخطة الآن؟
  ///
  /// - [force]، أو تغيّر التوقيع (إعداد أو موقع أو لغة أو منطق البناء)، أو لا
  ///   خطة محفوظة: نعم.
  /// - iOS: حين يقصر المتبقي من الخطة عن [iosRebuildBelowDays].
  /// - أندرويد وmacOS: مرة كل يوم، فيُضاف اليوم الجديد في آخر الأفق (بضع
  ///   عمليات بفضل مطبّق الفروق).
  static bool needsRebuild({
    required NotificationPlatform platform,
    required String signature,
    required DateTime now,
    String? storedSignature,
    DateTime? planUntil,
    DateTime? builtAt,
    bool force = false,
  }) {
    if (force || storedSignature != signature || planUntil == null) {
      return true;
    }
    final local = now.toLocal();
    switch (platform) {
      case NotificationPlatform.ios:
        final remaining = _calendarDaysBetween(local, planUntil.toLocal());
        return remaining < iosRebuildBelowDays;
      case NotificationPlatform.android:
      case NotificationPlatform.macos:
        if (builtAt == null) return true;
        final built = builtAt.toLocal();
        return built.year != local.year ||
            built.month != local.month ||
            built.day != local.day;
    }
  }

  /// أيام تقويمية صرفة، فلا يقتطع تغيّر التوقيت الصيفي يومًا.
  static int _calendarDaysBetween(DateTime from, DateTime to) => DateTime.utc(
    to.year,
    to.month,
    to.day,
  ).difference(DateTime.utc(from.year, from.month, from.day)).inDays;
}
