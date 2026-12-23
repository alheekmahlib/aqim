part of '../../prayers.dart';

/// عرض لوحات الشاشة في ثيم «أندلسي»: اللوحات نفسها وترتيبها المحفوظ
/// نفسه، بشكل مختلف. لوحات المشهد لا [builder] لها لأنها جزء منه.
class AndalusPanelDefinition {
  const AndalusPanelDefinition(this.previewBuilder, [this.builder]);
  final Widget Function(DashboardPreviewData data) previewBuilder;
  final PanelBuilder? builder;
}

final andalusRegistry = <PrayerPanel, AndalusPanelDefinition>{
  PrayerPanel.currentPrayer: AndalusPanelDefinition(
    (data) => _ScenePreview(data: data),
  ),
  PrayerPanel.locationDate: AndalusPanelDefinition(
    (data) => _PlacePreview(data: data),
  ),
  PrayerPanel.timeline: AndalusPanelDefinition(
    (data) => AndalusTimesStrip(
      data: data.card,
      currentIndex: data.card.currentIndex,
    ),
  ),
  PrayerPanel.weekCalendar: AndalusPanelDefinition(
    (_) => AndalusWeekCard(data: _previewWeek(), onPick: null),
    (c) => AndalusWeekCard(data: c.week, onPick: c.controller.selectDate),
  ),
  PrayerPanel.prohibition: AndalusPanelDefinition(
    (data) => AndalusProhibitionCard(data: data.card, interactive: false),
    (c) => AndalusProhibitionCard(data: c.data),
  ),
  PrayerPanel.verticalTimes: AndalusPanelDefinition(
    (data) =>
        AndalusTimesCard(data: data.card, navigation: _previewNavigation(data)),
    (c) => AndalusTimesCard(data: c.data, navigation: c.navigation),
  ),
  PrayerPanel.verticalTimeline: AndalusPanelDefinition(
    (data) => AndalusTimelineCard(data: data.card),
    (c) => AndalusTimelineCard(data: c.data),
  ),
  PrayerPanel.moon: AndalusPanelDefinition(
    (data) => AndalusMoonCard(data: data.card),
    (c) => AndalusMoonCard(data: c.data),
  ),
  PrayerPanel.calendar: AndalusPanelDefinition(
    (data) => AndalusMonthCard(data: data.card),
    (c) => AndalusMonthCard(data: c.data),
  ),
  PrayerPanel.countdown: AndalusPanelDefinition(
    (data) => AndalusCountdownCard(countdown: data.countdown),
    (c) => Obx(
      () => AndalusCountdownCard(
        countdown: const DashboardPresenter().presentCountdown(
          c.controller.countdown.value,
        ),
      ),
    ),
  ),
  PrayerPanel.nightThirds: AndalusPanelDefinition(
    (data) => AndalusNightCard(
      night: data.card.liveNight,
      now: data.card.liveNight!.midnight.add(const Duration(minutes: 40)),
    ),
    (c) => Obx(
      () => AndalusNightCard(
        night: c.data.liveNight,
        now: c.controller.tick.value,
      ),
    ),
  ),
  PrayerPanel.compactNow: AndalusPanelDefinition(
    (data) => AndalusCompactCard(data: data.card),
    (c) => AndalusCompactCard(data: c.data),
  ),
  PrayerPanel.prayerLog: AndalusPanelDefinition(
    (data) =>
        AndalusPrayerLogCard(data: data.card, log: data.log, onToggle: null),
    (c) {
      final logs = Get.find<PrayerLogController>();
      return Obx(
        () => AndalusPrayerLogCard(
          data: c.data,
          log: logs.log.value,
          onToggle: logs.toggle,
        ),
      );
    },
  ),
};

WeekCalendarViewData _previewWeek() {
  final day = DateTime(2026, 10, 26);
  final hijri = HijriDate.fromHijri(1448, 5, 15);
  return WeekCalendarViewData(
    day,
    PreparePrayerDashboard.shiftDay(day, -7),
    PreparePrayerDashboard.shiftDay(day, 7),
    hijri,
    hijri,
    hijri,
  );
}

class _ScenePreview extends StatelessWidget {
  const _ScenePreview({
    required this.data,
    this.counter = AndalusCounter.arcade,
  });
  final DashboardPreviewData data;
  final AndalusCounter counter;

  @override
  Widget build(BuildContext context) {
    final palette = AndalusPalette.of(context);
    final progress = data.countdown.progress;
    return ClipRRect(
      borderRadius: BorderRadius.circular(26),
      child: SizedBox(
        height: 350,
        child: switch (counter) {
          AndalusCounter.arcade => CordobaScene(
            palette: palette,
            view: const CordobaView(horizon: 380, scale: 1),
            progress: progress,
            interactive: false,
          ),
          AndalusCounter.minaret => CordobaMinaret(
            palette: palette,
            progress: progress,
            towerCenter: 195,
            ground: 326,
            scale: .86,
            animate: false,
          ),
        },
      ),
    );
  }
}

class _PlacePreview extends StatelessWidget {
  const _PlacePreview({required this.data});
  final DashboardPreviewData data;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
    child: Column(
      children: [
        Text(
          data.card.location,
          textAlign: TextAlign.center,
          style: andalusText(context, 34, bold: true),
        ),
        Text(
          '${data.card.hijriDay} ${data.card.hijriMonth}',
          textAlign: TextAlign.center,
          style: andalusText(context, 28, muted: true),
        ),
      ],
    ),
  );
}
