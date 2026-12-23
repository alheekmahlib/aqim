import 'package:flutter/material.dart';
import 'package:gap/gap.dart';
import 'package:get/get.dart';

import '../../../core/utils/helpers/app_fonts.dart';
import '../../controllers/theme_controller.dart';
import 'button_with_new_style.dart';
import 'package:aqim/core/widgets/andalus/andalus_ui.dart';

/// منتقي خط التطبيق: كل خيار يُكتب بخطه نفسه.
/// App font picker; each option is rendered in its own font.
class FontFamilyPicker extends StatelessWidget {
  FontFamilyPicker({super.key});

  final _loadingFont = ''.obs;

  void _changeFont(String font, ThemeController themeCtrl) {
    if (themeCtrl.currentFontFamily == font) return;
    _loadingFont.value = font;
    // مهلة قصيرة كي يظهر المؤشر قبل إعادة بناء التطبيق كله.
    Future.delayed(const Duration(milliseconds: 150), () {
      themeCtrl.setFontFamily(font);
      Future.delayed(const Duration(milliseconds: 100), () {
        _loadingFont.value = '';
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final themeCtrl = ThemeController.instance;
    return GetBuilder<ThemeController>(
      id: 'font_family',
      builder: (_) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'fontFamilyTitle'.tr,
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
                title: Text(
                  themeCtrl.currentFontDisplayName.tr,
                  style: TextStyle(
                    fontSize: 18,
                    color: context.theme.colorScheme.inversePrimary.withValues(
                      alpha: context.isAndalus ? 1 : .6,
                    ),
                    fontWeight: FontWeight.bold,
                    fontFamily: AppFonts.current,
                    height: 1.7,
                  ),
                ),
                children: [
                  ...AppFonts.all.map((font) {
                    final isSelected = themeCtrl.currentFontFamily == font;
                    return Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8.0,
                        vertical: 2.0,
                      ),
                      child: ButtonWithNewStyle(
                        onTap: () => _changeFont(font, themeCtrl),
                        controller: themeCtrl,
                        containerHeight: 50,
                        containerWidth: Get.width,
                        checkBoxColor: context.theme.colorScheme.surface,
                        value: isSelected,
                        svgPath: null,
                        imagePath: null,
                        child: Align(
                          alignment: context.isAndalus
                              ? AlignmentDirectional.centerStart
                              : Alignment.center,
                          child: Obx(
                            () => _loadingFont.value == font
                                ? SizedBox(
                                    height: 16,
                                    width: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.0,
                                      color: context.theme.colorScheme.surface,
                                    ),
                                  )
                                : Text(
                                    AppFonts.translationKeys[font]!.tr,
                                    style: TextStyle(
                                      color: isSelected
                                          ? context
                                                .theme
                                                .colorScheme
                                                .inversePrimary
                                          : context
                                                .theme
                                                .colorScheme
                                                .inversePrimary
                                                .withValues(
                                                  alpha: context.isAndalus
                                                      ? .8
                                                      : .5,
                                                ),
                                      fontSize: AppFonts.previewSize(font),
                                      fontWeight: isSelected
                                          ? FontWeight.bold
                                          : FontWeight.normal,
                                      fontFamily: font,
                                      height: 1.3,
                                    ),
                                  ),
                          ),
                        ),
                      ),
                    );
                  }),
                  const Gap(8),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
