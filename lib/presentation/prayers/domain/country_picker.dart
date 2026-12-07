import 'package:get/get.dart';

import 'country_defaults.dart';

/// منتقي الدول في إعدادات طريقة الحساب — دوالُ النطاق التي تُبنى منها صفوفه
/// وعرضه (الإصلاح 04): صفٌّ لكل رمز ISO-3166 alpha-2، والعرض الترجمةَ إن وُجدت
/// وإلا الاسم الإنجليزي من الملف. مصدر البيانات واحد: [CountryDefaults] من
/// madhabV2.json.

/// مفتاح ترجمة الدولة: `country_<الرمز صغيرًا>` (`country_sa`)، والمدخل بلا رمز
/// (Karachi) `country_<الاسم المبسّط>` — الحروف صغيرة وكل ما ليس حرفًا لاتينيًا
/// أو رقمًا `_` (فـ`Guinea-Bissau` ← `country_guinea_bissau`). ورمز المدخل مقدَّم
/// على اسمه: مدخلا الرمز المكرر (US) مفتاحهما واحد.
String countryTranslationKey(CountryDefaults country) {
  final code = country.code.trim().toLowerCase();
  if (code.isNotEmpty) return 'country_$code';
  final slug = country.name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '_');
  return 'country_$slug';
}

/// الاسم المعروض للدولة: الترجمة إن وُجدت وإلا الاسم الإنجليزي من الملف — فلا
/// يظهر مفتاح خام أبدًا. يعتمد `Get` (الترجمات واللغة الحالية) فهو وحده هنا
/// غير نقيٍّ: يُحسب عند كل قراءة ولا يتتبع تبديل اللغة بنفسه.
///
/// `.tr` يعيد المفتاح نفسه حين لا ترجمة له (لا لغة محدَّدة، أو المفتاح غائب في
/// لغة الجهاز والمشابهة والاحتياطية)، فمطابقتُه للمفتاح — أو كونُه فارغًا —
/// تعني غياب الترجمة.
String countryDisplayName(CountryDefaults country) {
  final key = countryTranslationKey(country);
  final translated = key.tr.trim();
  return translated.isEmpty || translated == key ? country.name : translated;
}

/// صفوف المنتقي: صفٌّ لكل رمز، والرمز المكرر (US: «USA» و«United States»؛ AE:
/// مدخلان) صفٌّ واحد يفوز فيه أول مدخل في [all]؛ والمداخل بلا رمز صفٌّ لكل اسم.
/// مدخل بلا اسم لا يُعرض (كقائمة الأسماء القديمة). والترتيب أبجدي بالاسم
/// المعروض [displayName] مقصوصًا صغيرًا — دائمًا لا في نتائج البحث وحدها.
List<CountryDefaults> pickerEntries({
  required List<CountryDefaults> all,
  required String Function(CountryDefaults) displayName,
}) {
  // خريطة تُحفظ بترتيب الإدراج: putIfAbsent يُبقي أول مدخل لكل مفتاح.
  final rows = <String, CountryDefaults>{};
  for (final entry in all) {
    final name = entry.name.trim();
    if (name.isEmpty) continue;
    final code = entry.code.trim().toUpperCase();
    rows.putIfAbsent(code.isEmpty ? name.toLowerCase() : code, () => entry);
  }
  return rows.values.toList()..sort(
    (a, b) =>
        displayName(a).toLowerCase().compareTo(displayName(b).toLowerCase()),
  );
}

/// هل [entry] هو صف القيمة المختارة؟ [selected] مدخل القيمة المخزَّنة بعد حلّها
/// (رمزًا كانت أو اسمًا قديمًا): فالتمييز بالرمز — والقيمة القديمة ('United
/// States') تميّز صفَّ رمزها — والمدخل بلا رمز بالاسم، فالرمز الفارغ لا يطابق
/// أحدًا.
bool pickerEntryIsSelected(CountryDefaults entry, CountryDefaults? selected) =>
    entry.code.isNotEmpty
    ? entry.code == selected?.code
    : entry.name == selected?.name;
