part of '../../prayers.dart';

class SetTimingCalculations extends StatelessWidget {
  SetTimingCalculations({super.key});

  final adhanCtrl = AdhanController.instance;

  static Widget _title(
    BuildContext context,
    String title, {
    double alpha = 1,
  }) => context.isAndalus
      ? AndalusSectionTitle(title.tr)
      : Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Text(
            title.tr,
            style: TextStyle(
              color: context.theme.colorScheme.inversePrimary.withValues(
                alpha: alpha,
              ),
              fontFamily: AppFonts.current,
              fontStyle: FontStyle.italic,
              fontWeight: FontWeight.bold,
              fontSize: 14,
            ),
          ),
        );

  @override
  Widget build(BuildContext context) {
    return GetBuilder<AdhanController>(
      id: 'init_athan',
      builder: (adhanCtrl) => Column(
        children: [
          _title(context, 'setTimingCalculations'),
          CustomSwitchWidget<AdhanController>(
            controller: AdhanController.instance,
            startPadding: 16.0,
            endPadding: 16.0,
            title: 'automaticallyDetermineCalculationMethod',
            value: adhanCtrl.state.autoCalculationMethod.value,
            onChanged: (bool value) => adhanCtrl.switchAutoCalculation(value),
          ),
          Obx(
            () => !adhanCtrl.state.autoCalculationMethod.value
                ? PickCalculationMethod()
                : const SizedBox.shrink(),
          ),
          _title(context, 'madhab', alpha: .7),
          _PrayerCalculationChoice(
            title: 'shafie',
            selected: !adhanCtrl.state.isHanafi,
            onTap: () => adhanCtrl.hanafiOnTap(false),
          ),
          _PrayerCalculationChoice(
            title: 'hanafe',
            selected: adhanCtrl.state.isHanafi,
            onTap: () => adhanCtrl.hanafiOnTap(true),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0),
            child: Text(
              'madhabNote'.tr,
              style: context.isAndalus
                  ? andalusText(context, 14, muted: true)
                  : TextStyle(
                      fontFamily: AppFonts.current,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: context.theme.colorScheme.inversePrimary
                          .withValues(alpha: .5),
                    ),
              textAlign: context.isAndalus
                  ? TextAlign.start
                  : TextAlign.justify,
            ),
          ),
          const Gap(32),
          _PrayerCalculationChoice(
            title: 'middleOfTheNight',
            selected: adhanCtrl.state.middleOfTheNight.value,
            onTap: () => adhanCtrl.getHighLatitudeRule(0),
          ),
          _PrayerCalculationChoice(
            title: 'SeventhOfTheNight',
            selected: adhanCtrl.state.seventhOfTheNight.value,
            onTap: () => adhanCtrl.getHighLatitudeRule(1),
          ),
          _PrayerCalculationChoice(
            title: 'usingTheAngle',
            selected: adhanCtrl.state.twilightAngle.value,
            onTap: () => adhanCtrl.getHighLatitudeRule(2),
          ),
        ],
      ),
    );
  }
}

class _PrayerCalculationChoice extends StatelessWidget {
  const _PrayerCalculationChoice({
    required this.title,
    required this.selected,
    required this.onTap,
  });
  final String title;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => context.isAndalus
      ? AndalusRow(
          margin: const EdgeInsets.only(bottom: 6),
          title: title.tr,
          selected: selected,
          chevron: false,
          leading: Icon(
            selected ? Icons.check_circle_rounded : Icons.circle_outlined,
            size: 22,
            color: selected
                ? AndalusPalette.onCoral
                : AndalusPalette.of(context).muted,
          ),
          onTap: onTap,
        )
      : _classic(context);

  Widget _classic(BuildContext context) => Semantics(
    selected: selected,
    inMutuallyExclusiveGroup: true,
    child: Material(
      color: Colors.transparent,
      child: ListTile(
        dense: true,
        onTap: onTap,
        leading: Icon(
          selected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
          color: context.theme.colorScheme.inversePrimary,
        ),
        title: Text(
          title.tr,
          style: TextStyle(
            fontFamily: AppFonts.current,
            fontWeight: FontWeight.bold,
            color: context.theme.colorScheme.inversePrimary,
          ),
        ),
      ),
    ),
  );
}
