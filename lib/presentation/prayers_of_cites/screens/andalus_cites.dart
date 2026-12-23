part of '../cites.dart';

/// مواقيت المدن في ثيم «أندلسي»: بحث، فبطاقة لكل مدينة بوقتها القادم
/// وشريط حجارة لما مضى من المدة.
class _AndalusCitiesView extends StatelessWidget {
  const _AndalusCitiesView({required this.controller});
  final PrayersOfCitesController controller;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      const AppBarWidget(title: 'citiesPrayerTimesTitle'),
      Expanded(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              children: [
                _searchPill(context),
                const Gap(14),
                Expanded(child: _cities(context)),
              ],
            ),
          ),
        ),
      ),
    ],
  );

  Widget _searchPill(BuildContext context) {
    final p = AndalusPalette.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Semantics(
        button: true,
        child: Material(
          color: p.card,
          borderRadius: BorderRadius.circular(26),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => context.showSearchBottomSheet(
              context,
              onCitySelected: controller.addFromSearchResult,
            ),
            child: Container(
              constraints: const BoxConstraints(minHeight: 52),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
              child: Row(
                children: [
                  Icon(Icons.search_rounded, color: p.accent),
                  const Gap(12),
                  Expanded(
                    child: Text(
                      'citiesPrayerTimesSearchHint'.tr,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: andalusText(context, 15, muted: true),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _cities(BuildContext context) {
    if (controller.isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: AndalusPalette.coral),
      );
    }
    if (controller.cities.isEmpty) {
      final p = AndalusPalette.of(context);
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(32, 0, 32, 96),
          child: HorseshoeArch(
            width: 190,
            height: 212,
            fill: p.stone,
            alignment: const Alignment(0, .1),
            child: const SizedBox().customSvgWithColor(
              SvgPath.svgHomeCites,
              width: 96,
              color: p.accent,
            ),
          ),
        ),
      );
    }
    return ReorderableListView.builder(
      padding: EdgeInsets.fromLTRB(
        16,
        0,
        16,
        104 + MediaQuery.paddingOf(context).bottom,
      ),
      buildDefaultDragHandles: false,
      proxyDecorator: (child, _, _) =>
          Material(type: MaterialType.transparency, child: child),
      itemCount: controller.cities.length,
      onReorderItem: controller.reorder,
      itemBuilder: (context, index) {
        final city = controller.cities[index];
        return _AndalusCityCard(
          key: ValueKey(city.id),
          city: city,
          index: index,
          onDelete: () => controller.removeCity(city.id),
          onTap: () => customBottomSheet(
            containerColor: context.theme.colorScheme.primaryContainer,
            child: CityPrayerTimesScreen(city: city),
          ),
        );
      },
    );
  }
}

class _AndalusCityCard extends StatelessWidget {
  const _AndalusCityCard({
    super.key,
    required this.city,
    required this.index,
    required this.onTap,
    required this.onDelete,
  });
  final SavedCity city;
  final int index;
  final VoidCallback onTap, onDelete;

  @override
  Widget build(BuildContext context) {
    final p = AndalusPalette.of(context);
    final ctrl = PrayersOfCitesController.instance;
    return FutureBuilder<CityPrayerTimesResult>(
      future: CityPrayerTimesService().getForCity(city),
      builder: (context, snapshot) {
        final data = snapshot.data;
        final next = data?.prayerList[data.currentIndex];
        return AndalusCard(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 6),
          onTap: onTap,
          child: Column(
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: _AndalusCityName(city: city)),
                  const Gap(12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        next == null ? '' : '${next['title']}'.tr,
                        style: andalusText(
                          context,
                          14,
                          bold: true,
                          color: p.accent,
                        ),
                      ),
                      ReactiveNumberText(
                        text: next == null ? '--' : '${next['time']}',
                        style: andalusText(context, 22, bold: true),
                      ),
                    ],
                  ),
                ],
              ),
              Row(
                children: [
                  ReorderableDragStartListener(
                    index: index,
                    child: SizedBox(
                      width: 40,
                      height: 44,
                      child: Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: Icon(Icons.drag_handle_rounded, color: p.muted),
                      ),
                    ),
                  ),
                  Expanded(
                    child: AndalusStoneBar(
                      height: 10,
                      segments: [
                        if (data != null)
                          (
                            0,
                            ctrl.cityTimeLeftPercentForIndex(
                                  data,
                                  data.currentIndex,
                                ) /
                                100,
                          ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: onDelete,
                    tooltip: 'delete'.tr,
                    alignment: AlignmentDirectional.centerEnd,
                    padding: EdgeInsets.zero,
                    icon: Icon(Icons.delete_outline_rounded, color: p.muted),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

/// اسم المدينة ودولتها بلغة التطبيق.
class _AndalusCityName extends StatelessWidget {
  const _AndalusCityName({required this.city, this.large = false});
  final SavedCity city;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final lang = (Get.locale?.languageCode ?? 'ar').toLowerCase();
    return FutureBuilder<({String city, String country})>(
      key: ValueKey('${city.id}|$lang'),
      future: PrayersOfCitesController.instance.localizedCityDisplay(
        city,
        languageCode: lang,
      ),
      builder: (context, snapshot) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            snapshot.data?.city ?? city.name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: andalusText(context, large ? 28 : 20, bold: true),
          ),
          Text(
            snapshot.data?.country ?? city.countryDisplay,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: andalusText(context, large ? 17 : 14, muted: true),
          ),
        ],
      ),
    );
  }
}

/// نافذة المدينة: اسمها، فعدّاد الصلاة القادمة، فقائمة المواقيت.
class _AndalusCityDetails extends StatelessWidget {
  const _AndalusCityDetails({required this.city, required this.data});
  final SavedCity city;
  final CityPrayerTimesResult data;

  @override
  Widget build(BuildContext context) {
    final ctrl = PrayersOfCitesController.instance;
    final index = data.currentIndex;
    final next = data.prayerList[index];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: _AndalusCityName(city: city, large: true),
          ),
          const Gap(16),
          AndalusCard(
            margin: EdgeInsets.zero,
            title: '${next['title']}'.tr,
            trailing: ReactiveNumberText(
              text: '${next['time']}',
              style: andalusText(context, 17, bold: true),
            ),
            child: Column(
              children: [
                Text(
                  'timeLeft'.tr,
                  style: andalusText(context, 14, muted: true),
                ),
                SlideCountdownWidget(
                  fontSize: 46,
                  fontHeight: 1.25,
                  color: AndalusPalette.of(context).ink,
                  duration: ctrl.cityDurationLeftForIndex(data, index),
                ),
                const Gap(8),
                StreamBuilder<int>(
                  stream: Stream<int>.periodic(
                    const Duration(seconds: 30),
                    (i) => i,
                  ),
                  builder: (context, _) => AndalusStoneBar(
                    segments: [
                      (0, ctrl.cityTimeLeftPercentForIndex(data, index) / 100),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Gap(12),
          AndalusPrayerList(prayers: data.prayerList, current: index),
        ],
      ),
    );
  }
}
