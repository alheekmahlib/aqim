import 'dart:convert';
import 'dart:io';

import 'package:adhan/adhan.dart';
import 'package:aqim/presentation/prayers/data/country_defaults/country_defaults_repository.dart';
import 'package:flutter_test/flutter_test.dart';

/// حارس سلامة `assets/json/madhabV2.json` (الإصلاح 06 — المرحلة أ).
///
/// يقرأ الملف مباشرة بـ`dart:io` ويقارنه بالمستودع `CountryDefaultsRepository`
/// بعد تحميله، فلا يمرّ تغيير في بنيته أو قيمه أو ترتيبه أو تنسيقه الحرفي دون
/// أن يوقف الاختبار ذاكرًا موضع المخالفة. الحالات 1–8 حارس يمرّ على البيانات
/// الحالية، والحالة 9 دليل تحول على نسخة مؤقتة تُحذف بعدها.
///
/// الاختبار يشير إلى المخالفة ولا يصلحها: لا قيمة `params` أو `madhab` أو
/// `cals` تتغير ولا يُضاف مدخل ولا يُحذف إلا بموافقة المستخدم (قرار 06/1)،
/// وقوائم السماح هنا معروفة ومؤقتة وتُحسم في 06-ج.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late String assetText;
  late List<Map<String, dynamic>> entries;

  setUpAll(() async {
    assetText = File(CountryDefaultsRepository.assetPath).readAsStringSync();
    entries = _entriesOf(assetText);
    CountryDefaultsRepository.reset();
    await CountryDefaultsRepository.load();
  });

  /// أسماء الدول (أو الرموز) في [list] من [field].
  Iterable<String> valuesOf(List<Map<String, dynamic>> list, String field) =>
      list.map((entry) => entry[field] as String);

  test(
    '1. البنية: مصفوفة، وكل مدخل خريطة بمفاتيح country, code, cals, params, madhab بالضبط وكلها نصوص',
    () {
      final decoded = jsonDecode(assetText);
      expect(
        decoded,
        isA<List<dynamic>>(),
        reason: 'جذر الملف يجب أن يكون مصفوفة',
      );

      final violations = <String>[];
      final list = decoded as List<dynamic>;
      for (var i = 0; i < list.length; i++) {
        final entry = list[i];
        if (entry is! Map<dynamic, dynamic>) {
          violations.add('المدخل ${i + 1}: ليس خريطة بل ${entry.runtimeType}');
          continue;
        }
        final keys = entry.keys.cast<String>().toSet();
        final missing = _fields.where((key) => !keys.contains(key)).toList();
        final unexpected = keys.where((key) => !_fields.contains(key)).toList();
        final nonText = <String>[
          for (final key in entry.keys)
            if (entry[key] is! String) '$key (${entry[key].runtimeType})',
        ];
        if (missing.isNotEmpty || unexpected.isNotEmpty || nonText.isNotEmpty) {
          violations.add(
            'المدخل ${i + 1} («${entry['country']}»): '
            'ناقص $missing، زائد $unexpected، غير نصي $nonText',
          );
        }
      }
      expect(violations, isEmpty, reason: violations.join('\n'));
    },
  );

  test(
    '2. لا تكرار في country (بعد trim وtoLowerCase) إلا قائمة السماح المعروفة',
    () {
      // الجديد خارج قائمة السماح هو ما يوقف الاختبار.
      final added = duplicateNames(
        valuesOf(entries, 'country'),
      ).difference(_knownDuplicateCountries);
      expect(
        added,
        isEmpty,
        reason: 'أسماء دول مكررة جديدة (تعارض byName: أول مدخل يفوز) — $added',
      );
    },
  );

  test('3. كل code حرفان بحروف كبيرة، إلا مداخل بلا رمز في قائمة السماح', () {
    final violations = <String>[];
    for (final entry in entries) {
      final country = (entry['country'] as String).trim();
      final code = entry['code'] as String;
      if (code.trim().isEmpty) {
        if (!_knownCodeless.contains(country)) {
          violations.add('«$country» بلا رمز وليس في قائمة السماح');
        }
      } else if (!_codePattern.hasMatch(code)) {
        violations.add('«$country» رمزه «$code» وليس حرفين بحروف كبيرة');
      }
    }
    expect(violations, isEmpty, reason: violations.join('\n'));
  });

  test('4. لا رمز مكرر إلا في قائمة السماح المعروفة {AE, US}', () {
    // الرموز تُقارن كما هي (بحروفها الكبيرة) بلا تطبيع الأسماء.
    final added = duplicatesOf(
      valuesOf(entries, 'code').where((code) => code.trim().isNotEmpty),
    ).difference(_knownDuplicateCodes);
    expect(
      added,
      isEmpty,
      reason: 'رموز مكررة جديدة (تعارض byCode: أول مدخل يفوز) — $added',
    );
  });

  test(
    '4ب. قوائم سماح 06 ليست قديمة: كل استثناء موصوف ما زال قائمًا فعلًا',
    () {
      final codeless = entries
          .where((entry) => (entry['code'] as String).trim().isEmpty)
          .map((entry) => (entry['country'] as String).trim())
          .toSet();
      final duplicatedCodes = duplicatesOf(
        valuesOf(entries, 'code').where((code) => code.trim().isNotEmpty),
      );
      final duplicatedNames = duplicateNames(valuesOf(entries, 'country'));
      // ما ينبغي أن يزال: «united arab emirates» مكرَّرًا، وAE وUS رمزين
      // مكررين، وKarachi المدخل بلا رمز — وإلا فالقائمة قديمة.
      final stale = <String>[
        for (final name in _knownDuplicateCountries)
          if (!duplicatedNames.contains(name)) 'الاسم «$name» لم يعد مكرَّرًا',
        for (final code in _knownDuplicateCodes)
          if (!duplicatedCodes.contains(code)) 'الرمز «$code» لم يعد مكرَّرًا',
        for (final country in _knownCodeless)
          if (!codeless.contains(country)) '«$country» لم يعد مدخلًا بلا رمز',
      ];
      expect(
        stale,
        isEmpty,
        reason: 'استثناءات قديمة تُحذف من قوائم السماح:\n${stale.join('\n')}',
      );
    },
  );

  test(
    '5. كل params اسم طريقة صالحة في CalculationMethod.values وليس other',
    () {
      final valid =
          CalculationMethod.values.map((method) => method.name).toSet()
            ..remove(CalculationMethod.other.name);
      // القيمة كما هي بلا trim: المستهلك (_method) يقارن الاسم حرفيًّا بلا
      // قصّ، فالحارس لا يكون ألين ممن يقرأ الملف.
      final violations = <String>[
        for (final entry in entries)
          if (!valid.contains(entry['params'] as String))
            '«${entry['country']}»: params = «${entry['params']}»',
      ];
      expect(violations, isEmpty, reason: violations.join('\n'));
    },
  );

  test('6. كل madhab إما Hanafi أو Shafi', () {
    // وكذلك بلا trim: المستهلك (_madhab) يصغّر الحروف بلا قصّ، فـ« Hanafi»
    // يصير شافعيًّا بصمت — والحارس يوقفه.
    final violations = <String>[
      for (final entry in entries)
        if (!_madhabs.contains(entry['madhab'] as String))
          '«${entry['country']}»: madhab = «${entry['madhab']}»',
    ];
    expect(violations, isEmpty, reason: violations.join('\n'));
  });

  test(
    '7. المستودع: all.length يساوي عدد مداخل الملف، وترتيب الأسماء واحدها',
    () {
      expect(
        CountryDefaultsRepository.isLoaded,
        isTrue,
        reason: 'المستودع لم يُحمَّل من الأصل',
      );
      // العدد مثبَّت عمدًا: إضافة مدخل أو حذفه قرار مستخدم (06-ج) لا يمرّ
      // بصمت — في الملف وفي المستودع المحمَّل منه.
      final countViolations = [
        ...entryCountViolations('الملف', entries.length),
        ...entryCountViolations(
          'المستودع',
          CountryDefaultsRepository.all.length,
        ),
      ];
      expect(countViolations, isEmpty, reason: countViolations.join('\n'));

      final fileNames = valuesOf(entries, 'country').toList();
      final repositoryNames = [
        for (final entry in CountryDefaultsRepository.all) entry.name,
      ];
      expect(
        repositoryNames,
        hasLength(fileNames.length),
        reason:
            'عدد مداخل المستودع يخالف عدد مداخل الملف '
            '(${repositoryNames.length} ≠ ${fileNames.length})',
      );

      String? firstMismatch;
      for (var i = 0; i < fileNames.length; i++) {
        if (repositoryNames[i] != fileNames[i]) {
          firstMismatch =
              'الموضع $i: الملف «${fileNames[i]}» ≠ المستودع «${repositoryNames[i]}»';
          break;
        }
      }
      expect(
        firstMismatch,
        isNull,
        reason: 'ترتيب أسماء المستودع يخالف ترتيب الملف — $firstMismatch',
      );
    },
  );

  test(
    '7ب. دليل: نسخة مؤقتة مقتطعة (أول 100 مدخل) تُفشل فحص العدد المثبَّت',
    () async {
      final dir = await tempDir();
      // قصّ الأصل عند نهاية المدخل رقم 100 ثم إغلاقه وإغلاق المصفوفة، بترتيب
      // الملف وتنسيقه نفسه — فيكون التحول في العدد وحده. الأصل لا يُمسّ.
      var cut = assetText.indexOf('\n  }');
      for (var i = 1; i < 100; i++) {
        cut = assetText.indexOf('\n  }', cut + 1);
      }
      final copy = File('${dir.path}/madhabV2.json');
      await copy.writeAsString(
        '${assetText.substring(0, cut)}\n  }\n]',
        flush: true,
      );
      final copyText = copy.readAsStringSync();
      final copyEntries = _entriesOf(copyText);
      expect(copyEntries, hasLength(100), reason: 'القصّ لم يطبق كما قُصد');
      expect(
        formatViolations(copyText),
        isEmpty,
        reason: 'التحول في العدد وحده لا في التنسيق',
      );

      // التعبير نفسه الذي يوقف الاختبار 7 يذكر العدد الفعلي والمتوقع.
      final violations = entryCountViolations(
        'النسخة المقتطعة',
        copyEntries.length,
      );
      expect(violations, hasLength(1), reason: '$violations');
      expect(violations.single, contains('100'));
      expect(violations.single, contains('$_expectedEntries'));
    },
  );

  test(
    '8. التنسيق: مسافتان بادئة لكل مستوى، وترتيب الحقول country, code, cals, params, madhab، ولا سطر جديد في نهاية الملف',
    () {
      final violations = formatViolations(assetText);
      expect(violations, isEmpty, reason: violations.join('\n'));
    },
  );

  test(
    '8ب. formatViolations: النص السليم بلا مخالفات، وأربع تحولات تُكتشف برقم سطرها',
    () {
      expect(formatViolations(_soundText), isEmpty);

      // كل تحول: دالته، وأرقام أسطر المخالفات التي يجب أن تُذكر.
      final mutations = <String, (String Function(String), Set<int>)>{
        'سطر جديد أخير': ((text) => '$text\n', {17}),
        'ثلاث مسافات لحقل': (
          (text) =>
              text.replaceFirst('\n    "code": "AL"', '\n   "code": "AL"'),
          {4},
        ),
        'تبديل ترتيب code وcals': (
          (text) => text.replaceFirst(
            '    "code": "AL",\n    "cals": "A",\n',
            '    "cals": "A",\n    "code": "AL",\n',
          ),
          {4, 5},
        ),
        'CRLF': ((text) => text.replaceAll('\n', '\r\n'), {1}),
      };
      for (final mutation in mutations.entries) {
        final mutated = mutation.value.$1(_soundText);
        expect(
          mutated == _soundText,
          isFalse,
          reason: '${mutation.key}: التحول لم يُطبَّق',
        );
        final violations = formatViolations(mutated);
        expect(violations, isNotEmpty, reason: '${mutation.key}: لم يُكتشف');
        for (final line in mutation.value.$2) {
          expect(
            violations.any((v) => v.contains('السطر $line:')),
            isTrue,
            reason: '${mutation.key}: لا مخالفة تذكر السطر $line — $violations',
          );
        }
      }
    },
  );

  test(
    '9. دليل التحول: تكرار اسم دولة في نسخة مؤقتة يشير إليه الدالة المساعدة لا إلى قائمة السماح',
    () async {
      final dir = await tempDir();
      // الضحية أول مدخل (بترتيب الملف) اسمه ليس في تكرار معروف، والرمز أول رمز
      // غير مستعمل — اختيار ديناميكي بترتيب ثابت كما يُختار المانح في 07/8.
      // النسخة تحمل مدخلًا ثانيًا باسم الضحية وحقوله، فلا يكون التكرار الجديد
      // إلا في الاسم. الأصل لا يُمسّ.
      final victim = entries.firstWhere(
        (entry) => !_knownDuplicateCountries.contains(
          (entry['country'] as String).trim().toLowerCase(),
        ),
      );
      final freshCode = _unusedCode(
        valuesOf(
          entries,
          'code',
        ).where((value) => value.trim().isNotEmpty).toSet(),
      );
      final injected = [
        for (final field in _fields)
          '    ${jsonEncode(field)}: '
              '${jsonEncode(field == 'code' ? freshCode : victim[field])}',
      ].join(',\n');
      final copy = File('${dir.path}/madhabV2.json');
      await copy.writeAsString(
        '${assetText.substring(0, assetText.length - 2)},\n  {\n'
        '$injected\n  }\n]',
        flush: true,
      );
      final copyText = copy.readAsStringSync();
      final copyEntries = _entriesOf(copyText);

      final originalDuplicates = duplicateNames(valuesOf(entries, 'country'));
      final copyDuplicates = duplicateNames(valuesOf(copyEntries, 'country'));
      // الجديد خارج قائمة السماح هو ما يوقف الاختبار 2.
      final added = copyDuplicates.difference(_knownDuplicateCountries);
      final copyCodes = duplicatesOf(
        valuesOf(copyEntries, 'code').where((code) => code.trim().isNotEmpty),
      ).difference(_knownDuplicateCodes);

      // الأصل لا يُنتج تكرارًا خارج قائمة السماح، والنسخة تُنتج واحدًا هو
      // اسم الضحية المطبَّع — فيوقفه الاختبار 2.
      expect(
        originalDuplicates.difference(_knownDuplicateCountries),
        isEmpty,
        reason: 'الأصل بلا تكرار جديد',
      );

      expect(copyEntries, hasLength(entries.length + 1));
      expect(added, {(victim['country'] as String).trim().toLowerCase()});
      expect(
        formatViolations(copyText),
        isEmpty,
        reason: 'التحول في الاسم وحده لا في التنسيق',
      );
      expect(copyCodes, isEmpty);
    },
  );
}

