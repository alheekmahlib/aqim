part of '../../prayers.dart';

class PrayerSettings extends StatelessWidget {
  const PrayerSettings({super.key});

  @override
  Widget build(BuildContext context) {
    final features = Get.find<PrayerFeatureSettingsController>();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        children: [
          _PrayerSettingsEntry(
            title: 'prayerSettingsLocation',
            description: 'prayerSettingsLocationDesc',
            icon: Icons.location_on_outlined,
            child: GetBuilder<GeneralController>(
              builder: (generalCtrl) => Column(
                children: [
                  CustomSwitchWidget(
                    controller: generalCtrl,
                    title: 'detectLocation',
                    value: generalCtrl.state.activeLocation.value,
                    startPadding: 16,
                    endPadding: 16,
                    onChanged: (_) => generalCtrl.toggleLocationService(),
                  ),
                  const Gap(8),
                  SetTimingCalculations(),
                ],
              ),
            ),
          ),
          _PrayerSettingsEntry(
            title: 'SetPrayerTimes',
            description: 'prayerSettingsTimesDesc',
            icon: Icons.schedule,
            child: GetBuilder<AdhanController>(
              id: 'init_athan',
              builder: (adhanCtrl) => Column(
                children: [
                  const Gap(8),
                  CustomSwitchWidget<AdhanController>(
                    controller: adhanCtrl,
                    title: 'showIqamaTimes',
                    value: adhanCtrl.state.showIqamaTimes.value,
                    startPadding: 16,
                    endPadding: 16,
                    onChanged: adhanCtrl.toggleShowIqamaTimes,
                  ),
                  const Gap(8),
                  const SettingPrayerTimes(
                    isOnePrayer: false,
                    showGeneralOptions: false,
                  ),
                ],
              ),
            ),
          ),
          _PrayerSettingsEntry(
            title: 'prayerSettingsSound',
            description: 'prayerSettingsSoundDesc',
            icon: Icons.volume_up_outlined,
            child: Column(
              children: [
                AdhanSounds(),
                const Gap(8),
                PrayerFeaturesSection(
                  controller: features,
                  features: const {
                    PrayerFeature.customAdhan,
                    PrayerFeature.flipToStop,
                    PrayerFeature.volumeToStop,
                  },
                ),
              ],
            ),
          ),
          _PrayerSettingsEntry(
            title: 'prayerSettingsNotifications',
            description: 'prayerSettingsNotificationsDesc',
            icon: Icons.notifications_outlined,
            child: GetBuilder<AdhanController>(
              id: 'init_athan',
              builder: (adhanCtrl) => Column(
                children: [
                  PrayerFeaturesSection(
                    controller: features,
                    features: const {PrayerFeature.reminder},
                  ),
                  CustomSwitchWidget<AdhanController>(
                    controller: adhanCtrl,
                    title: 'iqamaNotifications',
                    value: adhanCtrl.state.iqamaNotificationsEnabled.value,
                    startPadding: 16,
                    endPadding: 16,
                    onChanged: adhanCtrl.toggleIqamaNotifications,
                  ),
                  CustomSwitchWidget<AdhanController>(
                    controller: adhanCtrl,
                    title: 'prayerCountdownNotification',
                    value: adhanCtrl.state.prayerCountdownEnabled.value,
                    startPadding: 16,
                    endPadding: 16,
                    onChanged: adhanCtrl.togglePrayerCountdownNotification,
                  ),
                  PrayerCountdownCapsuleSwitch(adhanCtrl: adhanCtrl),
                ],
              ),
            ),
          ),
          if (features.availability(PrayerFeature.silence) ==
              PrayerFeatureAvailability.available)
            _PrayerSettingsEntry(
              title: 'prayerSettingsSilent',
              description: 'prayerSettingsSilentDesc',
              icon: Icons.volume_off_outlined,
              child: PrayerFeaturesSection(
                controller: features,
                features: const {PrayerFeature.silence},
              ),
            ),
          // بنمط وصف البطاقات نفسه: inversePrimary يتباين مع primaryContainer في
          // الثيمات كلها، بخلاف onSurfaceVariant الذي يبقى فاتحًا في blueTheme.
          if (Platform.isIOS) ...[
            const Gap(12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                'iosBackgroundRefreshHint'.tr,
                style: TextStyle(
                  fontSize: 14,
                  fontFamily: AppFonts.current,
                  color: context.theme.colorScheme.inversePrimary.withValues(
                    alpha: .7,
                  ),
                ),
              ),
            ),
          ],
          // macOS: سطر تغطية الإشعارات — آخر يوم مُجدول؛ يطمئن المستخدم ويشخّص
          // الانقطاع. بالسمت والمقاسات نفسها.
          if (Platform.isMacOS) ...[
            const Gap(12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Obx(() {
                const presenter = DashboardPresenter();
                return Text(
                  presenter.coverageLine(
                    PrayersNotificationsCtrl
                        .instance
                        .state
                        .scheduledUntilIso
                        .value,
                  ),
                  style: _explanatoryStyle(context),
                );
              }),
            ),
          ],
          // macOS 13+: «التشغيل في شريط القوائم» — مفعّل افتراضيًا، وسطر يبيّن
          // أثره وكيف يُعطَّل، وحالة التشغيل مع تسجيل الدخول إن عطّلها النظام.
          if (Platform.isMacOS)
            Obx(() {
              final menuBar = MenuBarController.instance;
              if (!menuBar.supported.value) return const SizedBox.shrink();
              final blocked =
                  menuBar.enabled.value &&
                  menuBar.loginItemStatus.value != 'enabled';
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Gap(12),
                  CustomSwitchWidget<MenuBarController>(
                    controller: menuBar,
                    title: 'menuBarMode',
                    value: menuBar.enabled.value,
                    startPadding: 0,
                    endPadding: 0,
                    onChanged: menuBar.setEnabled,
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Text(
                      'menuBarModeHint'.tr,
                      style: _explanatoryStyle(context),
                    ),
                  ),
                  if (blocked) ...[
                    const Gap(4),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'loginItemBlocked'.tr,
                            style: _explanatoryStyle(context),
                          ),
                        ),
                        TextButton(
                          onPressed: MacOSMenuBarService
                              .instance
                              .openLoginItemSettings,
                          child: Text('openSystemSettings'.tr),
                        ),
                      ],
                    ),
                  ],
                ],
              );
            }),
        ],
      ),
    );
  }
}

