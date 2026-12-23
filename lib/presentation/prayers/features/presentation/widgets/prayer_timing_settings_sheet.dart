import 'package:flutter/material.dart';
import 'package:gap/gap.dart';
import 'package:get/get.dart';

import '../../../../../../core/widgets/container_button_widget.dart';
import '../../domain/prayer_feature.dart';
import '../../domain/prayer_id.dart';
import '../prayer_feature_labels.dart';
import '../prayer_feature_settings_controller.dart';
import 'prayer_feature_toggle.dart';
import 'prayer_features_status.dart';
import 'prayer_minutes_stepper.dart';

import 'package:aqim/core/utils/helpers/app_fonts.dart';
import 'package:aqim/core/widgets/andalus/andalus_ui.dart';

class PrayerTimingSettingsSheet extends StatelessWidget {
  const PrayerTimingSettingsSheet({
    super.key,
    required this.controller,
    required this.feature,
  }) : assert(
         feature == PrayerFeature.silence || feature == PrayerFeature.reminder,
       );

  final PrayerFeatureSettingsController controller;
  final PrayerFeature feature;

  @override
  Widget build(BuildContext context) =>
      GetBuilder<PrayerFeatureSettingsController>(
        init: controller,
        autoRemove: false,
        builder: (controller) {
          if (context.isAndalus) return _andalus(context, controller);
          final preference = controller.state.settings[feature];
          final style = TextStyle(
            fontFamily: AppFonts.current,
            color: Theme.of(context).colorScheme.inversePrimary,
          );
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PrayerFeaturesStatus(controller: controller),
                Text(
                  (feature == PrayerFeature.silence
                          ? 'prayerFeaturesSilenceHelp'
                          : 'prayerFeaturesReminderHelp')
                      .tr,
                  style: style,
                ),
                const Gap(12),
                Text(
                  'prayerFeaturesGlobal'.tr,
                  style: style.copyWith(fontWeight: FontWeight.bold),
                ),
                PrayerMinutesStepper(
                  key: const ValueKey('global-minutes'),
                  minutes: preference.minutes!,
                  maximum: feature.maxMinutes!,
                  enabled: controller.canEdit,
                  onAdjust: (delta) => controller.adjustMinutes(feature, delta),
                ),
                const Gap(12),
                Text('prayerFeaturesPerPrayerHelp'.tr, style: style),
                for (final prayer in PrayerId.values)
                  Padding(
                    key: ValueKey('prayer-${prayer.name}'),
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        PrayerFeatureToggle(
                          controller: controller,
                          titleKey: prayer.titleKey,
                          value: preference.includesPrayer(prayer),
                          enabled: controller.canEdit,
                          onChanged: (value) => controller.setPrayerIncluded(
                            feature,
                            prayer,
                            value,
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: 4,
                            horizontal: 12,
                          ),
                          child: Text(
                            (preference.overrides[prayer]?.minutes == null
                                    ? 'prayerFeaturesInherited'
                                    : 'prayerFeaturesCustomized')
                                .tr,
                            style: style.copyWith(fontSize: 12),
                          ),
                        ),
                        PrayerMinutesStepper(
                          minutes: preference.minutesFor(prayer)!,
                          maximum: feature.maxMinutes!,
                          enabled:
                              controller.canEdit &&
                              preference.includesPrayer(prayer),
                          onAdjust: (delta) => controller.adjustMinutes(
                            feature,
                            delta,
                            prayer: prayer,
                          ),
                        ),
                        if (preference.overrides.containsKey(prayer))
                          ContainerButtonWidget(
                            title: 'prayerFeaturesResetPrayer'.tr,
                            titleColor: Theme.of(
                              context,
                            ).colorScheme.inversePrimary,
                            backgroundColor: Theme.of(
                              context,
                            ).colorScheme.surface.withValues(alpha: .15),
                            withShape: false,
                            useGradient: false,
                            borderRadius: 8,
                            onPressed: controller.canEdit
                                ? () => controller.resetPrayer(feature, prayer)
                                : null,
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          );
        },
      );

  /// بطاقة للقيمة العامة، ثم بطاقة لكل صلاة تجمع مبدّلها ودقائقها.
  Widget _andalus(
    BuildContext context,
    PrayerFeatureSettingsController controller,
  ) {
    final preference = controller.state.settings[feature];
    final help = andalusText(context, 15, muted: true);

    Widget minutes(String label, Widget stepper) => Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 12,
      children: [Text(label, style: help), stepper],
    );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PrayerFeaturesStatus(controller: controller),
          AndalusCard(
            margin: const EdgeInsets.only(bottom: 14),
            title: 'prayerFeaturesGlobal'.tr,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  (feature == PrayerFeature.silence
                          ? 'prayerFeaturesSilenceHelp'
                          : 'prayerFeaturesReminderHelp')
                      .tr,
                  style: help,
                ),
                const Gap(12),
                PrayerMinutesStepper(
                  key: const ValueKey('global-minutes'),
                  minutes: preference.minutes!,
                  maximum: feature.maxMinutes!,
                  enabled: controller.canEdit,
                  onAdjust: (delta) => controller.adjustMinutes(feature, delta),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
            child: Text('prayerFeaturesPerPrayerHelp'.tr, style: help),
          ),
          for (final prayer in PrayerId.values)
            AndalusCard(
              key: ValueKey('prayer-${prayer.name}'),
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  PrayerFeatureToggle(
                    controller: controller,
                    titleKey: prayer.titleKey,
                    color: Colors.transparent,
                    value: preference.includesPrayer(prayer),
                    enabled: controller.canEdit,
                    onChanged: (value) =>
                        controller.setPrayerIncluded(feature, prayer, value),
                  ),
                  const Gap(6),
                  minutes(
                    (preference.overrides[prayer]?.minutes == null
                            ? 'prayerFeaturesInherited'
                            : 'prayerFeaturesCustomized')
                        .tr,
                    PrayerMinutesStepper(
                      minutes: preference.minutesFor(prayer)!,
                      maximum: feature.maxMinutes!,
                      enabled:
                          controller.canEdit &&
                          preference.includesPrayer(prayer),
                      onAdjust: (delta) => controller.adjustMinutes(
                        feature,
                        delta,
                        prayer: prayer,
                      ),
                    ),
                  ),
                  if (preference.overrides.containsKey(prayer))
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: TextButton(
                        onPressed: controller.canEdit
                            ? () => controller.resetPrayer(feature, prayer)
                            : null,
                        child: Text(
                          'prayerFeaturesResetPrayer'.tr,
                          style: andalusText(
                            context,
                            15,
                            bold: true,
                            color: AndalusPalette.of(context).accent,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
