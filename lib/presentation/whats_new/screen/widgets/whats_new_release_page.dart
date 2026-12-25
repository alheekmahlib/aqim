part of '../../whats_new.dart';

/// صفحة إصدار واحد: رقم الإصدار، فالعنوان، فالملاحظات سطرًا سطرًا.
class WhatsNewReleasePage extends StatelessWidget {
  const WhatsNewReleasePage({super.key, required this.release});

  final WhatsNewRelease release;

  @override
  Widget build(BuildContext context) {
    final notes = [
      ...parseWhatsNewNotes(release.detailsKey.tr),
      if (release.androidDetailsKey.isNotEmpty &&
          defaultTargetPlatform == TargetPlatform.android)
        ...parseWhatsNewNotes(release.androidDetailsKey.tr),
    ];
    final title = release.titleKey.isEmpty
        ? "What's New".tr
        : release.titleKey.tr;

    return ListView(
      padding: const EdgeInsets.only(top: 24, bottom: 48),
      children: [
        Text(
          'whatsNewVersion'.trParams({
            'version': release.version.convertNumbersToCurrentLang(),
          }),
          style: TextStyle(
            fontFamily: AppFonts.current,
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: context.splashAccent,
            height: 1.4,
          ),
        ),
        const Gap(2),
        Text(
          title,
          style: TextStyle(
            fontFamily: AppFonts.current,
            fontSize: 30,
            fontWeight: FontWeight.w700,
            color: context.theme.canvasColor,
            height: 1.3,
          ),
        ),
        if (release.imagePath.isNotEmpty) ...[
          const Gap(20),
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Image.asset(release.imagePath, fit: BoxFit.cover),
          ),
        ],
        const Gap(20),
        for (var i = 0; i < notes.length; i++) ...[
          if (i > 0)
            Divider(
              height: 1,
              thickness: 1,
              color: context.theme.canvasColor.withValues(alpha: .08),
            ),
          WhatsNewNoteRow(text: notes[i]),
        ],
      ],
    );
  }
}
