/// سجل الصلوات المؤدّاة يومًا بيوم: لكل يوم قناع بتّات للصلوات الخمس
/// (الفجر = البت ٠ … العشاء = البت ٤). لا تخزين هنا ولا ساعة.
class PrayerLog {
  PrayerLog([Map<String, int> days = const {}]) : days = Map.unmodifiable(days);

  final Map<String, int> days;

  static const prayerCount = 5;
  static const fullMask = (1 << prayerCount) - 1;

  /// الأيام المحفوظة لا تتجاوز هذه المدة؛ ما قبلها يُحذف عند التعديل.
  static const keepDays = 120;

  static String key(DateTime day) =>
      '${day.year.toString().padLeft(4, '0')}-'
      '${day.month.toString().padLeft(2, '0')}-'
      '${day.day.toString().padLeft(2, '0')}';

  static DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

  int mask(DateTime day) => (days[key(day)] ?? 0) & fullMask;

  bool isDone(DateTime day, int prayer) => mask(day) & (1 << prayer) != 0;

  int count(DateTime day) {
    var m = mask(day), n = 0;
    while (m != 0) {
      n += m & 1;
      m >>= 1;
    }
    return n;
  }

  bool isComplete(DateTime day) => mask(day) == fullMask;

  PrayerLog toggle(DateTime day, int prayer) {
    if (prayer < 0 || prayer >= prayerCount) return this;
    final today = _day(day);
    final oldest = DateTime(today.year, today.month, today.day - keepDays);
    final next = <String, int>{};
    for (final entry in days.entries) {
      final parsed = DateTime.tryParse(entry.key);
      if (parsed != null && !parsed.isBefore(oldest)) {
        next[entry.key] = entry.value & fullMask;
      }
    }
    final updated = mask(today) ^ (1 << prayer);
    if (updated == 0) {
      next.remove(key(today));
    } else {
      next[key(today)] = updated;
    }
    return PrayerLog(next);
  }

  /// الأيام المكتملة المتتالية حتى [today]. اليوم يُحسب إن اكتمل، ولا يقطع
  /// السلسلة إن لم يكتمل بعد.
  int streak(DateTime today) {
    var cursor = _day(today);
    if (!isComplete(cursor)) {
      cursor = DateTime(cursor.year, cursor.month, cursor.day - 1);
    }
    var n = 0;
    while (isComplete(cursor) && n <= keepDays) {
      n++;
      cursor = DateTime(cursor.year, cursor.month, cursor.day - 1);
    }
    return n;
  }
}

abstract interface class PrayerLogRepository {
  PrayerLog load();
  Future<void> save(PrayerLog log);
}
