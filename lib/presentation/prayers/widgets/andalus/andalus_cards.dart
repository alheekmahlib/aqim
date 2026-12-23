part of '../../prayers.dart';

/// أسبوع يبدأ بالجمعة، واليوم المختار تحت عقد مرجاني. لا يُختار ما خارج الأسبوع
/// السابق والتالي كما في التقويم المعتاد.
class AndalusWeekCard extends StatelessWidget {
  const AndalusWeekCard({super.key, required this.data, required this.onPick});
  final WeekCalendarViewData data;
  final ValueChanged<DateTime>? onPick;

  static const _names = ['Fri', 'Sat', 'Sun', 'Mon', 'Tue', 'Wed', 'Thu'];

  @override
  Widget build(BuildContext context) {
    const presenter = DashboardPresenter();
    final p = AndalusPalette.of(context);
    final date = PreparePrayerDashboard.day(data.date);
    final friday = PreparePrayerDashboard.shiftDay(
      date,
      -((date.weekday - DateTime.friday) % 7),
    );
    // نفس إزاحة التقويم الهجري التي ضبطها المستخدم.
    final hijriStart = data.hijriDate.hijriToGregorian(
      data.hijriDate.hYear,
      data.hijriDate.hMonth,
      data.hijriDate.hDay,
    );
    bool inRange(DateTime d) =>
        !d.isBefore(data.minDate) && !d.isAfter(data.maxDate);
    // خطوة أسبوع تقف عند حدّ المدى بدل أن تتعطل قبله.
    VoidCallback? step(int days) {
      if (onPick == null) return null;
      final edge = days < 0
          ? friday
          : PreparePrayerDashboard.shiftDay(friday, 6);
      final beyond = PreparePrayerDashboard.shiftDay(edge, days.sign);
      if (!inRange(beyond)) return null;
      final target = PreparePrayerDashboard.shiftDay(date, days);
      return () => onPick!(inRange(target) ? target : beyond);
    }

    return AndalusCard(
      pinTrailing: true,
      title:
          '${data.hijriDate.getLongMonthName().tr} '
          '${presenter.number(data.hijriDate.hYear)}',
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          DashCircleButton(
            icon: Icons.chevron_left,
            tooltip: MaterialLocalizations.of(context).previousPageTooltip,
            onPressed: step(-7),
          ),
          const Gap(6),
          DashCircleButton(
            icon: Icons.chevron_right,
            tooltip: MaterialLocalizations.of(context).nextPageTooltip,
            onPressed: step(7),
          ),
        ],
      ),
      child: Row(
        children: [
          for (var i = 0; i < 7; i++)
            () {
              final day = PreparePrayerDashboard.shiftDay(friday, i);
              final offset = DateTime.utc(day.year, day.month, day.day)
                  .difference(DateTime.utc(date.year, date.month, date.day))
                  .inDays;
              final hijri = HijriDate.fromDate(
                PreparePrayerDashboard.shiftDay(hijriStart, offset),
              );
              final selected = offset == 0;
              final enabled = inRange(day);
              final color = selected ? AndalusPalette.onCoral : p.ink;
              return Expanded(
                child: Semantics(
                  button: true,
                  selected: selected,
                  enabled: enabled,
                  label: presenter.formatDate(day, 'EEEE d MMMM'),
                  excludeSemantics: true,
                  child: InkWell(
                    onTap: enabled && onPick != null
                        ? () => onPick!(day)
                        : null,
                    borderRadius: BorderRadius.circular(16),
                    child: Opacity(
                      opacity: enabled ? 1 : .4,
                      child: HorseshoeArch(
                        height: 72,
                        fill: selected ? AndalusPalette.coral : null,
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  _names[i].tr,
                                  maxLines: 1,
                                  style: andalusText(
                                    context,
                                    13,
                                    color: selected ? color : p.muted,
                                  ),
                                ),
                              ),
                              Text(
                                presenter.number(hijri.hDay),
                                style: andalusText(
                                  context,
                                  18,
                                  bold: true,
                                  color: color,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }(),
        ],
      ),
    );
  }
}

/// أوقات النهي الثلاثة على امتداد اليوم من الفجر إلى العشاء، وموضع «الآن» بينها.
class AndalusProhibitionCard extends StatelessWidget {
  const AndalusProhibitionCard({
    super.key,
    required this.data,
    this.interactive = true,
  });
  final DashboardViewData data;
  final bool interactive;

  @override
  Widget build(BuildContext context) {
    const presenter = DashboardPresenter();
    final today = data.today;
    if (today.length < 6 || today.take(6).any((t) => t.at == null)) {
      return const SizedBox.shrink();
    }
    final now = data.clock;
    final start = today[0].at!, end = today[5].at!;
    final windows = PreparePrayerDashboard.prohibitions(
      fajr: start,
      sunrise: today[1].at!,
      dhuhr: today[2].at!,
      asr: today[3].at!,
      maghrib: today[4].at!,
    );
    double x(DateTime at) => PreparePrayerDashboard.fraction(start, end, at);
    final current = windows.indexWhere(
      (w) => now.isAfter(w.$1) && now.isBefore(w.$2),
    );
    final next = windows.indexWhere((w) => w.$1.isAfter(now));
    final shown = current >= 0
        ? current
        : next >= 0
        ? next
        : null;
    // بعد آخر أوقات اليوم: التالي فجر الغد.
    final nextAt = shown == null ? data.liveNight?.fajr : windows[shown].$1;
    final range = shown == null
        ? null
        : '${presenter.time(windows[shown].$1)} — '
              '${presenter.time(windows[shown].$2)}';
    final wait = current >= 0 || nextAt == null
        ? null
        : 'dashboardIn'.trParams({
            'time': presenter.duration(nextAt.difference(now)),
          });

    return AndalusCard(
      title: 'dashboardPanel_prohibition'.tr,
      trailing: Text(
        current >= 0 ? 'andalusProhibitedNow'.tr : 'andalusNotProhibited'.tr,
        style: andalusText(
          context,
          14,
          bold: current >= 0,
          color: current >= 0
              ? AndalusPalette.of(context).accent
              : AndalusPalette.of(context).muted,
        ),
      ),
      onTap: interactive
          ? () => context.customBottomSheet(
              textTitle: 'prohibitionTimes'.tr,
              containerColor: Theme.of(context).colorScheme.primaryContainer,
              child: Builder(
                builder: (context) => const ProhibitionWidget()
                    .prohibitionDetails(context, shown ?? 0),
              ),
            )
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Gap(4),
          AndalusStoneBar(
            height: 22,
            stone: 7,
            segments: [for (final w in windows) (x(w.$1), x(w.$2))],
            marker: now.isBefore(start) || now.isAfter(end) ? null : x(now),
          ),
          const Gap(10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(today[0].name, style: andalusText(context, 14, muted: true)),
              Text(today[5].name, style: andalusText(context, 14, muted: true)),
            ],
          ),
          const Gap(6),
          Text(
            [?wait, ?range].join(' · '),
            style: andalusText(context, 15, bold: true),
          ),
        ],
      ),
    );
  }
}

