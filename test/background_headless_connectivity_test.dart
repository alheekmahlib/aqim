import 'package:aqim/core/services/background_services.dart';
import 'package:aqim/core/services/services_locator.dart';
import 'package:connectivity_kit/connectivity_kit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

/// مصدر اتصال «غير متصل» بلا إضافات منصة. `List<Never>` تُحقق نوع
/// `ConnectivityResult` دون استيراد connectivity_plus (ليست اعتمادًا مباشرًا).
class _OfflineConnectivitySource implements ConnectivitySource {
  @override
  Stream<List<Never>> get onConnectivityChanged => const Stream.empty();

  @override
  Future<List<Never>> checkConnectivity() async => const [];
}

ConnectionService _offlineService() => ConnectionService(
  options: const ConnectionOptions(enableReachability: false),
  connectivitySource: _OfflineConnectivitySource(),
);

/// مهمة الخلفية المستقلة (headless) لا تمرّ بـmain()، فلا يُسجَّل فيها
/// ConnectionService. كان تنشئ ConnectionController() فيرمي StateError قبل
/// حساب المواقيت أو تحديث الويدجت — فماتت المهمة في كل استيقاظ.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  ConnectionService? service;

  tearDown(() async {
    await service?.dispose();
    service = null;
    Get.reset();
  });

  group('اتصال العملية المستقلة (headless)', () {
    test(
      'ConnectionController بلا ConnectionService مسجَّلة يرمي StateError',
      () {
        // عقد المكتبة الذي تقوم عليه بقية الاختبارات.
        expect(ConnectionController.new, throwsStateError);
      },
    );

    test('connectionControllerOrNull يعيد null بدل الرمي حين لا خدمة', () {
      expect(connectionControllerOrNull(), isNull);
    });

    test(
      'registerConnectionService تسجّل الخدمة والمتحكم فيصبح الاتصال متاحًا',
      () async {
        service = _offlineService();

        final registered = await ServicesLocator.registerConnectionService(
          service: service,
        );

        expect(registered, same(service));
        expect(Get.isRegistered<ConnectionService>(), isTrue);
        expect(ConnectionController.instance.isOnline, isFalse);
        expect(connectionControllerOrNull()?.isOnline, isFalse);
      },
    );

    test(
      'registerConnectionService لا تكرّر التسجيل في العملية نفسها',
      () async {
        service = _offlineService();
        final first = await ServicesLocator.registerConnectionService(
          service: service,
        );
        final controller = ConnectionController.instance;

        final again = await ServicesLocator.registerConnectionService();

        expect(again, same(first));
        expect(ConnectionController.instance, same(controller));
      },
    );
  });
}
