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
/// وقوائم السماح هنا معروفة ومؤقتة وتُحسم في 06-ج؛ وما اعتُمد فيه (الـ14 حنفية، وتصحيح cals والأسماء، والمداخل الـ62) مثبَّت في الحالات 10–13.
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

  test(
    '10. المذهب كما اعتُمد في 06-ج (§4.ب خيار ب): الـ26 القديمة والـ14 الجديدة حنفية ولا سواهن',
    () {
      final approved = _hanafiCodesText.split(RegExp(r'\s+'));
      expect(approved, hasLength(40), reason: '26 قديمة + 14 معتمدة');
      expect(approved.toSet(), hasLength(40), reason: 'بلا رمز مكرر في الثابت');
      final hanafi = {
        for (final entry in entries)
          if (entry['madhab'] == 'Hanafi') entry['code'] as String,
      };
      final newlyMissing = approved.toSet().difference(hanafi);
      final notApproved = hanafi.difference(approved.toSet());
      expect(
        newlyMissing,
        isEmpty,
        reason: 'من ينبغي أن يكون حنفيًّا وليس كذلك: $newlyMissing',
      );
      expect(
        notApproved,
        isEmpty,
        reason:
            'مدخل حنفي لم يعتمده المستخدم (06-ج: الـ14 وحدها): $notApproved',
      );
    },
  );

  test(
    '11. params لا يتغير (06-ج): المداخل غير الاحتياطية معروفة بالرمز والاسم والطريقة، وما عداها رابطة العالم',
    () {
      final nonFallback = [
        for (final entry in entries)
          if (entry['params'] != 'muslim_world_league')
            '${entry['code']}|${entry['country']}|${entry['params']}',
      ]..sort();
      expect(
        nonFallback,
        orderedEquals(_nonFallbackParams),
        reason: 'params تغيّر في مدخل، أو مدخل خرج من الاحتياطي أو دخل فيه',
      );
    },
  );

  test(
    '12. cals يطابق params بصيغة الملف لهذه القيمة (06-ج §5)، إلا استثناءً معروفة',
    () {
      final violations = <String>[];
      final exceptionsSeen = <String>{};
      for (final entry in entries) {
        final key = '${entry['code']}|${entry['country']}';
        final label = _calsFor[entry['params']];
        // طريقة لها صيغة واحدة في الملف لا تُقاس.
        if (label == null) continue;
        if (entry['cals'] == label) continue;
        if (_calsExceptions.contains(key)) {
          exceptionsSeen.add(key);
          continue;
        }
        violations.add(
          '«${entry['country']}»: cals = «${entry['cals']}» والمتوقع «$label»',
        );
      }
      expect(violations, isEmpty, reason: violations.join('\n'));
      final stale = _calsExceptions.difference(exceptionsSeen);
      expect(stale, isEmpty, reason: 'استثناءات cals لم تعد قائمة: $stale');
    },
  );

  test(
    '13. المداخل المضافة في 06-ج (§7): رموزها الـ62 معتمدة وفريدة، بقيم الاحتياطي، ملحقة بعد «Karachi» ومرتبة أبجديًا بالاسم',
    () {
      final existing = entries.take(_existingEntries).toList();
      final added = entries.skip(_existingEntries).toList();
      expect(
        existing.last['country'],
        'Karachi',
        reason:
            'المداخل القديمة $_existingEntries) أولًا كما كانت وآخرها Karachi',
      );

      final approved = _addedCodesText.split(RegExp(r'\s+'));
      expect(approved, hasLength(62));
      expect(approved.toSet(), hasLength(62), reason: 'بلا رمز مكرر في الثابت');
      final addedCodes = [for (final entry in added) entry['code'] as String]
        ..sort();
      expect(
        addedCodes,
        orderedEquals(approved.toList()..sort()),
        reason: 'الرموز المضافة (مرتبة) لا تطابق المعتمد',
      );
      final oldCodes = {for (final entry in existing) entry['code'] as String}
        ..remove('');
      expect(
        addedCodes.toSet().intersection(oldCodes),
        isEmpty,
        reason: 'رمز مضاف يكرر رمزًا قديمًا',
      );

      final names = [for (final entry in added) entry['country'] as String];
      expect(
        names,
        orderedEquals([...names]..sort()),
        reason: 'المداخل المضافة مرتبة أبجديًا بالاسم',
      );

      final notFallback = [
        for (final entry in added)
          if (entry['params'] != 'muslim_world_league' ||
              entry['madhab'] != 'Shafi' ||
              entry['cals'] != 'Muslim World League')
            '${entry['code']} ${entry['country']}: '
                '${entry['params']}/${entry['madhab']}/${entry['cals']}',
      ];
      expect(
        notFallback,
        isEmpty,
        reason: 'مدخل مضاف ليس بقيم الاحتياطي:\n${notFallback.join('\n')}',
      );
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
/// (06-ج) ولا يتبدَّل تلقائيًا: 246 = 184 القائمة قبل 06-ج + 62 مدخلًا أضيفت فيه (§7).
const int _expectedEntries = 246;

/// عدد المداخل قبل إضافات 06-ج — أول موضع للمداخل المضافة.
const int _existingEntries = 184;

/// الرموز الحنفية كلها بعد 06-ج (مثبَّتة بالرمز): الـ26 القديمة، والـ14 التي
/// اعتمد المستخدم مذهبًا حنفيًّا (§4.ب خيار ب — النص الصريح وحده) بعدما كانت
/// شافعية. لا تتغير قيمة `madhab` في مدخل آخر ولا ترجع واحدة منها بصمت.
const String _hanafiCodesText =
    // الـ26 القديمة (§4.أ)
    'BG CA CY CZ DK EE FI GR HU IN IE IT LV LT LU NL NO PL PT RO SK SI ES SE CH GB '
    // الـ14 المعتمدة في 06-ج (§4.ب خيار ب): جنوب آسيا
    'AF BD NP PK '
    // آسيا الوسطى
    'KG KZ TJ TM UZ '
    // البلقان وتركيا
    'AL BA TR XK '
    // المحيط الهندي
    'MU';

/// المداخل التي `params` فيها ليس الاحتياطي (رابطة العالم الإسلامي)، «الرمز|الاسم|
/// params» مرتبة. القائمة تغطي كل مدخل: من خرج من الاحتياطي يظهر فيها ومن دخل
/// فيه يختفي، وتغيّر قيمة يغيّر السطر — و`params` لا يتغير إلا بموافقة
/// المستخدم (06-ج: بلا تغيير).
const List<String> _nonFallbackParams = [
  'AE|United Arab Emirates|dubai',
  'AE|United Arab Emirates|umm_al_qura',
  'BH|Bahrain|umm_al_qura',
  'CA|Canada|north_america',
  'EG|Egypt|egyptian',
  'GB|United Kingdom|north_america',
  'JO|Jordan|umm_al_qura',
  'KG|Kyrgyzstan|umm_al_qura',
  'KW|Kuwait|kuwait',
  'LY|Libya|egyptian',
  'NG|Nigeria|egyptian',
  'OM|Oman|umm_al_qura',
  'QA|Qatar|qatar',
  'SA|Saudi Arabia|umm_al_qura',
  'SD|Sudan|egyptian',
  'SS|South Sudan|egyptian',
  'SY|Syria|umm_al_qura',
  'TR|Turkey|turkey',
  'US|USA|north_america',
  'US|United States|north_america',
  'YE|Yemen|umm_al_qura',
  '|Karachi|karachi',
];

/// تسمية `cals` المعتمدة لكل قيمة `params` لها أكثر من مدخل في الملف: تسمية
/// تطابق الطريقة الفاعلة (06-ج، §5). الطرق ذات المدخل الواحد (turkey وdubai
/// وkarachi) لا تُقاس.
const Map<String, String> _calsFor = {
  'muslim_world_league': 'Muslim World League',
  'umm_al_qura': 'Umm al-Qura, Makkah',
  'north_america': 'Islamic Society of North America',
  'egyptian': 'Egyptian General Authority of Survey',
  'kuwait': 'Kuwait',
  'qatar': 'Qatar',
};

/// استثناء [_calsFor] الباقي عمدًا («الرمز|الاسم»): تسمية «United States»
/// (ت-1 من ملحق §5) لم تُصحَّح في 06-ج فصفها على قائمة «لا تُمسّ». ما لم يعد
/// قائمًا منها يُحذف.
const Set<String> _calsExceptions = {'US|United States'};

/// رموز المداخل الـ62 المضافة في 06-ج (§7): مفصولة بمسافة. كلها ISO 3166-1
/// alpha-2 وكانت غائبة؛ وقيمها الاحتياطي (رابطة العالم + شافعي).
const String _addedCodesText =
    // §7.أ: الأعضاء في الأمم المتحدة والمراقبان (فلسطين والكرسي الرسولي)
    'PS VA AD IS LI ME MK RS '
    'SM BN IL LA MN TL CI CV '
    'KM ML LS ST FM KI MH NR '
    'PW TO TV VU WS KN '
    // §7.ب: الأقاليم، إلا السبعة التي علّمها الاقتراح بلا سكان دائمين
    'AS AX BL BM BQ CC CK CW '
    'CX EH FO GG GL GP GU JE '
    'MF MO MP NC NF NU PF PM '
    'PN RE SH SJ SX TK WF YT';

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
