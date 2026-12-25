/// إصدار واحد في شاشة «ما الجديد».
///
/// [build] هو رقم البناء (الجزء بعد `+` في `pubspec.yaml`) لأول بناء نُشرت
/// معه هذه الملاحظات؛ وهو ما تُقارَن به آخر نسخة رآها المستخدم. [version] اسم
/// الإصدار للتوثيق ولحارس الاختبار. [detailsKey] مفتاح ترجمة خاص بهذا الإصدار
/// لا يُعاد استعماله لإصدار لاحق. [androidDetailsKey] مفتاح بنود تخص أندرويد
/// وحده، فلا تُعرض ولا تُذكر على غيره.
class WhatsNewRelease {
  const WhatsNewRelease({
    required this.version,
    required this.build,
    required this.detailsKey,
    this.androidDetailsKey = '',
    this.titleKey = '',
    this.imagePath = '',
  });

  final String version;
  final int build;
  final String detailsKey;
  final String androidDetailsKey;
  final String titleKey;
  final String imagePath;
}

/// سجل «ما الجديد» من الأقدم إلى الأحدث.
///
/// عند إصدار نسخة جديدة:
/// 1. ارفع `version` في `pubspec.yaml`.
/// 2. أضف مدخلًا في آخر القائمة بالإصدار نفسه ورقم بنائه، ومفتاحًا جديدًا
///    `whatsNew_<major>_<minor>_<patch>` في ملفات اللغات الإحدى عشرة.
/// 3. احذف أقدم مدخل (ومفاتيحه) إن تجاوزت القائمة ثلاثة إصدارات.
///
/// يرى المستخدم كل مدخل رقم بنائه أكبر من آخر ما رآه، صفحةً لكل إصدار.
const List<WhatsNewRelease> whatsNewReleases = [
  WhatsNewRelease(version: '1.6.2', build: 49, detailsKey: 'whatsNew_1_6_2'),
  WhatsNewRelease(version: '1.6.3', build: 50, detailsKey: 'whatsNew_1_6_3'),
  WhatsNewRelease(
    version: '1.7.0',
    build: 53,
    detailsKey: 'whatsNew_1_7_0',
    androidDetailsKey: 'whatsNew_1_7_0_android',
  ),
];

/// يقسّم نص الملاحظات إلى بنود: سطر لكل بند، وتُزال علامة ۞ البادئة إن وُجدت.
List<String> parseWhatsNewNotes(String text) => text
    .split('\n')
    .map((line) => line.replaceFirst(RegExp(r'^\s*۞\s*'), '').trim())
    .where((line) => line.isNotEmpty)
    .toList();
