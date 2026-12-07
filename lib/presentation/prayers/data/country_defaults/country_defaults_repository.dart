import 'dart:convert';
import 'dart:developer' show log;

import 'package:adhan/adhan.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../../domain/country_defaults.dart';

/// مستودع افتراضات الدول — المصدر الوحيد لقراءة ملف [assetPath].
///
/// يُحمَّل مرة واحدة من [rootBundle] ويُحلَّل مرة واحدة مهما تكرر النداء أو
/// تزامن. والتحليل الفاشل (نص فاسد، أو عنصر ليس خريطة، أو أصل غائب) لا يرمي
/// أبدًا: يُسجَّل تحذيرًا، تُفرَّغ القائمة وتبقى غير محمَّلة، فيعيد [lookup]
/// null ويقع المنادي على [fallback] — لا `CalculationMethod.other` أبدًا.
/// والفشل لا يُثبَّت: النداء التالي بعد [load] أو [loadFromString] فاشلَين
/// يحاول من جديد (كل طلب قراءة مستقل، كما في الكود القديم).
class CountryDefaultsRepository {
  CountryDefaultsRepository._();

  static const String assetPath = 'assets/json/madhabV2.json';

  /// الاحتياطي حين لا تُعرف الدولة: رابطة العالم الإسلامي + شافعي.
  static const CountryDefaults fallback = CountryDefaults(
    code: '',
    name: '',
    method: CalculationMethod.muslim_world_league,
    methodLabel: 'Muslim World League',
    madhab: Madhab.shafi,
  );

  static const String _logName = 'CountryDefaultsRepository';

  /// المداخل بترتيب الملف — قائمة للقراءة فقط.
  static List<CountryDefaults> _entries = const <CountryDefaults>[];
  static bool _isLoaded = false;

  /// عملية التحميل: تُنشأ مرةً وتُشارَك بين النداءات المتكررة والمتزامنة، فلا
  /// يُقرأ الأصل ولا يُحلَّل مرتين. وبعد التحميل الفاشل تُصفَّر ليحاول النداء
  /// التالي من جديد.
  static Future<void>? _loading;

  static bool get isLoaded => _isLoaded;

  /// يُحمَّل مرة واحدة (idempotent) من rootBundle. آمن للاستدعاء المتكرر
  /// والمتزامن ولا يرمي أبدًا.
  static Future<void> load() => _loading ??= _loadFromAsset();

  static Future<void> _loadFromAsset() async {
    try {
      // cache: false — المستودع هو الكاش؛ وrootBundle يحفظ محاولة القراءة الفاشلة
      // أيضًا، فلا تصل إعادة المحاولة إلى الأصل إن مرّت بكاشه.
      _apply(await rootBundle.loadString(assetPath, cache: false));
    } catch (e) {
      // غياب الأصل يعامل معاملة التحليل الفاشل.
      _warn('تعذّر قراءة $assetPath: $e — القائمة فارغة والبحث يعيد null');
      _clear();
    }
    if (!_isLoaded) _loading = null; // الفشل لا يُثبَّت
  }

  /// يحلّل نصًّا محقونًا (اختبارات). يطمس ما قبله ويغني عن قراءة الأصل حتى
  /// [reset]؛ نجاحُه يجعل [isLoaded] true ولو كانت القائمة فارغة، وفشلُه لا
  /// يُثبَّت فيقرأ النداءُ التالي الأصلَ الحقيقي.
  static void loadFromString(String jsonString) {
    _apply(jsonString);
    _loading = _isLoaded ? Future<void>.value() : null;
  }

  /// يعيد الحالة قبل التحميل (اختبارات).
  static void reset() {
    _loading = null;
    _clear();
  }

  /// البحث بالرمز أولًا ثم بالاسم المطبَّع؛ null إن لم يوجد. يحمّل عند الحاجة
  /// إن لم يكن محمَّلًا.
  static Future<CountryDefaults?> lookup({
    String code = '',
    String name = '',
  }) async {
    if (!isLoaded) await load();
    return byCode(code) ?? byName(name);
  }

  /// معاملات الحساب لدولة (بالرمز أولًا ثم بالاسم)، وإلا معاملات [fallback].
  /// اليوم يستعمله مسارٌ واحد: خدمة المدن. والمسار الرئيسي يأخذ افتراضاته من
  /// MonthlyPrayerCache.currentCalculationDefaults (متزامنة، فتمرّ بـ[byCode]
  /// ثم [byName] مباشرةً لا بـ[lookup]) — والسياسة واحدة في المسارين: الرمز
  /// أولًا ثم الاسم، وإلا [fallback] نفسه.
  static Future<CalculationParameters> parametersFor({
    String code = '',
    String name = '',
  }) async => ((await lookup(code: code, name: name)) ?? fallback).method
      .getParameters();

