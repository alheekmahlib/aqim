import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

/// غائب معروف في 9 لغات — تُفرَّغ القائمة تدريجيًا في الإصلاح 07-ب-2 ثم تُحذف.
const Set<String> _knownMissing54 = {
  'add',
  'addSadaqah',
  'amount',
  'beforeFajr',
  'beforeMaghrib',
  'completed',
  'completedJuz',
  'confirm',
  'day',
  'days',
  'download',
  'enterAmount',
  'familyMembers',
  'fastedDay',
  'fastedDays',
  'hijri',
  'iftarReminder',
  'iftarTime',
  'juz',
  'khatmas',
  'lastTenNights',
  'lastTenNightsDesc',
  'markAsFasted',
  'markDayAsFastedConfirm',
  'missedDay',
  'noMissedDays',
  'note',
  'notificationsSection',
  'optional',
  'prepareForIftar',
  'pricePerPerson',
  'qadaDays',
  'qadaSection',
  'quranSection',
  'quranTracker',
  'ramadanNotifications',
  'ramadanTimetable',
  'recentSadaqah',
  'remainingQada',
  'sadaqahDays',
  'sadaqahSection',
  'sadaqahTracker',
  'suhoorReminder',
  'suhoorTime',
  'tapCalendarToAddMissedDays',
  'tapToSelectMissedDays',
  'timeForSuhoor',
  'timetableSection',
  'totalMissedDays',
  'totalSadaqah',
  'totalZakat',
  'zakatCalculator',
  'zakatNote',
  'zakatSection',
};

/// مستعمل غير معرَّف معروف: 11 مفتاحًا مستعملة ساكنًا في الكود + مفتاحا
/// `title` من `religious_event.json` — تُعرَّف تدريجيًا في الإصلاح 07-ب-2 ثم
/// تُحذف القائمة.
const Set<String> _knownUndefined13 = {
  'Day',
  'Days',
  'delete',
  'editHijriDay',
  'eidGreetingContent',
  'eidGreetingContent2',
  'hasPassed',
  'hijriNote',
  'pleaseActivateLocationFirstToShowAdhan',
  'reminders',
  'twoDays',
  // من title في assets/json/religious_event.json
  'arafah',
  'ashura',
};

/// المرجع هو `ar` (لغة الارتداد المعرفة في الكود — قرار 07/1)، و`en` تلزمه
/// تعريفات `ar` نفسها (قرار 07/5).
const String _referenceLocale = 'ar';
const String _englishLocale = 'en';

/// اللغات التسع التي ينقصها الغائب المعروف الـ54.
const Set<String> _nineLocales = {
  'bn',
  'es',
  'fil',
  'id',
  'ku',
  'ms',
  'so',
  'tr',
  'ur',
};

const Set<String> _allLocales = {
  _referenceLocale,
  _englishLocale,
  ..._nineLocales,
};

const String _localesDir = 'assets/locales';
const String _dataEventsPath = 'assets/json/religious_event.json';

/// ملفات تحمل مفاتيح خارجية: تُفحص كغيرها ولا تُنسخ إلى مجلد مؤقت.
const Set<String> _neverCopied = {
  'api_keys.dart',
  'huawei_location_helper.dart',
};

/// مصدر Dart مصغَّر لاختبار المسح: اقتباس مفرد ومزدوج و`.trParams`، ومفاتيح
/// مركَّبة ديناميكيًا يجب ألا تُلتقط، وعضو `.trim` ليس ترجمة.
const String _miniDartSource = r'''
final a = 'greeting'.tr;
final b = "farewell".trParams({'name': 'x'});
final c = 'count'.tr.toUpperCase();
final d = 'qiblaStyle_${style.id}'.tr;
final e = '$name'.tr;
final f = '${list[index]['title']!}'.tr;
final g = 'notAKey'.trim;
''';

