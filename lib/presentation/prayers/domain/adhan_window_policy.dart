import 'dart:math' show max;

/// قرارات نقيّة (بلا Flutter ولا تخزين) لاستمرارية نافذة إشعارات الأذان.
///
/// النافذة = إشعارات الأذان المجدولة مسبقًا للأيام القادمة ضمن خانات iOS
/// الـ64. تُملأ من جديد حين يبقى منها أقل من نصف الأفق (وبما لا يبقى دون
/// يومين مغطيين)، فلا تفرغ أبدًا ما دام iOS يوقظ التطبيق بين حين وآخر،
/// وكل إشعار يُجدول يبقى بوقته الدقيق.
class AdhanWindowPolicy {
  const AdhanWindowPolicy._();

  /// يُعاد الملء حين يبقى أقل من هذه النسبة من الأفق.
  static const double refillBelowFraction = 0.5;

  /// أقل عدد أيام مغطاة يجب أن يتبقى لحظة بدء الملء: أرضية أمان تمنع أن
  /// يقتصر الهامش على يوم واحد في الآفاق الصغيرة (4 أيام في رمضان مع كل
  /// الميزات). الجدولة idempotent فلا تكلفة للملء المبكر.
  static const int minCoveredDaysAtRefill = 2;

  /// خانات منشورات الخادم المحجوزة على iOS؛ تطابق `IqamaSchedulePolicy.reservedSlots`.
  static const int reservedPostSlots = 4;

  /// آخر يوم تغطيه النافذة المملوءة اليوم: اليوم + الأفق − 1 (عند منتصف الليل).
  ///
  /// يُحسب بأيام التقويم لا بـ`Duration` كي لا يزيحه تغيّر التوقيت (DST)
  /// يومًا إلى الخلف فيصير الأفق يبدو أقصر مما هو.
  static DateTime lastCoveredDay({
    required DateTime now,
    required int horizonDays,
  }) {
    return DateTime(now.year, now.month, now.day + horizonDays - 1);
  }

  /// هل يلزم إعادة ملء النافذة؟ لا شيء يُملأ بلا أفق، وكل شيء يُملأ بلا سجل.
  static bool needsRefill({
    required DateTime now,
    required int horizonDays,
    DateTime? scheduledUntil,
  }) {
    if (horizonDays <= 0) return false;
    if (scheduledUntil == null) return true;
    // أيام تقويمية صرفة (UTC): فرق الساعة الذي يطرأ مع تغيّر التوقيت لا
    // يُقتطع يومًا فيُحسب المتبقي أقل مما هو.
    final remainingDays =
        DateTime.utc(
          scheduledUntil.year,
          scheduledUntil.month,
          scheduledUntil.day,
        ).difference(DateTime.utc(now.year, now.month, now.day)).inDays +
        1;
    // نصف الأفق، وبما يضمن بقاء [minCoveredDaysAtRefill] يومًا مغطى عند الملء.
    final threshold = max(
      (horizonDays * refillBelowFraction).ceil(),
      minCoveredDaysAtRefill + 1,
    );
    return remainingDays < threshold;
  }

  /// يحوّل القيمة المخزنة (ISO-8601) إلى تاريخ؛ null إن كانت فارغة أو فاسدة.
  static DateTime? parseScheduledUntil(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    return DateTime.tryParse(raw);
  }

  /// هل تُطلب استيقاظات الخلفية لأجل الإشعارات؟ iOS فقط، ومع إشعارات مفعّلة،
  /// وحين يكون تحديد الموقع مفعّلًا: من أطفأه لا تُحمَّل مواقيته من الكاش في
  /// عملية جديدة (AdhanController يملأ الحالة للموقع المفعّل فقط)، فلا تنفعه
  /// الخلفية. يُسقَط شرط الموقع حين يُملأ من الكاش لمن أطفأه.
  static bool shouldRunBackgroundTasks({
    required bool isIOS,
    required int enabledNotificationCount,
    required bool locationActive,
  }) {
    return isIOS && enabledNotificationCount > 0 && locationActive;
  }

  /// أحدث [count] عنصرًا؛ لقصر منشورات الخادم على الخانات المحجوزة.
  static List<T> keepLast<T>(List<T> items, int count) {
    if (items.length <= count) return List<T>.of(items);
    return items.sublist(items.length - count);
  }
}