/// مفاتيح كل مدخل بالترتيب المتفق عليه.
const List<String> _fields = ['country', 'code', 'cals', 'params', 'madhab'];

/// تعارض معروف يُحسم في 06-ج: مدخلان باسم «United Arab Emirates» (أم القرى
/// ثم دبي)، وأول مطابقة تفوز في `byName`.
const Set<String> _knownDuplicateCountries = {'united arab emirates'};

/// الرموز المكررة الموثَّقة مؤقتًا (قرار 06/5): `AE` للإمارات، و`US` لـ«USA»
/// و«United States».
const Set<String> _knownDuplicateCodes = {'AE', 'US'};

/// مداخل بلا رمز مسجَّلة تاريخيًا: «Karachi» مدينة لا دولة.
const Set<String> _knownCodeless = {'Karachi'};

/// المذهبان المعروفان في الملف.
const Set<String> _madhabs = {'Hanafi', 'Shafi'};

/// عدد المداخل المتوقع — يُحدَّث عمدًا مع كل إضافة/حذف يعتمدها المستخدم
/// (06-ج) ولا يتبدَّل تلقائيًا.
const int _expectedEntries = 184;

/// نص مصطنع لمدخلين سليمين على هيئة الملف (16 سطرًا) — لاختبار
/// [formatViolations] بلا ملفات.
const String _soundText =
    '[\n'
    '  {\n'
    '    "country": "Alpha",\n'
    '    "code": "AL",\n'
    '    "cals": "A",\n'
    '    "params": "kuwait",\n'
    '    "madhab": "Shafi"\n'
    '  },\n'
    '  {\n'
    '    "country": "Beta",\n'
    '    "code": "BT",\n'
    '    "cals": "B",\n'
    '    "params": "qatar",\n'
    '    "madhab": "Hanafi"\n'
    '  }\n'
    ']';