/// نص حرفي بلا تركيب `${}` يليه عضو ترجمة من GetX (.tr/.trParams/.trArgs/
/// .trPlural). المفتاح يبدأ بحرف ولا يحوي `$` ولا أقواسًا: فما فيه تركيب
/// ديناميكي (`'qiblaStyle_${style.id}'`، `'${list[index]['title']!}'`) خارج
/// نطاق الفحص (قرار 07/5). الاقتباسان المفرد والمزدوج معًا.
final RegExp _trUsage = RegExp(
  r'''(['"])([A-Za-z](?:\\.|(?!\1)[^\\$\[\]{}\n\r])*)\1\s*\.tr(?:Params|Args|Plural)?(?![A-Za-z0-9_])''',
);

/// حارس تكافؤ مفاتيح الترجمة (الإصلاح 07 — المرحلة أ).
///
/// `ar` هو المرجع: لا مفتاح زائد عنه في أي لغة، والغائب عن كل لغة من التسع
/// داخل قائمة السماح المعروفة الـ54، و`ar` و`en` متكافئان تمامًا، وكل مفتاح
/// مستعمل ساكنًا في `lib/` أو يحمله ملف البيانات معرَّفٌ في الاثنين — إلا
/// قائمة السماح المعروفة الـ13. القائمتان معروفتان ومؤقتتان وتُزالان في
/// 07-ب-2، والاختبار 5 يمنع أن يبقى في قائمة السماح مفتاحٌ نُفِّذت ترجمته.
///
/// الحالة 1 تختبر الدوال المساعدة على ملفات مصغَّرة في مجلد مؤقت، والحالات
/// 2–7 حارس يمرّ على البيانات الحالية، والحالة 8 دليل تحول على نسخ مؤقتة
/// تُحذف بعدها. لا ملف لغة ولا ملف بيانات يُمسّ.
void main() {
  late Map<String, Map<String, String>> localeKeys;
  late Set<String> usedKeys;
  late Set<String> eventTitles;

  setUpAll(() {
    localeKeys = {
      for (final locale in _allLocales)
        locale: loadLocaleKeys(p.join(_localesDir, '$locale.json')),
    };
    usedKeys = usedTranslationKeys('lib');
    eventTitles = dataEventTitles(_dataEventsPath);
  });

  /// مجلد مؤقت يُحذف بعد الاختبار؛ فشل حذفه ليس فشل اختبار.
  Future<Directory> tempDir() async {
    final dir = await Directory.systemTemp.createTemp('aqim_locale_parity_');
    addTearDown(() async {
      try {
        await dir.delete(recursive: true);
      } on FileSystemException {
        // تجاهل
      }
    });
    return dir;
  }

  /// مفاتيح اللغة [locale] الحقيقية (بلا `@`).
  Set<String> keysOf(String locale) => localeKeys[locale]!.keys.toSet();

  test('1أ. loadLocaleKeys: تقصي @meta وترفض القيم غير النصية', () async {
    final dir = await tempDir();
    final file = File('${dir.path}/ar.json');
    await file.writeAsString(
      jsonEncode({
        '@greeting': {'description': 'meta'},
        // وصفي وقيمته نص: يُستبعد لكونه @ بذاته لا لكون قيمته غير نصية.
        '@note': 'نص',
        'greeting': 'مرحبا',
        'farewell': 'وداعا',
        'brokenList': ['a'],
        'brokenNumber': 3,
      }),
    );

    expect(loadLocaleKeys(file.path), {
      'greeting': 'مرحبا',
      'farewell': 'وداعا',
    });

    // ما ليس كائن JSON ليس ملف لغة.
    final notObject = File('${dir.path}/not_object.json')
      ..writeAsStringSync('[1]');
    expect(() => loadLocaleKeys(notObject.path), throwsFormatException);
  });

  test(
    '1ب. usedTranslationKeys: يلتقط الاقتباسين المفرد والمزدوج وtrParams، ويتجاهل المركَّب ديناميكيًا',
    () async {
      final dir = await tempDir();
      final lib = Directory('${dir.path}/lib/nested')
        ..createSync(recursive: true);
      File('${lib.path}/sample.dart').writeAsStringSync(_miniDartSource);
      // ملف بنفس اسم ملف المفاتيح: يجب أن يُتخطى. وغير Dart لا يُفحص.
      File('${lib.path}/api_keys.dart').writeAsStringSync("'hiddenKey'.tr");
      File('${lib.path}/notes.txt').writeAsStringSync("'ignoredKey'.tr");

      expect(usedTranslationKeys('${dir.path}/lib'), {
        'greeting',
        'farewell',
        'count',
      });
    },
  );

  test('1ج. missingKeys: الغائب عن actual مقابل reference', () {
    expect(missingKeys(reference: {'a', 'b', 'c'}, actual: {'b', 'z'}), {
      'a',
      'c',
    });
    expect(missingKeys(reference: {'a'}, actual: {'a'}), isEmpty);
  });

  test(
    '1د. dataEventTitles: يلتقط title النصية في أي عمق ويتجاهل غير النصية',
    () async {
      final dir = await tempDir();
      final file = File('${dir.path}/events.json');
      await file.writeAsString(
        jsonEncode({
          'events': [
            {
              'title': 'EidAl-Fitr',
              'sub': {'title': 'eidGreetingContent'},
            },
            {'title': 3, 'other': 'text'},
            {'title': null, 'name': 'x'},
            {'title': 'eidGreetingContent'},
          ],
        }),
      );

      expect(dataEventTitles(file.path), {'EidAl-Fitr', 'eidGreetingContent'});
    },
  );

  test('2. 11 ملف لغة موجودة وتُحلَّل، وكل مفتاح حقيقي قيمته نص غير فارغ', () {
    final onDisk = Directory(_localesDir)
        .listSync()
        .whereType<File>()
        .map((file) => p.basename(file.path))
        .where((name) => name.endsWith('.json'))
        .toSet();
    expect(
      onDisk,
      _allLocales.map((locale) => '$locale.json').toSet(),
      reason: 'ملفات اللغة على القرص تخالف القائمة المتوقعة',
    );

    final violations = <String>[];
    for (final locale in _allLocales) {
      final decoded = jsonDecode(
        File(p.join(_localesDir, '$locale.json')).readAsStringSync(),
      );
      if (decoded is! Map<dynamic, dynamic>) {
        violations.add('$locale: الجذر ليس كائن JSON');
        continue;
      }
      for (final MapEntry<dynamic, dynamic> entry in decoded.entries) {
        final key = entry.key as String;
        if (key.startsWith('@')) continue;
        final value = entry.value;
        if (value is! String) {
          violations.add('$locale: «$key» قيمته ${value.runtimeType}');
        } else if (value.trim().isEmpty) {
          violations.add('$locale: «$key» قيمته نص فارغ');
        }
      }
    }
    expect(violations, isEmpty, reason: violations.join('\n'));
  });

  test(
    '2ب. لا مفتاح مكرَّر في ملف لغة واحد: المفتاح الجذري سطر بمسافتين ثم «"مفتاح"»',
    () {
      // jsonDecode يُسقط الأول بصمت ويُبقي الأخير، فالتكرار لا يُرى في النتيجة
      // المحلَّلة — يُفحص النص الخام.
      final violations = <String>[];
      for (final locale in _allLocales) {
        final text = File(
          p.join(_localesDir, '$locale.json'),
        ).readAsStringSync();
        for (final key in duplicateRootKeys(text)) {
          violations.add('$locale: $key (مفتاح جذري مكرَّر)');
        }
        // ضد النجاح الأجوف: المسح يرى المفاتيح الجذرية فعلًا — أسطرها بعدد
        // مفاتيح الكائن الجذري، والتكرار يرفع عدد الأسطر فوق عدد المفاتيح.
        final rootLines = text.split('\n').where(_rootKeyLine.hasMatch).length;
        final rootKeys = (jsonDecode(text) as Map<dynamic, dynamic>).length;
        if (rootLines != rootKeys) {
          violations.add(
            '$locale: أسطر المفاتيح الجذرية $rootLines ≠ '
            'مفاتيح الكائن الجذري $rootKeys',
          );
        }
      }
      expect(
        violations,
        isEmpty,
        reason:
            'مفاتيح جذرية مكرَّرة (اللغة: المفتاح):\n${violations.join('\n')}',
      );
    },
  );

  test(
    '2ج. دليل: نسخة مؤقتة من ar.json أُضيف إليها سطر مفتاح جذري مكرَّر فتُكتشف',
    () async {
      // التعبير يطابق أول سطر فقط في النص الكامل (بلا multiLine)، فيُقرأ سطرًا
      // سطرًا كما في duplicateRootKeys.
      int rootLines(String text) =>
          text.split('\n').where(_rootKeyLine.hasMatch).length;
      final dir = await tempDir();
      final copy = await File(
        p.join(_localesDir, '$_referenceLocale.json'),
      ).copy(p.join(dir.path, '$_referenceLocale.json'));
      final text = copy.readAsStringSync();
      expect(text.startsWith('{\n'), isTrue, reason: 'الملف يبدأ بـ«{» وسطر');
      expect(duplicateRootKeys(text), isEmpty, reason: 'الأصل بلا تكرار جذري');
      expect(rootLines(text), greaterThan(0), reason: 'المسح يرى المفاتيح');

      // أول مفتاح جذري في النسخة يُكرَّر كسطر أول داخل الكائن الجذري. الأصل
      // لا يُمسّ.
      final key = text
          .split('\n')
          .map(_rootKeyLine.firstMatch)
          .firstWhere((match) => match != null)!
          .group(1)!;
      await copy.writeAsString(
        text.replaceFirst('{\n', '{\n  ${jsonEncode(key)}: "مكرَّر",\n'),
        flush: true,
      );
      final copyText = copy.readAsStringSync();
      // الإشارتان اللتان يوقف بهما الاختبار 2ب: الاسم المكرَّر (اللغة:
      // المفتاح)، وارتفاع عدد أسطر المفاتيح الجذرية فوق عدد المفاتيح.
      expect(rootLines(copyText), rootLines(text) + 1);
      final reported = [
        for (final duplicated in duplicateRootKeys(copyText))
          '$_referenceLocale: $duplicated',
      ];
      expect(reported, ['$_referenceLocale: $key']);
    },
  );

  test('3. لا مفتاح زائد: مفاتيح كل لغة ⊆ مفاتيح ar', () {
    final reference = keysOf(_referenceLocale);
    final extras = <String>[
      for (final locale in _allLocales)
        if (locale != _referenceLocale)
          for (final key in keysOf(locale).difference(reference))
            '$locale: $key',
    ];
    expect(
      extras,
      isEmpty,
      reason: 'مفاتيح زائدة عن ar:\n${extras.join('\n')}',
    );
  });

  test(
    '4. الغائب ⊆ قائمة السماح: لكل لغة من التسعة missingKeys(ar, lang) ⊆ الـ54',
    () {
      final reference = keysOf(_referenceLocale);
      final added = <String>[
        for (final locale in _nineLocales)
          for (final key in missingKeys(
            reference: reference,
            actual: keysOf(locale),
          ).difference(_knownMissing54))
            '$locale: $key',
      ];
      expect(
        added,
        isEmpty,
        reason: 'مفاتيح غابت حديثًا (اللغة: المفتاح):\n${added.join('\n')}',
      );
    },
  );

  test(
    '5. قائمة السماح ليست قديمة: كل عنصر من الـ54 لا يزال غائبًا فعلًا عن التسعة',
    () {
      final stale = <String>[
        for (final key in _knownMissing54)
          for (final locale in _nineLocales)
            if (localeKeys[locale]!.containsKey(key)) '$key (تُرجم في $locale)',
      ];
      expect(
        stale,
        isEmpty,
        reason:
            'مفاتيح نُفِّذت ترجمتها ويجب حذفها من _knownMissing54:\n'
            '${stale.join('\n')}',
      );
    },
  );

  test('6. ar وen متكافئان تمامًا في الاتجاهين', () {
    final ar = keysOf(_referenceLocale);
    final en = keysOf(_englishLocale);
    final notInEn = missingKeys(reference: ar, actual: en);
    final notInAr = missingKeys(reference: en, actual: ar);
    expect(notInEn, isEmpty, reason: 'في ar ولا يوجد في en: $notInEn');
    expect(notInAr, isEmpty, reason: 'في en ولا يوجد في ar: $notInAr');
  });

  test(
    '7. المستعمل معرَّف: (المستعمل ساكنًا في lib ∪ عناوين religious_event) ⊆ ar و⊆ en إلا الـ13',
    () {
      final used = usedKeys.union(eventTitles);
      final notInAr = used
          .difference(keysOf(_referenceLocale))
          .difference(_knownUndefined13);
      final notInEn = used
          .difference(keysOf(_englishLocale))
          .difference(_knownUndefined13);
      expect(
        notInAr,
        isEmpty,
        reason: 'مفاتيح مستعملة بلا تعريف في ar: $notInAr',
      );
      expect(
        notInEn,
        isEmpty,
        reason: 'مفاتيح مستعملة بلا تعريف في en: $notInEn',
      );
    },
  );

  test('7ب. _knownUndefined13: مرساة في الكود وملف البيانات، وفحص قدامة', () {
    // المرساة: القائمة ليست وهمًا — مسح lib الحقيقي يضم الأحد عشر، وعناوين
    // المناسبات تضم الاثنين، ولا عنصر خارج المصدرين.
    final fromCode = _knownUndefined13.intersection(usedKeys);
    final fromData = _knownUndefined13.intersection(eventTitles);
    final unanchored = _knownUndefined13.difference(fromCode.union(fromData));
    expect(unanchored, isEmpty, reason: 'بلا مرساة: $unanchored');
    expect(
      fromCode,
      hasLength(11),
      reason: 'المستعمل ساكنًا في lib يجب أن يكون الأحد عشر — $fromCode',
    );
    expect(
      fromData,
      hasLength(2),
      reason: 'عناوين المناسبات يجب أن تكون اثنين — $fromData',
    );

    // القدامة: من عُرِّف في ar وen معًا لم يعد استثناءً ويُحذف من القائمة.
    final stale = <String>[
      for (final key in _knownUndefined13)
        if (keysOf(_referenceLocale).contains(key) &&
            keysOf(_englishLocale).contains(key))
          key,
    ];
    expect(
      stale,
      isEmpty,
      reason:
          'عناصر عُرِّفت في ar وen معًا ويجب حذفها من _knownUndefined13: '
          '$stale',
    );
  });

  test(
    '8. دليل التحول: حذف مفتاح مستعمل من نسخة ar.json تُظهره الدوال المساعدة غير معرَّف',
    () async {
      final dir = await tempDir();
      final locales = Directory(p.join(dir.path, 'locales'))..createSync();
      final lib = Directory(p.join(dir.path, 'lib'))..createSync();
      // نسخ من الأصول (لا تُمسّ): ar.json وملف Dart واحد كل مفاتيحه الساكنة
      // معرَّفة في ar، فيكون الحذف خللًا جديدًا صافيًا.
      final arCopy = await File(
        p.join(_localesDir, '$_referenceLocale.json'),
      ).copy(p.join(locales.path, '$_referenceLocale.json'));
      final donor = _donorFile(keysOf(_referenceLocale));
      await donor.copy(p.join(lib.path, p.basename(donor.path)));

      final used = usedTranslationKeys(lib.path);
      final before = missingKeys(
        reference: used,
        actual: loadLocaleKeys(arCopy.path).keys.toSet(),
      );
      // الضحية أول مفتاح مستعمل بترتيب ثابت، فلا يختلف الاختبار بين تشغيل وآخر.
      final victim = (used.toList()..sort()).first;
      final mutated =
          jsonDecode(arCopy.readAsStringSync()) as Map<dynamic, dynamic>;
      mutated
        ..remove(victim)
        ..remove('@$victim');
      await arCopy.writeAsString(
        const JsonEncoder.withIndent('  ').convert(mutated),
        flush: true,
      );

      final after = missingKeys(
        reference: used,
        actual: loadLocaleKeys(arCopy.path).keys.toSet(),
      );

      expect(used, isNotEmpty);
      expect(before, isEmpty);
      expect(after, {victim});
    },
  );
}

