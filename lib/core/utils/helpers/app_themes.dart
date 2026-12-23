import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'andalus_tokens.dart';
import 'app_fonts.dart';
import 'glass_tokens.dart';

/// الثيمات تُبنى مرة لكل خط ثم تُعاد نفسها، فلا يُنشأ ThemeData في كل بناء
/// ويبقى الثيم مساويًا لنفسه ما دام الخط ثابتًا.
final Map<String, ThemeData> _themeCache = {};

ThemeData _cachedTheme(String name, ThemeData Function() build) =>
    _themeCache.putIfAbsent('$name/${AppFonts.current}', build);

/// كل أنماط النص بخط التطبيق المختار، فيرثه كل نص لم يحدد خطه.
/// Every text role in the user's chosen font.
TextTheme _appTextTheme({required TextStyle titleMedium}) {
  final base = TextStyle(fontFamily: AppFonts.current);
  return TextTheme(
    displayLarge: base,
    displayMedium: base,
    displaySmall: base,
    headlineLarge: base,
    headlineMedium: base,
    headlineSmall: base,
    titleLarge: base,
    titleMedium: titleMedium.copyWith(fontFamily: AppFonts.current),
    titleSmall: base,
    bodyLarge: base,
    bodyMedium: base,
    bodySmall: base,
    labelLarge: base,
    labelMedium: base,
    labelSmall: base,
  );
}

ThemeData get blueTheme => _cachedTheme('blue', _buildBlueTheme);

ThemeData _buildBlueTheme() => ThemeData.light(useMaterial3: false).copyWith(
  colorScheme: const ColorScheme(
    brightness: Brightness.light,
    primary: Color(0xff001A23),
    onPrimary: Color(0xff001A23),
    secondary: Color(0xffeFF4FE),
    onSecondary: Color(0xff31493C),
    error: Color(0xffB3EFB2),
    onError: Color(0xffB3EFB2),
    surface: Color(0xff7A9E7E),
    onSurface: Color(0xffB3EFB2),
    inversePrimary: Color(0xff000000),
    inverseSurface: Color(0xffCD9974),
    primaryContainer: Color(0xffE8F1F2),
    onPrimaryContainer: Color(0xfff3efdf),
    onInverseSurface: Color(0xff000000),
    surfaceContainer: Color(0xfffaf7f3),
    secondaryContainer: Color(0xffFFFFFF),
  ),
  primaryColor: const Color(0xff001A23),
  primaryColorLight: const Color(0xff7A9E7E),
  primaryColorDark: const Color(0xff001A23),
  dividerColor: const Color(0xff31493C),
  highlightColor: const Color(0xff7A9E7E).withValues(alpha: 0.4),
  scaffoldBackgroundColor: const Color(0xff001A23),
  canvasColor: const Color(0xffEFF4FE),
  hoverColor: const Color(0xffEFF4FE).withValues(alpha: 0.3),
  disabledColor: const Color(0Xff000000),
  hintColor: const Color(0xff001A23),
  focusColor: const Color(0xffB3EFB2),
  secondaryHeaderColor: const Color(0xff7A9E7E),
  cardColor: const Color(0xff001A23),
  dividerTheme: const DividerThemeData(color: Color(0xff31493C)),
  textSelectionTheme: TextSelectionThemeData(
    selectionColor: const Color(0xffB3EFB2).withValues(alpha: 0.3),
    selectionHandleColor: const Color(0xffB3EFB2),
  ),
  cupertinoOverrideTheme: const CupertinoThemeData(
    primaryColor: Color(0xff7A9E7E),
  ),
  timePickerTheme: TimePickerThemeData(
    backgroundColor: const Color(0xff31493C),
    dialBackgroundColor: const Color(0xffEFF4FE),
    dialHandColor: const Color(0xff31493C),
    dialTextColor: const Color(0xff000000).withValues(alpha: .6),
    entryModeIconColor: const Color(0xff000000).withValues(alpha: .6),
    hourMinuteTextColor: const Color(0xff000000).withValues(alpha: .6),
    dayPeriodTextColor: const Color(0xff000000).withValues(alpha: .6),
    cancelButtonStyle: ButtonStyle(
      backgroundColor: WidgetStateProperty.all(
        const Color(0xff000000).withValues(alpha: .6),
      ),
      foregroundColor: WidgetStateProperty.all(const Color(0xffEFF4FE)),
      shape: WidgetStateProperty.all(
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(8.0)),
      ),
      textStyle: WidgetStateProperty.all(
        TextStyle(fontFamily: AppFonts.current, fontSize: 16),
      ),
    ),
    confirmButtonStyle: ButtonStyle(
      backgroundColor: WidgetStateProperty.all(
        const Color(0xff000000).withValues(alpha: .8),
      ),
      foregroundColor: WidgetStateProperty.all(const Color(0xffEFF4FE)),
      shape: WidgetStateProperty.all(
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(8.0)),
      ),
      textStyle: WidgetStateProperty.all(
        TextStyle(fontFamily: AppFonts.current, fontSize: 16),
      ),
    ),
  ),
  textTheme: _appTextTheme(
    titleMedium: const TextStyle(
      fontWeight: FontWeight.bold,
      fontSize: 12,
      color: Color(0xff001A23),
    ),
  ),
);

