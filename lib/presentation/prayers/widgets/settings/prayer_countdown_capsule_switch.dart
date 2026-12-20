part of '../../prayers.dart';

/// مفتاح «كبسولة شريط الحالة» تحت مفتاح الإشعار الدائم: يظهر في أندرويد 16+
/// فقط ومع تفعيل الإشعار. الكبسولة تبدّل الإشعار إلى قالب النظام (Live Update)
/// لأن النظام لا يروّج إشعارًا بتخطيط مخصص.
class PrayerCountdownCapsuleSwitch extends StatelessWidget {
  const PrayerCountdownCapsuleSwitch({
    super.key,
    required this.adhanCtrl,
    this.padding = 16,
  });

  final AdhanController adhanCtrl;
  final double padding;

  @override
  Widget build(BuildContext context) {
    final service = PrayerCountdownNotificationService.instance;
    return Obx(() {
      if (!service.capsuleSupported.value ||
          !adhanCtrl.state.prayerCountdownEnabled.value) {
        return const SizedBox.shrink();
      }
      return CustomSwitchWidget<AdhanController>(
        controller: adhanCtrl,
        title: 'prayerCountdownCapsule',
        value: service.capsuleEnabled.value,
        startPadding: padding,
        endPadding: padding,
        onChanged: (bool value) async {
          final allowed = await service.setCapsuleEnabled(value);
          if (!allowed && context.mounted) {
            context.showCustomErrorSnackBar(
              'prayerCountdownCapsulePermission'.tr,
            );
          }
        },
      );
    });
  }
}
