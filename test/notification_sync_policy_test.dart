import 'package:aqim/presentation/prayers/notifications/domain/notification_plan_inputs.dart';
import 'package:aqim/presentation/prayers/notifications/domain/notification_sync_policy.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 12, 13, 9);

  bool needs({
    NotificationPlatform platform = NotificationPlatform.ios,
    String signature = 'a',
    String? storedSignature = 'a',
    DateTime? planUntil,
    DateTime? builtAt,
    bool force = false,
  }) => NotificationSyncPolicy.needsRebuild(
    platform: platform,
    signature: signature,
    now: now,
    storedSignature: storedSignature,
    planUntil: planUntil,
    builtAt: builtAt,
    force: force,
  );

  test('a changed signature, a missing plan or force always rebuild', () {
    final until = DateTime(2027, 1, 10);
    expect(needs(signature: 'b', planUntil: until, builtAt: now), isTrue);
    expect(needs(storedSignature: null, planUntil: until), isTrue);
    expect(needs(planUntil: null, builtAt: now), isTrue);
    expect(needs(force: true, planUntil: until, builtAt: now), isTrue);
  });

  group('iOS', () {
    test('keeps the stored plan while 14 days or more remain', () {
      expect(needs(planUntil: DateTime(2026, 12, 27)), isFalse);
      expect(needs(planUntil: DateTime(2027, 1, 17)), isFalse);
    });

    test('rebuilds when less than 14 days remain', () {
      expect(needs(planUntil: DateTime(2026, 12, 26)), isTrue);
      expect(needs(planUntil: DateTime(2026, 12, 13)), isTrue);
    });
  });

  group('Android and macOS', () {
    for (final platform in [
      NotificationPlatform.android,
      NotificationPlatform.macos,
    ]) {
      test('${platform.name}: once per calendar day', () {
        final until = DateTime(2027, 1, 1);
        expect(
          needs(
            platform: platform,
            planUntil: until,
            builtAt: DateTime(2026, 12, 13, 0, 5),
          ),
          isFalse,
        );
        expect(
          needs(
            platform: platform,
            planUntil: until,
            builtAt: DateTime(2026, 12, 12, 23, 55),
          ),
          isTrue,
        );
        expect(needs(platform: platform, planUntil: until), isTrue);
      });
    }
  });
}
