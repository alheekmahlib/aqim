import 'dart:async';
import 'dart:io';

import 'package:aqim/core/services/location/locations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';

/// geolocator كما يتصرف على منصات Apple حين يعطّل الفحص المتزامن للإذن
/// (macOS 26 لتطبيق إذنه AuthorizedAlways): الوسيط الصفي المتزامن
/// `+[CLLocationManager authorizationStatus]` يعيد NotDetermined — فيعيد
/// `checkPermission` ‏denied ويرمي `getCurrentPosition` ‏PERMISSION_DENIED قبل
/// بدء أي تحديث — بينما مسار `getPositionStream` لا يفحص مسبقًا فيعمل.
class _SyncPermissionStaleGeolocator extends GeolocatorPlatform {
  final updates = StreamController<Position>();
  int getCurrentPositionCalls = 0;
  int streamListenCalls = 0;
  bool streamCancelled = false;

  _SyncPermissionStaleGeolocator() {
    updates.onCancel = () => streamCancelled = true;
  }

  @override
  Future<bool> isLocationServiceEnabled() async => true;

  @override
  Future<LocationPermission> checkPermission() async =>
      LocationPermission.denied;

  @override
  Future<LocationPermission> requestPermission() async =>
      LocationPermission.always;

  @override
  Future<Position> getCurrentPosition({LocationSettings? locationSettings}) {
    getCurrentPositionCalls++;
    throw const PermissionDeniedException(
      'User denied permissions to access the device\'s location.',
    );
  }

  @override
  Stream<Position> getPositionStream({LocationSettings? locationSettings}) {
    streamListenCalls++;
    return updates.stream;
  }
}

Position _position({double latitude = 24.5, Duration age = Duration.zero}) =>
    Position(
      longitude: 39.2,
      latitude: latitude,
      timestamp: DateTime.now().subtract(age),
      accuracy: 5,
      altitude: 0,
      altitudeAccuracy: 0,
      heading: 0,
      headingAccuracy: 0,
      speed: 0,
      speedAccuracy: 0,
    );

/// انحدار زر «تحديث الموقع» (1/12/2026): `fetchCurrentPosition` كان يعيد null
/// عند `checkPermission == denied` فيفتح التطبيق شيت اختيار المدينة، مع أن
/// السبب فحصٌ متزامن معطوب لا رفضًا من المستخدم.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late GeolocatorPlatform originalGeolocator;
  Duration? originalTimeout;

  setUp(() {
    originalGeolocator = GeolocatorPlatform.instance;
    originalTimeout = LocationHelper.positionTimeout;
  });

  tearDown(() async {
    GeolocatorPlatform.instance = originalGeolocator;
    LocationHelper.positionTimeout = originalTimeout!;
  });

  group(
    'LocationHelper.fetchCurrentPosition على منصات Apple',
    () {
      test(
        'يجلب الموضع من مسار التحديثات رغم الفحص المتزامن المعطوب',
        () async {
          final geolocator = _SyncPermissionStaleGeolocator();
          GeolocatorPlatform.instance = geolocator;

          final future = LocationHelper().fetchCurrentPosition;
          geolocator.updates.add(_position());

          final position = await future;
          expect(position?.latitude, 24.5);
          expect(
            geolocator.getCurrentPositionCalls,
            0,
            reason: 'getCurrentPosition يفحص الإذن بالوسيط المتزامن نفسه فيفشل',
          );
          expect(geolocator.streamListenCalls, 1);
          expect(geolocator.streamCancelled, isTrue, reason: 'الاشتراك يُلغى');
        },
      );

      test('يفضّل إصلاحًا حديثًا على موضع مخزَّن قديم يصل أولًا', () async {
        final geolocator = _SyncPermissionStaleGeolocator();
        GeolocatorPlatform.instance = geolocator;

        final future = LocationHelper().fetchCurrentPosition;
        geolocator.updates.add(
          _position(latitude: 21.4, age: const Duration(minutes: 10)),
        );
        // موضع مخزَّن فقط: يجب ألا يُحسم عليه بل يُنتظر إصلاح حديث.
        await Future<void>.delayed(const Duration(milliseconds: 30));
        geolocator.updates.add(_position(latitude: 24.5));

        final position = await future;
        expect(position?.latitude, 24.5);
      });

      test('يعيد أحدث موضع وصل إن لم يصل إصلاح حديث قبل المهلة', () async {
        final geolocator = _SyncPermissionStaleGeolocator();
        GeolocatorPlatform.instance = geolocator;
        LocationHelper.positionTimeout = const Duration(milliseconds: 60);

        final future = LocationHelper().fetchCurrentPosition;
        geolocator.updates
          ..add(_position(latitude: 21.4, age: const Duration(minutes: 30)))
          ..add(_position(latitude: 21.9, age: const Duration(minutes: 10)));

        final position = await future;
        expect(position?.latitude, 21.9, reason: 'أحدثهما زمنًا');
        expect(geolocator.streamCancelled, isTrue);
      });

      test('يرمي مهلة ويلغي الاشتراك إن لم يصل أي موضع قبل المهلة', () async {
        final geolocator = _SyncPermissionStaleGeolocator();
        GeolocatorPlatform.instance = geolocator;
        LocationHelper.positionTimeout = const Duration(milliseconds: 40);

        await expectLater(
          LocationHelper().fetchCurrentPosition,
          throwsA(isA<TimeoutException>()),
        );
        expect(geolocator.streamCancelled, isTrue);
      });

      test('يمرّر خطأ CoreLocation حين التطبيق غير مخوَّل فعلًا', () async {
        final geolocator = _SyncPermissionStaleGeolocator();
        GeolocatorPlatform.instance = geolocator;

        final future = LocationHelper().fetchCurrentPosition;
        geolocator.updates.addError(const PermissionDeniedException('denied'));

        await expectLater(future, throwsA(isA<PermissionDeniedException>()));
        expect(geolocator.getCurrentPositionCalls, 0);
      });
    },
    skip: !(Platform.isMacOS || Platform.isIOS)
        ? 'سلوك منصات Apple فقط'
        : false,
  );
}
