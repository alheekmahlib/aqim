import 'package:aqim/presentation/prayers/notifications/data/diff_applier.dart';
import 'package:aqim/presentation/prayers/notifications/domain/notification_plan.dart';
import 'package:aqim/presentation/prayers/notifications/domain/notification_plan_applier.dart';
import 'package:aqim/presentation/prayers/notifications/domain/planned_notification.dart';
import 'package:flutter_test/flutter_test.dart';

class MemoryStore implements NotificationSyncStore {
  final Map<String, Object?> values = {};

  @override
  T? read<T>(String key) => values[key] as T?;

  @override
  Future<void> write(String key, Object? value) async => values[key] = value;
}

/// منصة وهمية تسجّل ترتيب العمليات وتحفظ المؤجل.
class FakePlatform {
  final Set<int> pending = {};
  final List<String> ops = [];
  final Set<int> alarms = {};
  bool pendingReadable = true;

  Future<void> schedule(PlannedNotification n) async {
    ops.add('add ${n.id}');
    pending.add(n.id);
  }

  Future<void> cancel(int id) async {
    ops.add('cancel $id');
    pending.remove(id);
  }

  Future<Set<int>?> pendingIds() async => pendingReadable ? {...pending} : null;

  Future<void> scheduleAlarms(List<PlannedAlarm> list) async {
    ops.add('alarms ${list.map((a) => a.id).join(',')}');
    alarms.addAll(list.map((a) => a.id));
  }

  Future<void> cancelAlarms(List<int> ids) async {
    ops.add('cancelAlarms ${ids.join(',')}');
    alarms.removeAll(ids);
  }
}

final now = DateTime.utc(2026, 1, 10, 3);

PlannedNotification note(
  int id, {
  int hoursAhead = 1,
  String body = 'b',
  bool alarm = false,
  PlannedNotificationKind kind = PlannedNotificationKind.adhan,
}) => PlannedNotification(
  id: id,
  fireAt: now.add(Duration(hours: hoursAhead)),
  kind: kind,
  title: 't$id',
  body: body,
  androidSoundType: alarm ? 'sound' : 'bell',
  payload: const {'sound_type': 'bell'},
  adhanAlarm: alarm
      ? const PlannedAdhanAlarm(title: 't', text: 'x', stopActionLabel: 's')
      : null,
);

NotificationPlan planOf(List<PlannedNotification> notifications) =>
    NotificationPlan(
      signature: 'sig',
      planUntil: DateTime.utc(2026, 2, 1),
      notifications: notifications,
    );

void main() {
  late FakePlatform platform;
  late MemoryStore store;
  late DiffApplier applier;

  setUp(() {
    platform = FakePlatform();
    store = MemoryStore();
    applier = DiffApplier(
      store: store,
      schedule: platform.schedule,
      cancel: platform.cancel,
      pendingIds: platform.pendingIds,
      scheduleAlarms: platform.scheduleAlarms,
      cancelAlarms: platform.cancelAlarms,
      now: () => now,
    );
  });

  test(
    'first apply schedules everything and removes old managed ids',
    () async {
      platform.pending.addAll({20013, 20290, 5555}); // قديمان مُداران + منشور
      final result = await applier.apply(
        planOf([note(20000), note(20001, alarm: true)]),
      );
      expect(platform.pending, {20000, 20001, 5555});
      expect(result.removed, 2);
      expect(result.added, 2);
      // الحذف يسبق الإضافة.
      final firstAdd = platform.ops.indexWhere((op) => op.startsWith('add'));
      final lastCancel = platform.ops.lastIndexWhere(
        (op) => op.startsWith('cancel '),
      );
      expect(lastCancel, lessThan(firstAdd));
      expect(platform.alarms, {20001});
    },
  );

  test('re-applying the same plan does nothing', () async {
    final plan = planOf([note(20000), note(20001)]);
    await applier.apply(plan);
    platform.ops.clear();
    final result = await applier.apply(plan);
    expect(platform.ops, isEmpty);
    expect(result.added, 0);
    expect(result.removed, 0);
  });

  test('only new and changed entries are scheduled', () async {
    await applier.apply(planOf([note(20000), note(20001), note(20002)]));
    platform.ops.clear();
    await applier.apply(
      planOf([note(20001, body: 'changed'), note(20002), note(20003)]),
    );
    expect(platform.ops, ['cancel 20000', 'add 20001', 'add 20003']);
  });

  test('fired notifications are not cancelled again', () async {
    await applier.apply(planOf([note(20000), note(20001)]));
    platform.pending.remove(20000); // انطلق
    platform.ops.clear();
    await applier.apply(planOf([note(20001)]));
    expect(platform.ops, isEmpty);
  });

  test('a notification missing from the platform is rescheduled', () async {
    await applier.apply(planOf([note(20000)]));
    platform.pending.clear(); // مسحه النظام
    platform.ops.clear();
    await applier.apply(planOf([note(20000)]));
    expect(platform.ops, ['add 20000']);
  });

  test('switching adhan to bell cancels its alarm', () async {
    await applier.apply(planOf([note(20000, alarm: true)]));
    platform.ops.clear();
    await applier.apply(planOf([note(20000)]));
    expect(platform.ops, ['cancelAlarms 20000', 'add 20000']);
    expect(platform.alarms, isEmpty);
  });

  test('entries inside the lead time are skipped', () async {
    final soon = PlannedNotification(
      id: 20000,
      fireAt: now.add(const Duration(seconds: 2)),
      kind: PlannedNotificationKind.adhan,
      title: 't',
      body: 'b',
      androidSoundType: 'bell',
      payload: const {},
    );
    await applier.apply(planOf([soon]));
    expect(platform.pending, isEmpty);
  });

  test('without a pending list the stored record drives cancels', () async {
    await applier.apply(planOf([note(20000), note(20001)]));
    platform.pendingReadable = false;
    platform.ops.clear();
    await applier.apply(planOf([note(20001)]));
    expect(platform.ops, ['cancel 20000']);
  });
}
