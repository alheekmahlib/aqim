import 'package:flutter/material.dart';
import 'package:gap/gap.dart';
import 'package:get/get.dart';

import '../../../core/services/languages/app_constants.dart';
import '../../../core/services/languages/localization_controller.dart';
import '../../../core/widgets/custom_switch_widget.dart';
import '../../controllers/settings_controller.dart';
import 'button_with_new_style.dart';

import 'package:aqim/core/utils/helpers/app_fonts.dart';
import 'package:aqim/core/widgets/andalus/andalus_ui.dart';

class LanguageList extends StatelessWidget {
  const LanguageList({super.key});

  @override
  Widget build(BuildContext context) {
    return GetBuilder<LocalizationController>(
      builder: (localCtrl) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'langChange'.tr,
              style: TextStyle(
                color: context.theme.colorScheme.inversePrimary,
                fontFamily: AppFonts.current,
                fontStyle: context.panelSlant,
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
            const Gap(4),
            Container(
              decoration: BoxDecoration(
                border: context.isAndalus
                    ? null
                    : Border.all(
                        color: context.theme.highlightColor,
                        width: 1.5,
                      ),
                borderRadius: BorderRadius.circular(context.panelRadius(16)),
              ),
              child: ExpansionTile(
                textColor: context.panelAccent,
                backgroundColor: context.theme.colorScheme.primaryContainer,
                collapsedBackgroundColor:
                    context.theme.colorScheme.primaryContainer,
                collapsedIconColor: context.theme.colorScheme.inversePrimary,
                iconColor: context.theme.colorScheme.inversePrimary,
                collapsedShape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(context.panelRadius(16)),
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(context.panelRadius(16)),
                ),
                title: SizedBox(
                  width: 100.0,
                  child: Obx(() {
                    return Text(
                      SettingsController.instance.languageName.value,
                      style: TextStyle(
                        fontSize: 18,
                        color: context.theme.colorScheme.inversePrimary
                            .withValues(alpha: context.isAndalus ? 1 : .6),
                        fontWeight: FontWeight.bold,
                        fontFamily: AppFonts.current,
                        height: 1.7,
                      ),
                    );
                  }),
                ),
                children: <Widget>[
                  OverflowBar(
                    alignment: MainAxisAlignment.spaceAround,
                    children: List.generate(AppConstants.languages.length, (
                      index,
                    ) {
                      final lang = AppConstants.languages[index];
                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8.0),
                        child: ButtonWithNewStyle(
                          onTap: () => localCtrl.changeLangOnTap(index),
                          controller: localCtrl,
                          containerHeight: 37,
                          containerWidth: Get.width,
                          checkBoxColor: context.theme.colorScheme.surface,
                          value: 'lang'.tr == lang.languageName,
                          svgPath: null,
                          imagePath: null,
                          child: Align(
                            alignment: context.isAndalus
                                ? AlignmentDirectional.centerStart
                                : Alignment.center,
                            child: Text(
                              lang.languageName,
                              style: TextStyle(
                                color: 'lang'.tr == lang.languageName
                                    ? context.theme.colorScheme.inversePrimary
                                    : context.theme.colorScheme.inversePrimary
                                          .withValues(
                                            alpha: context.isAndalus ? .8 : .5,
                                          ),
                                fontSize: 16,
                                fontWeight: 'lang'.tr == lang.languageName
                                    ? FontWeight.bold
                                    : FontWeight.normal,
                                fontFamily: 'noto',
                              ),
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                  const Gap(8),
                ],
              ),
            ),
            // الأرقام الهندية افتراضية للعربية؛ الخيار لا يعني باقي اللغات.
            if (Get.locale?.languageCode == 'ar') ...[
              const Gap(8),
              Obx(
                () => CustomSwitchWidget<SettingsController>(
                  controller: SettingsController.instance,
                  title: 'useEnglishNumbers'.tr,
                  value: SettingsController.instance.isUseEnglishNumbers.value,
                  startPadding: 12,
                  endPadding: 12,
                  continerColor: context.theme.colorScheme.primaryContainer,
                  onChanged: (_) async =>
                      await SettingsController.instance.toggleEnglishNumbers(),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
