import 'dart:async';

import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:flutter/material.dart';

import '../../core/utils/constants/shared_preferences_constants.dart';
import '../../core/utils/helpers/app_fonts.dart';
import '../../core/utils/helpers/app_themes.dart';
import '../../core/widgets/home_widget/widget_appearance_service.dart';

enum AppTheme { blue, dark, liquidGlass }

class ThemeController extends GetxController {
  static ThemeController get instance =>
      GetInstance().putOrFind(() => ThemeController());

  AppTheme? initialTheme;
  ThemeData? initialThemeData;
  final Rx<AppTheme> _currentTheme = AppTheme.blue.obs;
  final box = GetStorage();

  /// يُقرأ مباشرة عند الإنشاء كي يُبنى أول إطار بالخط المحفوظ.
  late final RxString _fontFamily = AppFonts.current.obs;

  ThemeController() {
    // يُحمَّل عند الإنشاء كي يُبنى أول إطار بالخط المحفوظ.
    final saved = box.read<String>(APP_FONT_FAMILY);
    if (saved != null) AppFonts.current = saved;
  }

  @override
  void onInit() async {
    var theme = await loadThemePreference();
    setTheme(theme);
    super.onInit();
  }

  void checkTheme() {
    switch (initialTheme) {
      case AppTheme.blue:
        initialThemeData = blueTheme;
        break;
      case AppTheme.dark:
        initialThemeData = darkTheme;
        break;
      case AppTheme.liquidGlass:
        initialThemeData = liquidGlassTheme;
        break;
      default:
        initialThemeData = blueTheme;
    }
  }

  Future<AppTheme> loadThemePreference() async {
    String themeString = box.read(SET_THEME) ?? AppTheme.blue.toString();
    return initialTheme = AppTheme.values.firstWhere(
      (e) => e.toString() == themeString,
      orElse: () => AppTheme.blue,
    );
  }

  Future<void> setTheme(AppTheme theme) async {
    _currentTheme.value = theme;
    ThemeData newThemeData;
    switch (theme) {
      case AppTheme.blue:
        newThemeData = blueTheme;
        break;
      case AppTheme.dark:
        newThemeData = darkTheme;
        break;
      case AppTheme.liquidGlass:
        newThemeData = liquidGlassTheme;
        break;
    }

    Get.changeTheme(newThemeData);

    // Save theme preference
    box.write(SET_THEME, theme.toString());
    unawaited(WidgetAppearanceService.sync(appIsDark: theme == AppTheme.dark));
    update();
    Get.forceAppUpdate();
  }

  ThemeData get currentThemeData {
    switch (_currentTheme.value) {
      case AppTheme.blue:
        return blueTheme;
      case AppTheme.dark:
        return darkTheme;
      case AppTheme.liquidGlass:
        return liquidGlassTheme;
    }
  }

  AppTheme get currentTheme => _currentTheme.value;

  bool get isBlueMode => _currentTheme.value == AppTheme.blue;
  bool get isDarkMode => _currentTheme.value == AppTheme.dark;
  bool get isLiquidGlass => _currentTheme.value == AppTheme.liquidGlass;

  // ══════════════════════════════════════════════
  //                  FONT FAMILY
  // ══════════════════════════════════════════════

  String get currentFontFamily => _fontFamily.value;

  String get currentFontDisplayName =>
      AppFonts.translationKeys[_fontFamily.value] ??
      AppFonts.translationKeys[AppFonts.defaultFont]!;

  void setFontFamily(String fontFamily) {
    if (!AppFonts.all.contains(fontFamily)) return;
    AppFonts.current = fontFamily;
    _fontFamily.value = fontFamily;
    box.write(APP_FONT_FAMILY, fontFamily);
    // الثيمات تُبنى من جديد بالخط الحالي، ثم يُعاد بناء كل الشاشات.
    Get.changeTheme(currentThemeData);
    update();
    update(['font_family']);
    Get.forceAppUpdate();
  }
}
