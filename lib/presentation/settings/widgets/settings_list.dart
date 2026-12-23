import 'dart:developer';

import 'package:flutter/material.dart';
import 'package:gap/gap.dart';
import 'package:get/get.dart';

import '/core/utils/constants/extensions/bottom_sheet_extension.dart';
import '/core/utils/constants/extensions/extensions.dart';
import '/core/utils/constants/extensions/svg_extensions.dart';
import '../../../core/utils/constants/svg_constants.dart';
import '../../../core/utils/helpers/app_router.dart';
import '../../../core/widgets/home_widget/widget_appearance_service.dart';
import '../../../core/widgets/container_button_widget.dart';
import '../../controllers/general/general_controller.dart';
import '../../controllers/theme_controller.dart';
import '../../home/home.dart';
import 'font_family_picker.dart';
import 'language_list.dart';
import 'theme_change.dart';
import 'widget_customize_sheet.dart';

import 'package:aqim/core/utils/helpers/app_fonts.dart';
import 'package:aqim/core/widgets/andalus/andalus_ui.dart';

class SettingsList extends StatelessWidget {
  SettingsList({super.key});
  final generalCtrl = GeneralController.instance;

  /// التنقل من داخل قائمة الشريط العائم: نغلق القائمة أولاً حتى لا تبقى
  /// طبقة الإغلاق (barrier) الخاصة بها فوق المسار الجديد فتبتلع النقرات،
  /// فيتعطل زر الرجوع بينما يظل سحب الحافة يعمل.
  void _navigateFromMenu(String route) {
    HomeController.instance.floatyMenuController.close();
    Future.delayed(const Duration(seconds: 5));
    if (HomeController.instance.floatyMenuController.isOpen.obs.value) {
      log('floatyMenuController opened');
    }
    Get.toNamed(route);
  }

  void _openWidgetCustomize(BuildContext context) {
    HomeController.instance.floatyMenuController.close();
    context.customFamilyBottomSheet(
      containerColor: context.theme.colorScheme.primaryContainer,
      textTitle: 'widgetCustomize',
      child: const WidgetCustomizeSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return GetBuilder<ThemeController>(
      builder: (_) {
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 8.0),
          child: Column(
            children: [
              const LanguageList(),
              const Gap(8),
              FontFamilyPicker(),
              const Gap(8),
              ThemeChange(),
              const Gap(8),
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 16.0),
                padding: EdgeInsets.all(context.isAndalus ? 0 : 6),
                decoration: BoxDecoration(
                  border: context.isAndalus
                      ? null
                      : Border.all(
                          color: context.theme.highlightColor,
                          width: 1.5,
                        ),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  children: [
                    if (WidgetAppearanceService.isSupported) ...[
                      _customButtonWidget(
                        context,
                        title: 'widgetCustomize',
                        icon: Icons.widgets_outlined,
                        onTap: () => _openWidgetCustomize(context),
                      ),
                      const Gap(4),
                    ],
                    _customButtonWidget(
                      context,
                      title: 'ourApps',
                      svgPath: SvgPath.svgAlheekmahLogo,
                      onTap: () => _navigateFromMenu(AppRouter.ourApps),
                    ),
                    const Gap(4),
                    _customButtonWidget(
                      context,
                      title: 'aboutApp',
                      iconWidth: 40.0,
                      svgPath: SvgPath.svgLogoAqemLogo,
                      onTap: () => _navigateFromMenu(AppRouter.aboutApp),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _customButtonWidget(
    BuildContext context, {
    required VoidCallback onTap,
    required String title,
    String? svgPath,
    IconData? icon,
    double? iconWidth,
  }) {
    if (context.isAndalus) {
      final p = AndalusPalette.of(context);
      return AndalusRow(
        margin: const EdgeInsets.symmetric(vertical: 2),
        color: p.floor,
        title: title.tr,
        leading: AndalusArchIcon(
          size: 38,
          icon: icon,
          child: svgPath == null
              ? null
              : customSvgWithColor(svgPath, width: 20, color: p.accent),
        ),
        onTap: onTap,
      );
    }
    return SizedBox(
      height: 45,
      child: ContainerButtonWidget(
        glassBackdrop: false,
        onPressed: onTap,
        backgroundColor: context.theme.colorScheme.primaryContainer,
        svgColor: context.theme.colorScheme.surface,
        shapeColor: context.theme.colorScheme.surface.withValues(alpha: 0.1),
        verticalPadding: 0.0,
        child: Row(
          children: [
            Expanded(
              flex: 2,
              child: svgPath != null
                  ? customSvgWithColor(
                      svgPath,
                      width: (iconWidth ?? 60.0),
                      color: Theme.of(context).colorScheme.surface,
                    )
                  : Icon(
                      icon,
                      size: 24,
                      color: Theme.of(context).colorScheme.surface,
                    ),
            ),
            context.vDivider(height: 20.0),
            Expanded(
              flex: 8,
              child: Text(
                title.tr,
                style: TextStyle(
                  fontSize: 17,
                  color: context.theme.colorScheme.inversePrimary.withValues(
                    alpha: .6,
                  ),
                  fontWeight: FontWeight.bold,
                  fontFamily: AppFonts.current,
                  height: 1.4,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
