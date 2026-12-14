import 'dart:convert' show jsonEncode;

import '../domain/notification_plan.dart';
import '../domain/notification_plan_builder.dart';
import '../domain/planned_notification.dart';
import '../../domain/adhan_window_policy.dart';

/// عقد الخطة مع المطبّق الأصلي على iOS (`NotificationWindowStore.swift`).
///
/// الشكل ثابت ومشترك مع Swift؛ أي تغيير فيه يرفع [nativePlanVersion]:
/// ```
/// {"version":1,"signature":String,"planUntil":epochMs,"capacity":60,
///  "managedIdRanges":[[1000,1199],[20000,21999]],
///  "openAppReminder":{"id":21000,"title":String,"subtitle":String?,
///    "body":String,"sound":String?,"payload":String},
///  "entries":[{"id":Int,"fireAt":epochMs,"kind":String,"title":String,
///    "subtitle":String?,"body":String,"sound":String?,"payload":String,
///    "hash":String}]}
/// ```
const int nativePlanVersion = 1;

/// خانات iOS المتاحة للخطة: 64 ناقص الخانات المحجوزة لمنشورات الخادم.
const int nativePlanCapacity = 64 - AdhanWindowPolicy.reservedPostSlots;

extension NotificationPlanNativeJson on NotificationPlan {
  /// الخطة بصيغة العقد. `sound` اسم ملف iOS بالامتداد أو null للصامت (الخطة
  /// تُبنى لمنصة iOS)، و`payload` النص الذي ينتجه
  /// `LocalNotificationsService.encodePayload`.
  ///
  /// [openAppFallback] يُستعمل حين تخلو الخطة من العناصر، فيبقى الشكل ثابتًا؛
  /// ابنِه بـ `NotificationPlanBuilder.openAppReminder`.
  Map<String, Object?> toNativeJson({PlannedNotification? openAppFallback}) {
    final openApp = openAppReminder ?? openAppFallback;
    if (openApp == null) {
      throw StateError(
        'A plan without entries needs openAppFallback for the native contract',
      );
    }
    return {
      'version': nativePlanVersion,
      'signature': signature,
      'planUntil': planUntil.millisecondsSinceEpoch,
      'capacity': nativePlanCapacity,
      'managedIdRanges': [
        for (final range in NotificationIds.managedRanges) [...range],
      ],
      'openAppReminder': {
        'id': openApp.id,
        'title': openApp.title,
        'subtitle': openApp.subtitle,
        'body': openApp.body,
        'sound': openApp.darwinSound,
        'payload': openApp.encodedPayload,
      },
      'entries': [
        for (final entry in entries)
          {
            'id': entry.id,
            'fireAt': entry.fireAt.millisecondsSinceEpoch,
            'kind': entry.kind.wireName,
            'title': entry.title,
            'subtitle': entry.subtitle,
            'body': entry.body,
            'sound': entry.darwinSound,
            'payload': entry.encodedPayload,
            'hash': entry.contentHash,
          },
      ],
    };
  }

  /// [toNativeJson] نصًا جاهزًا لقناة `setPlan`.
  String toNativeJsonString({PlannedNotification? openAppFallback}) =>
      jsonEncode(toNativeJson(openAppFallback: openAppFallback));
}
