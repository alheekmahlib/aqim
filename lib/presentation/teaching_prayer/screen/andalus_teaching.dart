part of '../teaching.dart';

/// تعليم الصلاة في ثيم «أندلسي»: المحراب، فبطاقة الشهر، فالأقسام.
class _AndalusTeachingView extends StatelessWidget {
  const _AndalusTeachingView({required this.ctrl});
  final TeachingPrayerController ctrl;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      const AppBarWidget(withBackButton: false, title: 'teachingPrayer'),
      Expanded(
        child: GetBuilder<TeachingPrayerController>(
          id: 'content_state',
          builder: (_) => GetBuilder<TeachingPrayerController>(
            id: 'loading_state',
            builder: (_) => _content(context),
          ),
        ),
      ),
    ],
  );

  Widget _content(BuildContext context) {
    if (ctrl.isLoading.value) {
      return const Center(
        child: CircularProgressIndicator(color: AndalusPalette.coral),
      );
    }
    final sections = ctrl.sections;
    if (sections.isEmpty) {
      return Center(
        child: Text(
          'noData'.trParams({'x': 'TeachingPrayer'}),
          style: andalusText(context, 16, bold: true),
        ),
      );
    }
    final lang = ctrl.currentLang;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            16,
            4,
            16,
            104 + MediaQuery.paddingOf(context).bottom,
          ),
          children: [
            _AndalusMonthCard(ctrl: ctrl),
            for (final section in sections)
              AndalusCard(
                margin: const EdgeInsets.only(bottom: 14),
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
                title: section.resolveName(lang),
                child: Column(
                  children: [
                    for (final branch in section.branches)
                      _AndalusTopicRow(
                        name: branch.resolveName(lang),
                        onTap: () => _openTopic(
                          context,
                          sheet: section.resolveName(lang),
                          name: branch.resolveName(lang),
                          text: branch.resolveSubtitle(lang),
                        ),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  static void _openTopic(
    BuildContext context, {
    required String sheet,
    required String name,
    required String text,
  }) => context.customBottomSheet(
    textTitle: sheet,
    containerColor: context.theme.colorScheme.primaryContainer,
    child: Builder(
      builder: (context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: AndalusCard(
          margin: EdgeInsets.zero,
          title: name,
          child: _AndalusTopicText(text),
        ),
      ),
    ),
  );
}

/// موضوع داخل قسم: اسمه وسهم، وبينه وبين ما قبله خط رفيع.
class _AndalusTopicRow extends StatelessWidget {
  const _AndalusTopicRow({
    required this.name,
    required this.onTap,
    this.divider = true,
  });
  final String name;
  final bool divider;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = AndalusPalette.of(context);
    return InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 50),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          border: divider ? Border(top: BorderSide(color: p.track)) : null,
        ),
        child: Row(
          children: [
            Expanded(child: Text(name, style: andalusText(context, 16))),
            Icon(Icons.chevron_right_rounded, color: p.muted),
          ],
        ),
      ),
    );
  }
}

/// نص الشرح كما هو؛ ألوان الاقتباس وحدها تُبدَّل بلون يُقرأ فوق البطاقة.
class _AndalusTopicText extends StatelessWidget {
  const _AndalusTopicText(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    final p = AndalusPalette.of(context);
    final plain = context.theme.colorScheme.inversePrimary;
    return ArabicJustifiedRichText(
      textSpan: TextSpan(
        style: andalusText(context, 17).copyWith(height: 1.8),
        children: [
          for (final span in text.buildTextString())
            TextSpan(
              text: span.text,
              style: (span.style ?? const TextStyle()).copyWith(
                color: span.style?.color == plain ? p.ink : p.accent,
              ),
            ),
        ],
      ),
      textAlign: TextAlign.justify,
    );
  }
}

/// بطاقة الشهر الهجري في أعلى الصفحة، وتفتح ما ورد فيه.
class _AndalusMonthCard extends StatelessWidget {
  const _AndalusMonthCard({required this.ctrl});
  final TeachingPrayerController ctrl;

