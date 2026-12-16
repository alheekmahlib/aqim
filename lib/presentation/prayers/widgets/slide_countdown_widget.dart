part of '../prayers.dart';

class SlideCountdownWidget extends StatelessWidget {
  final double fontSize;
  final Color? color;
  final Duration? duration;
  final bool? shouldShowHours;
  final bool? shouldShowMinutes;
  final bool? shouldShowSeconds;
  final double? fontHeight;
  SlideCountdownWidget({
    super.key,
    required this.fontSize,
    this.color,
    this.duration,
    this.shouldShowHours,
    this.shouldShowMinutes,
    this.shouldShowSeconds,
    this.fontHeight,
  });

  final adhanCtrl = AdhanController.instance;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: SlideCountdown(
        digitsNumber: [
          '0'.convertNumbersToCurrentLang(),
          '1'.convertNumbersToCurrentLang(),
          '2'.convertNumbersToCurrentLang(),
          '3'.convertNumbersToCurrentLang(),
          '4'.convertNumbersToCurrentLang(),
          '5'.convertNumbersToCurrentLang(),
          '6'.convertNumbersToCurrentLang(),
          '7'.convertNumbersToCurrentLang(),
          '8'.convertNumbersToCurrentLang(),
          '9'.convertNumbersToCurrentLang()
        ],
        decoration: const BoxDecoration(
          color: Colors.transparent,
        ),
        showZeroValue: true,
        shouldShowHours: (_) => shouldShowHours ?? true,
        shouldShowMinutes: (_) => shouldShowMinutes ?? true,
        shouldShowSeconds: (_) => shouldShowSeconds ?? true,
        shouldShowDays: (_) => false,
        onDone: () => Get.forceAppUpdate(),
        slideDirection: SlideDirection.up,
        countUpAtDuration: true,
        duration: duration ??
            (adhanCtrl.state.prayerTimes == null
                ? const Duration(hours: 1)
                : adhanCtrl.getTimeLeftForNextPrayer),
        separatorStyle: TextStyle(
          color: color ?? Colors.white,
          fontSize: fontSize,
          fontFamily: AppFonts.current,
          fontWeight: FontWeight.bold,
          height: fontHeight ?? 1.5,
        ),
        style: TextStyle(
          color: color ?? Colors.white,
          locale: const Locale('ar'),
          fontFamily: AppFonts.current,
          fontSize: fontSize,
          fontWeight: FontWeight.bold,
          height: fontHeight ?? 1.5,
        ),
      ),
    );
  }
}
