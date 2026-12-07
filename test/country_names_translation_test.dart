import 'dart:convert';
import 'dart:io';

import 'package:aqim/presentation/prayers/data/country_defaults/country_defaults_repository.dart';
import 'package:aqim/presentation/prayers/domain/country_picker.dart';
import 'package:flutter_test/flutter_test.dart';

/// المفاتيح التي تبدأ بـ`country_` ولا يقابلها مدخل في ملف البيانات عبر
/// [countryTranslationKey].
Set<String> _orphanCountryKeys(Iterable<String> keys, Set<String> knownKeys) =>
    keys
        .where((key) => key.startsWith('country_') && !knownKeys.contains(key))
        .toSet();

/// ترجمة أسماء الدول (الإصلاح 04): حارس مفاتيح الترجمة.
///
/// مفاتيح الدول تُولَّد من ملف البيانات (`country_<الرمز>`، والمدخل بلا رمز
/// `country_<الاسم المبسّط>`). فكل مفتاح `country_*` يُكتب في ملف من ملفات اللغة
/// يجب أن يقابل مدخلًا — وإلا فهو يتيم: يُحمل في التطبيق ولا يعرضه منتقي الدول
/// أبدًا. (تُضاف إلى هذا الملف في المرحلة ب-2 بقية الاختبارات بعد دمج الترجمات.)
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'لا مفتاح country_* يتيمًا: كل مفتاح في ملفات اللغات الـ11 يقابل مدخلًا في madhabV2.json',
    () async {
      await CountryDefaultsRepository.load();
      final knownKeys = CountryDefaultsRepository.all
          .map(countryTranslationKey)
          .toSet();
      // أساس الحارس سليم: مفتاح لكل صف من صفوف المنتقي (181 رمزًا + Karachi).
      expect(knownKeys, hasLength(182));
      expect(knownKeys, containsAll(['country_karachi', 'country_us']));

      final localeFiles =
          Directory('assets/locales')
              .listSync()
              .whereType<File>()
              .where((file) => file.path.endsWith('.json'))
              .toList()
            ..sort((a, b) => a.path.compareTo(b.path));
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
}
