/// قرارات نقيّة (بلا Flutter ولا تخزين) حول نافذة إشعارات الصلاة ومهام الخلفية.
class AdhanWindowPolicy {
  const AdhanWindowPolicy._();

  /// خانات منشورات الخادم المحجوزة على iOS خارج خطة الإشعارات.
  static const int reservedPostSlots = 4;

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