/// المفاتيح الحقيقية (بلا @) في ملف لغة، مع قيمها. المفاتيح الوصفية `@…`
/// مقصية (قرار 07/2)، والقيم غير النصية مرفوضة ولا تدخل النتيجة. يرمي
/// [FormatException] إن لم يكن الملف كائن JSON.
Map<String, String> loadLocaleKeys(String filePath) {
  final decoded = jsonDecode(File(filePath).readAsStringSync());
  if (decoded is! Map<dynamic, dynamic>) {
    throw FormatException('ملف اللغة يجب أن يكون كائن JSON', filePath);
  }
  final keys = <String, String>{};
  decoded.forEach((dynamic key, dynamic value) {
    if (key is String && !key.startsWith('@') && value is String) {
      keys[key] = value;
    }
  });
  return Map<String, String>.unmodifiable(keys);
}

/// مفاتيح المستعملة ساكنًا في الكود تحت [libDir]: 'key'.tr و"key".trParams(
Set<String> usedTranslationKeys(String libDir) => {
  for (final file in _dartFiles(libDir))
    ..._staticKeysIn(file.readAsStringSync()),
};

/// مفاتيح يحملها ملف بيانات: كل قيمة نصية لحقل title في أي عمق.
Set<String> dataEventTitles(String jsonPath) {
  final titles = <String>{};
  void collect(Object? node) {
    if (node is Map<dynamic, dynamic>) {
      node.forEach((dynamic key, dynamic value) {
        if (key == 'title' && value is String) titles.add(value);
        collect(value);
      });
    } else if (node is List<dynamic>) {
      for (final item in node) {
        collect(item);
      }
    }
  }

  collect(jsonDecode(File(jsonPath).readAsStringSync()));
  return titles;
}

