/// قرارات نقيّة (بلا Flutter ولا تخزين) لمؤقت ملء نافذة إشعارات الصلاة على macOS.
class RefillTickPolicy {
  const RefillTickPolicy._();

  /// كم بين فحصين: قصير بما يكفي ألّا تفرغ النافذة بين فحصين، وطويل بما يوفر
  /// الطاقة في تطبيق مقيم.
  static const Duration interval = Duration(hours: 1);

  /// هل تغيّرت المنطقة الزمنية منذ آخر فحص؟ يكفي أن يتغير الاسم أو الإزاحة:
  /// الإشعارات مجدولة بالتوقيت المحلي، فبتغيّره تصير بمواقيت خاطئة وتُعاد كلها.
  static bool timeZoneChanged({
    required String previousName,
    required Duration previousOffset,
    required DateTime now,
  }) {
    return previousName != now.timeZoneName ||
        previousOffset != now.timeZoneOffset;
  }
}
