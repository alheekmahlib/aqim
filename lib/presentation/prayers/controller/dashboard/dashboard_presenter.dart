part of '../../prayers.dart';

class PrayerTimeView {
  const PrayerTimeView(
    this.name,
    this.time,
    this.shortTime,
    this.icon,
    this.legacy, {
    this.at,
  });
  final String name;
  final String time;
  final String shortTime;
  final IconData icon;
  final Map<String, dynamic> legacy;

  /// وقت الدخول الفعلي؛ يغيب في المعاينات التي لا تحتاجه.
  final DateTime? at;
}

class DashboardViewData {
  const DashboardViewData({
    required this.location,
    required this.locationDetails,
    required this.weekday,
    required this.hijriDay,
    required this.hijriMonth,
    required this.hijriMonthAsset,
    required this.hijriYear,
    required this.gregorianDate,
    required this.dateLabel,
    required this.ramadan,
    required this.moonInfo,
    required this.moonName,
    required this.illumination,
    required this.prayers,
    required this.night,
    required this.currentIndex,
    required this.date,
    required this.clock,
    required this.hijriDayNumber,
    required this.hijriMonthNumber,
    required this.hijriMonthLength,
    required this.hijriMonthStartWeekday,
    required this.daysToRamadan,
    required this.inRamadan,
    this.now,
    this.liveNight,
    this.today = const [],
  });
  final String location, weekday, hijriDay, hijriMonth, hijriYear;
  final String locationDetails, hijriMonthAsset;
  final String gregorianDate, dateLabel, ramadan, moonName, illumination;
  final MoonPhaseInfo moonInfo;
  final List<PrayerTimeView> prayers;
  final List<PrayerTimeView> night;
  final int currentIndex;

  /// اليوم المعروض، والساعة الآن (بدقة الدقيقة).
  final DateTime date, clock;

  /// الساعة الآن إن كان اليوم المعروض هو اليوم، وإلا null فلا يُعرض تقدّم.
  final DateTime? now;

  /// الليلة الجارية أو القادمة من المواقيت الحية، أيًّا كان اليوم المعروض.
  final NightWindow? liveNight;

  /// مواقيت اليوم الفعلي الثمانية (لا اليوم المعروض) للبطاقات الحية.
  final List<PrayerTimeView> today;
  final int hijriDayNumber, hijriMonthNumber, hijriMonthLength;

  /// يوم الأسبوع (`DateTime.weekday`) لأول الشهر الهجري.
  final int hijriMonthStartWeekday;
  final int daysToRamadan;
  final bool inRamadan;
}

class CountdownViewData {
  const CountdownViewData(
    this.title,
    this.remaining,
    this.previous,
    this.next,
    this.progress,
  );
  final String title, remaining, previous, next;
  final double progress;
}

class WeekCalendarViewData {
  const WeekCalendarViewData(
    this.date,
    this.minDate,
    this.maxDate,
    this.hijriDate,
    this.hijriMinDate,
    this.hijriMaxDate,
  );
  final DateTime date, minDate, maxDate;
  final HijriDate hijriDate, hijriMinDate, hijriMaxDate;
}

/// Formatting and adaptation for views only; no storage or prayer calculations.
class DashboardPresenter {
  const DashboardPresenter();
  static const icons = kPrayerIcons;
  String number(Object value) => '$value'.convertNumbersToCurrentLang();
  String get _locale => Get.locale?.languageCode == 'ph'
      ? 'fil'
      : Get.locale?.languageCode ?? 'ar';
  String formatDate(DateTime date, String pattern) {
    try {
      return number(intl.DateFormat(pattern, _locale).format(date));
    } catch (_) {
      return number(intl.DateFormat(pattern, 'en').format(date));
    }
  }

  String time(DateTime date) => formatDate(date, 'h:mm a');

  /// سطر تغطية الإشعارات على macOS: آخر يوم تغطيه النافذة المجدولة، أو نص
  /// «لا شيء مجدول» حين يكون [scheduledUntilIso] فارغًا أو فاسدًا.
  String coverageLine(String scheduledUntilIso) {
    final until = AdhanWindowPolicy.parseScheduledUntil(
      scheduledUntilIso.isEmpty ? null : scheduledUntilIso,
    );
    if (until == null) return 'notificationsNotScheduled'.tr;
    return 'notificationsScheduledUntil'.trParams({
      'date': formatDate(until, 'd MMM yyyy'),
    });
  }

  /// عنوان بطاقة التغطية في لوحة شريط القوائم: «حتى @date» باليوم والشهر فقط
  /// لأن البطاقة ضيقة، أو نص «لا شيء مجدول». السطر الكامل في [coverageLine].
  String coverageUntilLabel(String scheduledUntilIso) {
    final until = AdhanWindowPolicy.parseScheduledUntil(
      scheduledUntilIso.isEmpty ? null : scheduledUntilIso,
    );
    if (until == null) return 'notificationsNotScheduled'.tr;
    return 'menuBarCoverageUntil'.trParams({
      'date': formatDate(until, 'd MMM'),
    });
  }

  /// المتبقي من [remaining] بالساعات والدقائق والثواني (٠٠:٠٠:٠٠) بأرقام اللغة.
  String countdownClock(Duration remaining) {
    final seconds = remaining.inSeconds.clamp(0, 99 * 3600 * 24);
    final value =
        '${(seconds ~/ 3600).toString().padLeft(2, '0')}:'
        '${(seconds ~/ 60 % 60).toString().padLeft(2, '0')}:'
        '${(seconds % 60).toString().padLeft(2, '0')}';
    return number(value);
  }

