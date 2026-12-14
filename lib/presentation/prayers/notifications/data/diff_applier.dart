import 'dart:developer' show log;

import '../domain/notification_plan.dart';
import '../domain/notification_plan_applier.dart';
import '../domain/notification_plan_builder.dart';
import '../domain/planned_notification.dart';

/// منبّه أذان أندرويد كما يرسله المطبّق دفعةً واحدة.
typedef PlannedAlarm = ({int id, DateTime time, PlannedAdhanAlarm alarm});

/// مطبّق أندرويد وmacOS: يحفظ بصمة كل ما جدوله، فلا يعيد عند المزامنة إلا
/// الجديد والمتغيّر، ولا يلغي إلا ما خرج من الخطة وهو مؤجل فعلًا. الحذف يسبق
/// الإضافة فلا يتجاوز العدد حد المنصة (منبّهات أندرويد، أو 100 على macOS).
///
/// كل عمليات المنصة محقونة، فيُختبر دون منصة.
class DiffApplier implements NotificationPlanApplier {
  DiffApplier({
    required this.store,
    required this.schedule,
    required this.cancel,
    required this.pendingIds,
    this.scheduleAlarms,
    this.cancelAlarms,
    this.now = DateTime.now,
    this.yieldBetweenOps = _noYield,
  });

  static const String appliedKey = 'notification_plan.applied';
  static const String scheduledUntilKey = 'notification_plan.scheduledUntil';
  static const String planUntilKey = 'notification_plan.planUntil';

  /// لا يُجدول ما يقع خلال هذه المهلة؛ قد يفوت قبل أن يصل الطلب للمنصة.
  static const Duration minimumLead = Duration(seconds: 5);

  /// علامة في البصمة المحفوظة: لهذا المعرّف منبّه أذان على أندرويد.
  static const String _alarmMark = '|alarm';

  final NotificationSyncStore store;
  final Future<void> Function(PlannedNotification notification) schedule;
  final Future<void> Function(int id) cancel;

  /// المؤجل لدى المنصة؛ null إن تعذرت قراءته (فيُعتمد المحفوظ وحده).
  final Future<Set<int>?> Function() pendingIds;

  /// منبّهات الأذان دفعة واحدة (أندرويد)؛ null على المنصات الأخرى.
  final Future<void> Function(List<PlannedAlarm> alarms)? scheduleAlarms;
  final Future<void> Function(List<int> ids)? cancelAlarms;
  final DateTime Function() now;

  /// يتيح للواجهة رسم إطاراتها بين العمليات المتتالية.
  final Future<void> Function() yieldBetweenOps;

  static Future<void> _noYield() async {}

  @override
  Future<NotificationApplyResult> apply(NotificationPlan plan) async {
    final threshold = now().add(minimumLead);
    final desired = <int, PlannedNotification>{
      for (final n in plan.notifications)
        if (n.fireAt.isAfter(threshold)) n.id: n,
    };
    final applied = _readApplied();
    final pending = await pendingIds();

    // الإلغاء: كل معرّف مُدار طبّقناه أو وجدناه مؤجلًا وليس في الخطة. ما طبّقناه
    // وانطلق (لم يعد مؤجلًا) لا يُلغى، فلا تتكرر إلغاءات عبثية كل يوم.
    final candidates = <int>{
      ...applied.keys,
      if (pending != null) ...pending.where(NotificationIds.isManaged),
    };
    final remove = [
      for (final id in candidates)
        if (!desired.containsKey(id) &&
            (pending == null || pending.contains(id)))
          id,
    ]..sort();

    final add = [
      for (final n in desired.values)
        if (_hashOf(applied[n.id]) != n.contentHash ||
            (pending != null && !pending.contains(n.id)))
          n,
    ]..sort((a, b) => a.fireAt.compareTo(b.fireAt));

    // منبّهات تُلغى: ما أُلغي إشعاره وكان له منبّه أو لا نعرف (جدولة قديمة)،
    // وما تغيّر فصار بلا منبّه.
    final alarmCancels = <int>[
      for (final id in remove)
        if (applied[id] == null || _hasAlarm(applied[id])) id,
      for (final n in add)
        if (n.adhanAlarm == null && _hasAlarm(applied[n.id])) n.id,
    ];

    for (final id in remove) {
      try {
        await cancel(id);
      } catch (e) {
        log('Cancel $id failed: $e', name: 'DiffApplier');
      }
      await yieldBetweenOps();
    }
    if (alarmCancels.isNotEmpty) await cancelAlarms?.call(alarmCancels);

    final next = <int, String>{
      for (final entry in applied.entries)
        if (desired.containsKey(entry.key)) entry.key: entry.value,
    };
    final alarms = <PlannedAlarm>[];
    var added = 0;
    for (final n in add) {
      try {
        await schedule(n);
        next[n.id] = n.contentHash + (n.adhanAlarm != null ? _alarmMark : '');
        added++;
        final alarm = n.adhanAlarm;
        if (alarm != null) alarms.add((id: n.id, time: n.fireAt, alarm: alarm));
      } catch (e) {
        // يبقى خارج المحفوظ فتعيد المزامنة التالية محاولته.
        next.remove(n.id);
        log('Schedule ${n.id} failed: $e', name: 'DiffApplier');
      }
      await yieldBetweenOps();
    }
    if (alarms.isNotEmpty) await scheduleAlarms?.call(alarms);

    final scheduledUntil = plan.entries.isEmpty
        ? null
        : plan.entries.last.fireAt;
    await store.write(appliedKey, {
      for (final entry in next.entries) '${entry.key}': entry.value,
    });
    await store.write(
      scheduledUntilKey,
      scheduledUntil?.millisecondsSinceEpoch,
    );
    await store.write(planUntilKey, plan.planUntil.millisecondsSinceEpoch);

    log(
      'Applied plan: removed ${remove.length}, added $added, '
      'kept ${desired.length - add.length}',
      name: 'DiffApplier',
    );
    return NotificationApplyResult(
      removed: remove.length,
      added: added,
      status: NotificationWindowStatus(
        scheduledUntil: scheduledUntil,
        planUntil: plan.planUntil,
        pendingCount: pending == null
            ? null
            : pending.length - remove.length + added,
      ),
    );
  }

  /// كل الخطة مجدولة لدى المنصة، فلا نافذة تُملأ.
  @override
  Future<void> topUp() async {}

  @override
  Future<NotificationWindowStatus> status() async {
    DateTime? at(String key) {
      final value = store.read<int>(key);
      return value == null ? null : DateTime.fromMillisecondsSinceEpoch(value);
    }

    final pending = await pendingIds();
    return NotificationWindowStatus(
      scheduledUntil: at(scheduledUntilKey),
      planUntil: at(planUntilKey),
      pendingCount: pending?.length,
    );
  }

  Map<int, String> _readApplied() {
    final raw = store.read<Map<dynamic, dynamic>>(appliedKey);
    if (raw == null) return {};
    final result = <int, String>{};
    raw.forEach((key, value) {
      final id = int.tryParse('$key');
      if (id != null && value is String) result[id] = value;
    });
    return result;
  }

  static String? _hashOf(String? stored) =>
      stored?.replaceFirst(_alarmMark, '');

  static bool _hasAlarm(String? stored) =>
      stored != null && stored.endsWith(_alarmMark);
}
