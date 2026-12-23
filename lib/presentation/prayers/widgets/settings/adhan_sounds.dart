part of '../../prayers.dart';

class AdhanSounds extends StatelessWidget {
  AdhanSounds({super.key});

  final notificationCtrl = PrayersNotificationsCtrl.instance;

  @override
  Widget build(BuildContext context) {
    if (context.isAndalus) {
      return AndalusRow(
        margin: EdgeInsets.zero,
        title: 'adhanSounds'.tr,
        leading: const AndalusArchIcon(icon: Icons.graphic_eq_rounded),
        onTap: () => _open(context),
      );
    }
    return SizedBox(
      height: 37,
      child: ContainerButtonWidget(
        onPressed: () => _open(context),
        title: 'adhanSounds'.tr,
        titleColor: Theme.of(context).colorScheme.inversePrimary,
        width: Get.width,
        withShape: false,
        useGradient: false,
        borderRadius: 8.0,
        borderColor: Colors.transparent,
        backgroundColor: Theme.of(
          context,
        ).colorScheme.surface.withValues(alpha: .3),
        mainAxisAlignment: MainAxisAlignment.start,
      ),
    );
  }

  void _open(BuildContext context) => context.customSettingsPage(
    context: context,
    textTitle: 'adhanSounds',
    child: bottomSheetWidget(context),
    containerColor: context.theme.colorScheme.primaryContainer,
  );

  Widget bottomSheetWidget(BuildContext context) {
    return SizedBox(
      height: Get.height * .5,
      child: FutureBuilder<List<AdhanData>>(
        future: notificationCtrl.state.adhanData,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.done) {
            final customAdhanEnabled = StoredPrayerFeatureSettings(
              GetStorage(),
            ).read()[PrayerFeature.customAdhan].enabled;
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 8.0),
              child: ListView(
                children: [
                  if (customAdhanEnabled &&
                      Get.isRegistered<CustomAdhanController>())
                    CustomAdhanSection(
                      controller: Get.find<CustomAdhanController>(),
                    ),
                  ...List.generate(
                    snapshot.data!.length,
                    (index) => adhanListBuild(context, index),
                  ),
                ],
              ),
            );
          } else {
            return const Center(child: CircularProgressIndicator.adaptive());
          }
        },
      ),
    );
  }

  Widget adhanListBuild(BuildContext context, int index) {
    final notificationCtrl = PrayersNotificationsCtrl.instance;
    return FutureBuilder<List<AdhanData>>(
      future: notificationCtrl.state.adhanData,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.done) {
          List<AdhanData> adhans = snapshot.data!;
          return GetX<PrayersNotificationsCtrl>(
            builder: (notificationCtrl) {
              bool isSelected = notificationCtrl
                  .isAdhanSelectByIndex(index)
                  .value;
              if (context.isAndalus) {
                return _andalusSound(context, adhans, index, isSelected);
              }
              return Container(
                decoration: BoxDecoration(
                  borderRadius: const BorderRadius.all(Radius.circular(8.0)),
                  border: Border.all(
                    color: isSelected
                        ? context.theme.colorScheme.surface
                        : context.theme.colorScheme.surface.withValues(
                            alpha: .5,
                          ),
                    width: isSelected ? 2 : 1,
                  ),
                ),
                margin: const EdgeInsets.symmetric(
                  horizontal: 16.0,
                  vertical: 4.0,
                ),
                child: Row(
                  children: [
                    Expanded(
                      flex: 10,
                      // Material بدل Container ملوّن حتى تظهر تموّجات نقر
                      // ListTile فوق الخلفية لا خلفها.
                      child: Material(
                        color: isSelected
                            ? context.theme.colorScheme.surface.withValues(
                                alpha: .5,
                              )
                            : context.theme.colorScheme.surface.withValues(
                                alpha: .2,
                              ),
                        borderRadius: const BorderRadius.all(
                          Radius.circular(8.0),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: ListTile(
                          minTileHeight: 40,
                          onTap: () => _select(adhans, index),
                          title: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                adhans[index].adhanName.tr,
                                style: TextStyle(
                                  color: context
                                      .theme
                                      .colorScheme
                                      .inversePrimary
                                      .withValues(alpha: .7),
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                  fontFamily: AppFonts.current,
                                ),
                                textAlign: TextAlign.center,
                              ),
                              PlayButton(adhanData: adhans, index: index),
                            ],
                          ),
                          // leading: PlayButton(),
                        ),
                      ),
                    ),
                    isSelected
                        ? Expanded(
                            flex: 2,
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                Obx(
                                  () => SquarePercentIndicator(
                                    width: 45,
                                    height: 45,
                                    borderRadius: 4,
                                    shadowWidth: 1.5,
                                    progressWidth: 2,
                                    shadowColor: Colors.transparent,
                                    progressColor:
                                        index ==
                                            notificationCtrl
                                                .state
                                                .downloadIndex
                                                .value
                                        ? notificationCtrl
                                                  .state
                                                  .isDownloading
                                                  .value
                                              ? context
                                                    .theme
                                                    .colorScheme
                                                    .surface
                                              : Colors.transparent
                                        : Colors.transparent,
                                    progress:
                                        notificationCtrl.state.progress.value,
                                  ),
                                ),
                                isSelected
                                    ? Icon(
                                        Icons.done,
                                        size: 28,
                                        color:
                                            context.theme.colorScheme.surface,
                                      )
                                    : const SizedBox.shrink(),
                              ],
                            ),
                          )
                        : const SizedBox.shrink(),
                  ],
                ),
              );
            },
          );
        } else {
          return const Center(child: CircularProgressIndicator.adaptive());
        }
      },
    );
  }

  Future<void> _select(List<AdhanData> adhans, int index) async {
    notificationCtrl.switchAdhanOnTap(index);
    if (!notificationCtrl.isAdhanDownloadedByIndex(index).value) {
      await notificationCtrl.adhanDownload(adhans[index]);
    }
    await notificationCtrl.reschedulePrayers();
  }

  /// المؤذن المختار مرجاني، وحلقة التنزيل مكان علامته حتى تكتمل.
  Widget _andalusSound(
    BuildContext context,
    List<AdhanData> adhans,
    int index,
    bool selected,
  ) {
    final downloading =
        selected &&
        notificationCtrl.state.isDownloading.value &&
        notificationCtrl.state.downloadIndex.value == index;
    final ink = selected
        ? AndalusPalette.onCoral
        : AndalusPalette.of(context).ink;
    return AndalusRow(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      title: adhans[index].adhanName.tr,
      selected: selected,
      leading: SizedBox.square(
        dimension: 22,
        child: downloading
            ? CircularProgressIndicator(
                strokeWidth: 2.5,
                color: ink,
                value: notificationCtrl.state.progress.value > 0
                    ? (notificationCtrl.state.progress.value).clamp(0.0, 1.0)
                    : null,
              )
            : Icon(
                selected ? Icons.check_circle_rounded : Icons.circle_outlined,
                size: 22,
                color: selected ? ink : AndalusPalette.of(context).muted,
              ),
      ),
      trailing: PlayButton(adhanData: adhans, index: index, color: ink),
      onTap: () => _select(adhans, index),
    );
  }
}