  WeekCalendarViewData week(DashboardData data, DateTime now) {
    final h = data.calendar;
    final hijri = HijriDate.fromHijri(h.year, h.month, h.day);
    final first = PreparePrayerDashboard.shiftDay(now, -7);
    final last = PreparePrayerDashboard.shiftDay(now, 7);
    final adjusted = hijri.hijriToGregorian(h.year, h.month, h.day);
    final offset = DateTime.utc(adjusted.year, adjusted.month, adjusted.day)
        .difference(
          DateTime.utc(data.date.year, data.date.month, data.date.day),
        )
        .inDays;
    return WeekCalendarViewData(
      data.date,
      first,
      last,
      hijri,
      HijriDate.fromDate(PreparePrayerDashboard.shiftDay(first, offset)),
      HijriDate.fromDate(PreparePrayerDashboard.shiftDay(last, offset)),
    );
  }

  DashboardViewData present(DashboardData data, DateTime now) {
    final h = data.calendar;
    final hijri = HijriDate.fromHijri(h.year, h.month, h.day);
    final month = hijri.getLongMonthName().tr;
    final moon = data.moon;
    final moonInfo = MoonPhaseInfo(
      phase: MoonPhase.values.byName(moon.phase.name),
      illumination: moon.illumination,
      age: moon.age,
      nextFullMoon: moon.nextFullMoon,
      nextNewMoon: moon.nextNewMoon,
      arabicName: 'dashboardMoon_${moon.phase.name}'.tr,
      englishName: 'dashboardMoon_${moon.phase.name}'.tr,
    );
    PrayerTimeView view(PrayerTimeEntry p) => PrayerTimeView(
      p.name.tr,
      time(p.at),
      formatDate(p.at, 'h:mm'),
      icons[p.index],
      {
        'title': p.name,
        'time': time(p.at),
        'dateTime': p.at,
        'icon': icons[p.index],
        'iqamaTime': data.showIqama && p.iqama != null ? time(p.iqama!) : null,
      },
      at: p.at,
    );
    final entries = data.times.map(view).toList(growable: false);
    final liveToday = PreparePrayerDashboard.dayOf(
      data.liveTimes,
      now,
    ).map(view).toList(growable: false);
    var currentIndex = -1;
    final isToday = PreparePrayerDashboard.sameDay(data.date, now);
    final firstOfMonth = PreparePrayerDashboard.shiftDay(data.date, 1 - h.day);
    if (isToday) {
      for (final p in data.times) {
        if (!p.at.isAfter(now)) currentIndex = p.index;
      }
    }
    return DashboardViewData(
      location: data.location.replaceAll('\n', ' · '),
      locationDetails: data.location,
      weekday: formatDate(data.date, 'EEEE'),
      hijriDay: number(h.day),
      hijriMonth: month,
      hijriMonthAsset: 'assets/svg/hijri/${h.month}.svg',
      hijriYear: number(h.year),
      gregorianDate: formatDate(data.date, 'd MMMM yyyy'),
      dateLabel: '${number(h.day)} $month • ${formatDate(data.date, 'd MMM')}',
      ramadan: h.inRamadan
          ? 'dashboardRamadanNow'.tr
          : 'dashboardRamadanIn'.trParams({'days': number(h.daysToRamadan)}),
      moonInfo: moonInfo,
      moonName: 'dashboardMoon_${moon.phase.name}'.tr,
      illumination: '${number((moon.illumination * 100).round())}%',
      prayers: entries.take(6).toList(),
      night: entries.skip(6).toList(),
      currentIndex: currentIndex,
      date: data.date,
      clock: now,
      now: isToday ? now : null,
      liveNight: PreparePrayerDashboard.night(data.liveTimes, now),
      today: liveToday,
      hijriDayNumber: h.day,
      hijriMonthNumber: h.month,
      hijriMonthLength: hijri.lengthOfMonth,
      hijriMonthStartWeekday: firstOfMonth.weekday,
      daysToRamadan: h.daysToRamadan,
      inRamadan: h.inRamadan,
    );
  }

  /// مدة بالساعات والدقائق («٣ س ١٢ د») بأرقام اللغة.
  String duration(Duration value) {
    final minutes = value.inMinutes.clamp(0, 99 * 60);
    final h = minutes ~/ 60, m = minutes % 60;
    if (h == 0) return 'dashboardDurationM'.trParams({'m': number(m)});
    if (m == 0) return 'dashboardDurationH'.trParams({'h': number(h)});
    return 'dashboardDurationHm'.trParams({'h': number(h), 'm': number(m)});
  }

  String percent(double value) => '${number((value * 100).round())}%';

  CountdownViewData? presentCountdown(PrayerCountdown? countdown) {
    if (countdown == null) return null;
    return CountdownViewData(
      'dashboardTimeUntil'.trParams({'prayer': countdown.next.name.tr}),
      countdownClock(countdown.remaining),
      '${countdown.previous.name.tr} ${time(countdown.previous.at)}',
      '${countdown.next.name.tr} ${time(countdown.next.at)}',
      countdown.progress,
    );
  }
}
