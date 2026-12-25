import 'dart:convert';
import 'dart:io';

import 'package:aqim/core/utils/constants/shared_preferences_constants.dart';
import 'package:aqim/presentation/whats_new/data/whats_new_progress.dart';
import 'package:aqim/presentation/whats_new/data/whats_new_release.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_storage/get_storage.dart';

const _container = 'whatsNewUnit';

const _releases = [
  WhatsNewRelease(version: '1.5.0', build: 42, detailsKey: 'a'),
  WhatsNewRelease(version: '1.6.0', build: 43, detailsKey: 'b'),
];

const _locales = [
  'ar',
  'en',
  'bn',
  'es',
  'fil',
  'id',
  'ku',
  'ms',
  'so',
  'tr',
  'ur',
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempDir;
  late GetStorage box;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('whats_new_test');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (MethodCall call) async => tempDir.path,
        );
    await GetStorage.init(_container);
    box = GetStorage(_container);
  });

  setUp(() async => box.erase());

  tearDownAll(() async {
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  WhatsNewProgress progress() =>
      WhatsNewProgress(storage: box, releases: _releases);

  group('WhatsNewProgress', () {
    test('بلا أي سجل: كل الإصدارات معلّقة ولا سجل', () {
      expect(progress().hasRecord, isFalse);
      expect(progress().pending.map((r) => r.build), [42, 43]);
    });

    test('ترحيل الفهرس القديم 8: رأى 1.5.0 فيبقى 1.6.0 وحده', () async {
      await box.write(LAST_SHOWN_UPDATE_INDEX, 8);
      expect(progress().lastSeenBuild, 42);
      expect(progress().pending.map((r) => r.build), [43]);
    });

    test('ترحيل فهرس أقدم من 8: يُعرض كل ما في السجل', () async {
      await box.write(LAST_SHOWN_UPDATE_INDEX, 7);
      expect(progress().lastSeenBuild, 0);
      expect(progress().pending.map((r) => r.build), [42, 43]);
    });

    test('المفتاح الجديد مقدَّم على القديم', () async {
      await box.write(LAST_SHOWN_UPDATE_INDEX, 1);
      await box.write(LAST_SEEN_WHATS_NEW_BUILD, 43);
      expect(progress().pending, isEmpty);
    });

    test('markSeen يسجّل أحدث بناء فلا يبقى شيء معلّق', () async {
      await progress().markSeen();
      expect(box.read(LAST_SEEN_WHATS_NEW_BUILD), 43);
      expect(progress().pending, isEmpty);
    });

    test('إصدار لاحق يظهر لمن رأى ما قبله', () async {
      await progress().markSeen();
      final next = WhatsNewProgress(
        storage: box,
        releases: const [
          ..._releases,
          WhatsNewRelease(version: '1.7.0', build: 50, detailsKey: 'c'),
        ],
      );
      expect(next.pending.map((r) => r.build), [50]);
    });

    test('التثبيت الجديد يتخطى «ما الجديد»', () async {
      await progress().skipForFreshInstall();
      expect(progress().pending, isEmpty);
    });

    test('skipForFreshInstall لا يمس من له سجل سابق', () async {
      await box.write(LAST_SHOWN_UPDATE_INDEX, 8);
      await progress().skipForFreshInstall();
      expect(box.read(LAST_SEEN_WHATS_NEW_BUILD), isNull);
      expect(progress().pending.map((r) => r.build), [43]);
    });
  });

  test('parseWhatsNewNotes: سطر لكل بند بلا ۞ ولا أسطر فارغة', () {
    expect(parseWhatsNewNotes('۞ أول.\n\n  ۞  ثانٍ.\nثالث بلا علامة.'), [
      'أول.',
      'ثانٍ.',
      'ثالث بلا علامة.',
    ]);
  });

  group('سجل whatsNewReleases', () {
    test('مرتب تصاعديًا بأرقام بناء فريدة', () {
      for (var i = 1; i < whatsNewReleases.length; i++) {
        expect(
          whatsNewReleases[i].build,
          greaterThan(whatsNewReleases[i - 1].build),
        );
      }
    });

    test('أحدث مدخل يطابق إصدار pubspec.yaml ولا يتجاوز رقم بنائه', () {
      final match = RegExp(
        r'^version:\s*(\S+)\+(\d+)\s*$',
        multiLine: true,
      ).firstMatch(File('pubspec.yaml').readAsStringSync())!;
      final latest = whatsNewReleases.last;
      expect(
        latest.version,
        match.group(1),
        reason: 'رُفع إصدار pubspec دون إضافة مدخل له في whatsNewReleases',
      );
      expect(latest.build, lessThanOrEqualTo(int.parse(match.group(2)!)));
    });

    test('كل مفتاح تفاصيل موجود وغير فارغ في اللغات الإحدى عشرة', () {
      for (final locale in _locales) {
        final json =
            jsonDecode(File('assets/locales/$locale.json').readAsStringSync())
                as Map<String, dynamic>;
        for (final release in whatsNewReleases) {
          expect(
            (json[release.detailsKey] as String?)?.trim(),
            isNotEmpty,
            reason: '${release.detailsKey} مفقود في $locale',
          );
          if (release.androidDetailsKey.isEmpty) continue;
          expect(
            (json[release.androidDetailsKey] as String?)?.trim(),
            isNotEmpty,
            reason: '${release.androidDetailsKey} مفقود في $locale',
          );
        }
      }
    });
  });
}
