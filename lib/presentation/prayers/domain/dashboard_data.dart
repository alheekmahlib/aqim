class PrayerTimeEntry {
  const PrayerTimeEntry({
    required this.index,
    required this.name,
    required this.at,
    this.iqama,
  });
  final int index;
  final String name;
  final DateTime at;
  final DateTime? iqama;
  bool get isPrayer => const {0, 2, 3, 4, 5}.contains(index);
}

enum LunarPhase {
  newMoon,
  waxingCrescent,
  firstQuarter,
  waxingGibbous,
  fullMoon,
  waningGibbous,
  lastQuarter,
  waningCrescent,
}

class LunarData {
  const LunarData({
    required this.phase,
    required this.illumination,
    required this.age,
    required this.nextFullMoon,
    required this.nextNewMoon,
  });
  final LunarPhase phase;
  final double illumination;
  final double age;
  final DateTime nextFullMoon;
  final DateTime nextNewMoon;
}

class CalendarData {
  const CalendarData({
    required this.year,
    required this.month,
    required this.day,
    required this.daysToRamadan,
    required this.inRamadan,
  });
  final int year;
  final int month;
  final int day;
  final int daysToRamadan;
  final bool inRamadan;
}

class DashboardData {
  DashboardData({
    required this.date,
    required this.location,
    required Iterable<PrayerTimeEntry> times,
    required Iterable<PrayerTimeEntry> liveTimes,
    required this.calendar,
    required this.moon,
    required this.showIqama,
  }) : times = List.unmodifiable(times),
       liveTimes = List.unmodifiable(liveTimes);
  final DateTime date;
  final String location;
  final List<PrayerTimeEntry> times;
  final List<PrayerTimeEntry> liveTimes;
  final CalendarData calendar;
  final LunarData moon;
  final bool showIqama;
}

enum DashboardAvailability { ready, loading, locationRequired }

abstract interface class DashboardDataRepository {
  DashboardAvailability get availability;
  Stream<void> get changes;
  Future<DashboardData> load(DateTime date, DateTime now);
  Future<void> updateLocation();
}

abstract interface class DashboardClock {
  DateTime now();
  Stream<DateTime> ticks(Duration interval);
}

class PrayerCountdown {
  const PrayerCountdown({
    required this.previous,
    required this.next,
    required this.remaining,
    required this.progress,
  });
  final PrayerTimeEntry previous;
  final PrayerTimeEntry next;
  final Duration remaining;
  final double progress;
}

/// ليلة واحدة من المغرب إلى فجر اليوم التالي، بأوقاتها الوسيطة.
class NightWindow {
  const NightWindow({
    required this.maghrib,
    required this.isha,
    required this.midnight,
    required this.lastThird,
    required this.fajr,
  });
  final DateTime maghrib, isha, midnight, lastThird, fajr;

  /// موضع [at] على الليل كنسبة (٠–١).
  double position(DateTime at) =>
      PreparePrayerDashboard.fraction(maghrib, fajr, at);
}

class PreparePrayerDashboard {
  const PreparePrayerDashboard(this.repository);
  final DashboardDataRepository repository;

  Future<DashboardData> load(DateTime date, DateTime now) =>
      repository.load(date, now);

  static DateTime day(DateTime date) =>
      DateTime(date.year, date.month, date.day);
  static bool sameDay(DateTime a, DateTime b) => day(a) == day(b);
  static DateTime shiftDay(DateTime date, int days) =>
      DateTime(date.year, date.month, date.day + days);

  static DateTime constrainDate(DateTime date, DateTime now) {
    final first = shiftDay(now, -7);
    final last = shiftDay(now, 7);
    final normalized = day(date);
    return normalized.isBefore(first)
        ? first
        : normalized.isAfter(last)
        ? last
        : normalized;
  }

  /// صلوات القائمة مرتبة بالوقت (دون الشروق وأوقات الليل).
  static List<PrayerTimeEntry> _prayers(List<PrayerTimeEntry> entries) =>
      entries.where((p) => p.isPrayer).toList()
        ..sort((a, b) => a.at.compareTo(b.at));

  static PrayerCountdown? countdown(
    List<PrayerTimeEntry> entries,
    DateTime now,
  ) => _between(_prayers(entries), now);

  /// الفترة الجارية بين وقتين متتاليين من الأوقات الستة، والشروق منها.
  static PrayerCountdown? period(List<PrayerTimeEntry> entries, DateTime now) =>
      _between(
        entries.where((p) => p.index <= 5).toList()
          ..sort((a, b) => a.at.compareTo(b.at)),
        now,
      );

