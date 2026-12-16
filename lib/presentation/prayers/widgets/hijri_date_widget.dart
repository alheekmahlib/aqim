part of '../prayers.dart';

class HijriDateWidget extends StatelessWidget {
  final Color? svgColor;
  final Color? fontColor;
  final double? horizontalPadding;
  final AlignmentGeometry? alignment;
  const HijriDateWidget(
      {super.key,
      this.svgColor,
      this.fontColor,
      this.horizontalPadding,
      this.alignment});

  @override
  Widget build(BuildContext context) {
    final hijri = EventController.instance.hijriNow;
    return Align(
      alignment: alignment ?? AlignmentDirectional.centerEnd,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: horizontalPadding ?? 0.0),
        child: Stack(
          alignment: Alignment.center,
          children: [
            customSvgWithColor(
              'assets/svg/hijri/${hijri.hMonth}.svg',
              color:
                  (svgColor ?? context.theme.canvasColor).withValues(alpha: .4),
              height: 48,
            ),
            Column(
              children: [
                Text(
                  hijri.hDay
                      .toString()
                      .convertNumbersToCurrentLang(),
                  style: TextStyle(
                    fontSize: 24,
                    fontFamily: AppFonts.current,
                    fontWeight: FontWeight.w700,
                    color:
                        fontColor ?? context.theme.colorScheme.inversePrimary,
                    height: 1.2,
                  ),
                ),
                Text(
                  weekDaysFullName[hijri.weekDay() - 1].tr,
                  style: TextStyle(
                    fontSize: 18,
                    fontFamily: AppFonts.current,
                    fontWeight: FontWeight.w700,
                    color:
                        fontColor ?? context.theme.colorScheme.inversePrimary,
                    height: 1.2,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