/// مواقيت اليوم المعروض صفًّا صفًّا، مع الإقامة وأوقات الليل.
class AndalusTimesCard extends StatelessWidget {
  const AndalusTimesCard({
    super.key,
    required this.data,
    required this.navigation,
  });
  final DashboardViewData data;
  final Widget navigation;

  @override
  Widget build(BuildContext context) {
    final p = AndalusPalette.of(context);
    return AndalusCard(
      padding: const EdgeInsets.fromLTRB(12, 18, 12, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: DashDayHeader(
              title: '${data.weekday} ${data.hijriDay} ${data.hijriMonth}',
              subtitle: data.gregorianDate,
              navigation: navigation,
              titleFirst: true,
            ),
          ),
          const Gap(8),
          for (final (i, prayer) in [...data.prayers, ...data.night].indexed)
            () {
              final current = i == data.currentIndex;
              final color = current ? AndalusPalette.onCoral : p.ink;
              final iqama = prayer.legacy['iqamaTime'];
              final night = i >= data.prayers.length;
              return Material(
                color: current ? AndalusPalette.coral : Colors.transparent,
                borderRadius: BorderRadius.circular(13),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: _prayerDetailsAction(context, prayer),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 44),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              prayer.name,
                              style: andalusText(
                                context,
                                night ? 15 : 17,
                                bold: !night,
                                color: night && !current ? p.muted : color,
                              ),
                            ),
                          ),
                          if (iqama is String) ...[
                            Text(
                              '${'iqama'.tr} $iqama',
                              style: andalusText(
                                context,
                                13,
                                color: current ? color : p.muted,
                              ),
                            ),
                            const Gap(12),
                          ],
                          Text(
                            prayer.time,
                            style: andalusText(
                              context,
                              night ? 15 : 17,
                              bold: true,
                              color: night && !current ? p.muted : color,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }(),
        ],
      ),
    );
  }
}