/// سمات سطر الشرح أسفل المفاتيح: inversePrimary يتباين مع primaryContainer في
/// الثيمات كلها.
TextStyle _explanatoryStyle(BuildContext context) => TextStyle(
  fontSize: 14,
  fontFamily: AppFonts.current,
  color: context.theme.colorScheme.inversePrimary.withValues(alpha: .7),
);

class _PrayerSettingsEntry extends StatelessWidget {
  const _PrayerSettingsEntry({
    required this.title,
    required this.description,
    required this.icon,
    required this.child,
  });

  final String title;
  final String description;
  final IconData icon;
  final Widget child;

  @override
  Widget build(BuildContext context) => context.isAndalus
      ? AndalusRow(
          title: title.tr,
          subtitle: description.tr,
          leading: AndalusArchIcon(icon: icon),
          onTap: () => _open(context),
        )
      : _classic(context);

  void _open(BuildContext context) => context.customPushToPage(
    context: context,
    textTitle: title,
    containerColor: context.theme.colorScheme.primaryContainer,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: child,
    ),
  );

  Widget _classic(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: GlassContainer(
      onTap: () => _open(context),
      radius: 24,
      variant: GlassVariant.hero,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      backgroundColor: context.theme.colorScheme.surface.withValues(alpha: .3),
      child: Row(
        children: [
          Icon(icon, color: context.theme.colorScheme.inversePrimary),
          const Gap(8),
          Expanded(
            child: Column(
              crossAxisAlignment: .start,
              children: [
                Text(
                  title.tr,
                  style: TextStyle(
                    fontSize: 16,
                    fontFamily: AppFonts.current,
                    fontWeight: FontWeight.bold,
                    color: context.theme.colorScheme.inversePrimary,
                  ),
                ),
                Text(
                  description.tr,
                  style: TextStyle(
                    fontSize: 14,
                    fontFamily: AppFonts.current,
                    color: context.theme.colorScheme.inversePrimary.withValues(
                      alpha: .7,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Gap(8),
          Icon(
            Icons.chevron_right,
            textDirection: Directionality.of(context),
            color: context.theme.colorScheme.inversePrimary,
          ),
        ],
      ),
    ),
  );
}
