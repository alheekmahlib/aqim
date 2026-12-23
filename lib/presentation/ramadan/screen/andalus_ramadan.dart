part of '../events.dart';

/// شاشة رمضان في ثيم «أندلسي»: القضاء، فالختمة، فالتنبيهات.
class _AndalusRamadanView extends StatelessWidget {
  const _AndalusRamadanView();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: customSvgWithColor(
            'assets/svg/hijri/9.svg',
            width: 190,
            color: AndalusPalette.of(context).accent,
          ),
        ),
        const Gap(16),
        AndalusCard(
          margin: const EdgeInsets.only(bottom: 14),
          title: 'qadaSection'.tr,
          child: const Column(
            children: [_AndalusQadaSummary(), Gap(18), QadaCalendarWidget()],
          ),
        ),
        AndalusCard(
          margin: const EdgeInsets.only(bottom: 14),
          title: 'quranSection'.tr,
          child: const _AndalusKhatma(),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(6, 6, 6, 10),
          child: Text(
            'notificationsSection'.tr,
            style: andalusText(context, 17, bold: true),
          ),
        ),
        const RamadanNotificationsSettings(),
      ],
    ),
  );
}

/// حلقة ما قُضي، وبجانبها الإجمالي والمتبقي.
class _AndalusQadaSummary extends StatelessWidget {
  const _AndalusQadaSummary();

  @override
  Widget build(BuildContext context) => Obx(() {
    final ctrl = RamadanController.instance;
    final missed = ctrl.missedDays.length;
    final fasted = ctrl.fastedDays.length;
    final p = AndalusPalette.of(context);
    if (missed == 0) {
      return Row(
        children: [
          const AndalusArchIcon(icon: SolarIconsOutline.calendar, size: 54),
          const Gap(14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'noMissedDays'.tr,
                  style: andalusText(context, 16, bold: true),
                ),
                Text(
                  'tapCalendarToAddMissedDays'.tr,
                  style: andalusText(context, 14, muted: true),
                ),
              ],
            ),
          ),
        ],
      );
    }
    final progress = fasted / missed;
    Widget stat(String label, int value, {bool strong = false}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Expanded(
            child: Text(label, style: andalusText(context, 14, muted: true)),
          ),
          const Gap(8),
          Text(
            '$value'.convertNumbersToCurrentLang(),
            style: andalusText(
              context,
              18,
              bold: true,
              color: strong ? p.accent : p.ink,
            ),
          ),
        ],
      ),
    );
    return Row(
      children: [
        AndalusRing(
          size: 116,
          progress: progress,
          stones: 28,
          child: progress >= 1
              ? Icon(Icons.check_rounded, size: 42, color: p.accent)
              : Text(
                  '${(progress * 100).round()}%'.convertNumbersToCurrentLang(),
                  style: andalusText(context, 22, bold: true),
                ),
        ),
        const Gap(18),
        Expanded(
          child: Column(
            children: [
              stat('totalMissedDays'.tr, missed),
              stat('fastedDays'.tr, fasted),
              stat('remainingQada'.tr, missed - fasted, strong: true),
            ],
          ),
        ),
      ],
    );
  });
}

/// حلقة الأجزاء وزرّا الزيادة والنقص، ثم عدد الختمات.
class _AndalusKhatma extends StatelessWidget {
  const _AndalusKhatma();

  @override
  Widget build(BuildContext context) => GetBuilder<RamadanController>(
    init: RamadanController.instance,
    builder: (ctrl) {
      final p = AndalusPalette.of(context);
      return Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              AndalusRoundButton(
                icon: Icons.remove_rounded,
                size: 48,
                color: p.track,
                onPressed: ctrl.decrementJuz,
              ),
              // ثلاثون حجرًا: حجر لكل جزء.
              AndalusRing(
                size: 136,
                stones: 30,
                progress: ctrl.khatmaProgress / 100,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${ctrl.currentJuz.value}'.convertNumbersToCurrentLang(),
                      style: andalusText(context, 34, bold: true),
                    ),
                    Text(
                      'juz'.tr,
                      style: andalusText(context, 14, muted: true),
                    ),
                  ],
                ),
              ),
              AndalusRoundButton(
                icon: Icons.add_rounded,
                size: 48,
                color: p.track,
                onPressed: ctrl.incrementJuz,
              ),
            ],
          ),
          const Gap(14),
          Row(
            children: [
              Expanded(
                child: Text(
                  '${ctrl.completedKhatmasCount} ${'khatmas'.tr}'
                      .convertNumbersToCurrentLang(),
                  style: andalusText(context, 17, bold: true),
                ),
              ),
              AndalusButton(
                label: 'reset'.tr,
                secondary: true,
                onPressed: ctrl.resetQuranData,
              ),
            ],
          ),
        ],
      );
    },
  );
}