/// المواقيت على خط رأسي: ما انقضى مملوء، والجاري مرجاني، وما بقي مفرّغ.
class AndalusTimelineCard extends StatelessWidget {
  const AndalusTimelineCard({super.key, required this.data});
  final DashboardViewData data;

  @override
  Widget build(BuildContext context) {
    const presenter = DashboardPresenter();
    final p = AndalusPalette.of(context);
    final now = data.now;
    return AndalusCard(
      title: 'dashboardPanel_vertical_timeline'.tr,
      trailing: Text(
        '${data.hijriDay} ${data.hijriMonth}',
        style: andalusText(context, 14, muted: true),
      ),
      child: Stack(
        children: [
          PositionedDirectional(
            start: 7,
            top: 18,
            bottom: 24,
            child: SizedBox(width: 2, child: ColoredBox(color: p.track)),
          ),
          Column(
            children: [
              for (final (i, prayer) in data.prayers.indexed)
                () {
                  final current = i == data.currentIndex;
                  final past = now != null && i < data.currentIndex;
                  final at = prayer.at;
                  final note = now == null || at == null
                      ? null
                      : current
                      ? 'dashboardPrayerNow'.tr
                      : past
                      ? 'dashboardPrayerEnded'.tr
                      : 'dashboardIn'.trParams({
                          'time': presenter.duration(at.difference(now)),
                        });
                  return InkWell(
                    onTap: _prayerDetailsAction(context, prayer),
                    borderRadius: BorderRadius.circular(12),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 46),
                      child: Row(
                        children: [
                          Container(
                            width: 16,
                            height: 16,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: current
                                  ? AndalusPalette.coral
                                  : past
                                  ? p.muted
                                  : p.card,
                              border: Border.all(
                                width: 3,
                                color: current ? AndalusPalette.coral : p.muted,
                              ),
                            ),
                          ),
                          const Gap(14),
                          Expanded(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  prayer.name,
                                  style: andalusText(context, 16, bold: true),
                                ),
                                if (note != null)
                                  Text(
                                    note,
                                    style: andalusText(
                                      context,
                                      13,
                                      muted: true,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          Text(
                            prayer.time,
                            style: andalusText(context, 17, bold: true),
                          ),
                        ],
                      ),
                    ),
                  );
                }(),
            ],
          ),
        ],
      ),
    );
  }
}

class AndalusMoonCard extends StatelessWidget {
  const AndalusMoonCard({super.key, required this.data});
  final DashboardViewData data;

