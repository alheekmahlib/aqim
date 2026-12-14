import 'package:get_storage/get_storage.dart';

import '/core/utils/constants/shared_preferences_constants.dart';
import 'whats_new_release.dart';

/// يتتبع آخر إصدار رأى المستخدم ملاحظاته، ويحدد ما بقي ليُعرض.
///
/// منطق متزامن خالص فوق التخزين، بلا متحكم GetX: يُستدعى من شاشة البداية قبل
/// إنشاء [WhatsNewController] دون آثاره الجانبية.
class WhatsNewProgress {
  WhatsNewProgress({
    GetStorage? storage,
    List<WhatsNewRelease> releases = whatsNewReleases,
  }) : _box = storage ?? GetStorage(),
       _releases = List.unmodifiable(releases);

  final GetStorage _box;
  final List<WhatsNewRelease> _releases;

  /// آخر فهرس في النظام القديم (`LAST_SHOWN_UPDATE_INDEX`)؛ كان يصف 1.5.0.
  static const int legacyLatestIndex = 8;

  /// رقم البناء المقابل لذلك الفهرس عند الترحيل.
  static const int legacyLatestBuild = 42;

  /// آخر رقم بناء رأى المستخدم ملاحظاته، أو `null` إن لم يرَ شيئًا قط.
  ///
  /// المفتاح الجديد أولًا، ثم ترحيل الفهرس القديم: من رأى الفهرس 8 رأى
  /// ملاحظات 1.5.0، ومن رأى ما قبله يُعرض عليه كل ما في السجل.
  int? get lastSeenBuild {
    final stored = _box.read(LAST_SEEN_WHATS_NEW_BUILD);
    if (stored is int) return stored;
    final legacy = _box.read(LAST_SHOWN_UPDATE_INDEX);
    if (legacy is int) {
      return legacy >= legacyLatestIndex ? legacyLatestBuild : 0;
    }
    return null;
  }

  bool get hasRecord => lastSeenBuild != null;

  /// الإصدارات التي لم يرَها المستخدم بعد، من الأقدم إلى الأحدث.
  List<WhatsNewRelease> get pending {
    final seen = lastSeenBuild ?? 0;
    return _releases.where((release) => release.build > seen).toList();
  }

  int get _latestBuild => _releases.isEmpty ? 0 : _releases.last.build;

  /// يسجّل أن المستخدم رأى كل ما في السجل.
  Future<void> markSeen() =>
      _box.write(LAST_SEEN_WHATS_NEW_BUILD, _latestBuild);

  /// التثبيت الجديد لا يُعرض عليه «ما الجديد»: يُسجَّل السجل الحالي مقروءًا
  /// ما دام لا أثر لمشاهدة سابقة.
  Future<void> skipForFreshInstall() async {
    if (!hasRecord) await markSeen();
  }
}
