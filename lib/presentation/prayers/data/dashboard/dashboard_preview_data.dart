part of '../../prayers.dart';

/// Illustrative presentation values, independent of permissions, storage and
/// live prayer controllers. They are never used by the actual dashboard.
class DashboardPreviewData {
  const DashboardPreviewData(this.card, this.countdown, this.log);
  final DashboardViewData card;
  final CountdownViewData countdown;
  final PrayerLog log;

  factory DashboardPreviewData.localized() {
    const presenter = DashboardPresenter();
    const names = [
      'Fajr',
      'Sunrise',
      'Dhuhr',
      'Asr',
      'Maghrib',
      'Isha',
      'middleOfTheNight',
      'lastThirdOfTheNight',
    ];
    const times = [
      '5:20',
      '6:40',
      '12:15',
      '3:30',
      '6:10',
      '7:30',
      '12:00',
      '2:15',
    ];
    // يوم ثابت للمعاينة؛ الساعة الآن بين العصر والمغرب كما في العدّاد أدناه.
    final day = DateTime(2026, 10, 26);
    const minutes = [320, 400, 735, 930, 1090, 1170, 1440, 1575];
    final clock = day.add(const Duration(hours: 16, minutes: 26));
    final entries = List.generate(
      names.length,
      (i) => PrayerTimeView(
        names[i].tr,
        presenter.number(times[i]),
        presenter.number(times[i]),
        DashboardPresenter.icons[i],
        const {},
        at: day.add(Duration(minutes: minutes[i])),
      ),
    );
    final phaseName = 'dashboardMoon_waningGibbous'.tr;
    final card = DashboardViewData(
      location: 'dashboardPanel_location_date'.tr,
      locationDetails: 'dashboardPanel_location_date'.tr,
      weekday: 'Mon'.tr,
      hijriDay: presenter.number(15),
      hijriMonth: 'Jumada Al-Awwal'.tr,
      hijriMonthAsset: 'assets/svg/hijri/5.svg',
      hijriYear: presenter.number(1448),
      gregorianDate: presenter.number('26 / 10 / 2026'),
      dateLabel: '${presenter.number(15)} ${'Jumada Al-Awwal'.tr}',
      ramadan: 'dashboardRamadanIn'.trParams({'days': presenter.number(104)}),
      moonInfo: MoonPhaseInfo(
        phase: MoonPhase.waningGibbous,
        illumination: .85,
        age: 18,
        nextFullMoon: DateTime(2026, 11, 24),
        nextNewMoon: DateTime(2026, 11, 9),
        arabicName: phaseName,
        englishName: phaseName,
      ),
      moonName: phaseName,
      illumination: presenter.number('85%'),
      prayers: List.unmodifiable(entries.take(6)),
      night: List.unmodifiable(entries.skip(6)),
      today: List.unmodifiable(entries),
      currentIndex: 3,
      date: day,
      clock: clock,
      now: clock,
      liveNight: NightWindow(
        maghrib: day.add(const Duration(minutes: 1090)),
        isha: day.add(const Duration(minutes: 1170)),
        midnight: day.add(const Duration(minutes: 1440)),
        lastThird: day.add(const Duration(minutes: 1575)),
        fajr: day.add(const Duration(minutes: 1440 + 321)),
      ),
      hijriDayNumber: 15,
      hijriMonthNumber: 5,
      hijriMonthLength: 30,
      hijriMonthStartWeekday: DateTime.sunday,
      daysToRamadan: 104,
      inRamadan: false,
    );
    return DashboardPreviewData(
      card,
      CountdownViewData(
        'dashboardTimeUntil'.trParams({'prayer': 'Maghrib'.tr}),
        presenter.number('02:14:36'),
        '${'Asr'.tr} ${presenter.number('3:30')}',
        '${'Maghrib'.tr} ${presenter.number('6:10')}',
        .42,
      ),
      PrayerLog({
        for (var i = 1; i <= 6; i++)
          PrayerLog.key(day.subtract(Duration(days: i))): PrayerLog.fullMask,
        PrayerLog.key(day): 0x7,
      }),
    );
  }
}
