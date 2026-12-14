import 'dart:io' show File, Platform;

import 'package:get_storage/get_storage.dart';

import '../../../../core/utils/constants/shared_preferences_constants.dart';
import '../domain/selected_adhan_sound.dart';

/// يقرأ اختيار صوت الأذان من التخزين (حاوية AdhanSounds) ويتحقق من وجود
/// الملفات المحمّلة على القرص. أي خطأ في القراءة يعني الرجوع للمدمج.
class StoredSelectedAdhanSound {
  const StoredSelectedAdhanSound._();

  static const String _boxName = 'AdhanSounds';

  static SelectedAdhanSound read() {
    String? selectedIndex;
    String? legacyPathIndex;
    String? storedPath;
    try {
      final box = GetStorage(_boxName);
      selectedIndex = box.read<String?>(ADHAN_SELECTED_INDEX);
      legacyPathIndex = box.read<String?>(ADHAN_PATH_INDEX);
      storedPath = box.read<String?>(ADHAN_PATH);
    } catch (_) {}
    return SelectedAdhanSound(
      selectedIndex: selectedIndex,
      legacyPathIndex: legacyPathIndex,
      storedPath: storedPath,
      downloadedSegmentName: downloadedDarwinSegmentName(),
      adhanAudioPath: adhanAudioPath(),
      fajrAdhanAudioPath: adhanAudioPath(fajr: true),
    );
  }

  /// فهرس المقرئ المختار، بالرجوع للفهرس القديم.
  static int? _selectedIndex(GetStorage box) => int.tryParse(
    box.read<String?>(ADHAN_SELECTED_INDEX) ??
        box.read<String?>(ADHAN_PATH_INDEX) ??
        '',
  );

  /// مسار الصوت الكامل المحمّل للمقرئ المختار (الفجري عند الطلب)، إن وُجد
  /// الملف فعلاً على القرص. يستخدمه مشغّل أذان أندرويد وتشغيل الأذان
  /// الكامل داخل التطبيق؛ null يعني الرجوع للمورد الافتراضي المدمج.
  static String? adhanAudioPath({bool fajr = false}) {
    try {
      final box = GetStorage(_boxName);
      final selectedIndex = _selectedIndex(box);
      if (selectedIndex == null) return null;
      final key = fajr
          ? '$selectedIndex$ADHAN_PATH_FAJIR_AUDIO'
          : '$selectedIndex$ADHAN_PATH_AUDIO';
      final path = box.read<String?>(key);
      return (path != null && File(path).existsSync()) ? path : null;
    } catch (_) {
      return null;
    }
  }

  /// اسم ملف مقطع Darwin المحمّل (≤30 ثانية) في Library/Sounds — يُحله
  /// UNNotificationSound — أو null للرجوع للصوت المدمج من حزمة التطبيق.
  /// لا توجد مقاطع فجرية منفصلة حالياً؛ مقطع الفجر يرجع للعادي.
  static String? downloadedDarwinSegmentName() {
    if (!Platform.isIOS && !Platform.isMacOS) return null;
    try {
      final box = GetStorage(_boxName);
      final selectedIndex = _selectedIndex(box);
      if (selectedIndex == null) return null;
      final path = box.read<String?>('$selectedIndex$ADHAN_PATH_SEGMENT_AUDIO');
      if (path == null || !File(path).existsSync()) return null;
      return path.split(Platform.pathSeparator).last;
    } catch (_) {
      return null;
    }
  }
}
