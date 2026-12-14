import 'dart:convert' show jsonEncode;

import 'stable_hash.dart';

/// أنواع الإشعارات التي تنتجها خطة الإشعارات. [wireName] هو الاسم الثابت في
/// عقد JSON مع الطبقة الأصلية، فلا يُغيَّر.
enum PlannedNotificationKind {
  adhan('adhan'),
  iqama('iqama'),
  reminder('reminder'),
  suhoor('suhoor'),
  iftar('iftar'),
  lastTen('lastTen'),
  openApp('openApp');

  const PlannedNotificationKind(this.wireName);

  final String wireName;
}

/// بيانات منبّه الأذان الأصلي على أندرويد، الذي يعمل بجانب الإشعار نفسه
/// وبمعرفه (انظر `AdhanAlarmsScheduler`). على غير أندرويد لا يُستخدم.
class PlannedAdhanAlarm {
  const PlannedAdhanAlarm({
    this.filePath,
    required this.title,
    required this.text,
    required this.stopActionLabel,
  });

  /// مسار ملف الأذان المحمّل؛ null يعني المورد المدمج.
  final String? filePath;
  final String title;
  final String text;
  final String stopActionLabel;

  String get _canonical => jsonEncode([filePath, title, text, stopActionLabel]);

  @override
  bool operator ==(Object other) =>
      other is PlannedAdhanAlarm && other._canonical == _canonical;

  @override
  int get hashCode => _canonical.hashCode;
}

/// إشعار واحد في الخطة، بكل ما يلزم لجدولته على أي منصة.
class PlannedNotification {
  PlannedNotification({
    required this.id,
    required DateTime fireAt,
    required this.kind,
    required this.title,
    this.subtitle,
    required this.body,
    this.darwinSound,
    required this.androidSoundType,
    required Map<String, String?> payload,
    this.adhanAlarm,
  }) : fireAt = fireAt.toUtc(),
       payload = Map.unmodifiable(payload);

  final int id;

  /// وقت الإطلاق بالتوقيت العالمي.
  final DateTime fireAt;
  final PlannedNotificationKind kind;
  final String title;

  /// السطر الثاني (summary في الكود القائم).
  final String? subtitle;
  final String body;

  /// اسم ملف الصوت على iOS (بالامتداد) أو macOS (بلا امتداد)؛ null للصامت.
  final String? darwinSound;

  /// قيمة `sound_type` التي تمرَّر لـ `LocalNotificationsService` على أندرويد:
  /// sound أو bell أو silent.
  final String androidSoundType;

  /// الحمولة كما يبنيها `NotifyHelper.scheduledNotification`، أي مع مفاتيح
  /// title وsummary وfired_at.
  final Map<String, String?> payload;

  /// منبّه الأذان على أندرويد، لإشعارات الأذان بالصوت الكامل فقط.
  final PlannedAdhanAlarm? adhanAlarm;

  /// الحمولة نصًا بالترميز نفسه الذي يستعمله
  /// `LocalNotificationsService.encodePayload`.
  String get encodedPayload => jsonEncode(payload);

  /// بصمة المحتوى: تتغير إذا تغير أي شيء يراه المستخدم أو يسمعه، فيعيد
  /// المطبّق جدولة هذا المعرّف وحده.
  late final String contentHash = stableHash(
    jsonEncode([
      id,
      fireAt.millisecondsSinceEpoch,
      kind.wireName,
      title,
      subtitle,
      body,
      darwinSound,
      androidSoundType,
      encodedPayload,
      adhanAlarm?._canonical,
    ]),
  );

  @override
  bool operator ==(Object other) =>
      other is PlannedNotification && other.contentHash == contentHash;

  @override
  int get hashCode => contentHash.hashCode;

  @override
  String toString() =>
      'PlannedNotification(${kind.wireName} #$id at '
      '${fireAt.toIso8601String()})';
}