ThemeData get darkTheme => _cachedTheme('dark', _buildDarkTheme);

ThemeData _buildDarkTheme() => ThemeData.dark(useMaterial3: false).copyWith(
  colorScheme: const ColorScheme(
    brightness: Brightness.light,
    primary: Color(0xff001A23),
    onPrimary: Color(0xff000000),
    secondary: Color(0xffeFF4FE),
    onSecondary: Color(0xff373737),
    error: Color(0xff001A23),
    onError: Color(0xff001A23),
    surface: Color(0xff7A9E7E),
    onSurface: Color(0xff001A23),
    inversePrimary: Color(0xffeFF4FE),
    inverseSurface: Color(0xffCD9974),
    primaryContainer: Color(0xff001A23),
    onPrimaryContainer: Color(0xff1E1E1E),
    onInverseSurface: Color(0xff000000),
    surfaceContainer: Color(0xff1E1E1E),
    secondaryContainer: Color(0xff1E1E1E),
  ),
  primaryColor: const Color(0xff1E1E1E),
  primaryColorLight: const Color(0xff373737),
  primaryColorDark: const Color(0xff010101),
  dividerColor: const Color(0xff001A23),
  highlightColor: const Color(0xff7A9E7E).withValues(alpha: 0.2),
  scaffoldBackgroundColor: const Color(0xff000000),
  canvasColor: const Color(0xffF6F6EE),
  hoverColor: const Color(0xffF6F6EE).withValues(alpha: 0.3),
  disabledColor: const Color(0xff000000),
  hintColor: const Color(0xffeFF4FE),
  focusColor: const Color(0xff001A23),
  secondaryHeaderColor: const Color(0xff001A23),
  cardColor: const Color(0xffF6F6EE),
  textSelectionTheme: TextSelectionThemeData(
    selectionColor: const Color(0xff001A23).withValues(alpha: 0.3),
    selectionHandleColor: const Color(0xff001A23),
  ),
  cupertinoOverrideTheme: const CupertinoThemeData(
    primaryColor: Color(0xff001A23),
  ),
  timePickerTheme: TimePickerThemeData(
    backgroundColor: const Color(0xff7A9E7E),
    dialBackgroundColor: const Color(0xff1E1E1E),
    dialHandColor: const Color(0xff7A9E7E),
    dialTextColor: const Color(0xffF6F6EE).withValues(alpha: .6),
    entryModeIconColor: const Color(0xffF6F6EE).withValues(alpha: .6),
    hourMinuteTextColor: const Color(0xffF6F6EE).withValues(alpha: .6),
    dayPeriodTextColor: const Color(0xffF6F6EE).withValues(alpha: .6),
    dayPeriodColor: const Color(0xff1E1E1E),
    cancelButtonStyle: ButtonStyle(
      backgroundColor: WidgetStateProperty.all(
        const Color(0xffF6F6EE).withValues(alpha: .6),
      ),
      foregroundColor: WidgetStateProperty.all(const Color(0xff1E1E1E)),
      shape: WidgetStateProperty.all(
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(8.0)),
      ),
      textStyle: WidgetStateProperty.all(
        TextStyle(fontFamily: AppFonts.current, fontSize: 16),
      ),
    ),
    confirmButtonStyle: ButtonStyle(
      backgroundColor: WidgetStateProperty.all(
        const Color(0xffF6F6EE).withValues(alpha: .8),
      ),
      foregroundColor: WidgetStateProperty.all(const Color(0xff1E1E1E)),
      shape: WidgetStateProperty.all(
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(8.0)),
      ),
      textStyle: WidgetStateProperty.all(
        TextStyle(fontFamily: AppFonts.current, fontSize: 16),
      ),
    ),
  ),
  textTheme: _appTextTheme(
    titleMedium: const TextStyle(
      fontWeight: FontWeight.bold,
      fontSize: 12,
      color: Color(0xff001A23),
    ),
  ),
);

