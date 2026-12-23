part of '../../prayers.dart';

/// ناقص، فالقيمة، فزائد: ضبط الدقائق في ثيم «أندلسي».
class _AndalusStepper extends StatelessWidget {
  const _AndalusStepper({required this.value, required this.onStep});
  final int value;
  final ValueChanged<int> onStep;

  @override
  Widget build(BuildContext context) {
    final p = AndalusPalette.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        AndalusRoundButton(
          icon: Icons.remove_rounded,
          label: 'prayerFeaturesDecrease'.tr,
          color: p.track,
          onPressed: () => onStep(-1),
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 44),
          child: ReactiveNumberText(
            text: '$value'.convertNumbersToCurrentLang(),
            textAlign: TextAlign.center,
            style: andalusText(context, 17, bold: true),
          ),
        ),
        AndalusRoundButton(
          icon: Icons.add_rounded,
          label: 'prayerFeaturesIncrease'.tr,
          color: p.track,
          onPressed: () => onStep(1),
        ),
      ],
    );
  }
}

/// ضبط وقت صلاة وإقامتها في بطاقة واحدة.
class _AndalusTimeAdjustCard extends StatelessWidget {
  const _AndalusTimeAdjustCard({
    required this.adhanCtrl,
    required this.index,
    this.showName = true,
  });
  final AdhanController adhanCtrl;
  final int index;
  final bool showName;