  @override
  Widget build(BuildContext context) => Obx(() {
    final p = AndalusPalette.of(context);
    final hijri = EventController.instance.hijriNow;
    final month = hijri.hMonth;
    final hasMonth =
        ctrl.getMonthData(month) != null &&
        ctrl.getHadithForMonth(month) != null;
    return AndalusCard(
      margin: const EdgeInsets.only(bottom: 14),
      onTap: hasMonth
          ? () => customBottomSheet(
              textTitle: 'aboutMonth'.tr,
              containerColor: context.theme.colorScheme.primaryContainer,
              child: _AndalusMonthSheet(ctrl: ctrl, month: month),
            )
          : null,
      child: Row(
        children: [
          HorseshoeArch(
            width: 84,
            height: 94,
            fill: p.stone,
            alignment: const Alignment(0, .1),
            child: customSvgWithColor(
              SvgPath.svgLiatafaqahuu,
              width: 58,
              color: p.accent,
            ),
          ),
          const Gap(16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  weekDaysFullName[hijri.weekDay() - 1].tr,
                  style: andalusText(context, 15, muted: true),
                ),
                Row(
                  children: [
                    Text(
                      '${hijri.hDay}'.convertNumbersToCurrentLang(),
                      style: andalusText(context, 34, bold: true),
                    ),
                    const Gap(10),
                    Flexible(
                      child: customSvgWithColor(
                        'assets/svg/hijri/${hijri.hMonth}.svg',
                        height: 40,
                        color: p.ink,
                      ),
                    ),
                  ],
                ),
                if (hasMonth) ...[
                  const Gap(4),
                  Text(
                    'aboutMonth'.tr,
                    style: andalusText(
                      context,
                      15,
                      bold: true,
                      color: p.accent,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (hasMonth) Icon(Icons.chevron_right_rounded, color: p.muted),
        ],
      ),
    );
  });
}

enum _MonthTab { about, sunnahs, heresies }

/// ما ورد في الشهر: نصّه، وسننه، وبدعه.
class _AndalusMonthSheet extends StatefulWidget {
  const _AndalusMonthSheet({required this.ctrl, required this.month});
  final TeachingPrayerController ctrl;
  final int month;

  @override
  State<_AndalusMonthSheet> createState() => _AndalusMonthSheetState();
}

class _AndalusMonthSheetState extends State<_AndalusMonthSheet> {
  _MonthTab? _picked;

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.ctrl;
    final lang = ctrl.currentLang;
    final hadith = ctrl.getHadithForMonth(widget.month);
    final items = {
      _MonthTab.sunnahs: [
        for (final s in ctrl.getSunnahsForMonth(widget.month))
          (s.resolveName(lang), s.resolveDescription(lang)),
      ],
      _MonthTab.heresies: [
        for (final h in ctrl.getHeresiesForMonth(widget.month))
          (h.resolveName(lang), h.resolveDescription(lang)),
      ],
    };
    String label(_MonthTab tab) => tab == _MonthTab.about
        ? 'aboutMonth'.tr
        : FloatingMenuWidget._getLocalizedText(tab.name, lang);

    final tabs = [
      if (hadith != null && hadith.isNotEmpty) _MonthTab.about,
      for (final MapEntry(:key, :value) in items.entries)
        if (value.isNotEmpty) key,
    ];
    if (tabs.isEmpty) return const SizedBox.shrink();
    final tab = _picked ?? tabs.first;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (tabs.length > 1) ...[
            AndalusSegments<_MonthTab>(
              values: tabs,
              selected: tab,
              label: label,
              onChanged: (value) => setState(() => _picked = value),
            ),
            const Gap(14),
          ],
          AndalusCard(
            margin: EdgeInsets.zero,
            padding: tab == _MonthTab.about
                ? const EdgeInsets.all(18)
                : const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
            child: tab == _MonthTab.about
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _AndalusTopicText(hadith!.ayahOrHadith),
                      if (hadith.bookInfo.isNotEmpty) ...[
                        const Gap(12),
                        Text(
                          hadith.bookInfo,
                          style: andalusText(context, 14, muted: true),
                        ),
                      ],
                    ],
                  )
                : Column(
                    children: [
                      for (final (i, (name, text)) in items[tab]!.indexed)
                        _AndalusTopicRow(
                          name: name,
                          divider: i > 0,
                          onTap: () => _AndalusTeachingView._openTopic(
                            context,
                            sheet: label(tab),
                            name: name,
                            text: text,
                          ),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}