/// الغائب عن لغة مقابل المرجع.
Set<String> missingKeys({
  required Set<String> reference,
  required Set<String> actual,
}) => reference.difference(actual);

/// سطر مفتاح جذري في نص ملف لغة: مسافتان ثم «"مفتاح"» ثم نقطتان. ما هو أعمق
/// (المفاتيح المتداخلة داخل كائنات «@…») لا يطابق.
final RegExp _rootKeyLine = RegExp(r'^ {2}"((?:\\.|[^"\\])*)"\s*:');

/// المفاتيح الجذرية المكرَّرة في نص ملف لغة خام [text] كما هي (بلا تطبيع):
/// jsonDecode يُسقط الأول بصمت ويُبقي الأخير، فلا يُرى التكرار في النتيجة
/// المحلَّلة.
Set<String> duplicateRootKeys(String text) {
  final seen = <String>{};
  final duplicates = <String>{};
  for (final line in text.split('\n')) {
    final match = _rootKeyLine.firstMatch(line);
    if (match != null && !seen.add(match.group(1)!)) {
      duplicates.add(match.group(1)!);
    }
  }
  return duplicates;
}

/// ملفات Dart تحت [dir] بترتيب المسارات. يُتخطى `api_keys.dart` صراحةً: يحوي
/// مفاتيح سرية لا شأن لهذا الفحص بها.
List<File> _dartFiles(String dir) {
  final files = <File>[];
  void collect(Directory directory) {
    final entities = directory.listSync()
      ..sort((a, b) => a.path.compareTo(b.path));
    for (final entity in entities) {
      if (entity is File) {
        if (entity.path.endsWith('.dart') &&
            p.basename(entity.path) != 'api_keys.dart') {
          files.add(entity);
        }
      } else if (entity is Directory) {
        collect(entity);
      }
    }
  }

  collect(Directory(dir));
  return files;
}

/// المفاتيح المستعملة ساكنًا في نص Dart واحد — شرح النمط عند [_trUsage].
Set<String> _staticKeysIn(String source) => {
  for (final match in _trUsage.allMatches(source))
    (match.group(2) ?? '')
        .replaceAll(r"\'", "'")
        .replaceAll(r'\"', '"')
        .replaceAll(r'\\', r'\'),
};

/// أول ملف Dart في `lib/` (بترتيب المسارات) كل مفاتيحه الساكنة معرَّفة في
/// [defined] — فحذف أيٍّ منها من نسخة `ar.json` خللٌ جديد صافٍ.
File _donorFile(Set<String> defined) => _dartFiles('lib').firstWhere((file) {
  if (_neverCopied.contains(p.basename(file.path))) return false;
  final keys = _staticKeysIn(file.readAsStringSync());
  return keys.isNotEmpty && defined.containsAll(keys);
}, orElse: () => fail('لا ملف Dart في lib/ كل مفاتيحه الساكنة معرَّفة'));
