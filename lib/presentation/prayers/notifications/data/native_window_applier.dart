import 'dart:developer' show log;

import 'package:flutter/services.dart';

import '../domain/notification_plan.dart';
import '../domain/notification_plan_applier.dart';
import '../domain/planned_notification.dart';
import 'notification_plan_native_json.dart';

/// مطبّق iOS: يسلّم الخطة كلها للطبقة الأصلية بنداء واحد
/// (`NotificationWindowChannel.swift`)، وهي تملأ الخانات الـ64 منها الآن
/// ولاحقًا من مهام الخلفية دون Flutter.
class NativeWindowApplier implements NotificationPlanApplier {
  NativeWindowApplier({
    required this.openAppFallback,
    this.channel = const MethodChannel(channelName),
  });

  static const String channelName = 'com.alheekmah.aqimApp/notification_window';

  /// تذكير «افتح التطبيق» حين تخلو الخطة من العناصر؛ العقد يحتاجه دائمًا.
  final PlannedNotification Function() openAppFallback;
  final MethodChannel channel;

  @override
  Future<NotificationApplyResult> apply(NotificationPlan plan) async {
    final json = plan.toNativeJsonString(
      openAppFallback: plan.openAppReminder == null ? openAppFallback() : null,
    );
    final result = await channel.invokeMapMethod<String, Object?>(
      'setPlan',
      json,
    );
    return NotificationApplyResult(
      removed: (result?['removed'] as num?)?.toInt() ?? 0,
      added: (result?['added'] as num?)?.toInt() ?? 0,
      status: _statusFrom(result),
    );
  }

  @override
  Future<void> topUp() async {
    try {
      await channel.invokeMethod<Object?>('topUp');
    } catch (e) {
      log('Native window topUp failed: $e', name: 'NativeWindowApplier');
    }
  }

  @override
  Future<NotificationWindowStatus> status() async {
    try {
      return _statusFrom(
        await channel.invokeMapMethod<String, Object?>('status'),
      );
    } catch (e) {
      log('Native window status failed: $e', name: 'NativeWindowApplier');
      return const NotificationWindowStatus();
    }
  }

  static NotificationWindowStatus _statusFrom(Map<String, Object?>? map) {
    DateTime? at(String key) {
      final value = map?[key];
      return value is num
          ? DateTime.fromMillisecondsSinceEpoch(value.toInt())
          : null;
    }

    return NotificationWindowStatus(
      scheduledUntil: at('scheduledUntil'),
      planUntil: at('planUntil'),
      pendingCount: (map?['pendingCount'] as num?)?.toInt(),
    );
  }
}
