import 'dart:async';

import 'package:aqim/presentation/prayers/domain/refill_tick_policy.dart';

/// مؤقت ملء نافذة إشعارات الصلاة على macOS: كل ساعة يمسح النافذة، وعند تغيّر
/// المنطقة الزمنية يعيد الجدولة كاملة.
///
/// لا يُعتمد عليه وحده في الاستيقاظ من النوم: مؤقّتات Dart تتوقف والماك نائم
/// فتنطلق بعد الاستيقاظ ببقية الدورة لا فورًا — لذا يستدعي [checkNow] من يستقبل
/// إشعار استيقاظ النظام (didWake من Swift).
class PrayerRefillTicker {
  PrayerRefillTicker({
    required this.onTick,
    required this.onTimeZoneChanged,
    this.interval = RefillTickPolicy.interval,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  /// مسح النافذة: يعيد ملءها إن قصرت (لا يفعل شيئًا وهي كافية).
  final Future<void> Function() onTick;

  /// إعادة جدولة كاملة (تغيّرت المنطقة الزمنية).
  final Future<void> Function() onTimeZoneChanged;

  final Duration interval;
  final DateTime Function() _now;

  Timer? _timer;
  String? _zoneName;
  Duration? _zoneOffset;
  bool _inFlight = false;

  bool get isRunning => _timer != null;

  void start() {
    if (_timer != null) return;
    _rememberZone();
    _timer = Timer.periodic(interval, (_) => unawaited(_fire()));
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
  }

  /// فحص فوري خارج الدورة (استيقاظ من النوم).
  Future<void> checkNow() => _fire();

  Future<void> _fire() async {
    // فحص واحد في الوقت: إن كان فحص سابق ما زال قائمًا تُخطَّى هذه الدورة.
    if (_inFlight) return;
    _inFlight = true;
    try {
      final now = _now();
      final zoneChanged = RefillTickPolicy.timeZoneChanged(
        previousName: _zoneName ?? now.timeZoneName,
        previousOffset: _zoneOffset ?? now.timeZoneOffset,
        now: now,
      );
      if (zoneChanged) {
        await onTimeZoneChanged();
      } else {
        await onTick();
      }
      _rememberZone();
    } finally {
      _inFlight = false;
    }
  }

  void _rememberZone() {
    final now = _now();
    _zoneName = now.timeZoneName;
    _zoneOffset = now.timeZoneOffset;
  }
}
