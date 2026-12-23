import 'package:flutter/material.dart';
import 'package:gap/gap.dart';
import 'package:get/get.dart';

import '/core/utils/constants/extensions/bottom_sheet_extension.dart';
import '/core/utils/constants/extensions/svg_extensions.dart';
import '/presentation/prayers/prayers.dart';
import '../../../core/utils/constants/svg_constants.dart';
import '../../../core/widgets/andalus/andalus_ui.dart';
import '../../../core/widgets/glass/glass_container.dart';
import '../../home/home.dart';
import '../widgets/settings_list.dart';

import 'package:aqim/core/utils/helpers/app_fonts.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  void _openPrayerSettings(BuildContext context) {
    if (HomeController.instance.floatyMenuController.isOpen) {
      HomeController.instance.floatyMenuController.close();
    }
    context.customFamilyBottomSheet(
      containerColor: context.theme.colorScheme.primaryContainer,
      textTitle: 'prayerSetting',
      child: const PrayerSettings(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ink = context.theme.canvasColor;
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      child: Column(
        children: [
          const Gap(16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0),
            child: context.isAndalus
                ? AndalusRow(
                    margin: EdgeInsets.zero,
                    selected: true,
                    title: 'prayerSetting'.tr,
                    leading: AndalusArchIcon(
                      size: 38,
                      child: customSvgWithColor(
                        SvgPath.svgHomeSettings,
                        height: 18,
                        color: AndalusPalette.of(context).accent,
                      ),
                    ),
                    onTap: () => _openPrayerSettings(context),
                  )
                : GlassContainer(
                    useBackdrop: false,
                    onTap: () => _openPrayerSettings(context),
                    radius: 24,
                    variant: GlassVariant.subtle,
                    padding: const EdgeInsets.all(8),
                    border: Border.all(color: ink, width: 1),
                    backgroundColor: ink.withValues(alpha: .3),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.start,
                      children: [
                        const Gap(8),
                        customSvgWithColor(
                          SvgPath.svgHomeSettings,
                          height: 22,
                          color: ink,
                        ),
                        const Gap(16),
                        Text(
                          'prayerSetting'.tr,
                          style: TextStyle(
                            fontSize: 18,
                            color: ink,
                            fontWeight: FontWeight.bold,
                            fontFamily: AppFonts.current,
                            height: 1.4,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
          ),
          // const Gap(8),
          SettingsList(),
          const Gap(80),
        ],
      ),
    );
  }
}