  @override
  Widget build(BuildContext context) {
    final p = AndalusPalette.of(context);
    final prayer = adhanCtrl.prayerNameList[index];

    Widget row(String label, String time, _AndalusStepper stepper) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: andalusText(context, 14, muted: true)),
                ReactiveNumberText(
                  text: time
                      .replaceFirst(RegExp(r'^[0٠০۰](?=.)'), '')
                      .convertNumbersToCurrentLang(),
                  style: andalusText(context, 18, bold: true),
                ),
              ],
            ),
          ),
          stepper,
        ],
      ),
    );

    return AndalusCard(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
      child: Column(
        children: [
          row(
            showName ? '${prayer['title']}'.tr : 'SetPrayerTimes'.tr,
            '${prayer['time']}',
            _AndalusStepper(
              value: adhanCtrl.state.adjustments.getAdjustmentByIndex(index),
              onStep: (step) =>
                  adhanCtrl.adjustPrayerTime(index, isAdding: step > 0),
            ),
          ),
          if (IqamaOffsets.hasIqama(index)) ...[
            Divider(height: 1, color: p.track),
            row(
              'iqama'.tr,
              '${prayer['iqamaTime'] ?? ''}',
              _AndalusStepper(
                value: adhanCtrl.state.iqamaOffsets.getByIndex(index),
                onStep: (step) =>
                    adhanCtrl.adjustIqamaOffset(index, isAdding: step > 0),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// تفاصيل الصلاة: وقتها، فالعدّاد، فما ورد فيها، فضبطها وتنبيهها.
class _AndalusPrayerDetails extends StatelessWidget {
  const _AndalusPrayerDetails({
    required this.adhanCtrl,
    required this.index,
    this.summary,
    this.notificationPrayer,
  });
  final AdhanController adhanCtrl;
  final int index;
  final String? summary;

  /// اسم الصلاة لخيارات تنبيهها، أو null لما لا تنبيه له.
  final String? notificationPrayer;

  @override
  Widget build(BuildContext context) {
    final prayer = adhanCtrl.prayerNameList[index];
    final text = prayerHadithsList[index];
    final showIqama =
        IqamaOffsets.hasIqama(index) &&
        adhanCtrl.state.showIqamaTimes.value &&
        prayer['iqamaTime'] != null;
    return SingleChildScrollView(
      physics: const ClampingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 16),
            child: Row(
              children: [
                AndalusArchIcon(
                  icon: prayer['icon'] as IconData? ?? Icons.access_time,
                  selected: true,
                  size: 54,
                ),
                const Gap(14),
                Expanded(
                  child: Text(
                    summary ?? '${prayer['title']}'.tr,
                    style: andalusText(context, 26, bold: true),
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    ReactiveNumberText(
                      text: '${prayer['time']}'.convertNumbersToCurrentLang(),
                      style: andalusText(context, 24, bold: true),
                    ),
                    if (showIqama)
                      ReactiveNumberText(
                        text: '${'iqama'.tr} ${prayer['iqamaTime']}',
                        style: andalusText(context, 14, muted: true),
                      ),
                  ],
                ),
              ],
            ),
          ),
          AndalusCard(
            margin: const EdgeInsets.only(bottom: 10),
            child: Column(
              children: [
                Text(
                  'timeLeft'.tr,
                  style: andalusText(context, 14, muted: true),
                ),
                SlideCountdownWidget(
                  fontSize: 42,
                  fontHeight: 1.25,
                  color: AndalusPalette.of(context).ink,
                  duration: adhanCtrl
                      .getDurationLeftForPrayerByIndex(index)
                      .value,
                ),
                const Gap(8),
                Obx(
                  () => AndalusStoneBar(
                    segments: [
                      (
                        0,
                        adhanCtrl.getTimeLeftForPrayerByIndex(index).value /
                            100,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (text['fromQuran'] != '')
            _AndalusSourceCard(
              title: 'fromQuran:',
              reference: '${text['ayahNumber']}',
              child: Text(
                '${text['fromQuran']}',
                style: andalusText(
                  context,
                  20,
                ).copyWith(fontFamily: 'uthmanic2', height: 1.8),
              ),
            ),
          if (text['fromSunnah'] != '')
            _AndalusSourceCard(
              title: 'fromSunnah:',
              reference: '${text['rule']}',
              child: ArabicJustifiedText(
                '${text['fromSunnah']}',
                style: andalusText(
                  context,
                  18,
                ).copyWith(fontFamily: 'naskh', height: 1.7),
              ),
            ),
          _AndalusTimeAdjustCard(
            adhanCtrl: adhanCtrl,
            index: index,
            showName: false,
          ),
          if (notificationPrayer != null)
            ActivateAdhanButton(index: index, prayerTitle: notificationPrayer!),
        ],
      ),
    );
  }
}

/// نص من القرآن أو السنة في بطاقة، وتحته مرجعه.
class _AndalusSourceCard extends StatelessWidget {
  const _AndalusSourceCard({
    required this.title,
    required this.reference,
    required this.child,
  });
  final String title, reference;
  final Widget child;

  @override
  Widget build(BuildContext context) => AndalusCard(
    margin: const EdgeInsets.only(bottom: 10),
    title: title.tr,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        child,
        const Gap(10),
        Text(
          reference,
          style: andalusText(
            context,
            14,
            muted: true,
          ).copyWith(fontFamily: 'naskh'),
        ),
      ],
    ),
  );
}

/// وقت النهي: متى يكون، ثم ما ورد فيه.
class _AndalusProhibitionDetails extends StatelessWidget {
  const _AndalusProhibitionDetails({required this.index});
  final int index;

  @override
  Widget build(BuildContext context) {
    final entry = prohibitionTimesList[index];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 16),
            child: Text(
              '${entry['title']}'.tr,
              style: andalusText(context, 18),
            ),
          ),
          _AndalusSourceCard(
            title: 'fromSunnah:',
            reference: '${entry['source']}',
            child: ArabicJustifiedText(
              '${entry['hadith']}',
              style: andalusText(
                context,
                18,
              ).copyWith(fontFamily: 'naskh', height: 1.7),
            ),
          ),
        ],
      ),
    );
  }
}

/// خيارات تنبيه الصلاة، والمختار منها مرجاني.
class _AndalusNotificationOptions extends StatelessWidget {
  const _AndalusNotificationOptions({
    required this.adhanCtrl,
    required this.index,
    required this.prayerTitle,
  });
  final AdhanController adhanCtrl;
  final int index;
  final String prayerTitle;

  @override
  Widget build(BuildContext context) {
    final selected = adhanCtrl.getPrayerNotificationIndexForPrayer(prayerTitle);
    return AndalusCard(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(8, 16, 8, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
            child: Text(
              'notificationOptions'.tr,
              style: andalusText(context, 17, bold: true),
            ),
          ),
          for (final (i, option) in notificationOptions.indexed)
            _option(context, i, option, i == selected),
        ],
      ),
    );
  }

  Widget _option(
    BuildContext context,
    int i,
    Map<String, dynamic> option,
    bool selected,
  ) {
    final ink = selected
        ? AndalusPalette.onCoral
        : AndalusPalette.of(context).ink;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? AndalusPalette.coral : Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => adhanCtrl.notificationOptionsOnTap(i, index),
          child: Container(
            constraints: const BoxConstraints(minHeight: 50),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              children: [
                Icon(option['icon'] as IconData, size: 24, color: ink),
                const Gap(14),
                Expanded(
                  child: Text(
                    '${option['title']}'.tr,
                    style: andalusText(context, 16, bold: selected, color: ink),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
