part of '../prayers.dart';

/// شاشة الصلاة في ثيم «أندلسي»: مشهد العقود أعلى الشاشة وفيه العدّاد
/// والمواقيت، وتحته بقية اللوحات بالترتيب الذي اختاره المستخدم.
class AndalusPrayerView extends StatelessWidget {
  const AndalusPrayerView({
    super.key,
    required this.controller,
    required this.layoutController,
    required this.onCustomize,
  });
  final DashboardController controller;
  final DashboardLayoutController layoutController;
  final VoidCallback onCustomize;

  static const _presenter = DashboardPresenter();

  @override
  Widget build(BuildContext context) => GetBuilder<LocalizationController>(
    id: 'changeLanguage',
    builder: (_) => Obx(() => _content(context)),
  );

  Widget _content(BuildContext context) {
    final panels = layoutController.layout.value.panels
        .where((p) => p.visible)
        .map((p) => p.panel)
        .toList();
    final status = controller.status.value;
    final source = controller.data.value;
    final now = controller.now.value;
    final refreshing = controller.refreshingLocation.value;
    final locationFailed = controller.locationFailed.value;
    final counter = layoutController.andalusCounter.value;
    final tokens = context.andalusTokens ?? const AndalusTokens();

    if (status != DashboardStatus.ready || source == null || panels.isEmpty) {
      return AndalusScope(
        palette: tokens.palette,
        child: _AndalusMessage(
          onCustomize: onCustomize,
          child: panels.isEmpty
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'dashboardEmpty'.tr,
                      style: dashboardText(context, 17),
                    ),
                    const Gap(8),
                    TextButton(
                      onPressed: onCustomize,
                      child: Text('dashboardAdd'.tr),
                    ),
                  ],
                )
              : switch (status) {
                  DashboardStatus.locationRequired => ActiveLocationButton(),
                  DashboardStatus.error => TextButton.icon(
                    onPressed: controller.reload,
                    icon: const Icon(Icons.refresh),
                    label: Text('dashboardLoadRetry'.tr),
                  ),
                  _ => const CircularProgressIndicator(
                    color: AndalusPalette.coral,
                  ),
                },
        ),
      );
    }

    final data = _presenter.present(source, now);
    final period = controller.period;
    final panelContext = DashboardPanelContext(
      data,
      controller,
      _presenter.week(source, now),
    );
    final target = tokens.paletteFor(
      period == null
          ? AndalusPeriod.asr
          : AndalusPeriod.values[period.previous.index],
    );
    final cards = [
      if (locationFailed)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: TextButton(
            onPressed: controller.updateLocation,
            child: Text('dashboardLocationRetry'.tr),
          ),
        ),
      for (final panel in panels)
        if (andalusRegistry[panel]!.builder case final builder?)
          KeyedSubtree(
            key: ValueKey('panel-${panel.id}'),
            child: builder(panelContext),
          ),
    ];
    final inScene = panels.where(PrayerPanel.inAndalusScene.contains).toSet();
    final showTimes = inScene.contains(PrayerPanel.timeline);
    // المنارة عدّاد كلها: حين يُخفى العدّاد يبقى مشهد العقود خلفية للمواقيت.
    final minaret =
        counter == AndalusCounter.minaret &&
        period != null &&
        inScene.contains(PrayerPanel.currentPrayer);

    return TweenAnimationBuilder<AndalusPalette>(
      tween: AndalusPaletteTween(begin: target, end: target),
      duration: dashReduceMotion(context)
          ? Duration.zero
          : const Duration(milliseconds: 900),
      curve: Curves.easeInOut,
      builder: (context, palette, _) => AndalusScope(
        palette: palette,
        child: ColoredBox(
          color: palette.floor,
          child: _AndalusLayout(
            cards: cards,
            hasScene: inScene.isNotEmpty,
            designHeight: minaret
                ? AndalusMinaretHero.designHeight(showTimes: showTimes)
                : AndalusSceneHero._designHeight,
            header: _AndalusHeader(
              data: inScene.contains(PrayerPanel.locationDate) ? data : null,
              refreshing: refreshing,
              onRefresh: controller.updateLocation,
              onToday: data.now == null ? controller.today : null,
              onCustomize: onCustomize,
            ),
            scene: (height, topInset, {bottomInset = 0}) => minaret
                ? AndalusMinaretHero(
                    data: data,
                    period: period,
                    tick: controller.tick,
                    height: height,
                    topInset: topInset,
                    bottomInset: bottomInset,
                    showTimes: showTimes,
                    settled: identical(palette, target),
                  )
                : AndalusSceneHero(
                    bottomInset: bottomInset,
                    data: data,
                    period: period,
                    tick: controller.tick,
                    height: height,
                    topInset: topInset,
                    showCountdown: inScene.contains(PrayerPanel.currentPrayer),
                    showTimes: showTimes,
                    settled: identical(palette, target),
                  ),
          ),
        ),
      ),
    );
  }
}

