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

  /// هل تُطلب استيقاظات الخلفية لأجل الإشعارات؟ على المنصّات التي يدعمها
  /// المستدعي ([supported]: iOS وAndroid)، ومع إشعارات مفعّلة، وحين يفيد الملء
  /// صاحبَها: إما تحديد الموقع مفعّل، أو يوجد موقع مخزَّن تُملأ منه مواقيت من
  /// أطفأه (انظر [shouldHydrateFromStorage]). من لا موقع له أصلًا لا تُملأ له
  /// مواقيت، فلا فائدة من إيقاظه.
  static bool shouldRunBackgroundTasks({
    required bool supported,
    required int enabledNotificationCount,
    required bool locationActive,
    required bool hasStoredLocation,
  }) {
    return supported &&
        enabledNotificationCount > 0 &&
        (locationActive || hasStoredLocation);
  }

  /// هل تُملأ حالة المواقيت من المخزَّن؟ حيث يدعم المستدعي الملء
  /// ([supported]) وتحديد الموقع معطّل والحالة غير جاهزة لليومها: كل مسارات
  /// التهيئة الأخرى في AdhanController مشروطة بموقع مفعّل، فتبقى الحالة فارغة
  /// في عملية جديدة ولا تنفعه استيقاظات الخلفية.
  static bool shouldHydrateFromStorage({
    required bool supported,
    required bool locationActive,
    required bool stateReady,
  }) {
    return supported && !locationActive && !stateReady;
  }

  /// أحدث [count] عنصرًا بحسب المعرّف — بترتيب صريح لا بترتيب القائمة —
  /// لقصر منشورات الخادم على الخانات المحجوزة. الناتج تصاعديّ المعرّف
  /// (الأحدث آخره).
  static List<T> keepNewest<T>(List<T> items, int count, int Function(T) idOf) {
    final sorted = [...items]..sort((a, b) => idOf(a).compareTo(idOf(b)));
    return sorted.length <= count
        ? sorted
        : sorted.sublist(sorted.length - count);
  }

  /// يوم تقويمي بعد [days] من [date] بالساعة نفسها — لا بـ`Duration` كي لا
  /// يزيحه تغيّر التوقيت (DST) يومًا في ساعات الفجر الأولى من يوم التحويل
  /// الشتوي: جمع 24 ساعة حينها يبقي التاريخ نفسه.
  static DateTime addCalendarDays(DateTime date, int days) {
    final build = date.isUtc ? DateTime.utc : DateTime.new;
    return build(
      date.year,
      date.month,
      date.day + days,
      date.hour,
      date.minute,
      date.second,
      date.millisecond,
      date.microsecond,
    );
  }
}
