part of '../home.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return GetBuilder<HomeController>(
      init: HomeController.instance,
      builder: (ctrl) {
        // مشهد «أندلسي» يمتد خلف شريط الحالة وأسفل الشاشة.
        final andalus = context.andalusTokens;
        final fullBleed =
            andalus != null &&
            NavBarTab.values[ctrl.currentIndex] == NavBarTab.prayer;
        // رموز شريط الحالة تتبع لون نص الثيم المعروض، وإلا بقيت على لون الثيم
        // السابق بعد التبديل.
        final lightIcons =
            context.theme.colorScheme.inversePrimary.computeLuminance() > .5;
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle(
            statusBarBrightness: lightIcons
                ? Brightness.dark
                : Brightness.light,
            statusBarIconBrightness: lightIcons
                ? Brightness.light
                : Brightness.dark,
          ),
          child: Scaffold(
            extendBody: false,
            backgroundColor: context.theme.colorScheme.primaryContainer,
            body: SafeArea(
              top: !fullBleed,
              // صفحات الأندلس تمتد خلف الشريط العائم حتى الحافة.
              bottom: andalus == null,
              left: !fullBleed,
              right: !fullBleed,
              child: Stack(
                children: [
                  NavBarTab.values
                      .map((nav) => nav.currentScreen)
                      .toList()[ctrl.currentIndex],
                  SafeArea(
                    // الشريط يحجز هامشه السفلي بنفسه، وحاجب القائمة يبلغ الحافة.
                    bottom: andalus == null,
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: FloatyNavBar(
                        height: 45,
                        backgroundColor: andalus != null
                            ? andalus.dock
                            : context.glassTokens == null
                            ? context.theme.colorScheme.surface.withValues(
                                alpha: .8,
                              )
                            : Colors.transparent,
                        glassEffect: context.glassTokens == null
                            ? null
                            : const FloaticaGlassEffect.liquidGlass(),
                        selectedTab: ctrl.currentIndex,
                        margin: EdgeInsets.symmetric(
                          horizontal: context.customOrientation(
                            16.0,
                            Get.width * .2,
                          ),
                          vertical: 16.0,
                        ),
                        borderRadius: BorderRadius.circular(32),
                        menu: FloaticaMenu(
                          height: context.customOrientation(
                            400.0,
                            Get.height * .7,
                          ),
                          controller: ctrl.floatyMenuController,
                          child: const SettingsScreen(),
                          icon: Obx(
                            () => customSvgWithColor(
                              height: 30,
                              ctrl.floatyMenuController.isOpen.obs.value
                                  ? SvgPath.svgHomeClose
                                  : SvgPath.svgHomeSettings,
                              color:
                                  andalus != null &&
                                      ctrl.floatyMenuController.isOpen.obs.value
                                  ? AndalusPalette.onCoral
                                  : context.theme.hintColor,
                            ),
                          ),
                          title: 'settings'.tr,
                          titleStyle: TextStyle(
                            fontFamily: AppFonts.current,
                            fontSize: 12,
                            height: 1,
                            color: context.theme.hintColor,
                          ),
                          selectedColor: andalus != null
                              ? AndalusPalette.coral
                              : context.theme.canvasColor.withValues(alpha: .2),
                          unselectedColor: Colors.transparent,
                          selectedDisplayMode: FloaticaTabDisplayMode.iconOnly,
                          unselectedDisplayMode:
                              FloaticaTabDisplayMode.iconOnly,
                          labelPosition: FloaticaLabelPosition.bottom,
                        ),
                        tabs: NavBarTab.values
                            .map(
                              (nav) => FloaticaTab(
                                height: 35,
                                // المؤشر الداكن يختفي فوق الزجاج الداكن — صاجاني مع الزجاج
                                indicatorColor: andalus != null
                                    ? AndalusPalette.coral
                                    : context.glassTokens == null
                                    ? context.theme.colorScheme.primary
                                    : context.theme.colorScheme.surface,
                                enableHaptics: true,
                                isSelected: ctrl.currentIndex == nav.tapIndex,
                                title: nav.label.tr,
                                margin: EdgeInsets.zero,
                                selectedColor: andalus != null
                                    ? AndalusPalette.coral
                                    : context.theme.canvasColor.withValues(
                                        alpha: .2,
                                      ),
                                unselectedColor: Colors.transparent,
                                selectedDisplayMode:
                                    FloaticaTabDisplayMode.iconOnly,
                                unselectedDisplayMode:
                                    FloaticaTabDisplayMode.iconOnly,
                                labelPosition: FloaticaLabelPosition.bottom,
                                titleStyle: TextStyle(
                                  fontFamily: AppFonts.current,
                                  fontSize: 12,
                                  height: 1,
                                  color: context.theme.hintColor,
                                ),
                                icon: ListenableBuilder(
                                  listenable: ctrl.floatyMenuController,
                                  // مع القائمة المفتوحة ينتقل المؤشر المرجاني
                                  // إليها، فيعود الرمز إلى لونه.
                                  builder: (context, _) => customSvgWithColor(
                                    height: 30,
                                    nav.icon,
                                    color:
                                        andalus != null &&
                                            ctrl.currentIndex == nav.tapIndex &&
                                            !ctrl.floatyMenuController.isOpen
                                        ? AndalusPalette.onCoral
                                        : context.theme.hintColor,
                                  ),
                                ),
                                onTap: () => ctrl.changeIndex(nav.tapIndex),
                                floatyActionButton: FloaticaActionButton(
                                  size: 50,
                                  // الشريط لا يحدّث لون الزر إلا بتبديل التبويب،
                                  // فيُلوَّن من الداخل ليتبع الثيم فورًا.
                                  icon: const _RamadanButtonFace(),
                                  backgroundColor: Colors.transparent,
                                  onTap: () => customBottomSheet(
                                    containerColor: context
                                        .theme
                                        .colorScheme
                                        .primaryContainer,
                                    child: RamadanScreen(),
                                  ),
                                ),
                              ),
                            )
                            .toList(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _RamadanButtonFace extends StatelessWidget {
  const _RamadanButtonFace();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: 50,
      height: 50,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color:
            context.andalusTokens?.dock ??
            theme.colorScheme.surface.withValues(alpha: .8),
      ),
      child: customSvgWithColor(
        height: 30,
        SvgPath.svgHomeRamadan,
        color: theme.hintColor,
      ),
    );
  }
}
