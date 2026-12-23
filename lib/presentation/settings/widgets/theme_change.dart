import 'package:aqim/core/utils/constants/extensions/svg_extensions.dart';
import 'package:flutter/material.dart';
import 'package:gap/gap.dart';
import 'package:get/get.dart';

import '../../../core/utils/constants/lists.dart';
import '../../../core/utils/constants/svg_constants.dart';
import '../../../core/utils/helpers/andalus_tokens.dart';
import '../../../core/utils/helpers/app_themes.dart';
import '../../../core/utils/helpers/glass_tokens.dart';
import '../../controllers/theme_controller.dart';
import '../../prayers/widgets/andalus/cordoba_scene.dart';

import 'package:aqim/core/utils/helpers/app_fonts.dart';

/// اختيار المظهر: معاينة مصغّرة لكل ثيم باسمه، وإضاءة «ذكرى الأندلس» حين تُختار.
class ThemeChange extends StatelessWidget {
  ThemeChange({super.key});

  final themeCtrl = ThemeController.instance;

  Future<void> _select(AppTheme theme) async {
    await themeCtrl.setTheme(theme);
    await Get.forceAppUpdate();
    // تبقى القائمة مفتوحة مع «ذكرى الأندلس» لاختيار إضاءته.
    if (theme != AppTheme.andalus) Get.back();
  }

  @override
  Widget build(BuildContext context) => GetBuilder<ThemeController>(
    builder: (_) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'themeTitle'.tr,
            style: TextStyle(
              color: context.theme.colorScheme.inversePrimary,
              fontFamily: AppFonts.current,
              fontStyle: FontStyle.italic,
              fontWeight: FontWeight.bold,
              fontSize: 14,
            ),
          ),
          const Gap(8),
          for (var row = 0; row < themeList.length; row += 2)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var i = row; i < row + 2; i++) ...[
                    if (i > row) const Gap(12),
                    Expanded(
                      child: i < themeList.length
                          ? _ThemeOption(
                              theme: themeList[i]['name'] as AppTheme,
                              title: (themeList[i]['title'] as String).tr,
                              selected:
                                  themeList[i]['name'] ==
                                  themeCtrl.currentTheme,
                              onTap: () =>
                                  _select(themeList[i]['name'] as AppTheme),
                            )
                          : const SizedBox.shrink(),
                    ),
                  ],
                ],
              ),
            ),
          if (themeCtrl.isAndalus)
            _LightingChoice(
              value: themeCtrl.andalusLighting,
              onChanged: themeCtrl.setAndalusLighting,
            ),
        ],
      ),
    ),
  );
}

class _ThemeOption extends StatelessWidget {
  const _ThemeOption({
    required this.theme,
    required this.title,
    required this.selected,
    required this.onTap,
  });
  final AppTheme theme;
  final String title;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // خلفية القائمة بلون surface في الثيمات الأخرى، فلا يميّز المختار عليها.
    final mark = context.andalusTokens != null
        ? scheme.surface
        : scheme.inversePrimary;
    return Semantics(
      button: true,
      selected: selected,
      label: title,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              height: 128,
              width: double.infinity,
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(19),
                border: Border.all(
                  width: 2.5,
                  color: selected
                      ? mark
                      : scheme.inversePrimary.withValues(alpha: .12),
                ),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: switch (theme) {
                  AppTheme.andalus => const _AndalusThumbnail(),
                  AppTheme.blue => _ClassicThumbnail(blueTheme),
                  AppTheme.dark => _ClassicThumbnail(darkTheme),
                  AppTheme.liquidGlass => _ClassicThumbnail(liquidGlassTheme),
                },
              ),
            ),
            const Gap(6),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  selected
                      ? Icons.radio_button_checked_rounded
                      : Icons.radio_button_off_rounded,
                  size: 20,
                  color: selected
                      ? mark
                      : scheme.inversePrimary.withValues(alpha: .6),
                ),
                const Gap(6),
                Flexible(
                  child: Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: AppFonts.current,
                      fontSize: 14,
                      height: 1.3,
                      fontWeight: FontWeight.bold,
                      color: scheme.inversePrimary,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// شاشة مصغّرة بألوان الثيم نفسه: شعار وبطاقة تقدّم وثلاثة أسطر.
class _ClassicThumbnail extends StatelessWidget {
  const _ClassicThumbnail(this.theme);
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    final scheme = theme.colorScheme;
    final ink = scheme.inversePrimary;
    Widget bar(double factor, Color color, double height) =>
        FractionallySizedBox(
          widthFactor: factor,
          child: Container(
            height: height,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(height),
            ),
          ),
        );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.primaryContainer,
        gradient: theme.extension<GlassTokens>()?.backgroundGradient,
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: customSvgWithCustomColor(
                SvgPath.svgLogoAqemLogo,
                height: 18,
                color: scheme.surface,
              ),
            ),
            const Gap(10),
            Container(
              height: 34,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              alignment: AlignmentDirectional.centerStart,
              decoration: BoxDecoration(
                color: scheme.surface.withValues(alpha: .3),
                borderRadius: BorderRadius.circular(9),
              ),
              child: bar(.55, scheme.surface, 7),
            ),
            const Gap(10),
            bar(.8, ink.withValues(alpha: .35), 4),
            const Gap(7),
            bar(.6, ink.withValues(alpha: .35), 4),
          ],
        ),
      ),
    );
  }
}

class _AndalusThumbnail extends StatelessWidget {
  const _AndalusThumbnail();

  @override
  Widget build(BuildContext context) => CordobaScene(
    palette: AndalusPalette.of(context),
    view: const CordobaView(horizon: 104, scale: .27),
    progress: .4,
    interactive: false,
  );
}

class _LightingChoice extends StatelessWidget {
  const _LightingChoice({required this.value, required this.onChanged});
  final AndalusLighting value;
  final ValueChanged<AndalusLighting> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = AndalusPalette.of(context);
    final style = TextStyle(
      fontFamily: AppFonts.current,
      fontSize: 14,
      height: 1.3,
      fontWeight: FontWeight.bold,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('andalusLighting'.tr, style: style.copyWith(color: p.ink)),
        const Gap(6),
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: p.track,
            borderRadius: BorderRadius.circular(24),
          ),
          child: Row(
            children: [
              for (final lighting in AndalusLighting.values)
                Expanded(
                  child: Semantics(
                    button: true,
                    selected: lighting == value,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => onChanged(lighting),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        height: 44,
                        alignment: Alignment.center,
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        decoration: BoxDecoration(
                          color: lighting == value
                              ? AndalusPalette.coral
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            lighting.labelKey.tr,
                            style: style.copyWith(
                              color: lighting == value
                                  ? AndalusPalette.onCoral
                                  : p.ink,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
