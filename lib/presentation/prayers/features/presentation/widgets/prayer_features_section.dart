import 'package:flutter/material.dart';
import 'package:gap/gap.dart';
import 'package:get/get.dart';

import '../../../../../../core/utils/constants/extensions/bottom_sheet_extension.dart';
import '../../../../../../core/widgets/container_button_widget.dart';
import '../../domain/prayer_feature.dart';
import '../../domain/prayer_feature_availability.dart';
import '../custom_adhan_controller.dart';
import '../prayer_feature_labels.dart';
import '../prayer_feature_settings_controller.dart';
import 'custom_adhan_section.dart';
import 'prayer_feature_toggle.dart';
import 'prayer_features_status.dart';
import 'prayer_timing_settings_sheet.dart';

import 'package:aqim/core/utils/helpers/app_fonts.dart';
import 'package:aqim/core/widgets/andalus/andalus_ui.dart';

class PrayerFeaturesSection extends StatelessWidget {
  const PrayerFeaturesSection({
    super.key,
    required this.controller,
    this.features,
  });

  final PrayerFeatureSettingsController controller;
  final Set<PrayerFeature>? features;

  @override
  Widget build(BuildContext context) =>
      GetBuilder<PrayerFeatureSettingsController>(
        init: controller,
        autoRemove: false,
        builder: (controller) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (features == null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  'prayerFeaturesTitle'.tr,
                  style: TextStyle(
                    fontFamily: AppFonts.current,
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                    color: Theme.of(context).colorScheme.inversePrimary,
                  ),
                ),
              ),
            PrayerFeaturesStatus(controller: controller),
            if (features != null &&
                features!.length == 1 &&
                features!.contains(PrayerFeature.silence) &&
                controller.availability(PrayerFeature.silence) ==
                    PrayerFeatureAvailability.unsupported)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  'prayerFeaturesFocusHint'.tr,
                  style: TextStyle(
                    fontFamily: AppFonts.current,
                    color: Theme.of(context).colorScheme.inversePrimary,
                  ),
                ),
              ),
            for (final feature in PrayerFeature.values.where(
              (feature) =>
                  (features == null || features!.contains(feature)) &&
                  controller.availability(feature) !=
                      PrayerFeatureAvailability.unsupported,
            )) ...[
              PrayerFeatureToggle(
                key: ValueKey('feature-${feature.name}'),
                controller: controller,
                titleKey: feature.titleKey,
                value: controller.isEnabled(feature),
                enabled: controller.canToggle(feature),
                onChanged: (value) => controller.setEnabled(feature, value),
              ),
              const Gap(8),
              if (feature == PrayerFeature.customAdhan &&
                  controller.isEnabled(feature))
                CustomAdhanSection(
                  controller: Get.find<CustomAdhanController>(),
                ),
              // وصول عدم الإزعاج لا يُمنح برمجيًا؛ مسار منح صريح للتصميت.
              if (feature == PrayerFeature.silence &&
                  controller.availability(feature) ==
                      PrayerFeatureAvailability.needsPermission)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: ContainerButtonWidget(
                    key: const ValueKey('grant-silence'),
                    title: 'prayerFeaturesGrantSilence'.tr,
                    titleColor: Theme.of(context).colorScheme.inversePrimary,
                    backgroundColor: Theme.of(
                      context,
                    ).colorScheme.surface.withValues(alpha: .15),
                    borderRadius: 8,
                    withShape: false,
                    useGradient: false,
                    onPressed: controller.grantSilenceAccess,
                  ),
                ),
              if (feature.hasTiming)
                if (context.isAndalus)
                  AndalusRow(
                    key: ValueKey('configure-${feature.name}'),
                    title: feature.timingTitleKey.tr,
                    leading: const AndalusArchIcon(icon: Icons.timer_outlined),
                    onTap: () => _openTiming(context, controller, feature),
                  )
                else
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: ContainerButtonWidget(
                      key: ValueKey('configure-${feature.name}'),
                      title: feature.timingTitleKey.tr,
                      titleColor: Theme.of(context).colorScheme.inversePrimary,
                      backgroundColor: Theme.of(
                        context,
                      ).colorScheme.surface.withValues(alpha: .15),
                      borderRadius: 8,
                      withShape: false,
                      useGradient: false,
                      onPressed: () =>
                          _openTiming(context, controller, feature),
                    ),
                  ),
            ],
          ],
        ),
      );

  static void _openTiming(
    BuildContext context,
    PrayerFeatureSettingsController controller,
    PrayerFeature feature,
  ) => context.customSettingsPage(
    context: context,
    textTitle: feature.timingTitleKey,
    containerColor: Theme.of(context).colorScheme.primaryContainer,
    child: PrayerTimingSettingsSheet(controller: controller, feature: feature),
  );
}
