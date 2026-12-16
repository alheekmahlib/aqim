/// خطوط التطبيق المتاحة، والخط الذي اختاره المستخدم.
/// App font families and the one the user picked.
class AppFonts {
  AppFonts._();

  static const String cairo = 'cairo';
  static const String playpen = 'playpen';
  static const String naskh = 'naskh';
  static const String kufi = 'kufi';
  static const String thmanyah = 'thmanyah';

  static const String defaultFont = cairo;

  static const List<String> all = [cairo, playpen, naskh, kufi, thmanyah];

  static const Map<String, String> translationKeys = {
    cairo: 'cairoFont',
    playpen: 'playpenFont',
    naskh: 'naskhFont',
    kufi: 'kufiFont',
    thmanyah: 'thmanyahFont',
  };

  static String _current = defaultFont;

  /// الخط الحالي لكل نصوص التطبيق. يحمّله ThemeController من التخزين عند
  /// إنشائه ويحدّثه عند كل تغيير؛ ولا يلمس هذا الصنف التخزين ولا ينشئ متحكمًا،
  /// فيصلح استدعاؤه من بناء السمات في أي سياق.
  static String get current => _current;

  static set current(String font) {
    if (all.contains(font)) _current = font;
  }

  /// حجم معاينة متقارب بصريًا بين الخطوط في منتقي الخط.
  static double previewSize(String font) => switch (font) {
    naskh => 19,
    kufi => 15,
    _ => 17,
  };
}
