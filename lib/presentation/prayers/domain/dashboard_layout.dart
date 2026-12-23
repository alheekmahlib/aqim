/// Stable identifiers are persisted; never use enum ordinals as storage keys.
enum PrayerPanel {
  currentPrayer('current_prayer', true),
  locationDate('location_date', true),
  weekCalendar('week_calendar', true),
  prohibition('prohibition', true),
  timeline('timeline', true),
  verticalTimes('vertical_times', false),
  verticalTimeline('vertical_timeline', false),
  moon('moon', false),
  calendar('calendar', false),
  countdown('countdown', false),
  nightThirds('night_thirds', false),
  compactNow('compact_now', false),
  prayerLog('prayer_log', false);

  const PrayerPanel(this.id, this.visibleByDefault);
  final String id;
  final bool visibleByDefault;

  /// في ثيم «أندلسي» هذه أجزاء من مشهد العقود نفسه: تُخفى ولا تُرتَّب.
  static const Set<PrayerPanel> inAndalusScene = {
    PrayerPanel.currentPrayer,
    PrayerPanel.locationDate,
    PrayerPanel.timeline,
  };

  /// لوحات تعرض عدّادًا بالثواني، فتحتاج نبضة الشاشة كل ثانية.
  bool get ticksEverySecond => const {
    PrayerPanel.currentPrayer,
    PrayerPanel.countdown,
    PrayerPanel.verticalTimeline,
    PrayerPanel.nightThirds,
  }.contains(this);
}

/// شكل عدّاد الصلاة أعلى الشاشة في ثيم «أندلسي».
enum AndalusCounter {
  arcade('andalusCounter_arcade'),
  minaret('andalusCounter_minaret');

  const AndalusCounter(this.labelKey);
  final String labelKey;
}

class PanelPreference {
  const PanelPreference(this.panel, this.visible);
  final PrayerPanel panel;
  final bool visible;
}

class DashboardLayout {
  DashboardLayout(Iterable<PanelPreference> panels)
    : panels = List.unmodifiable(panels);

  factory DashboardLayout.defaults() => DashboardLayout(
    PrayerPanel.values.map((p) => PanelPreference(p, p.visibleByDefault)),
  );

  final List<PanelPreference> panels;

  /// اللوحات عدا [pinned] بترتيبها.
  List<PanelPreference> without(Set<PrayerPanel> pinned) =>
      panels.where((p) => !pinned.contains(p.panel)).toList();

  /// يرتّب ما عدا [pinned] (الفهرسان ضمن [without])، وتبقى المثبتة في مواضعها
  /// المحفوظة فلا يتغيّر ترتيبها في الثيمات الأخرى.
  DashboardLayout reorderExcept(
    Set<PrayerPanel> pinned,
    int oldIndex,
    int newIndex,
  ) {
    final moved = DashboardLayout(
      without(pinned),
    ).reorder(oldIndex, newIndex).panels.iterator;
    return DashboardLayout([
      for (final p in panels)
        if (pinned.contains(p.panel)) p else (moved..moveNext()).current,
    ]);
  }

  DashboardLayout toggle(PrayerPanel panel, bool visible) => DashboardLayout(
    panels.map((p) => p.panel == panel ? PanelPreference(panel, visible) : p),
  );

  DashboardLayout reorder(int oldIndex, int newIndex) {
    if (oldIndex < 0 ||
        oldIndex >= panels.length ||
        newIndex < 0 ||
        newIndex >= panels.length) {
      return this;
    }
    final reordered = panels.toList();
    reordered.insert(newIndex, reordered.removeAt(oldIndex));
    return DashboardLayout(reordered);
  }
}

abstract interface class DashboardLayoutRepository {
  DashboardLayout load();
  Future<void> save(DashboardLayout layout);
  AndalusCounter loadCounter();
  Future<void> saveCounter(AndalusCounter counter);
}

class CustomizeDashboard {
  const CustomizeDashboard(this.repository);
  final DashboardLayoutRepository repository;
  DashboardLayout load() => repository.load();
  Future<void> save(DashboardLayout layout) => repository.save(layout);
  AndalusCounter loadCounter() => repository.loadCounter();
  Future<void> saveCounter(AndalusCounter counter) =>
      repository.saveCounter(counter);
  DashboardLayout defaults() => DashboardLayout.defaults();
}
