import 'package:flutter/material.dart';

/// فترات اليوم الست كما تتلوّن بها شاشة الصلاة؛ ترتيبها ترتيب المواقيت.
enum AndalusPeriod { fajr, sunrise, dhuhr, asr, maghrib, isha }

/// إضاءة الثيم: تتبع وقت الصلاة، أو فاتحة دائمًا، أو داكنة دائمًا.
enum AndalusLighting {
  time('andalusFollowTime'),
  light('widgetTheme_light'),
  dark('widgetTheme_dark');

  const AndalusLighting(this.labelKey);
  final String labelKey;
}

/// ألوان المشهد والبطاقات في فترة واحدة.
@immutable
class AndalusPalette {
  const AndalusPalette({
    required this.near,
    required this.far,
    required this.portal,
    required this.portalGlow,
    required this.floor,
    required this.ink,
    required this.muted,
    required this.stone,
    required this.shadow,
    required this.shadowOpacity,
    required this.rim,
    required this.light,
    this.card = const Color(0xffFFFFFF),
    this.track = const Color(0xffDFE2EA),
    this.accent = const Color(0xffB83013),
  });

  /// أقرب العقود وأبعدها، وضوء البوابة ووهجها.
  final Color near, far, portal, portalGlow;

  /// أرضية المشهد وخلفية الشاشة، ولونا النص.
  final Color floor, ink, muted;

  /// حجارة العقد (لون على لون) وظلال العقود.
  final Color stone, shadow;
  final double shadowOpacity;

  /// شدة الحافة المضيئة، واتجاه الضوء أفقيًا (‎-١ إلى ١).
  final double rim, light;

  /// البطاقات ومساراتها، ولون النص المميّز فوقها.
  final Color card, track, accent;

  /// المرجاني: التقدّم والعنصر الجاري، وما يُكتب فوقه، وحجره الفاتح.
  static const Color coral = Color(0xffFF6A4A);
  static const Color coralStone = Color(0xffFFD3C6);
  static const Color onCoral = Color(0xff1B0904);

  bool get isDark => card.computeLuminance() < .2;

  static AndalusPalette of(BuildContext context) =>
      AndalusScope.maybeOf(context) ??
      context.andalusTokens?.palette ??
      byPeriod[AndalusPeriod.asr]!;

  static const Map<AndalusPeriod, AndalusPalette> byPeriod = {
    AndalusPeriod.fajr: AndalusPalette(
      near: Color(0xffEEF2FB),
      far: Color(0xffA9C0F5),
      portal: Color(0xffFFFFFF),
      portalGlow: Color(0xff7E9DF2),
      floor: Color(0xffE9EEFA),
      ink: Color(0xff121A2E),
      muted: Color(0xff4A5673),
      stone: Color(0xffD9E2F7),
      shadow: Color(0xff3A56A8),
      shadowOpacity: .30,
      rim: 1,
      light: -1,
    ),
    AndalusPeriod.sunrise: AndalusPalette(
      near: Color(0xffFBF7F5),
      far: Color(0xffFFD3BE),
      portal: Color(0xffFFFFFF),
      portalGlow: Color(0xffFFA37C),
      floor: Color(0xffF8F2EF),
      ink: Color(0xff1B1716),
      muted: Color(0xff66564F),
      stone: Color(0xffF4E4DC),
      shadow: Color(0xffB2593A),
      shadowOpacity: .26,
      rim: 1,
      light: -1,
      track: Color(0xffEDE3DE),
    ),
    AndalusPeriod.dhuhr: AndalusPalette(
      near: Color(0xffFBFCFD),
      far: Color(0xffC4E4F7),
      portal: Color(0xffFFFFFF),
      portalGlow: Color(0xff7CC6F2),
      floor: Color(0xffF3F8FB),
      ink: Color(0xff10191F),
      muted: Color(0xff4B5C66),
      stone: Color(0xffE3EFF6),
      shadow: Color(0xff2F7CA8),
      shadowOpacity: .24,
      rim: 1,
      light: .2,
    ),
    AndalusPeriod.asr: AndalusPalette(
      near: Color(0xffFCFAF9),
      far: Color(0xffFFC3A3),
      portal: Color(0xffFFFFFF),
      portalGlow: Color(0xffFF8A5C),
      floor: Color(0xffF9F4F2),
      ink: Color(0xff17130F),
      muted: Color(0xff62544D),
      stone: Color(0xffF5E3DA),
      shadow: Color(0xffB24A26),
      shadowOpacity: .28,
      rim: 1,
      light: 1,
      track: Color(0xffEDE3DE),
    ),
    AndalusPeriod.maghrib: AndalusPalette(
      near: Color(0xffF2F2F6),
      far: Color(0xffBFC0D6),
      portal: Color(0xffFFF4E8),
      portalGlow: Color(0xffE9C3AC),
      floor: Color(0xffECECF2),
      ink: Color(0xff1C1D2B),
      muted: Color(0xff53556B),
      stone: Color(0xffDEDFE9),
      shadow: Color(0xff4A4C74),
      shadowOpacity: .26,
      rim: 1,
      light: 1,
    ),
    AndalusPeriod.isha: AndalusPalette(
      near: Color(0xff17242C),
      far: Color(0xff0C4A57),
      portal: Color(0xffFFF1DC),
      portalGlow: Color(0xffFF9E66),
      floor: Color(0xff101A20),
      ink: Color(0xffFFFFFF),
      muted: Color(0xffAEBFC6),
      stone: Color(0xff21333D),
      shadow: Color(0xff000000),
      shadowOpacity: .62,
      rim: .34,
      light: 0,
      card: Color(0xff1C2A33),
      track: Color(0xff33454F),
      accent: Color(0xffFF9A7D),
    ),
  };

