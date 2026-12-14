/// لقطة من اختيار المستخدم لصوت الأذان، بما يلزم لاختيار صوت الإشعار على كل
/// منصة. تقرؤها `StoredSelectedAdhanSound` من التخزين والقرص، فيبقى ما
/// يستعملها نقيًّا.
class SelectedAdhanSound {
  const SelectedAdhanSound({
    this.selectedIndex,
    this.legacyPathIndex,
    this.storedPath,
    this.downloadedSegmentName,
    this.adhanAudioPath,
    this.fajrAdhanAudioPath,
  });

  /// فهرس المقرئ في الكتالوج (ADHAN_SELECTED_INDEX).
  final String? selectedIndex;

  /// الفهرس القديم (ADHAN_PATH_INDEX)، يُرجع إليه حين يغيب [selectedIndex].
  final String? legacyPathIndex;

  /// المسار المخزّن للأذان (ADHAN_PATH)، يُشتق منه المقرئ على macOS.
  final String? storedPath;

  /// اسم مقطع داروين المحمّل (30 ثانية أو أقل) في Library/Sounds إن وُجد.
  final String? downloadedSegmentName;

  /// مسار ملف الأذان الكامل المحمّل لمنبّه أندرويد، إن وُجد على القرص.
  final String? adhanAudioPath;

  /// مسار ملف أذان الفجر الكامل المحمّل، إن وُجد على القرص.
  final String? fajrAdhanAudioPath;

  /// قيم ثابتة الترتيب تدخل في توقيع مدخلات الخطة.
  List<String?> get signatureParts => [
    selectedIndex,
    legacyPathIndex,
    storedPath,
    downloadedSegmentName,
    adhanAudioPath,
    fajrAdhanAudioPath,
  ];
}
