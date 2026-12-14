part of '../whats_new.dart';

class WhatsNewController extends GetxController {
  static WhatsNewController get instance =>
      GetInstance().putOrFind(() => WhatsNewController());

  WhatsNewState state = WhatsNewState();
  final WhatsNewProgress progress = WhatsNewProgress();

  /// متزامن عمدًا: شاشة البداية تقرأ [hasNewFeatures] فور إنشاء المتحكم.
  @override
  void onInit() {
    super.onInit();
    activeLocation();
    state.newFeatures = progress.pending;
  }

  bool get hasNewFeatures => state.newFeatures.isNotEmpty;

  /// -------- [Methods] ----------

  void activeLocation() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!GeneralController.instance.isFirstLaunch) {
        GetStorage().write(IS_LOCATION_ACTIVE, true);
      }
    });
  }
}
