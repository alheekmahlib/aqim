import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:aqim/core/utils/helpers/app_themes.dart';
import 'package:aqim/presentation/controllers/general/general_controller.dart';
import 'package:aqim/presentation/whats_new/whats_new.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

/// متحكم بلا آثار جانبية: onInit الأصلي يقرأ GeneralController ويكتب التخزين.
class _TestWhatsNewController extends WhatsNewController {
  @override
  // ignore: must_call_super
  void onInit() {}
}

class _TestGeneralController extends GeneralController {
  @override
  // ignore: must_call_super
  void onInit() {}
}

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

/// لقطات PNG اختيارية للمراجعة البصرية: `WHATS_NEW_SHOTS=<مجلد> flutter test ...`.
final String? _shotsDir = Platform.environment['WHATS_NEW_SHOTS'];

Future<void> _loadFonts() async {
  final cairo = FontLoader('cairo');
  for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
    cairo.addFont(rootBundle.load('assets/fonts/Cairo-$weight.ttf'));
  }
  await cairo.load();
  final flutterRoot = Platform.environment['FLUTTER_ROOT'];
  final icons = File(
    '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
  );
  if (flutterRoot != null && icons.existsSync()) {
    final loader = FontLoader('MaterialIcons')
      ..addFont(Future.value(ByteData.sublistView(icons.readAsBytesSync())));
    await loader.load();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempDir;

  final translations = <String, Map<String, String>>{};

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('whats_new_render');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (MethodCall call) async => tempDir.path,
        );
    await GetStorage.init();
    for (final locale in _locales) {
      translations[locale] =
          (jsonDecode(File('assets/locales/$locale.json').readAsStringSync())
                  as Map<String, dynamic>)
              .map((k, v) => MapEntry(k, '$v'));
    }
    await _loadFonts();
  });

  tearDownAll(() async {
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  setUp(() {
    Get.put<GeneralController>(_TestGeneralController());
    Get.put<WhatsNewController>(_TestWhatsNewController());
  });

  tearDown(Get.reset);

  final boundaryKey = GlobalKey();

  Future<void> pumpScreen(
    WidgetTester tester, {
    required String locale,
    required List<WhatsNewRelease> releases,
    Size size = const Size(390, 844),
  }) async {
    Get.locale = Locale(locale);
    tester.view.physicalSize = size * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      GetMaterialApp(
        theme: blueTheme,
        translationsKeys: translations,
        locale: Locale(locale),
        debugShowCheckedModeBanner: false,
        home: RepaintBoundary(
          key: boundaryKey,
          child: Scaffold(
            backgroundColor: blueTheme.colorScheme.primary,
            // شاشة البداية تفرض الاتجاه من اليمين إلى اليسار لكل اللغات.
            body: SafeArea(
              child: Directionality(
                textDirection: TextDirection.rtl,
                child: Align(child: WhatsNewScreen(newFeatures: releases)),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> shoot(WidgetTester tester, String name) async {
    final dir = _shotsDir;
    if (dir == null) return;
    await tester.runAsync(() async {
      final boundary =
          boundaryKey.currentContext!.findRenderObject()!
              as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 3);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      File('$dir/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
    });
  }

  for (final locale in _locales) {
    testWidgets('يُرسم أحدث إصدار بلا فيض ($locale)', (tester) async {
      await pumpScreen(
        tester,
        locale: locale,
        releases: [whatsNewReleases.last],
      );
      expect(tester.takeException(), isNull);
      await shoot(tester, 'latest_$locale');
    });
  }

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets('بنود أندرويد تظهر عليه وحده (${platform.name})', (
      tester,
    ) async {
      const release = WhatsNewRelease(
        version: '1.7.0',
        build: 53,
        detailsKey: 'whatsNew_1_7_0',
        androidDetailsKey: 'whatsNew_1_7_0_android',
      );
      debugDefaultTargetPlatformOverride = platform;
      await pumpScreen(tester, locale: 'ar', releases: [release]);
      final note = parseWhatsNewNotes(
        translations['ar']![release.androidDetailsKey]!,
      ).single;
      expect(
        find.textContaining(note, findRichText: true),
        platform == TargetPlatform.android ? findsOneWidget : findsNothing,
      );
      debugDefaultTargetPlatformOverride = null;
    });
  }

  testWidgets('عدة إصدارات: صفحة لكل إصدار بلا فيض على شاشة صغيرة', (
    tester,
  ) async {
    await pumpScreen(
      tester,
      locale: 'ar',
      releases: whatsNewReleases,
      size: const Size(320, 568),
    );
    expect(tester.takeException(), isNull);
    await shoot(tester, 'all_ar_small');
  });
}