  /// البحث بالرمز (trim + toUpperCase). الرمز الفارغ مفتاحٌ لبلا شيء: '' في
  /// المدخل تعني «بلا رمز» (Karachi) فلا تُطابق. رمز مكرر: أول مدخل يفوز
  /// (الإمارات: أم القرى قبل دبي — تعارض موثَّق للإصلاح 06).
  static CountryDefaults? byCode(String code) {
    final key = code.trim().toUpperCase();
    if (key.isEmpty) return null;
    for (final entry in _entries) {
      if (entry.code == key) return entry;
    }
    return null;
  }

  /// مرادفات قراءة لأسماء قديمة صُحّح إملاؤها (06-ج §6): الاسم القديم المطبَّع
  /// (trim + toLowerCase) ← رمز مدخله. الاسم الإنجليزي مفتاح مخزَّن (يُكتب كما
  /// عُرض وقت الاختيار)، فبدونها يقع من خزّن الاسم القديم يدويًا على الاحتياطي.
  /// تصحيحا حالة الأحرف وحدهما (Trinidad And Tobago، Isle Of Man) لا يحتاجان
  /// مرادفًا: البحث بالاسم بلا حالة أحرف.
  static const Map<String, String> _nameAliases = {
    'belgiums': 'BE',
    'bosnia-herzegovina': 'BA',
    'congo': 'CG',
    'democratic republic congo': 'CD',
    'guinea bissau': 'GW',
    'swaziland': 'SZ',
    'turks caicos islands': 'TC',
  };

  /// البحث بالاسم (trim + toLowerCase): اسم في الملف أولًا، ثم مرادفات القراءة
  /// [_nameAliases] برمز صاحبها. الاسم المكرر: أول مدخل يفوز.
  static CountryDefaults? byName(String name) {
    final key = name.trim().toLowerCase();
    if (key.isEmpty) return null;
    for (final entry in _entries) {
      if (entry.name.trim().toLowerCase() == key) return entry;
    }
    final aliasCode = _nameAliases[key];
    return aliasCode == null ? null : byCode(aliasCode);
  }

  /// حلّ قيمة الدولة المخزَّنة (اختيار طريقة الحساب): بالرمز أولًا ثم بالاسم —
  /// ترحيلٌ بالقراءة: القيم القديمة المحفوظة بالاسم الإنجليزي ('United States')
  /// تبقى تعمل بعد الحفظ بالرمز ('US')، ولا يُعاد كتابة التخزين إلا بحفظ جديد.
  /// null إن لم تُعرف؛ والقيمة الفارغة لا تحلّ (لا رمز ولا اسم) فلا تسقط إلى
  /// مدخل بلا رمز.
  static CountryDefaults? resolveSelected(String raw) =>
      byCode(raw) ?? byName(raw);

  /// كل المداخل بترتيب الملف.
  static List<CountryDefaults> get all => _entries;

  static void _apply(String jsonString) {
    try {
      _entries = _parse(jsonString);
      _isLoaded = true;
    } catch (e) {
      _warn('فشل تحليل مداخل الدول: $e — القائمة فارغة والبحث يعيد null');
      _clear();
    }
  }

  /// يرمي [FormatException] إن لم يكن النص مصفوفة خرائط صالحة.
  static List<CountryDefaults> _parse(String jsonString) {
    final decoded = jsonDecode(jsonString);
    if (decoded is! List<dynamic>) {
      throw const FormatException('expected a JSON array');
    }
    return List<CountryDefaults>.unmodifiable(decoded.map(_entryFromJson));
  }

  static CountryDefaults _entryFromJson(Object? raw) {
    if (raw is! Map<dynamic, dynamic>) {
      throw const FormatException('entry is not a JSON object');
    }
    // تُقصّ كل القيم النصية عند التحميل: الفراغات المحيطية لا تُفسد المطابقة.
    final name = _string(raw['country']).trim();
    return CountryDefaults(
      code: _string(raw['code']).trim().toUpperCase(),
      name: name,
      method: _method(_string(raw['params']).trim(), name),
      methodLabel: _string(raw['cals']).trim(),
      madhab: _madhab(_string(raw['madhab']).trim()),
    );
  }

  /// [params] غير معروف بالاسم في [CalculationMethod.values] (أو هو `other`)
  /// ← [fallback.method] مع تحذير — لا `other` أبدًا.
  static CalculationMethod _method(String params, String name) {
    for (final method in CalculationMethod.values) {
      if (method.name == params && method != CalculationMethod.other) {
        return method;
      }
    }
    _warn('طريقة حساب غير معروفة "$params" لـ"$name" — الاحتياطي رابطة العالم');
    return fallback.method;
  }

  /// 'hanafi' بغضّ النظر عن حالة الأحرف ← حنفي، وإلا شافعي.
  static Madhab _madhab(String value) =>
      value.toLowerCase() == 'hanafi' ? Madhab.hanafi : Madhab.shafi;

  static String _string(Object? value) => value is String ? value : '';

  static void _clear() {
    _entries = const <CountryDefaults>[];
    _isLoaded = false;
  }

  static void _warn(String message) => log(message, name: _logName, level: 900);
}
