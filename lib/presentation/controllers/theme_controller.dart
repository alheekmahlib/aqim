import 'dart:async';

import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:flutter/material.dart';

import '../../core/utils/constants/shared_preferences_constants.dart';
import '../../core/utils/helpers/andalus_tokens.dart';
import '../../core/utils/helpers/app_fonts.dart';
import '../../core/utils/helpers/app_themes.dart';
import '../../core/widgets/home_widget/widget_appearance_service.dart';

enum AppTheme { blue, dark, liquidGlass, andalus }

class ThemeController extends GetxController {
  static ThemeController get instance =>
      GetInstance().putOrFind(() => ThemeController());

  AppTheme? initialTheme;
  ThemeData? initialThemeData;
  /// ثيم من لم يختر ثيمًا بعد.
  static const defaultTheme = AppTheme.andalus;
  final Rx<AppTheme> _currentTheme = defaultTheme.obs;
  final box = GetStorage();

  /// يُقرأ مباشرة عند الإنشاء كي يُبنى أول إطار بالخط المحفوظ.
  late final RxString _fontFamily = AppFonts.current.obs;

  ThemeController() {
    // يُحمَّل عند الإنشاء كي يُبنى أول إطار بالخط المحفوظ.
    final saved = box.read<String>(APP_FONT_FAMILY);
    if (saved != null) AppFonts.current = saved;
    final lighting = box.read<String>(ANDALUS_LIGHTING);
    _andalusLighting.value = AndalusLighting.values.firstWhere(
      (l) => l.name == lighting,
      orElse: () => AndalusLighting.time,
    );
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
      case AppTheme.andalus:
        initialThemeData = _andalusThemeData;
        break;
      default:
        initialThemeData = _andalusThemeData;
    }
  }

  Future<AppTheme> loadThemePreference() async {
    String themeString = box.read(SET_THEME) ?? defaultTheme.toString();
    return initialTheme = AppTheme.values.firstWhere(
      (e) => e.toString() == themeString,
      orElse: () => defaultTheme,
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
      case AppTheme.andalus:
        newThemeData = _andalusThemeData;
        break;
    }

    Get.changeTheme(newThemeData);

    // Save theme preference
    box.write(SET_THEME, theme.toString());
    unawaited(WidgetAppearanceService.sync(appIsDark: isDarkMode, appIsAndalus: isAndalus));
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
      case AppTheme.andalus:
        return _andalusThemeData;
    }
  }

  AppTheme get currentTheme => _currentTheme.value;

  bool get isBlueMode => _currentTheme.value == AppTheme.blue;

  /// المظهر المعروض داكن: الثيم الداكن، أو «أندلسي» في إضاءتها الليلية.
  bool get isDarkMode =>
      _currentTheme.value == AppTheme.dark || (isAndalus && _andalusIsDark);
  bool get isLiquidGlass => _currentTheme.value == AppTheme.liquidGlass;
  bool get isAndalus => _currentTheme.value == AppTheme.andalus;

  // ══════════════════════════════════════════════
  //              إضاءة «أندلسي»
  // ══════════════════════════════════════════════

  final Rx<AndalusLighting> _andalusLighting = AndalusLighting.time.obs;

  /// الفترة الجارية من مواقيت المستخدم؛ وقبل تحميلها تُقدَّر من ساعة الجهاز.
  AndalusPeriod? _andalusPeriod;

  AndalusLighting get andalusLighting => _andalusLighting.value;

  AndalusPeriod get _period =>
      _andalusPeriod ??
      switch (DateTime.now().hour) {
        >= 19 || < 5 => AndalusPeriod.isha,
        _ => AndalusPeriod.asr,
      };

  AndalusTokens get _andalusTokens =>
      AndalusTokens(lighting: _andalusLighting.value, period: _period);

  bool get _andalusIsDark => _andalusTokens.dark;

  ThemeData get _andalusThemeData =>
      andalusTheme(lighting: _andalusLighting.value, period: _period);

  void setAndalusLighting(AndalusLighting lighting) {
    if (_andalusLighting.value == lighting) return;
    _andalusLighting.value = lighting;
    box.write(ANDALUS_LIGHTING, lighting.name);
    if (isAndalus) _applyAndalus();
  }

  /// تُستدعى كلما عُرفت الفترة الجارية؛ لا يتبدّل الثيم إلا بتبدّل ألوانها.
  void setAndalusPeriod(AndalusPeriod period) {
    final before = _andalusTokens.palette;
    _andalusPeriod = period;
    if (isAndalus && !identical(before, _andalusTokens.palette)) {
      _applyAndalus();
    }
  }

  void _applyAndalus() {
    Get.changeTheme(currentThemeData);
    unawaited(WidgetAppearanceService.sync(appIsDark: isDarkMode, appIsAndalus: isAndalus));
    update();
  }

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