/// حالات التحميل والموقع والخطأ والشاشة الفارغة على أرضية الثيم.
class _AndalusMessage extends StatelessWidget {
  const _AndalusMessage({required this.child, required this.onCustomize});
  final Widget child;
  final VoidCallback onCustomize;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: AndalusPalette.of(context).floor,
    child: SafeArea(
      child: Column(
        children: [
          _AndalusHeader(onCustomize: onCustomize),
          Expanded(child: Center(child: child)),
        ],
      ),
    ),
  );
}

/// هاتف: المشهد ثم البطاقات في تمرير واحد. شاشة عريضة: المشهد ثابت جانبًا
/// والبطاقات في أعمدة.
class _AndalusLayout extends StatelessWidget {
  const _AndalusLayout({
    required this.cards,
    required this.header,
    required this.scene,
    required this.hasScene,
    required this.designHeight,
  });
  final List<Widget> cards;
  final Widget header;
  final Widget Function(double height, double topInset, {double bottomInset})
  scene;
  final bool hasScene;

  /// ارتفاع المشهد تحت شريط الحالة في عرض ٣٩٠، ويختلف باختلاف شكل العدّاد.
  final double designHeight;

  static const _gap = 12.0;

  /// ارتفاع شريط التنقل العائم وهامشه.
  static const _dock = 78.0;

