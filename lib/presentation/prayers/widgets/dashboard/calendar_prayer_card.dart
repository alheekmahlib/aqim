part of '../../prayers.dart';

/// «ورقة الشهر الهجري»: اليوم الهجري بارزًا مع القمر، وشبكة الشهر كاملة يُضغط
/// فيها اليوم فيظهر تاريخه الميلادي، وعدّادا رمضان والأيام البيض.
class CalendarPrayerCard extends StatefulWidget {
  const CalendarPrayerCard({super.key, required this.data});
  final DashboardViewData data;

  @override
  State<CalendarPrayerCard> createState() => _CalendarPrayerCardState();
}

class _CalendarPrayerCardState extends State<CalendarPrayerCard> {
  int? _picked;

  @override
  void didUpdateWidget(CalendarPrayerCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.data.hijriMonthNumber != widget.data.hijriMonthNumber) {
      _picked = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    const presenter = DashboardPresenter();
    final d = widget.data;
    final dark = Theme.of(context).brightness == Brightness.dark;
    // ورقة فاتحة في الوضع الداكن، وداكنة في الفاتح، لتبرز بين البطاقات.
    final paper = dark ? const Color(0xffE8F1F2) : const Color(0xff0B2A33);
    final ink = dark ? const Color(0xff001A23) : const Color(0xffEFF4FE);
    final muted = ink.withValues(alpha: .72);
    final green = dark ? const Color(0xff2F6A4F) : const Color(0xff9FC2A3);
    const gold = Color(0xffD6AD61);
    final length = d.hijriMonthLength.clamp(29, 30);
    final today = d.hijriDayNumber.clamp(1, length);
    final picked = (_picked ?? today).clamp(1, length);
    // أعمدة الشبكة من الأحد (٠) إلى السبت (٦).
    final offset = d.hijriMonthStartWeekday % 7;
    DateTime gregorian(int day) =>
        PreparePrayerDashboard.shiftDay(d.date, day - today);
    final sundays = PreparePrayerDashboard.shiftDay(
      d.date,
      -(d.date.weekday % 7),
    );
    final narrow = [
      for (var i = 0; i < 7; i++)
        presenter.formatDate(
          PreparePrayerDashboard.shiftDay(sundays, i),
          'EEEEE',
        ),
    ];
    final sacred = const {1, 7, 11, 12}.contains(d.hijriMonthNumber);
    final whiteIn = today < 13
        ? 13 - today
        : today <= 15
        ? 0
        : length - today + 13;
    final pickedDate = gregorian(picked);
    final pickedTags = [
      presenter.formatDate(pickedDate, 'EEEE d MMMM'),
      if (picked >= 13 && picked <= 15) 'dashboardWhiteDays'.tr,
    ].join(' · ');

    TextStyle text(
      double size,
      Color color, [
      FontWeight w = FontWeight.w600,
    ]) => dashboardText(context, size, color).copyWith(fontWeight: w);

    return DashCard(
      color: paper,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 92,
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: ink,
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Column(
                  children: [
                    Text(d.weekday, style: text(12, gold, FontWeight.w700)),
                    Text(
                      d.hijriDay,
                      style: text(
                        44,
                        paper,
                        FontWeight.w900,
                      ).copyWith(height: 1.15),
                    ),
                    Text(
                      d.hijriMonth,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text(12, paper.withValues(alpha: .8)),
                    ),
                  ],
                ),
              ),
              const Gap(16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${d.hijriMonth} ${d.hijriYear}',
                      style: text(
                        21,
                        ink,
                        FontWeight.w800,
                      ).copyWith(height: 1.3),
                    ),
                    Text(d.gregorianDate, style: text(13, muted)),
                    if (sacred) ...[
                      const Gap(4),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xff7A9E7E).withValues(alpha: .25),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          'dashboardSacredMonth'.tr,
                          style: text(12, green, FontWeight.w700),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Column(
                children: [
                  _GlowingMoon(info: d.moonInfo),
                  Text(d.illumination, style: text(11, muted, FontWeight.w700)),
                ],
              ),
            ],
          ),
          const Gap(16),
          Row(
            children: [
              Expanded(
                child: Text(
                  'dashboardMonthElapsed'.tr,
                  style: text(12, muted, FontWeight.w700),
                ),
              ),
              Text(
                'dashboardMonthDay'.trParams({
                  'day': presenter.number(today),
                  'total': presenter.number(length),
                }),
                style: text(12, muted, FontWeight.w700),
              ),
            ],
          ),
          const Gap(6),
          DashProgressBar(
            value: today / length,
            color: ink,
            height: 6,
            trackColor: ink.withValues(alpha: .1),
          ),
          const Gap(14),
          LayoutBuilder(
            builder: (context, constraints) {
              const gap = 4.0;
              final cell = (constraints.maxWidth - gap * 6) / 7;
              final cells = offset + length;
              return Column(
                children: [
                  Row(
                    children: [
                      for (var i = 0; i < 7; i++)
                        SizedBox(
                          width: cell + (i < 6 ? gap : 0),
                          child: Padding(
                            padding: EdgeInsetsDirectional.only(
                              end: i < 6 ? gap : 0,
                            ),
                            child: Text(
                              narrow[i],
                              textAlign: TextAlign.center,
                              style: text(
                                11,
                                i == 5 ? green : muted,
                                FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const Gap(4),
                  Wrap(
                    spacing: gap,
                    runSpacing: gap,
                    children: [
                      for (var i = 0; i < cells; i++)
                        if (i < offset)
                          SizedBox(width: cell, height: 38)
                        else
                          _MonthDay(
                            size: cell,
                            label: presenter.number(i - offset + 1),
                            semantics:
                                '${presenter.number(i - offset + 1)} ${d.hijriMonth}، '
                                '${presenter.formatDate(gregorian(i - offset + 1), 'EEEE d MMMM')}',
                            today: i - offset + 1 == today,
                            picked: i - offset + 1 == picked,
                            past: i - offset + 1 < today,
                            friday: i % 7 == 5,
                            white: i - offset + 1 >= 13 && i - offset + 1 <= 15,
                            order: i ~/ 7,
                            ink: ink,
                            paper: paper,
                            green: green,
                            onTap: () =>
                                setState(() => _picked = i - offset + 1),
                          ),
                    ],
                  ),
                ],
              );
            },
          ),
          const Gap(12),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            child: Container(
              key: ValueKey(picked),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: ink.withValues(alpha: .07),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 2,
                children: [
                  Text(
                    picked == today
                        ? '${presenter.number(picked)} ${d.hijriMonth} · ${'menuBarToday'.tr}'
                        : '${presenter.number(picked)} ${d.hijriMonth}',
                    style: text(14, ink, FontWeight.w800),
                  ),
                  Text(pickedTags, style: text(12, muted)),
                ],
              ),
            ),
          ),
          const Gap(12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _CountdownTile(
                  title: 'Ramadan'.tr,
                  value: d.inRamadan
                      ? 'dashboardRamadanNow'.tr
                      : 'dashboardInDays'.trParams({
                          'days': presenter.number(d.daysToRamadan),
                        }),
                  progress: d.inRamadan
                      ? today / length
                      : 1 - (d.daysToRamadan / 354).clamp(0.0, 1.0),
                  background: ink,
                  foreground: paper,
                  bar: gold,
                ),
              ),
              const Gap(8),
              Expanded(
                child: _CountdownTile(
                  title: 'dashboardWhiteDays'.tr,
                  value: whiteIn == 0
                      ? 'menuBarToday'.tr
                      : 'dashboardInDays'.trParams({
                          'days': presenter.number(whiteIn),
                        }),
                  progress: 1 - whiteIn / length,
                  background: const Color(0xff7A9E7E).withValues(alpha: .28),
                  foreground: ink,
                  bar: green,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MonthDay extends StatelessWidget {
  const _MonthDay({
    required this.size,
    required this.label,
    required this.semantics,
    required this.today,
    required this.picked,
    required this.past,
    required this.friday,
    required this.white,
    required this.order,
    required this.ink,
    required this.paper,
    required this.green,
    required this.onTap,
  });
  final double size;
  final String label, semantics;
  final bool today, picked, past, friday, white;
  final int order;
  final Color ink, paper, green;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cell = Material(
      color: today
          ? ink
          : friday
          ? const Color(0xff7A9E7E).withValues(alpha: .22)
          : Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: picked && !today
            ? BorderSide(color: ink, width: 2)
            : BorderSide.none,
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: SizedBox(
          width: size,
          height: 38,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Text(
                label,
                style: dashboardText(
                  context,
                  14,
                  today
                      ? paper
                      : past
                      ? ink.withValues(alpha: .5)
                      : ink,
                ).copyWith(fontWeight: FontWeight.w700),
              ),
              if (white)
                Positioned(
                  bottom: 4,
                  child: Container(
                    width: 4,
                    height: 4,
                    decoration: const BoxDecoration(
                      color: Color(0xffB8893F),
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    return Semantics(
      button: true,
      selected: picked,
      label: semantics,
      excludeSemantics: true,
      child: DashRise(order: order, child: cell),
    );
  }
}

class _CountdownTile extends StatelessWidget {
  const _CountdownTile({
    required this.title,
    required this.value,
    required this.progress,
    required this.background,
    required this.foreground,
    required this.bar,
  });
  final String title, value;
  final double progress;
  final Color background, foreground, bar;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    decoration: BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(16),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: dashboardText(context, 12, foreground.withValues(alpha: .75)),
        ),
        Text(
          value,
          style: dashboardText(
            context,
            16,
            foreground,
          ).copyWith(fontWeight: FontWeight.w800),
        ),
        const Gap(6),
        DashProgressBar(
          value: progress,
          color: bar,
          height: 5,
          trackColor: foreground.withValues(alpha: .14),
        ),
      ],
    ),
  );
}

/// القمر بتوهّج يتنفّس ببطء.
class _GlowingMoon extends StatefulWidget {
  const _GlowingMoon({required this.info});
  final MoonPhaseInfo info;

  @override
  State<_GlowingMoon> createState() => _GlowingMoonState();
}

class _GlowingMoonState extends State<_GlowingMoon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3000),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (dashReduceMotion(context)) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    child: SizedBox.square(
      dimension: 52,
      child: DashboardMoon(info: widget.info, size: 52, height: 52),
    ),
    builder: (context, child) => DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: const Color(
              0xffD6AD61,
            ).withValues(alpha: .2 + .3 * _c.value),
            blurRadius: 6 + 10 * _c.value,
          ),
        ],
      ),
      child: child,
    ),
  );
}
