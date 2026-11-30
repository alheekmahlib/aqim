import 'dart:io';

import 'package:aqim/core/utils/constants/shared_preferences_constants.dart';
import 'package:aqim/presentation/qibla/domain/qibla_style.dart';
import 'package:aqim/presentation/qibla/qibla.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

/// The EventChannel compassx listens to.
const _compassChannel = 'studio.midoridesign/compassx';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempDir;
  late int haptics;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('aqim_qibla_controller');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (_) async => tempDir.path,
        );
    await GetStorage.init();
  });

  setUp(() async {
    haptics = 0;
    await GetStorage().erase();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'HapticFeedback.vibrate') haptics++;
          return null;
        });
  });

  tearDown(() => Get.reset());

  /// A controller needs a theme context, so it is created inside an app.
  Future<QiblaController> pumpController(WidgetTester tester) async {
    await tester.pumpWidget(
      const GetMaterialApp(home: Scaffold(body: SizedBox.shrink())),
    );
    return Get.put(QiblaController());
  }

  /// A controller with a stand-in for the device check, as the test host has
  /// no compass.
  Future<QiblaController> pumpControllerProbing(
    WidgetTester tester,
    Future<bool> Function() probe,
  ) async {
    await tester.pumpWidget(
      const GetMaterialApp(home: Scaffold(body: SizedBox.shrink())),
    );
    return Get.put(QiblaController(compassProbe: (_) => probe()));
  }

  Future<void> saveStyle(String id) => GetStorage().write(QIBLA_STYLE, id);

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

  group('QiblaController style', () {
    testWidgets('starts on the classic style when nothing was saved', (
      tester,
    ) async {
      final controller = await pumpController(tester);

      expect(controller.style.value, QiblaStyle.classic);
    });

    testWidgets('selects a style and persists its id', (tester) async {
      final controller = await pumpController(tester);

      controller.selectStyle(QiblaStyle.arc);

      expect(controller.style.value, QiblaStyle.arc);
      expect(GetStorage().read(QIBLA_STYLE), 'arc');
    });

    testWidgets('restores the saved style', (tester) async {
      await saveStyle('horizon');

      final controller = await pumpController(tester);

      expect(controller.style.value, QiblaStyle.horizon);
    });

    testWidgets('ignores an unknown saved style', (tester) async {
      await saveStyle('ornate');

      final controller = await pumpController(tester);

      expect(controller.style.value, QiblaStyle.classic);
    });

    testWidgets('resets to the classic style', (tester) async {
      final controller = await pumpController(tester);
      controller.selectStyle(QiblaStyle.star);

      controller.resetStyle();

      expect(controller.style.value, QiblaStyle.classic);
      expect(GetStorage().read(QIBLA_STYLE), 'classic');
    });
  });

  group('QiblaController alignment tracking', () {
    testWidgets('vibrates once when the phone reaches the Qibla', (
      tester,
    ) async {
      final controller = await pumpController(tester);
      controller.qiblaDirection.value = 299.3;
      final readings = <double>[];
      final subscription = controller.trackedCompassEvents.listen(
        (event) => readings.add(event.heading),
      );
      addTearDown(subscription.cancel);

      await emitCompass(tester, 272);
      expect(controller.isAligned.value, isFalse);
      expect(haptics, 0);

      await emitCompass(tester, 299.3);
      expect(controller.isAligned.value, isTrue);
      expect(haptics, 1);

      // Staying aligned must not vibrate again on every sensor event.
      await emitCompass(tester, 299.2);
      expect(haptics, 1);

      await emitCompass(tester, 290);
      expect(controller.isAligned.value, isFalse);
      expect(readings, [272, 299.3, 299.2, 290]);
    });

    testWidgets('never reports alignment while the Qibla is unknown', (
      tester,
    ) async {
      final controller = await pumpController(tester);
      final subscription = controller.trackedCompassEvents.listen((_) {});
      addTearDown(subscription.cancel);

      await emitCompass(tester, 0);

      expect(controller.isAligned.value, isFalse);
      expect(haptics, 0);
    });
  });

  group('QiblaController compass availability', () {
    testWidgets('remembers a positive answer, so a rebuild needs no reading', (
      tester,
    ) async {
      var probes = 0;
      final controller = await pumpControllerProbing(tester, () async {
        probes++;
        return true;
      });

      expect(await controller.checkCompassAvailability(), isTrue);
      expect(await controller.checkCompassAvailability(), isTrue);

      expect(probes, 1);
    });

    testWidgets('asks the device again after a negative answer', (
      tester,
    ) async {
      final answers = [false, true];
      var probes = 0;
      final controller = await pumpControllerProbing(
        tester,
        () async => answers[probes++],
      );

      expect(await controller.checkCompassAvailability(), isFalse);
      expect(await controller.checkCompassAvailability(), isTrue);

      expect(probes, 2);
    });
  });

  group('QiblaController last reading', () {
    testWidgets('keeps the heading the needle reports for the next style', (
      tester,
    ) async {
      final controller = await pumpController(tester);

      // The classic needle and the map report every event through `direction`.
      controller.direction.value = 272;

      expect(controller.lastCompassEvent?.heading, 272);
    });

    testWidgets('keeps the full reading its own stream delivers', (
      tester,
    ) async {
      final controller = await pumpController(tester);
      final subscription = controller.trackedCompassEvents.listen((_) {});
      addTearDown(subscription.cancel);

      await emitCompass(tester, 299.3);

      expect(controller.lastCompassEvent?.heading, 299.3);
      expect(controller.lastCompassEvent?.accuracy, 5.0);
    });

    testWidgets('starts the next style aligned when the last heading was', (
      tester,
    ) async {
      final controller = await pumpController(tester);
      controller.qiblaDirection.value = 299.3;
      controller.direction.value = 299.3;

      controller.selectStyle(QiblaStyle.arc);

      expect(controller.isAligned.value, isTrue);
      expect(haptics, 0);
    });
  });
}