  @override
  Widget build(BuildContext context) {
    final inset = MediaQuery.paddingOf(context);
    final bottom = _dock + inset.bottom + 26;
    return LayoutBuilder(
      builder: (context, box) {
        final wide = box.maxWidth >= 720;
        if (!wide) {
          // تطلّ أول بطاقة خلف شريط التنقل فيُفهم أن الشاشة تُمرَّر.
          final visible =
              box.maxHeight - (cards.isEmpty ? 0 : _dock + inset.bottom);
          final height = math.max(
            math.min(520.0, designHeight),
            math.min(visible, _sceneHeight(box.maxWidth, inset.top)),
          );
          final list = ListView(
            key: const PageStorageKey('prayer-dashboard-andalus'),
            padding: EdgeInsets.only(bottom: bottom),
            children: [
              if (hasScene)
                _KeepAlive(
                  child: Stack(
                    children: [
                      scene(height, inset.top),
                      Positioned(
                        top: inset.top,
                        left: 0,
                        right: 0,
                        child: header,
                      ),
                    ],
                  ),
                )
              else
                Padding(
                  padding: EdgeInsets.only(top: inset.top, bottom: _gap),
                  child: header,
                ),
              for (final card in cards) ...[card, const Gap(_gap)],
            ],
          );
          return _StatusBarShade(height: inset.top, child: list);
        }
        final columns = math.max(
          1,
          ((box.maxWidth - (hasScene ? _wideScene(box) : 0)) / 380).floor(),
        );
        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (hasScene)
              SizedBox(
                width: _wideScene(box),
                child: scene(
                  box.maxHeight,
                  inset.top,
                  bottomInset: _dock + inset.bottom,
                ),
              ),
            Expanded(
              child: _StatusBarShade(
                height: inset.top,
                child: SingleChildScrollView(
                  key: const PageStorageKey('prayer-dashboard-andalus'),
                  padding: EdgeInsets.only(top: inset.top, bottom: bottom),
                  child: Column(
                    children: [
                      header,
                      const Gap(_gap),
                      StaggeredGrid.count(
                        crossAxisCount: columns,
                        mainAxisSpacing: _gap,
                        children: [
                          for (final card in cards)
                            StaggeredGridTile.fit(
                              crossAxisCellCount: 1,
                              child: card,
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  static double _wideScene(BoxConstraints box) =>
      (box.maxWidth * .44).clamp(320.0, 560.0);

  double _sceneHeight(double width, double topInset) =>
      topInset + designHeight * math.min(1.5, width / 390);
}

/// يُبقي المشهد حيًّا خارج الشاشة: بناؤه من جديد عند العودة إلى أعلى يعيد رسمه
/// كاملًا وحركة دخوله، فيتقطّع التمرير.
class _KeepAlive extends StatefulWidget {
  const _KeepAlive({required this.child});
  final Widget child;

  @override
  State<_KeepAlive> createState() => _KeepAliveState();
}

class _KeepAliveState extends State<_KeepAlive>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}

/// يغطي شريط الحالة بلون الأرضية متى مرّت البطاقات تحته، فتبقى الساعة مقروءة.
class _StatusBarShade extends StatefulWidget {
  const _StatusBarShade({required this.height, required this.child});
  final double height;
  final Widget child;

  @override
  State<_StatusBarShade> createState() => _StatusBarShadeState();
}

class _StatusBarShadeState extends State<_StatusBarShade> {
  bool _scrolled = false;

  @override
  Widget build(BuildContext context) {
    final floor = AndalusPalette.of(context).floor;
    return NotificationListener<ScrollNotification>(
      onNotification: (n) {
        final scrolled =
            n.metrics.axis == Axis.vertical && n.metrics.pixels > 8;
        if (scrolled != _scrolled) setState(() => _scrolled = scrolled);
        return false;
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          widget.child,
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: widget.height + 12,
            child: IgnorePointer(
              child: AnimatedOpacity(
                opacity: _scrolled ? 1 : 0,
                duration: const Duration(milliseconds: 200),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: const [0, .75, 1],
                      colors: [floor, floor, floor.withValues(alpha: 0)],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AndalusHeader extends StatelessWidget {
  const _AndalusHeader({
    this.data,
    this.refreshing = false,
    this.onRefresh,
    this.onToday,
    required this.onCustomize,
  });

  /// بيانات الموقع والتاريخ، أو null حين تُخفى من التخصيص.
  final DashboardViewData? data;
  final bool refreshing;
  final VoidCallback? onRefresh;

  /// يظهر حين يُعرض يوم غير اليوم.
  final VoidCallback? onToday;
  final VoidCallback onCustomize;

  @override
  Widget build(BuildContext context) {
    final p = AndalusPalette.of(context);
    final d = data;
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 8, 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: d == null
                ? const SizedBox(height: 48)
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Semantics(
                        button: true,
                        child: InkWell(
                          onTap: refreshing ? null : onRefresh,
                          borderRadius: BorderRadius.circular(12),
                          child: Padding(
                            padding: const EdgeInsets.all(8),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        d.location,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: andalusText(
                                          context,
                                          18,
                                          bold: true,
                                        ),
                                      ),
                                    ),
                                    const Gap(6),
                                    if (refreshing)
                                      SizedBox.square(
                                        dimension: 14,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: p.muted,
                                        ),
                                      )
                                    else
                                      Icon(
                                        Icons.refresh_rounded,
                                        size: 16,
                                        color: p.muted,
                                      ),
                                  ],
                                ),
                                Text(
                                  '${d.weekday} ${d.hijriDay} '
                                  '${d.hijriMonth} ${d.hijriYear}',
                                  style: andalusText(context, 14, muted: true),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      if (onToday != null)
                        TextButton.icon(
                          onPressed: onToday,
                          style: TextButton.styleFrom(
                            backgroundColor: p.card.withValues(alpha: .9),
                            foregroundColor: p.ink,
                            minimumSize: const Size(0, 44),
                            shape: const StadiumBorder(),
                          ),
                          icon: const Icon(Icons.today_rounded, size: 18),
                          label: Text(
                            'dashboardToday'.tr,
                            style: andalusText(context, 14, bold: true),
                          ),
                        ),
                    ],
                  ),
          ),
          IconButton(
            tooltip: 'sharePrayerTime'.tr,
            constraints: const BoxConstraints.tightFor(width: 48, height: 48),
            color: p.ink,
            icon: const Icon(Icons.ios_share_rounded, size: 22),
            onPressed: () => context.customBottomSheet(
              containerColor: Theme.of(context).colorScheme.primaryContainer,
              textTitle: 'sharePrayerTime',
              child: const ShareOptionsWidget(),
            ),
          ),
          IconButton(
            key: const ValueKey('customize-prayer-dashboard'),
            tooltip: 'dashboardCustomize'.tr,
            constraints: const BoxConstraints.tightFor(width: 48, height: 48),
            color: p.ink,
            icon: const Icon(Icons.dashboard_customize_outlined, size: 22),
            onPressed: onCustomize,
          ),
        ],
      ),
    );
  }
}

/// المشهد ومعه العدّاد على الأرض اللامعة وشريط المواقيت الستة.
class AndalusSceneHero extends StatelessWidget {
  const AndalusSceneHero({
    super.key,
    required this.data,
    required this.period,
    this.tick,
    required this.height,
    required this.topInset,
    this.bottomInset = 0,
    this.showCountdown = true,
    this.showTimes = true,
    this.settled = true,
  });
  final DashboardViewData data;
  final PrayerCountdown? period;

  /// نبضة الشاشة كل ثانية، وبغيرها يسكن التايمر.
  final Rx<DateTime>? tick;
  final double height, topInset;

  /// ما يغطيه شريط التنقل من أسفل المشهد حين يملأ الشاشة طولًا.
  final double bottomInset;
  final bool showCountdown, showTimes, settled;

  /// أبعاد التصميم تحت شريط الحالة: الأفق، ونهاية العدّاد، والارتفاع الكلي.
  static const _horizon = 419.0, _designHeight = 722.0;

  /// المتبقي بالساعات والدقائق مقرَّبًا إلى أعلى: «١:٢٤»، لقارئ الشاشة.
  static String clock(Duration remaining) {
    final minutes = (remaining.inSeconds / 60).ceil().clamp(0, 99 * 60);
    return const DashboardPresenter().number(
      '${minutes ~/ 60}:${(minutes % 60).toString().padLeft(2, '0')}',
    );
  }

  @override
  Widget build(BuildContext context) {
    const presenter = DashboardPresenter();
    final p = AndalusPalette.of(context);
    final c = period;
    return LayoutBuilder(
      builder: (context, box) {
        final scale = math.min(
          1.5,
          math.min(
            // العمود الطويل يُكبَّر فيه المشهد وتُقصّ أطرافه بدل فراغ فوقه.
            box.maxWidth / (bottomInset > 0 ? 310 : 390),
            (height - topInset - bottomInset) / _designHeight,
          ),
        );
        final view = CordobaView(
          horizon: height - bottomInset - (_designHeight - _horizon) * scale,
          scale: scale,
        );
        return SizedBox(
          height: height,
          child: Stack(
            children: [
              Positioned.fill(
                child: CordobaScene(
                  palette: p,
                  view: view,
                  progress: showCountdown ? c?.progress ?? 0 : null,
                  settled: settled,
                  semanticLabel: showCountdown && c != null
                      ? '${'dashboardElapsedShort'.tr} '
                            '${presenter.percent(c.progress)}'
                      : null,
                ),
              ),
              Positioned(
                left: 12,
                right: 12,
                bottom: bottomInset + 14 * scale,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (showCountdown && c != null)
                      IgnorePointer(
                        child: Column(
                          children: [
                            Text(
                              'dashboardTimeUntil'.trParams({
                                'prayer': c.next.name.tr,
                              }),
                              textAlign: TextAlign.center,
                              style: andalusText(context, 18, bold: true),
                            ),
                            AndalusTimer(
                              period: c,
                              tick: tick,
                              fontSize: 76 * scale,
                            ),
                          ],
                        ),
                      ),
                    Gap(16 * scale),
                    if (showTimes)
                      AndalusTimesStrip(
                        data: data,
                        // بعد منتصف الليل الجارية عشاء الأمس وإن لم يحن من
                        // مواقيت اليوم شيء.
                        currentIndex: data.now == null
                            ? null
                            : c?.previous.index,
                      )
                    else
                      Gap(24 * scale),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// المواقيت الستة على سطر واحد؛ الضغط يفتح تفاصيل الصلاة وأذانها.
class AndalusTimesStrip extends StatelessWidget {
  const AndalusTimesStrip({super.key, required this.data, this.currentIndex});
  final DashboardViewData data;

  /// الوقت الجاري، أو null حين يُعرض يوم آخر.
  final int? currentIndex;

  @override
  Widget build(BuildContext context) {
    final p = AndalusPalette.of(context);
    return Row(
      children: [
        for (final (i, prayer) in data.prayers.indexed)
          () {
            final now = currentIndex;
            final current = i == now;
            final next = now != null && i == (now + 1) % data.prayers.length;
            final color = current
                ? p.accent
                : next
                ? p.ink
                : p.muted;
            return Expanded(
              child: Semantics(
                button: true,
                selected: current,
                label: '${prayer.name} ${prayer.time}',
                excludeSemantics: true,
                child: InkWell(
                  onTap: _prayerDetailsAction(context, prayer),
                  borderRadius: BorderRadius.circular(14),
                  child: SizedBox(
                    height: 62,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            prayer.name,
                            maxLines: 1,
                            style: andalusText(context, 14, color: color),
                          ),
                        ),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            prayer.shortTime,
                            maxLines: 1,
                            style: andalusText(
                              context,
                              18,
                              bold: true,
                              color: color,
                            ),
                          ),
                        ),
                        const Gap(4),
                        Container(
                          width: 18,
                          height: 3,
                          decoration: BoxDecoration(
                            color: current ? color : Colors.transparent,
                            borderRadius: BorderRadius.circular(2),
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
    );
  }
}