final RegExp _codePattern = RegExp(r'^[A-Z]{2}$');

/// مدخل نص الملف كخرائط — يرمي إن لم يكن مصفوفة خرائط.
List<Map<String, dynamic>> _entriesOf(String text) => [
  for (final entry in jsonDecode(text) as List<dynamic>)
    Map<String, dynamic>.from(entry as Map<dynamic, dynamic>),
];

/// القيم المتكررة في [values] كما هي بعد trim — لرموز الدولة بحروفها الكبيرة.
Set<String> duplicatesOf(Iterable<String> values) {
  final seen = <String>{};
  final duplicates = <String>{};
  for (final value in values) {
    if (!seen.add(value.trim())) duplicates.add(value.trim());
  }
  return duplicates;
}

/// الأسماء المكررة المطبَّعة (trim + toLowerCase) في [names] — مفتاح بحث
/// `byName`. والمكرَّر خارج قائمة السماح هو ما يوقف الاختبار.
Set<String> duplicateNames(Iterable<String> names) =>
    duplicatesOf(names.map((name) => name.toLowerCase()));

/// مخالفة عدد المداخل [count] في [source] مقابل [_expectedEntries] — فارغة
/// إن طابقه.
List<String> entryCountViolations(String source, int count) => [
  if (count != _expectedEntries)
    'عدد مداخل $source $count ≠ المتوقع $_expectedEntries',
];