  static AndalusPalette lerp(AndalusPalette a, AndalusPalette b, double t) {
    if (t <= 0 || identical(a, b)) return a;
    if (t >= 1) return b;
    Color c(Color x, Color y) => Color.lerp(x, y, t)!;
    double d(double x, double y) => x + (y - x) * t;
    return AndalusPalette(
      near: c(a.near, b.near),
      far: c(a.far, b.far),
      portal: c(a.portal, b.portal),
      portalGlow: c(a.portalGlow, b.portalGlow),
      floor: c(a.floor, b.floor),
      ink: c(a.ink, b.ink),
      muted: c(a.muted, b.muted),
      stone: c(a.stone, b.stone),
      shadow: c(a.shadow, b.shadow),
      shadowOpacity: d(a.shadowOpacity, b.shadowOpacity),
      rim: d(a.rim, b.rim),
      light: d(a.light, b.light),
      card: c(a.card, b.card),
      track: c(a.track, b.track),
      accent: c(a.accent, b.accent),
    );
  }
}

class AndalusPaletteTween extends Tween<AndalusPalette> {
  AndalusPaletteTween({super.begin, super.end});

  @override
  AndalusPalette lerp(double t) => AndalusPalette.lerp(begin!, end!, t);
}

/// يمرّر ألوان الفترة الجارية إلى ما تحته؛ وبغيره تُؤخذ الألوان من الثيم.
class AndalusScope extends InheritedWidget {
  const AndalusScope({super.key, required this.palette, required super.child});
  final AndalusPalette palette;

  static AndalusPalette? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AndalusScope>()?.palette;

  @override
  bool updateShouldNotify(AndalusScope oldWidget) =>
      !identical(oldWidget.palette, palette);
}

/// يُرفق بثيم «أندلسي» وحده؛ غيابه يعني أن الشاشات تُعرض بشكلها المعتاد.
class AndalusTokens extends ThemeExtension<AndalusTokens> {
  const AndalusTokens({
    this.lighting = AndalusLighting.time,
    this.period = AndalusPeriod.asr,
  });
  final AndalusLighting lighting;

  /// الفترة الجارية؛ تتلوّن بها صفحات التطبيق كلها.
  final AndalusPeriod period;

  AndalusPalette get palette => paletteFor(period);
  bool get dark => palette.isDark;

  /// سطح شريط التنقل: أفتح من البطاقة ليلًا كي لا يندمج معها حين تمرّ تحته.
  Color get dock =>
      dark ? Color.lerp(palette.card, Colors.white, .1)! : palette.card;

  /// ألوان [period] بعد مراعاة الإضاءة المختارة.
  AndalusPalette paletteFor(AndalusPeriod period) =>
      AndalusPalette.byPeriod[switch (lighting) {
        AndalusLighting.time => period,
        AndalusLighting.dark => AndalusPeriod.isha,
        // لا ليل في الإضاءة الفاتحة: العشاء بألوان المغرب الهادئة.
        AndalusLighting.light =>
          period == AndalusPeriod.isha ? AndalusPeriod.maghrib : period,
      }]!;

  @override
  AndalusTokens copyWith({AndalusLighting? lighting, AndalusPeriod? period}) =>
      AndalusTokens(
        lighting: lighting ?? this.lighting,
        period: period ?? this.period,
      );

  @override
  AndalusTokens lerp(covariant AndalusTokens? other, double t) =>
      other == null || t < .5 ? this : other;
}

extension AndalusTokensContext on BuildContext {
  AndalusTokens? get andalusTokens => Theme.of(this).extension<AndalusTokens>();
}