/// Dark Liquid Glass theme: a deep petrol gradient backdrop with light
/// text roles (mirroring [darkTheme] semantics) and translucent dark
/// content surfaces, so glass shapes blur a colorful backdrop and their
/// refraction/edges read clearly.
ThemeData get liquidGlassTheme =>
    _cachedTheme('liquidGlass', _buildLiquidGlassTheme);

ThemeData _buildLiquidGlassTheme() =>
    ThemeData.light(useMaterial3: false).copyWith(
      colorScheme: const ColorScheme(
        brightness: Brightness.light,
        primary: Color(0xff001A23),
        onPrimary: Color(0xff000000),
        secondary: Color(0xffeFF4FE),
        onSecondary: Color(0xff373737),
        error: Color(0xff001A23),
        onError: Color(0xff001A23),
        surface: Color(0xff7A9E7E),
        onSurface: Color(0xff001A23),
        inversePrimary: Color(0xffeFF4FE),
        inverseSurface: Color(0xffCD9974),
        primaryContainer: Color(0x66001A23),
        onPrimaryContainer: Color(0xffeFF4FE),
        onInverseSurface: Color(0xff000000),
        surfaceContainer: Color(0x801E1E1E),
        secondaryContainer: Color(0x661E1E1E),
      ),
      primaryColor: const Color(0xff001A23),
      primaryColorLight: const Color(0xff7A9E7E),
      primaryColorDark: const Color(0xff010101),
      dividerColor: const Color(0xff001A23),
      highlightColor: const Color(0xff7A9E7E).withValues(alpha: 0.2),
      scaffoldBackgroundColor: Colors.transparent,
      canvasColor: const Color(0xffF6F6EE),
      hoverColor: const Color(0xffF6F6EE).withValues(alpha: 0.3),
      disabledColor: const Color(0Xff000000),
      hintColor: const Color(0xffeFF4FE),
      focusColor: const Color(0xffB3EFB2),
      secondaryHeaderColor: const Color(0xff001A23),
      cardColor: const Color(0xCCF6F6EE),
      dividerTheme: const DividerThemeData(color: Color(0xff001A23)),
      textSelectionTheme: TextSelectionThemeData(
        selectionColor: const Color(0xffB3EFB2).withValues(alpha: 0.3),
        selectionHandleColor: const Color(0xffB3EFB2),
      ),
      cupertinoOverrideTheme: const CupertinoThemeData(
        primaryColor: Color(0xff7A9E7E),
      ),
      textTheme: _appTextTheme(
        titleMedium: const TextStyle(
          fontWeight: FontWeight.bold,
          fontSize: 12,
          color: Color(0xffeFF4FE),
        ),
      ),
      extensions: <ThemeExtension<dynamic>>[GlassTokens.defaults],
    );

