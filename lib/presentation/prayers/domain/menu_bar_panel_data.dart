/// بيانات لوحة شريط القوائم كنصوص جاهزة للعرض (مترجمة ومنسّقة): يبنيها المحرك
/// الرئيسي ويستقبلها محرك اللوحة عبر Swift. خالصة بلا Flutter حتى تُرسَل JSON.
class MenuBarPanelData {
  const MenuBarPanelData({
    required this.weekday,
    required this.gregorianDate,
    required this.hijriDay,
    required this.hijriMonth,
    required this.hijriYear,
    required this.prayers,
    required this.nextIndex,
    required this.nextTitle,
    required this.nextName,
    required this.nextTime,
    required this.remaining,
    required this.dayProgressText,
    required this.coverageLine,
    required this.coverageUntil,
    required this.coverageActive,
    required this.locationNeeded,
    required this.timeLeftLabel,
    required this.todayLabel,
    required this.dayProgressLabel,
    required this.notificationsLabel,
    required this.timesLabel,
    required this.openLabel,
    required this.settingsLabel,
    required this.stopLabel,
    this.adhanPlaying = false,
    this.loading = false,
  });

  /// قبل جهوزية بيانات اليوم: مؤشر انتظار، أو نص «افتح أقم لتحديد موقعك».
  /// بطاقة التغطية تُعرض بلا مواقيت أيضًا، فتُنقل نصوصها كاملة.
  const MenuBarPanelData.empty({
    required this.nextTitle,
    required this.coverageLine,
    required this.coverageUntil,
    required this.coverageActive,
    required this.notificationsLabel,
    required this.locationNeeded,
    required this.openLabel,
    required this.settingsLabel,
    required this.stopLabel,
    this.adhanPlaying = false,
    this.loading = true,
  }) : weekday = '',
       gregorianDate = '',
       hijriDay = '',
       hijriMonth = '',
       hijriYear = '',
       prayers = const [],
       nextIndex = -1,
       nextName = '',
       nextTime = '',
       remaining = '',
       dayProgressText = '',
       timeLeftLabel = '',
       todayLabel = '',
       dayProgressLabel = '',
       timesLabel = '';

  final String weekday, gregorianDate;
  final String hijriDay, hijriMonth, hijriYear;
  final List<MenuBarPanelPrayer> prayers;

  /// ترتيب الصلاة القادمة في [prayers] (أو −1 إن لم تكن منها، كفجر الغد).
  final int nextIndex;

  /// اسم الصلاة القادمة ووقتها — من العدّ التنازلي، فقد تكون من يوم آخر.
  final String nextTitle, nextName, nextTime, remaining;

  /// ما مضى من صلوات اليوم نسبةً مئوية بأرقام اللغة.
  final String dayProgressText;

  /// سطر التغطية الكامل (تلميح البطاقة) وعنوانها المختصر، وهل الإشعارات مجدولة
  /// فعلًا (لون مؤشر البطاقة).
  final String coverageLine, coverageUntil;
  final bool coverageActive;
  final String locationNeeded;

  final String timeLeftLabel, todayLabel, dayProgressLabel;
  final String notificationsLabel, timesLabel;
  final String openLabel, settingsLabel, stopLabel;
  final bool adhanPlaying, loading;

  Map<String, Object?> toMap() => {
    'weekday': weekday,
    'gregorianDate': gregorianDate,
    'hijriDay': hijriDay,
    'hijriMonth': hijriMonth,
    'hijriYear': hijriYear,
    'prayers': [for (final p in prayers) p.toMap()],
    'nextIndex': nextIndex,
    'nextTitle': nextTitle,
    'nextName': nextName,
    'nextTime': nextTime,
    'remaining': remaining,
    'dayProgressText': dayProgressText,
    'coverageLine': coverageLine,
    'coverageUntil': coverageUntil,
    'coverageActive': coverageActive,
    'locationNeeded': locationNeeded,
    'timeLeftLabel': timeLeftLabel,
    'todayLabel': todayLabel,
    'dayProgressLabel': dayProgressLabel,
    'notificationsLabel': notificationsLabel,
    'timesLabel': timesLabel,
    'openLabel': openLabel,
    'settingsLabel': settingsLabel,
    'stopLabel': stopLabel,
    'adhanPlaying': adhanPlaying,
    'loading': loading,
  };

  factory MenuBarPanelData.fromMap(Map<Object?, Object?> map) {
    String text(String key) => map[key] as String? ?? '';
    return MenuBarPanelData(
      weekday: text('weekday'),
      gregorianDate: text('gregorianDate'),
      hijriDay: text('hijriDay'),
      hijriMonth: text('hijriMonth'),
      hijriYear: text('hijriYear'),
      prayers: (map['prayers'] as List<Object?>? ?? const [])
          .whereType<Map<Object?, Object?>>()
          .map(MenuBarPanelPrayer.fromMap)
          .toList(),
      nextIndex: (map['nextIndex'] as num?)?.toInt() ?? -1,
      nextTitle: text('nextTitle'),
      nextName: text('nextName'),
      nextTime: text('nextTime'),
      remaining: text('remaining'),
      dayProgressText: text('dayProgressText'),
      coverageLine: text('coverageLine'),
      coverageUntil: text('coverageUntil'),
      coverageActive: map['coverageActive'] as bool? ?? false,
      locationNeeded: text('locationNeeded'),
      timeLeftLabel: text('timeLeftLabel'),
      todayLabel: text('todayLabel'),
      dayProgressLabel: text('dayProgressLabel'),
      notificationsLabel: text('notificationsLabel'),
      timesLabel: text('timesLabel'),
      openLabel: text('openLabel'),
      settingsLabel: text('settingsLabel'),
      stopLabel: text('stopLabel'),
      adhanPlaying: map['adhanPlaying'] as bool? ?? false,
      loading: map['loading'] as bool? ?? false,
    );
  }
}

/// صلاة واحدة في صف المواقيت: الاسم والوقت نصين جاهزين.
class MenuBarPanelPrayer {
  const MenuBarPanelPrayer(this.name, this.time);

  final String name, time;

  Map<String, Object?> toMap() => {'name': name, 'time': time};

  factory MenuBarPanelPrayer.fromMap(Map<Object?, Object?> map) =>
      MenuBarPanelPrayer(
        map['name'] as String? ?? '',
        map['time'] as String? ?? '',
      );
}
