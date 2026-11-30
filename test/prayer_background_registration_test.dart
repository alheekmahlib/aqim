import 'dart:io';

import 'package:aqim/core/utils/constants/shared_preferences_constants.dart';
import 'package:aqim/presentation/prayers/prayers.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_storage/get_storage.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempDir;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('prayer_bg_registration');
    // محاكاة قناة path_provider لتعمل GetStorage داخل بيئة الاختبار. تبقى
    // حتى نهاية الملف: flush المؤجل قد يكتمل بعد انتهاء الاختبار نفسه.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (MethodCall call) async => tempDir.path,
        );
    await GetStorage.init();
    await GetStorage.init('AdhanSounds');
  });

  tearDownAll(() async {
    // ننتظر flush المؤجل قبل الحذف؛ فشل التنظيف لا يُفشل الاختبارات.
    await Future<void>.delayed(const Duration(milliseconds: 700));
    try {
      await tempDir.delete(recursive: true);
    } catch (_) {}
  });

  setUp(() async {
    await GetStorage('AdhanSounds').erase();
    await GetStorage().erase();
  });

  group('enabledPrayerNotificationCount', () {
    test('counts nothing when no prayer notification is enabled', () {
      expect(enabledPrayerNotificationCount(), 0);
    });

    test(
      'counts enabled adhan types and the iqama flag; nothing is ignored',
      () async {
        final adhan = GetStorage('AdhanSounds');
        await adhan.write('scheduledAdhan_Fajr', 'sound');
        await adhan.write('scheduledAdhan_Dhuhr', 'nothing');
        await adhan.write('scheduledAdhan_Isha', 'notification');
        await GetStorage().write(IQAMA_NOTIFICATIONS_ENABLED, true);

        expect(enabledPrayerNotificationCount(), 3);
      },
    );
  });

  group('shouldRegisterPrayerBackgroundTasks', () {
    test(
      'never registers outside iOS even with notifications enabled',
      () async {
        await GetStorage('AdhanSounds').write('scheduledAdhan_Fajr', 'sound');

        expect(Platform.isIOS, isFalse);
        expect(shouldRegisterPrayerBackgroundTasks(), isFalse);
      },
    );
  });
}
