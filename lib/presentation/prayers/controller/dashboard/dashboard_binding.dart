part of '../../prayers.dart';

class PrayerDashboardBinding extends Bindings {
  @override
  void dependencies() {
    if (!Get.isRegistered<DashboardLayoutController>()) {
      Get.put(
        DashboardLayoutController(
          CustomizeDashboard(StoredDashboardLayout(GetStorage())),
        ),
      );
    }
    if (!Get.isRegistered<PrayerLogController>()) {
      Get.put(PrayerLogController(StoredPrayerLog(GetStorage())));
    }
    if (!Get.isRegistered<DashboardController>()) {
      final layout = Get.find<DashboardLayoutController>();
      final controller = Get.put(
        DashboardController(
          PreparePrayerDashboard(
            AdhanDashboardRepository(
              AdhanController.instance,
              GeneralController.instance,
              EventController.instance,
              readLocationName: () =>
                  AdhanController.instance.localizedLocation,
            ),
          ),
          const SystemDashboardClock(),
          onExit: () =>
              PrayersNotificationsCtrl.instance.state.adhanPlayer.stop(),
        ),
      );
      void sync(DashboardLayout value) => controller.setCountdownVisible(
        value.panels.any((p) => p.panel.ticksEverySecond && p.visible),
      );
      sync(layout.layout.value);
      controller.attachWorker(ever(layout.layout, sync));
      // إضاءة «ذكرى الأندلس» تتبع الفترة الجارية في التطبيق كله.
      void syncPeriod(_) {
        final period = controller.period;
        if (period == null) return;
        ThemeController.instance.setAndalusPeriod(
          AndalusPeriod.values[period.previous.index],
        );
      }

      controller.attachWorker(ever(controller.data, syncPeriod));
      controller.attachWorker(ever(controller.now, syncPeriod));
    } else {
      Get.find<DashboardController>().setVisible(true);
    }
  }
}
