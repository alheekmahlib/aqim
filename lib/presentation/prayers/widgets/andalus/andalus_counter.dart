part of '../../prayers.dart';

/// العدّاد بشكل «المنارة»: المنارة في جانب والمتبقي بجوارها، وتحتهما المواقيت.
class AndalusMinaretHero extends StatelessWidget {
  const AndalusMinaretHero({
    super.key,
    required this.data,
    required this.period,
    required this.height,
    required this.topInset,
    this.bottomInset = 0,
    this.showTimes = true,
  });
  final DashboardViewData data;
  final PrayerCountdown period;
  final double height, topInset, bottomInset;
  final bool showTimes;

  /// في عرض ٣٩٠: ما فوق رأس المنارة للأزرار، والمنارة، وما بين أرضها
  /// والمواقيت، والمواقيت.
  static const _header = 66.0, _tower = 432.0, _gap = 26.0, _times = 62.0;
  static const _side = 24.0;

  static double _below({required bool showTimes}) =>
      _gap + (showTimes ? _times : 0) + 8;

  static double designHeight({required bool showTimes}) =>
      _header + _tower + _below(showTimes: showTimes);

  @override
  Widget build(BuildContext context) {
    final p = AndalusPalette.of(context);
    return SizedBox(
      height: height,
      child: LayoutBuilder(
        builder: (context, box) {
          final ground = height - bottomInset - _below(showTimes: showTimes);
          final scale = math.max(
            .3,
            math.min(
              (ground - topInset - _header) / CordobaMinaret.towerHeight,
              box.maxWidth / 390 * 1.24,
            ),
          );
          final reach = CordobaMinaret.towerHalfWidth * scale;
          final center = box.maxWidth * .05 + reach;
          return Stack(
            fit: StackFit.expand,
            children: [
              CordobaMinaret(
                palette: p,
                progress: period.progress,
                towerCenter: center,
                ground: ground,
                scale: scale,
                semanticLabel:
                    '${'dashboardElapsedShort'.tr} '
                    '${const DashboardPresenter().percent(period.progress)}',
              ),
              PositionedDirectional(
                start: _side,
                end: center + reach + 10,
                top: topInset + _header,
                // فوق أشجار الصحن وسقف الرواق.
                bottom: height - ground + 70 * scale,
                child: Align(
                  alignment: const AlignmentDirectional(-1, -.12),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: _MinaretClock(
                      period: period,
                      scale: (box.maxWidth / 390).clamp(.8, 1.5),
                    ),
                  ),
                ),
              ),
              if (showTimes)
                Positioned(
                  left: 12,
                  right: 12,
                  bottom: bottomInset + 8,
                  child: AndalusTimesStrip(
                    data: data,
                    currentIndex: data.now == null
                        ? null
                        : period.previous.index,
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// اسم الصلاة القادمة والمتبقي ووقتها، بجوار المنارة.
class _MinaretClock extends StatelessWidget {
  const _MinaretClock({required this.period, required this.scale});
  final PrayerCountdown period;
  final double scale;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        'dashboardTimeUntil'.trParams({'prayer': period.next.name.tr}),
        style: andalusText(context, 19 * scale, bold: true),
      ),
      Text(
        AndalusSceneHero.clock(period.remaining),
        textDirection: TextDirection.ltr,
        style: andalusText(context, 78 * scale, bold: true),
      ),
      Text(
        const DashboardPresenter().time(period.next.at),
        style: andalusText(context, 18 * scale, muted: true),
      ),
    ],
  );
}

/// اختيار شكل العدّاد أعلى نافذة التخصيص: صورة مصغّرة لكل شكل واسمه.
class _CounterChoice extends StatelessWidget {
  const _CounterChoice({required this.value, required this.onChanged});
  final AndalusCounter value;
  final ValueChanged<AndalusCounter> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = AndalusPalette.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'andalusCounterTitle'.tr,
            style: andalusText(context, 15, bold: true),
          ),
          const Gap(8),
          Row(
            children: [
              for (final counter in AndalusCounter.values) ...[
                if (counter.index > 0) const Gap(12),
                Expanded(
                  child: Semantics(
                    button: true,
                    selected: counter == value,
                    label: counter.labelKey.tr,
                    excludeSemantics: true,
                    child: Material(
                      color: p.card,
                      clipBehavior: Clip.antiAlias,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                        side: BorderSide(
                          width: 2,
                          color: counter == value
                              ? AndalusPalette.coral
                              : p.track,
                        ),
                      ),
                      child: InkWell(
                        onTap: () => onChanged(counter),
                        child: Padding(
                          padding: const EdgeInsets.all(6),
                          child: Row(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: SizedBox.square(
                                  dimension: 64,
                                  child: _CounterThumbnail(counter),
                                ),
                              ),
                              const Gap(10),
                              Expanded(
                                child: Text(
                                  counter.labelKey.tr,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: andalusText(
                                    context,
                                    15,
                                    bold: counter == value,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _CounterThumbnail extends StatelessWidget {
  const _CounterThumbnail(this.counter);
  final AndalusCounter counter;

  @override
  Widget build(BuildContext context) {
    final p = AndalusPalette.of(context);
    return switch (counter) {
      AndalusCounter.arcade => CordobaScene(
        palette: p,
        view: const CordobaView(horizon: 56, scale: .19),
        progress: .4,
        interactive: false,
      ),
      AndalusCounter.minaret => CordobaMinaret(
        palette: p,
        progress: .5,
        towerCenter: 32,
        ground: 60,
        scale: .155,
        animate: false,
      ),
    };
  }
}
