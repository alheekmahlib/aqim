part of '../whats_new.dart';

class WhatsNewState {
  /// -------- [Variables] ----------
  RxInt currentPageIndex = 0.obs;
  RxInt onboardingPageNumber = 0.obs;
  List<WhatsNewRelease> newFeatures = const [];
}
