import 'dart:io';

import 'package:aqim/core/services/macos_menu_bar_service.dart';
import 'package:aqim/core/utils/constants/shared_preferences_constants.dart';
import 'package:aqim/presentation/prayers/prayers.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

/// يسجّل استدعاءات Dart→Swift ويردّ كأنه Swift.
class _FakeNative {
  _FakeNative() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(MacOSMenuBarService.channel, (call) async {
          calls.add(call);
          switch (call.method) {
            case 'isSupported':
              return hostSupported;
            case 'loginItemStatus':
              return 'enabled';
            default:
              return null;
          }
        });
  }

  final calls = <MethodCall>[];
  bool hostSupported = true;

  Iterable<String> get methods => calls.map((c) => c.method);

  /// حدث Swift→Dart كما يصل إلى معالج القناة.
  void emit(String event, String? payload) {
    ServicesBinding.instance.channelBuffers.push(
      MacOSMenuBarService.channel.name,
      const StandardMethodCodec().encodeMethodCall(MethodCall(event, payload)),
      (ByteData? reply) {},
    );
  }
}

void main() {
  group('MenuBarController', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    late Directory tempDir;
    late _FakeNative native;

    setUpAll(() async {
      tempDir = await Directory.systemTemp.createTemp('menu_bar_ctrl');
      // يبقى مسار المزوّد حتى نهاية الملف: flush المؤجل يكتمل بعد الاختبار.
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel('plugins.flutter.io/path_provider'),
            (MethodCall call) async => tempDir.path,
          );
      await GetStorage.init();
      native = _FakeNative();
    });

    tearDownAll(() async {
      await Future<void>.delayed(const Duration(milliseconds: 700));
      try {
        await tempDir.delete(recursive: true);
      } catch (_) {}
    });

    setUp(() async {
      await GetStorage().erase();
      native.calls.clear();
      native.hostSupported = true;
      // القناة تُربط مرة واحدة لكل نسخة: نبدأ بنسخة جديدة كي يكون مستمعها في
      // منطقة هذا الاختبار.
      MacOSMenuBarService.resetForTesting();
    });

    tearDown(Get.reset);

    test(
      'is on by default on a supported Mac and installs everything',
      () async {
        final controller = Get.put(MenuBarController(), permanent: true);
        await pumpEventQueue();

        expect(controller.supported.value, isTrue);
        expect(controller.enabled.value, isTrue);
        expect(controller.loginItemStatus.value, 'enabled');
        // الافتراضي المفعّل يُكتب صراحةً كي يُقرر المستخدم بعده.
        expect(GetStorage().read<bool>(MACOS_MENU_BAR_ENABLED), isTrue);

        expect(
          native.methods,
          containsAll([
            'isSupported',
            'setEnabled',
            'setContextMenu',
            'setTooltip',
            'loginItemStatus',
          ]),
        );
        final enable = native.calls.firstWhere((c) => c.method == 'setEnabled');
        expect(enable.arguments, {'enabled': true});
        final menu = native.calls.firstWhere(
          (c) => c.method == 'setContextMenu',
        );
        expect(
          (menu.arguments as Map).keys,
          unorderedEquals(['open', 'settings', 'quit']),
        );
      },
    );

    test('turning it off removes the icon and stores the choice', () async {
      final controller = Get.put(MenuBarController(), permanent: true);
      await pumpEventQueue();

      await controller.setEnabled(false);

      expect(controller.enabled.value, isFalse);
      expect(GetStorage().read<bool>(MACOS_MENU_BAR_ENABLED), isFalse);
      final enableCalls = native.calls.where((c) => c.method == 'setEnabled');
      expect(enableCalls.last.arguments, {'enabled': false});
    });

    test('honours a stored "off" from an earlier run', () async {
      await GetStorage().write(MACOS_MENU_BAR_ENABLED, false);

      final controller = Get.put(MenuBarController(), permanent: true);
      await pumpEventQueue();

      expect(controller.enabled.value, isFalse);
      expect(native.methods, isNot(contains('setContextMenu')));
    });

    test('does nothing and stores nothing on an unsupported Mac', () async {
      native.hostSupported = false;

      final controller = Get.put(MenuBarController(), permanent: true);
      await pumpEventQueue();

      expect(controller.supported.value, isFalse);
      expect(controller.enabled.value, isFalse);
      // لا قيمة مكتوبة: لو رُقي النظام لاحقًا أخذ الافتراضي لا قيمة قديمة.
      expect(GetStorage().read<bool>(MACOS_MENU_BAR_ENABLED), isNull);
      expect(native.methods, isNot(contains('setEnabled')));
    });

    test('tracks whether the main window is shown', () async {
      final controller = Get.put(MenuBarController(), permanent: true);
      await pumpEventQueue();
      expect(controller.isMainWindowShown, isTrue);

      native.emit('surfaceChanged', 'hidden');
      await pumpEventQueue();
      expect(controller.isMainWindowShown, isFalse);

      native.emit('surfaceChanged', 'main');
      await pumpEventQueue();
      expect(controller.isMainWindowShown, isTrue);
    });

    testWidgets('feeds the panel engine while the panel is shown', (
      tester,
    ) async {
      Get.put(MenuBarController(), permanent: true);
      await tester.pump();

      native.emit('panelShown', null);
      await tester.pump();

      // الثيم أولًا ثم لقطة نصوص جاهزة يمررها Swift إلى محرك اللوحة.
      expect(native.methods, containsAll(['updatePanelTheme', 'updatePanel']));
      int snapshots() =>
          native.calls.where((c) => c.method == 'updatePanel').length;
      expect(snapshots(), 1);

      await tester.pump(const Duration(seconds: 1));
      expect(snapshots(), 2);

      final snapshot =
          native.calls.firstWhere((c) => c.method == 'updatePanel').arguments
              as Map<Object?, Object?>;
      expect(snapshot['openLabel'], isA<String>());
      expect(snapshot['loading'], isFalse);

      native.emit('panelHidden', null);
      await tester.pump();
      await tester.pump(const Duration(seconds: 3));
      // أُغلقت اللوحة: لا لقطات بعدها.
      expect(snapshots(), 2);

      // نمرر زمنًا كافيًا لـflush GetStorage المؤجل داخل الاختبار: مؤقت باقٍ
      // يفشل testWidgets.
      await tester.pump(const Duration(seconds: 1));
      Get.delete<MenuBarController>(force: true);
    });
  }, skip: !Platform.isMacOS);
}
