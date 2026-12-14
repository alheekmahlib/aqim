part of '../../whats_new.dart';

extension WhatsNewGetters on WhatsNewController {
  /// يسجّل أن المستخدم رأى الملاحظات الحالية، فلا تُعرض حتى إصدار لاحق.
  Future<void> markAsSeen() => progress.markSeen();
}
