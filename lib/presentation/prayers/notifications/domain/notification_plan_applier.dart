import 'notification_plan.dart';

/// حال نافذة الإشعارات المجدولة فعلًا لدى المنصة.
class NotificationWindowStatus {
  const NotificationWindowStatus({
    this.scheduledUntil,
    this.planUntil,
    this.pendingCount,
  });

  /// موعد آخر إشعار من الخطة مجدول الآن (دون تذكير «افتح التطبيق»).
  final DateTime? scheduledUntil;

  /// نهاية أفق الخطة المحفوظة.
  final DateTime? planUntil;

  /// كل الإشعارات المؤجلة لدى المنصة؛ null إن تعذرت قراءتها.
  final int? pendingCount;
}

/// نتيجة تطبيق خطة: كم أُلغي وكم جُدول، لقياس الكلفة في السجل.
class NotificationApplyResult {
  const NotificationApplyResult({
    required this.removed,
    required this.added,
    required this.status,
  });

  final int removed;
  final int added;
  final NotificationWindowStatus status;
}

/// يحوّل الخطة إلى إشعارات مجدولة لدى المنصة، بأقل عدد من العمليات.
abstract interface class NotificationPlanApplier {
  /// يجعل المجدول مطابقًا لـ[plan]: يلغي ما خرج منها أولًا ثم يجدول الجديد
  /// والمتغيّر وحده، فلا يتجاوز العدد حد المنصة ولو لحظيًا.
  Future<NotificationApplyResult> apply(NotificationPlan plan);

  /// يملأ النافذة من الخطة المحفوظة دون بنائها من جديد. على iOS يملأ المطبّق
  /// الأصلي الخانات الـ64؛ وعلى غيره لا عمل له (الخطة كلها مجدولة).
  Future<void> topUp();

  Future<NotificationWindowStatus> status();
}

/// تخزين بسيط بمفاتيح، يحفظ فيه المطبّق والمزامنة ما طُبّق آخر مرة.
abstract interface class NotificationSyncStore {
  T? read<T>(String key);
  Future<void> write(String key, Object? value);
}
