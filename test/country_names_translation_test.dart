import 'dart:convert';
import 'dart:io';

import 'package:aqim/presentation/prayers/data/country_defaults/country_defaults_repository.dart';
import 'package:aqim/presentation/prayers/domain/country_picker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

/// المفاتيح التي تبدأ بـ`country_` ولا يقابلها مدخل في ملف البيانات عبر
/// [countryTranslationKey].
Set<String> _orphanCountryKeys(Iterable<String> keys, Set<String> knownKeys) =>
    keys
        .where((key) => key.startsWith('country_') && !knownKeys.contains(key))
        .toSet();

/// ملفات اللغة الـ11 (أصول `assets/locales`) بترتيب المسارات.
List<File> _localeFiles() =>
    Directory('assets/locales')
        .listSync()
        .whereType<File>()
        .where((file) => file.path.endsWith('.json'))
        .toList()
      ..sort((a, b) => a.path.compareTo(b.path));

/// قيم ملف لغة الحقيقية (بلا `@` الوصفية) من نصه الخام [text].
Map<String, String> _stringValues(String text) {
  final decoded = jsonDecode(text) as Map<String, dynamic>;
  return {
    for (final entry in decoded.entries)
      if (!entry.key.startsWith('@') && entry.value is String)
        entry.key: entry.value as String,
  };
}

/// من [knownKeys] ما ليس في [strings] بقيمة نص غير فارغ، مرتَّبًا:
/// «المفتاح (بلا قيمة)» أو «المفتاح (قيمة فارغة)».
List<String> _untranslatedCountryKeys(
  Set<String> knownKeys,
  Map<String, String> strings,
) {
  final sorted = knownKeys.toList()..sort();
  return [
    for (final key in sorted)
      if (!strings.containsKey(key))
        '$key (بلا قيمة)'
      else if (strings[key]!.trim().isEmpty)
        '$key (قيمة فارغة)',
  ];
}

/// ترجمة أسماء الدول (الإصلاح 04): حارس مفاتيح الترجمة.
///
/// مفاتيح الدول تُولَّد من ملف البيانات (`country_<الرمز>`، والمدخل بلا رمز
/// `country_<الاسم المبسّط>`). فكل مفتاح `country_*` يُكتب في ملف من ملفات اللغة
/// يجب أن يقابل مدخلًا — وإلا فهو يتيم: يُحمل في التطبيق ولا يعرضه منتقي الدول
/// أبدًا. وبعد دمج الترجمات (المرحلة ب-2) العكس واجب أيضًا: كل مدخل في ملف
/// البيانات — أي كل مفتاح يولّده المنتقي — له قيمة نص غير فارغ في اللغات الـ11
/// كلها.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'لا مفتاح country_* يتيمًا: كل مفتاح في ملفات اللغات الـ11 يقابل مدخلًا في madhabV2.json',
    () async {
      await CountryDefaultsRepository.load();
      final knownKeys = CountryDefaultsRepository.all
          .map(countryTranslationKey)
          .toSet();
      // أساس الحارس سليم: مفتاح لكل صف من صفوف المنتقي (243 رمزًا + Karachi).
      expect(knownKeys, hasLength(244));
      expect(knownKeys, containsAll(['country_karachi', 'country_us']));

      final localeFiles = _localeFiles();
      expect(localeFiles, hasLength(11), reason: 'ملفات اللغة الـ11 كلها');

      final localeKeys = <String>{
        for (final file in localeFiles)
          ...(jsonDecode(file.readAsStringSync()) as Map<String, dynamic>).keys,
      };
      expect(
        _orphanCountryKeys(localeKeys, knownKeys),
        isEmpty,
        reason: 'مفاتيح country_* بلا مدخل مقابل في ملف البيانات',
      );

      // وللحارس أسنان: مفتاح لا يقابل مدخلًا يُكتشف، وما يقابل مدخلًا يُترك.
      expect(_orphanCountryKeys(['country_sa', 'country_zz_typo'], knownKeys), {
        'country_zz_typo',
      });
    },
  );

  test(
    'كل رمز في madhabV2.json له مفتاح country_* بقيمة نص غير فارغ في ملفات اللغات الـ11 كلها',
    () async {
      await CountryDefaultsRepository.load();
      final knownKeys = CountryDefaultsRepository.all
          .map(countryTranslationKey)
          .toSet();
      final localeFiles = _localeFiles();
      expect(localeFiles, hasLength(11), reason: 'ملفات اللغة الـ11 كلها');

      final untranslated = <String>[
        for (final file in localeFiles)
          for (final key in _untranslatedCountryKeys(
            knownKeys,
            _stringValues(file.readAsStringSync()),
          ))
            '${p.basename(file.path)}: $key',
      ];
      expect(
        untranslated,
        isEmpty,
        reason:
            'ترجمة دولة غائبة (الملف: المفتاح):\n${untranslated.join('\n')}',
      );

      // وللحارس أسنان: الغائب والفارغ يُكتشفان بترتيب ثابت، والمترجم يُترك.
      const known = {'country_ye', 'country_sa'};
      expect(_untranslatedCountryKeys(known, {'country_sa': 'السعودية'}), [
        'country_ye (بلا قيمة)',
      ]);
      expect(_untranslatedCountryKeys(known, {'country_sa': ' '}), [
        'country_sa (قيمة فارغة)',
        'country_ye (بلا قيمة)',
      ]);
    },
  );
}
