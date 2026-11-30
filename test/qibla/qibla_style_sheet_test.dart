import 'dart:convert';
import 'dart:io';
import 'dart:ui' show Tristate;

import 'package:aqim/core/utils/constants/shared_preferences_constants.dart';
import 'package:aqim/core/utils/helpers/app_themes.dart';
import 'package:aqim/presentation/qibla/domain/qibla_style.dart';
import 'package:aqim/presentation/qibla/qibla.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

class _Translations extends Translations {
  @override
  Map<String, Map<String, String>> get keys => {
    for (final lang in ['ar', 'en'])
      lang:
          (jsonDecode(File('assets/locales/$lang.json').readAsStringSync())
                  as Map<String, dynamic>)
              .map((key, value) => MapEntry(key, value.toString())),
  };
}

const _selectedBadge = ValueKey('qibla-style-selected');

Key _tile(QiblaStyle style) => ValueKey('qibla-style-tile-${style.id}');

/// Rebuilds the sheet the way a style change would, then settles animations.
Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempDir;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('aqim_qibla_sheet');
    // Real glyph widths: the test font makes every character one em wide.
    final fonts = FontLoader('cairo')
      ..addFont(rootBundle.load('assets/fonts/Cairo-Regular.ttf'))
      ..addFont(rootBundle.load('assets/fonts/Cairo-Bold.ttf'));
    await fonts.load();
    final materialFonts = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await materialFonts.load();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (_) async => tempDir.path,
        );
    await GetStorage.init();
  });

  setUp(() async {
    await GetStorage().erase();
    Get.locale = const Locale('ar');
    Get.addTranslations(_Translations().keys);
  });

  tearDown(() => Get.reset());

  Future<QiblaController> pumpSheet(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      GetMaterialApp(
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar'), Locale('en')],
        translations: _Translations(),
        theme: darkTheme,
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: Scaffold(
          backgroundColor: darkTheme.colorScheme.primaryContainer,
          body: const Align(
            alignment: Alignment.bottomCenter,
            child: QiblaStyleSheet(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    // The sheet is shown while the compass is already known.
    return QiblaController.instance;
  }

  Finder selectedWithin(QiblaStyle style) => find.descendant(
    of: find.byKey(_tile(style)),
    matching: find.byKey(_selectedBadge),
  );

  testWidgets('lists the six styles by name', (tester) async {
    await pumpSheet(tester);

    for (final name in [
      'الإبرة',
      'القوس',
      'المدار',
      'الأفق',
      'الرقمي',
      'النجمة',
    ]) {
      expect(find.text(name), findsOneWidget);
    }
  });

  testWidgets('marks the current style only', (tester) async {
    await pumpSheet(tester);

    expect(find.byKey(_selectedBadge), findsOneWidget);
    expect(selectedWithin(QiblaStyle.classic), findsOneWidget);
    expect(selectedWithin(QiblaStyle.arc), findsNothing);
  });

  testWidgets('selects a style on tap and persists it', (tester) async {
    final controller = await pumpSheet(tester);

    await tester.tap(find.byKey(_tile(QiblaStyle.arc)));
    await _settle(tester);

    expect(controller.style.value, QiblaStyle.arc);
    expect(GetStorage().read(QIBLA_STYLE), 'arc');
    expect(selectedWithin(QiblaStyle.arc), findsOneWidget);
    expect(selectedWithin(QiblaStyle.classic), findsNothing);
  });

  testWidgets('restores the classic style', (tester) async {
    final controller = await pumpSheet(tester);
    controller.selectStyle(QiblaStyle.star);
    await _settle(tester);

    await tester.tap(find.text('استعادة الافتراضي'));
    await _settle(tester);

    expect(controller.style.value, QiblaStyle.classic);
    expect(GetStorage().read(QIBLA_STYLE), 'classic');
  });

  testWidgets('offers large enough targets and renders every preview', (
    tester,
  ) async {
    await pumpSheet(tester);

    for (final style in QiblaStyle.values) {
      expect(tester.getSize(find.byKey(_tile(style))).height, greaterThan(44));
      expect(tester.getSize(find.byKey(_tile(style))).width, greaterThan(44));
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('announces each tile as a selectable button', (tester) async {
    final handle = tester.ensureSemantics();
    try {
      await pumpSheet(tester);

      final semantics = tester.getSemantics(find.byKey(_tile(QiblaStyle.arc)));
      expect(semantics.label, 'القوس');
      expect(semantics.flagsCollection.isButton, isTrue);
      expect(semantics.flagsCollection.isSelected, Tristate.isFalse);
    } finally {
      handle.dispose();
    }
  });
}
