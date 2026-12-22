/// أفق الجدولة على أندرويد ضمن حدّ 500 منبّه متزامن لكل تطبيق؛ عند بلوغه
/// يرفض النظام أي منبّه جديد، حتى ما يستبدل منبّهًا قائمًا.
class AndroidSchedulePolicy {
  const AndroidSchedulePolicy._();

  static const int alarmsLimit = 500;

  /// الصيام (3 أنواع × 15 يومًا) + تذكير فتح التطبيق (5) + هامش 15 للعدّ
  /// التنازلي والتصميت والودجات ومنشورات الخادم.
  static const int reservedAlarms = 65;

  static const int maxHorizonDays = 30;

  /// مهلة المنبّه غير الدقيق قبل اعتبار إشعاره فائتًا.
  static const Duration staleAfter = Duration(hours: 1);

  /// [fullAdhanCount]: الصلوات بصوت الأذان الكامل (من ضمن [enabledAdhanCount])؛
  /// لكل منها منبّهان: الإشعار وخدمة التشغيل.
  static int horizonDays({
    required int enabledAdhanCount,
    required int fullAdhanCount,
    required bool iqamaEnabled,
    required bool remindersEnabled,
  }) {
    final perDay =
        enabledAdhanCount +
        fullAdhanCount +
        (iqamaEnabled ? 5 : 0) +
        (remindersEnabled ? 5 : 0);
    if (perDay <= 0) return maxHorizonDays;
    return ((alarmsLimit - reservedAlarms) ~/ perDay).clamp(1, maxHorizonDays);
  }

  /// ما يُلغى قبل الجدولة: الفائت الذي لم يُعرض، وأذان وإقامة الأيام خارج
  /// الأفق. [pending]: معرف الإشعار ← موعده (null إن جُهل).
  static List<int> idsToRelease({
    required Map<int, DateTime?> pending,
    required DateTime now,
    required int horizonDays,
    required int baseId,
    required int dayStride,
  }) {
    final staleBefore = now.subtract(staleAfter);
    final firstOutside = baseId + horizonDays * dayStride;
    final end = baseId + maxHorizonDays * dayStride;
    return [
      for (final MapEntry(key: id, value: time) in pending.entries)
        if ((time != null && time.isBefore(staleBefore)) ||
            (id >= firstOutside && id < end))
          id,
    ];
  }
}
