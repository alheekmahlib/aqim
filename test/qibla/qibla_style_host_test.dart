import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:aqim/core/utils/constants/shared_preferences_constants.dart';
import 'package:aqim/core/widgets/app_bar_widget.dart';
import 'package:aqim/core/utils/helpers/app_themes.dart';
import 'package:aqim/presentation/qibla/domain/qibla_style.dart';
import 'package:aqim/presentation/qibla/qibla.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:compassx/compassx.dart';

/// The EventChannel compassx listens to.
const _compassChannel = 'studio.midoridesign/compassx';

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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempDir;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('aqim_qibla_host');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (_) async => tempDir.path,
        );
    await GetStorage.init();
    final fonts = FontLoader('cairo')
      ..addFont(rootBundle.load('assets/fonts/Cairo-Regular.ttf'))
      ..addFont(rootBundle.load('assets/fonts/Cairo-Bold.ttf'));
    await fonts.load();
    final materialFonts = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await materialFonts.load();
  });

  setUp(() async {
    await GetStorage().erase();
    Get.locale = const Locale('ar');
    Get.addTranslations(_Translations().keys);
  });

  /// Stands in for the map tab, which stays mounted behind the compass and
  /// keeps the compass stream running.
  StreamSubscription<CompassXEvent>? mapListener;

  tearDown(() async {
    await mapListener?.cancel();
    mapListener = null;
    Get.reset();
  });

  /// Lets the stream's queued events and the header's looping Lottie pass.
  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }

  Future<void> emitCompass(WidgetTester tester, double heading) async {
    await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      _compassChannel,
      const StandardMethodCodec().encodeSuccessEnvelope({
        'heading': heading,
        'accuracy': 5.0,
        'shouldCalibrate': false,
      }),
      (_) {},
    );
    await tester.pump();
  }

  /// Builds [home] once the app exists: the Qibla controller needs its theme.
  Future<void> pump(WidgetTester tester, WidgetBuilder home) async {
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
          body: Builder(builder: home),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('shows the untouched classic needle by default', (tester) async {
    await pump(tester, (_) => const QiblaStyleHost());

    expect(find.byType(QiblaCompassWidget), findsOneWidget);
    expect(find.byType(QiblaArcStyle), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the classic needle stays stateless', (tester) async {
    await pump(tester, (_) => const QiblaStyleHost());

    expect(
      tester.widget(find.byType(QiblaCompassWidget)),
      isNot(isA<StatefulWidget>()),
    );
  });

  testWidgets('switching the style replaces the classic needle', (
    tester,
  ) async {
    await pump(tester, (_) => const QiblaStyleHost());
    final controller = QiblaController.instance;
    controller.qiblaDirection.value = 299.3;

    controller.selectStyle(QiblaStyle.arc);
    await tester.pump();
    await emitCompass(tester, 272);
    // The header's Lottie loops forever, so the tree never "settles".
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(QiblaArcStyle), findsOneWidget);
    expect(find.byType(QiblaCompassWidget), findsNothing);
    expect(find.textContaining('أدر يمينًا'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('keeps the shared header while the compass is still silent', (
    tester,
  ) async {
    await pump(tester, (_) => const QiblaStyleHost());
    final controller = QiblaController.instance;
    controller.qiblaDirection.value = 299.3;

    controller.selectStyle(QiblaStyle.orbit);
    await tester.pump();

    expect(find.byType(HeaderCardWidget), findsOneWidget);
    expect(find.byType(QiblaOrbitStyle), findsNothing);

    await emitCompass(tester, 272);
    // The header's Lottie loops forever, so the tree never "settles".
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(HeaderCardWidget), findsOneWidget);
    expect(find.byType(QiblaOrbitStyle), findsOneWidget);
  });

  testWidgets('the picker applies a choice as soon as it is tapped', (
    tester,
  ) async {
    await pump(
      tester,
      (context) => TextButton(
        onPressed: () => showQiblaStyleSheet(context),
        child: const Text('open'),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.byType(QiblaStyleSheet), findsOneWidget);

    await tester.tap(
      find.byKey(ValueKey('qibla-style-tile-${QiblaStyle.horizon.id}')),
    );
    await tester.pump();

    expect(QiblaController.instance.style.value, QiblaStyle.horizon);
    expect(GetStorage().read(QIBLA_STYLE), 'horizon');
    expect(tester.takeException(), isNull);
  });

  testWidgets('hides the customize button where no compass can report', (
    tester,
  ) async {
    // `flutter test` runs on a desktop host, where compassx is unsupported.
    await pump(
      tester,
      (_) => const Align(
        alignment: AlignmentDirectional.topStart,
        child: QiblaStyleButton(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('customize-qibla-style')), findsNothing);
  });

  group('Qibla styles on a still phone', () {
    // iOS reports the heading only when it changes, so once the stream is
    // running a newly mounted listener gets nothing until the phone moves.
    testWidgets('shows a style at once when leaving the needle', (
      tester,
    ) async {
      await pump(tester, (_) => const QiblaStyleHost());
      final controller = QiblaController.instance;
      // The stored location gives the Qibla its bearing; `update` lets the
      // needle, which is existing code, start its compass stream.
      controller.qiblaDirection.value = 299.3;
      controller.update();
      await tester.pump();
      mapListener = CompassX.events.listen((_) {});
      await emitCompass(tester, 272);
      await settle(tester);
      expect(find.byType(CircularProgressIndicator), findsNothing);

      controller.selectStyle(QiblaStyle.arc);
      await settle(tester);

      expect(find.byType(QiblaArcStyle), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.textContaining('أدر يمينًا'), findsOneWidget);
    });

    testWidgets('shows the needle at once when returning to it', (
      tester,
    ) async {
      await pump(tester, (_) => const QiblaStyleHost());
      final controller = QiblaController.instance;
      controller.qiblaDirection.value = 299.3;
      mapListener = CompassX.events.listen((_) {});
      controller.selectStyle(QiblaStyle.arc);
      await tester.pump();
      await emitCompass(tester, 272);
      await settle(tester);
      expect(find.byType(QiblaArcStyle), findsOneWidget);

      controller.selectStyle(QiblaStyle.classic);
      await settle(tester);

      expect(find.byType(QiblaCompassWidget), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });
  });

  testWidgets('keeps every style clear of the floating navigation bar', (
    tester,
  ) async {
    const navBar = ValueKey('nav-bar');
    // Laid out as HomeScreen lays a tab out: the screen fills the body and
    // the navigation bar floats over its bottom edge.
    await pump(
      tester,
      (_) => Stack(
        children: [
          const Column(
            children: [
              AppBarWidget(),
              Expanded(child: QiblaStyleHost()),
            ],
          ),
          Positioned(
            left: 16,
            right: 16,
            bottom: 16,
            height: 45,
            child: Container(key: navBar, color: Colors.black),
          ),
        ],
      ),
    );
    final controller = QiblaController.instance;
    controller.qiblaDirection.value = 299.3;
    controller.selectStyle(QiblaStyle.arc);
    await tester.pump();
    await emitCompass(tester, 272);
    await settle(tester);
    final barTop = tester.getRect(find.byKey(navBar)).top;

    const styles = [
      (QiblaStyle.arc, QiblaArcStyle),
      (QiblaStyle.orbit, QiblaOrbitStyle),
      (QiblaStyle.horizon, QiblaHorizonStyle),
      (QiblaStyle.digital, QiblaDigitalStyle),
      (QiblaStyle.star, QiblaStarStyle),
    ];
    for (final (style, type) in styles) {
      controller.selectStyle(style);
      await settle(tester);

      expect(
        tester.getRect(find.byType(type)).bottom,
        lessThanOrEqualTo(barTop),
        reason: '${style.id} hides behind the navigation bar',
      );
    }
  });

  testWidgets('the customize button survives a rebuild on a still phone', (
    tester,
  ) async {
    // The first check succeeds when the screen opens; a later one would wait
    // for a compass reading that a still phone never sends.
    var checks = 0;
    await pump(tester, (_) => const Scaffold(body: SizedBox.shrink()));
    Get.put(
      QiblaController(
        compassProbe: (_) async {
          checks++;
          return checks == 1;
        },
      ),
    );
    // Built without `const`, so pumping it again rebuilds every element with
    // a new widget, as a theme switch (Get.forceAppUpdate) does.
    Widget home() => Scaffold(body: AppBarWidget(trailing: QiblaStyleButton()));
    await pump(tester, (_) => home());
    await tester.pump();
    const button = ValueKey('customize-qibla-style');
    expect(find.byKey(button), findsOneWidget);

    await pump(tester, (_) => home());

    expect(find.byKey(button), findsOneWidget);
    expect(checks, 1);
  });
}