/// ثيم «أندلسي»: أرضية فاتحة أو ليلية ولون مرجاني واحد للتمييز. مشهد
/// العقود وألوانه حسب الوقت في شاشة الصلاة، ويصل إليها عبر [AndalusTokens].
ThemeData andalusTheme({
  AndalusLighting lighting = AndalusLighting.time,
  AndalusPeriod period = AndalusPeriod.asr,
}) => _cachedTheme(
  'andalus/${lighting.name}/${period.name}',
  () => _buildAndalusTheme(AndalusTokens(lighting: lighting, period: period)),
);

ThemeData _buildAndalusTheme(AndalusTokens tokens) {
  final palette = tokens.palette;
  final dark = tokens.dark;
  const petrol = Color(0xff17242C);
  const onDark = Color(0xffFFF6F2);
  // لون التمييز يُكتب به على الخلفية، ويُملأ به تحت نص فاتح: متوازن بينهما.
  final accent = dark ? const Color(0xffE45A3C) : const Color(0xffB83013);
  final base = dark
      ? ThemeData.dark(useMaterial3: false)
      : ThemeData.light(useMaterial3: false);
  final buttonShape = WidgetStateProperty.all<OutlinedBorder>(
    RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
  );
  final buttonText = WidgetStateProperty.all(
    TextStyle(fontFamily: AppFonts.current, fontSize: 16),
  );
  return base.copyWith(
    colorScheme: ColorScheme(
      brightness: dark ? Brightness.dark : Brightness.light,
      primary: petrol,
      onPrimary: petrol,
      secondary: onDark,
      onSecondary: const Color(0xff22333D),
      error: AndalusPalette.coralStone,
      onError: AndalusPalette.coralStone,
      surface: accent,
      onSurface: AndalusPalette.coralStone,
      inversePrimary: palette.ink,
      inverseSurface: const Color(0xffE9A98C),
      primaryContainer: palette.floor,
      onPrimaryContainer: dark ? palette.card : palette.stone,
      onInverseSurface: const Color(0xff000000),
      surfaceContainer: palette.card,
      secondaryContainer: palette.card,
    ),
    primaryColor: petrol,
    primaryColorLight: accent,
    primaryColorDark: petrol,
    dividerColor: palette.track,
    highlightColor: accent.withValues(alpha: dark ? .2 : .25),
    scaffoldBackgroundColor: palette.floor,
    canvasColor: onDark,
    hoverColor: onDark.withValues(alpha: .3),
    disabledColor: const Color(0xff000000),
    hintColor: palette.ink,
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: AndalusPalette.coral,
    ),
    focusColor: AndalusPalette.coralStone,
    secondaryHeaderColor: accent,
    cardColor: dark ? onDark : petrol,
    dividerTheme: DividerThemeData(color: palette.track),
    textSelectionTheme: TextSelectionThemeData(
      selectionColor: AndalusPalette.coral.withValues(alpha: .3),
      selectionHandleColor: AndalusPalette.coral,
    ),
    cupertinoOverrideTheme: CupertinoThemeData(primaryColor: accent),
    timePickerTheme: TimePickerThemeData(
      backgroundColor: palette.floor,
      dialBackgroundColor: palette.card,
      dialHandColor: accent,
      dialTextColor: palette.ink,
      entryModeIconColor: palette.muted,
      hourMinuteTextColor: palette.ink,
      dayPeriodTextColor: palette.ink,
      cancelButtonStyle: ButtonStyle(
        foregroundColor: WidgetStateProperty.all(palette.ink),
        shape: buttonShape,
        textStyle: buttonText,
      ),
      confirmButtonStyle: ButtonStyle(
        backgroundColor: WidgetStateProperty.all(AndalusPalette.coral),
        foregroundColor: WidgetStateProperty.all(AndalusPalette.onCoral),
        shape: buttonShape,
        textStyle: buttonText,
      ),
    ),
    textTheme: _appTextTheme(
      titleMedium: TextStyle(
        fontWeight: FontWeight.bold,
        fontSize: 12,
        color: palette.ink,
      ),
    ),
    extensions: <ThemeExtension<dynamic>>[tokens],
  );
}