  static PrayerCountdown? _between(List<PrayerTimeEntry> sorted, DateTime now) {
    PrayerTimeEntry? previous;
    for (final prayer in sorted) {
      if (!prayer.at.isAfter(now)) {
        previous = prayer;
      } else if (previous != null) {
        final total = prayer.at.difference(previous.at).inMilliseconds;
        return PrayerCountdown(
          previous: previous,
          next: prayer,
          remaining: prayer.at.difference(now),
          progress: total <= 0
              ? 0
              : (now.difference(previous.at).inMilliseconds / total).clamp(
                  0.0,
                  1.0,
                ),
        );
      }
    }
    return null;
  }

  /// أوقات النهي الثلاثة ليوم واحد، بحدود `AdhanController.prohibitionTimesBool`
  /// نفسها وبترتيب `prohibitionTimesList`.
  static List<(DateTime, DateTime)> prohibitions({
    required DateTime fajr,
    required DateTime sunrise,
    required DateTime dhuhr,
    required DateTime asr,
    required DateTime maghrib,
  }) => [
    (fajr, sunrise),
    (dhuhr.subtract(const Duration(minutes: 10)), dhuhr),
    (asr, maghrib.subtract(const Duration(minutes: 15))),
  ];

  /// أول صلاة لم يحن وقتها في [entries]، أو null بعدها جميعًا. الشروق وقتٌ لا صلاة.
  static PrayerTimeEntry? nextPrayer(
    List<PrayerTimeEntry> entries,
    DateTime now,
  ) {
    for (final prayer in _prayers(entries)) {
      if (prayer.at.isAfter(now)) return prayer;
    }
    return null;
  }

  /// نسبة [at] بين [start] و[end] (٠–١)، وصفر لفترة فارغة أو معكوسة.
  static double fraction(DateTime start, DateTime end, DateTime at) {
    final total = end.difference(start).inMilliseconds;
    if (total <= 0) return 0;
    return (at.difference(start).inMilliseconds / total).clamp(0.0, 1.0);
  }

  /// مواقيت أيام متتالية مقسّمة يومًا يومًا؛ كل يوم يبدأ بالفجر (index 0).
  static List<List<PrayerTimeEntry>> _days(List<PrayerTimeEntry> entries) {
    final days = <List<PrayerTimeEntry>>[];
    for (final entry in entries) {
      if (entry.index == 0 || days.isEmpty) days.add([]);
      days.last.add(entry);
    }
    return days;
  }

  /// مواقيت اليوم الذي يقع فجره في تاريخ [now]، أو قائمة فارغة.
  static List<PrayerTimeEntry> dayOf(
    List<PrayerTimeEntry> entries,
    DateTime now,
  ) {
    for (final day in _days(entries)) {
      if (day.first.index == 0 && sameDay(day.first.at, now)) return day;
    }
    return const [];
  }

  /// الليلة الجارية عند [now]، أو القادمة إن كان النهار قائمًا. تُعطى مواقيت
  /// أيام متتالية كاملة (كل يوم ثمانية أوقات تبدأ بالفجر) كما في `liveTimes`.
  static NightWindow? night(List<PrayerTimeEntry> entries, DateTime now) {
    final days = _days(entries);
    PrayerTimeEntry? pick(List<PrayerTimeEntry> day, int index) {
      for (final e in day) {
        if (e.index == index) return e;
      }
      return null;
    }

    for (var i = 0; i + 1 < days.length; i++) {
      final maghrib = pick(days[i], 4);
      final isha = pick(days[i], 5);
      final midnight = pick(days[i], 6);
      final lastThird = pick(days[i], 7);
      final fajr = pick(days[i + 1], 0);
      if (maghrib == null ||
          isha == null ||
          midnight == null ||
          lastThird == null ||
          fajr == null) {
        continue;
      }
      if (fajr.at.isAfter(now)) {
        return NightWindow(
          maghrib: maghrib.at,
          isha: isha.at,
          midnight: midnight.at,
          lastThird: lastThird.at,
          fajr: fajr.at,
        );
      }
    }
    return null;
  }

  /// نسبة ما مضى من صلوات [entries] (٠–١): الصلوات المنقضية وتقدّم الفترة الجارية
  /// معًا، فلا تقفز النسبة بين صلاة وأخرى. تُعطى مواقيت يوم واحد.
  static double dayProgress(List<PrayerTimeEntry> entries, DateTime now) {
    final prayers = _prayers(entries);
    if (prayers.isEmpty) return 0;
    final passed = prayers.where((p) => !p.at.isAfter(now)).length;
    if (passed == 0) return 0;
    if (passed == prayers.length) return 1;
    return (passed + (countdown(entries, now)?.progress ?? 0)) / prayers.length;
  }
}