/// أول رمز من حرفين بحروف كبيرة غير موجود في [used] — لمدخل التكرار المحقون
/// حتى يكون التكرار الجديد في الاسم وحده.
String _unusedCode(Set<String> used) {
  for (var i = 0; i < 26 * 26; i++) {
    final code = String.fromCharCodes([65 + i ~/ 26, 65 + i % 26]);
    if (!used.contains(code)) return code;
  }
  throw StateError('لا رمز غير مستعمل من حرفين');
}

/// مجلد مؤقت يُحذف بعد الاختبار؛ فشل حذفه ليس فشل اختبار.
Future<Directory> tempDir() async {
  final dir = await Directory.systemTemp.createTemp('aqim_madhab_v2_guard_');
  addTearDown(() async {
    try {
      await dir.delete(recursive: true);
    } on FileSystemException {
      // تجاهل
    }
  });
  return dir;
}

/// مخالفات التنسيق الحرفي في نص الملف [text] — فارغة إن كان على هيئة الأصل:
/// «[» وحده في أول سطر، و«]» وحده في آخر سطر بلا سطر جديد، وكل مدخل بين
/// «  {» و«  }»، وكل حقل في سطر بمسافتين بادئة إضافيتين بترتيب [_fields]،
/// وبلا CR. المخالفات الكلية تُبلَّغ وحدها أولًا لأنها تُفسد قراءة الأسطر.
List<String> formatViolations(String text) {
  final violations = <String>[];
  final lines = text.split('\n');
  void bad(int index, String detail) =>
      violations.add('السطر ${index + 1}: $detail');

  if (text.contains('\r')) bad(0, 'فيه CR (CRLF) والأصل بـLF وحده');
  if (lines.first != '[') bad(0, 'الملف يجب أن يبدأ بـ«[» وحده في السطر الأول');
  if (lines.last != ']') {
    bad(lines.length - 1, 'الملف يجب أن ينتهي بـ«]» بلا سطر جديد (كالأصل)');
  }
  if (violations.isNotEmpty) return violations;

  final fieldLine = RegExp(r'^ {4}"([A-Za-z]+)": "(.*)"(,?)$');
  final closeLine = RegExp(r'^ {2}\}(,?)$');
  var index = 1;
  var entry = 0;
  while (index < lines.length - 1) {
    entry++;
    if (lines[index] != '  {') {
      bad(index, 'المدخل $entry يجب أن يبدأ بـ«  {» — وُجد «${lines[index]}»');
      index++;
      continue;
    }
    index++;

    var fieldsRead = 0;
    while (fieldsRead < _fields.length && index < lines.length - 1) {
      final line = lines[index];
      final match = fieldLine.firstMatch(line);
      if (match == null) {
        bad(
          index,
          'حقل «${_fields[fieldsRead]}» يجب أن يكون في سطر بمسافتين بادئة '
          'إضافيتين («    "${_fields[fieldsRead]}": "…"») — وُجد «$line»',
        );
      } else if (match.group(1) != _fields[fieldsRead]) {
        bad(
          index,
          'ترتيب الحقول: وُجد «${match.group(1)}» وتُوُدِّع '
          '«${_fields[fieldsRead]}»',
        );
      }
      index++;
      fieldsRead++;
    }
    if (fieldsRead < _fields.length) {
      bad(index, 'المدخل $entry: حقول ناقصة قبل نهاية الملف');
      break;
    }
    if (index >= lines.length - 1) {
      bad(index, 'المدخل $entry: «  }» غائب قبل «]»');
      break;
    }
    if (closeLine.firstMatch(lines[index]) == null) {
      bad(index, 'المدخل $entry يجب أن يُغلق بـ«  }» — وُجد «${lines[index]}»');
    }
    index++;
  }
  return violations;
}