  @override
  Widget build(BuildContext context) {
    final white = const {13, 14, 15}.contains(data.hijriDayNumber);
    return AndalusCard(
      child: Row(
        children: [
          Container(
            width: 88,
            height: 88,
            clipBehavior: Clip.antiAlias,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: Color(0xff22333D),
            ),
            // صورة القمر تشغل نحو ٠٫٥٧ من حجمها؛ تُكبَّر لتملأ دائرتها.
            child: OverflowBox(
              maxWidth: 140,
              maxHeight: 140,
              child: DashboardMoon(info: data.moonInfo, size: 140, height: 140),
            ),
          ),
          const Gap(18),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${data.hijriDay} ${data.hijriMonth}',
                  style: andalusText(context, 24, bold: true),
                ),
                Text(
                  '${data.moonName} · ${data.illumination}',
                  style: andalusText(context, 16, muted: true),
                ),
                if (white)
                  Text(
                    'dashboardWhiteDays'.tr,
                    style: andalusText(
                      context,
                      15,
                      bold: true,
                      color: AndalusPalette.of(context).accent,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// الشهر الهجري شرطةً لكل يوم.
class AndalusMonthCard extends StatelessWidget {
  const AndalusMonthCard({super.key, required this.data});
  final DashboardViewData data;

  @override
  Widget build(BuildContext context) {
    const presenter = DashboardPresenter();
    final p = AndalusPalette.of(context);
    final length = data.hijriMonthLength.clamp(29, 30);
    final today = data.hijriDayNumber;
    final sacred = const {1, 7, 11, 12}.contains(data.hijriMonthNumber);
    return AndalusCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '${data.hijriMonth} ${data.hijriYear}',
            style: andalusText(context, 24, bold: true),
          ),
          if (sacred)
            Text(
              'dashboardSacredMonth'.tr,
              style: andalusText(context, 14, muted: true),
            ),
          const Gap(12),
          ExcludeSemantics(
            child: SizedBox(
              height: 24,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  for (var d = 1; d <= length; d++)
                    Container(
                      width: 6,
                      height: d == today ? 24 : 14,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(3),
                        color: d == today
                            ? AndalusPalette.coral
                            : d < today
                            ? p.muted
                            : p.track,
                      ),
                    ),
                ],
              ),
            ),
          ),
          const Gap(10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  'dashboardMonthDay'.trParams({
                    'day': presenter.number(today),
                    'total': presenter.number(length),
                  }),
                  style: andalusText(context, 14, muted: true),
                ),
              ),
              const Gap(12),
              Flexible(
                child: Text(
                  data.ramadan,
                  textAlign: TextAlign.end,
                  style: andalusText(context, 15, bold: true),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class AndalusCountdownCard extends StatelessWidget {
  const AndalusCountdownCard({super.key, required this.countdown});
  final CountdownViewData? countdown;

  @override
  Widget build(BuildContext context) {
    final c = countdown;
    if (c == null) return const SizedBox.shrink();
    return AndalusCard(
      title: c.title,
      trailing: Text(
        '${'dashboardElapsedShort'.tr} '
        '${const DashboardPresenter().percent(c.progress)}',
        style: andalusText(context, 14, muted: true),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              c.remaining,
              textDirection: TextDirection.ltr,
              style: andalusText(
                context,
                60,
                bold: true,
              ).copyWith(fontFeatures: const [ui.FontFeature.tabularFigures()]),
            ),
          ),
          const Gap(8),
          AndalusStoneBar(segments: [(0, c.progress)]),
          const Gap(8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  c.previous,
                  style: andalusText(context, 14, muted: true),
                ),
              ),
              Flexible(
                child: Text(
                  c.next,
                  textAlign: TextAlign.end,
                  style: andalusText(context, 14, muted: true),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// ثلاثة عقود لأثلاث الليل، والثلث الجاري مرجاني.
class AndalusNightCard extends StatelessWidget {
  const AndalusNightCard({super.key, required this.night, required this.now});
  final NightWindow? night;
  final DateTime now;

  static const _tones = [
    Color(0xff4F7790),
    Color(0xff3E647C),
    Color(0xff2E4F65),
  ];

  @override
  Widget build(BuildContext context) {
    final n = night;
    if (n == null) return const SizedBox.shrink();
    const presenter = DashboardPresenter();
    final second = n.maghrib.add(n.fajr.difference(n.maghrib) ~/ 3);
    final starts = [n.maghrib, second, n.lastThird];
    final names = [
      'dashboardFirstThird'.tr,
      'dashboardSecondThird'.tr,
      'lastThirdOfTheNight'.tr,
    ];
    final current = now.isBefore(n.maghrib)
        ? -1
        : starts.lastIndexWhere((s) => !s.isAfter(now));
    return AndalusCard(
      title: 'dashboardPanel_night_thirds'.tr,
      trailing: Text(
        '${'Fajr'.tr} ${presenter.time(n.fajr)}',
        style: andalusText(context, 14, muted: true),
      ),
      child: Row(
        children: [
          for (var i = 0; i < 3; i++) ...[
            if (i > 0) const Gap(12),
            Expanded(
              child: () {
                final color = i == current
                    ? AndalusPalette.onCoral
                    : Colors.white;
                return HorseshoeArch(
                  height: 124,
                  fill: i == current ? AndalusPalette.coral : _tones[i],
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(10, 0, 10, 12),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            names[i],
                            style: andalusText(context, 13, color: color),
                          ),
                        ),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            presenter.time(starts[i]),
                            style: andalusText(
                              context,
                              17,
                              bold: true,
                              color: color,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }(),
            ),
          ],
        ],
      ),
    );
  }
}

class AndalusCompactCard extends StatelessWidget {
  const AndalusCompactCard({super.key, required this.data});
  final DashboardViewData data;

  @override
  Widget build(BuildContext context) {
    const presenter = DashboardPresenter();
    final live = LivePrayerState.of(data.today, data.liveNight, data.clock);
    if (live == null || live.nextAt == null) return const SizedBox.shrink();
    // بعد منتصف الليل الجارية عشاء الليلة الماضية، وبعد العشاء التالية الفجر.
    final current = live.current?.name ?? 'Isha'.tr;
    final next = live.next?.name ?? 'Fajr'.tr;
    Widget column(String label, String value, CrossAxisAlignment align) =>
        Column(
          crossAxisAlignment: align,
          children: [
            Text(
              label,
              textAlign: align == CrossAxisAlignment.end
                  ? TextAlign.end
                  : TextAlign.start,
              style: andalusText(context, 13, muted: true),
            ),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(value, style: andalusText(context, 20, bold: true)),
            ),
          ],
        );
    return AndalusCard(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      child: Row(
        children: [
          const HorseshoeArch(
            width: 34,
            height: 48,
            fill: AndalusPalette.coral,
          ),
          const Gap(14),
          Expanded(
            child: column(
              'dashboardCurrentPrayer'.tr,
              current,
              CrossAxisAlignment.start,
            ),
          ),
          const Gap(12),
          Expanded(
            child: column(
              'dashboardTimeUntil'.trParams({'prayer': next}),
              presenter.duration(live.nextAt!.difference(data.clock)),
              CrossAxisAlignment.end,
            ),
          ),
        ],
      ),
    );
  }
}

/// «صلواتي اليوم» بخمسة عقود تُملأ بالضغط بعد أداء الصلاة.
class AndalusPrayerLogCard extends StatelessWidget {
  const AndalusPrayerLogCard({
    super.key,
    required this.data,
    required this.log,
    required this.onToggle,
  });
  final DashboardViewData data;
  final PrayerLog log;
  final void Function(DateTime day, int prayer)? onToggle;

  @override
  Widget build(BuildContext context) {
    if (data.today.length < 6) return const SizedBox.shrink();
    final p = AndalusPalette.of(context);
    final today = PreparePrayerDashboard.day(data.clock);
    final streak = log.streak(today);
    return AndalusCard(
      title: 'dashboardPanel_prayer_log'.tr,
      trailing: streak == 0
          ? null
          : Text(
              'dashboardStreak'.trParams({
                'days': const DashboardPresenter().number(streak),
              }),
              style: andalusText(context, 14, muted: true),
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              for (final (i, slot) in LivePrayerState.slots.indexed)
                () {
                  final prayer = data.today[slot];
                  final done = log.isDone(today, i);
                  final locked = prayer.at?.isAfter(data.clock) ?? true;
                  final state = done
                      ? 'dashboardPrayed'.tr
                      : locked
                      ? 'dashboardNotYet'.tr
                      : 'dashboardNotLogged'.tr;
                  return Expanded(
                    child: Semantics(
                      button: true,
                      toggled: done,
                      enabled: !locked,
                      label: '${prayer.name}، $state',
                      excludeSemantics: true,
                      child: InkWell(
                        onTap: locked || onToggle == null
                            ? null
                            : () => onToggle!(today, i),
                        borderRadius: BorderRadius.circular(16),
                        child: Opacity(
                          opacity: locked ? .55 : 1,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 2),
                            child: Column(
                              children: [
                                HorseshoeArch(
                                  width: 44,
                                  height: 60,
                                  fill: done ? AndalusPalette.coral : null,
                                  stroke: done ? null : p.muted,
                                  alignment: const Alignment(0, -.35),
                                  child: AnimatedScale(
                                    scale: done ? 1 : 0,
                                    duration: dashReduceMotion(context)
                                        ? Duration.zero
                                        : const Duration(milliseconds: 280),
                                    curve: Curves.easeOutBack,
                                    child: const Icon(
                                      Icons.check_rounded,
                                      size: 26,
                                      color: AndalusPalette.onCoral,
                                    ),
                                  ),
                                ),
                                const Gap(6),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    prayer.name,
                                    style: andalusText(context, 14, bold: true),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                }(),
            ],
          ),
          const Gap(8),
          Text(
            'dashboardPrayerLogHint'.tr,
            style: andalusText(context, 14, muted: true),
          ),
        ],
      ),
    );
  }
}

/// يفتح تفاصيل الصلاة (الأذان والتنبيهات) كما في القائمة المعتادة، أو null في
/// المعاينات التي لا تحمل اسم الصلاة.
VoidCallback? _prayerDetailsAction(BuildContext context, PrayerTimeView p) {
  final title = p.legacy['title'];
  if (title is! String) return null;
  return () => context.customBottomSheet(
    textTitle: 'prayerDetails'.tr,
    containerColor: Theme.of(context).colorScheme.primaryContainer,
    child: PrayerDetails(prayerName: title),
  );
}
