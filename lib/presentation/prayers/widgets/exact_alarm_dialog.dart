part of '../prayers.dart';

/// يشرح سبب إذن المنبّهات الدقيقة قبل فتح شاشته في النظام.
class ExactAlarmDialog extends StatelessWidget {
  const ExactAlarmDialog({super.key});

  @override
  Widget build(BuildContext context) {
    final textColor = context.theme.colorScheme.inversePrimary;
    return Dialog(
      backgroundColor: context.theme.colorScheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'exactAlarmTitle'.tr,
              style: TextStyle(
                fontFamily: AppFonts.current,
                fontSize: 17,
                fontWeight: FontWeight.bold,
                color: textColor,
              ),
            ),
            const Gap(8),
            Text(
              'exactAlarmBody'.tr,
              style: TextStyle(
                fontFamily: AppFonts.current,
                fontSize: 15,
                color: textColor,
              ),
            ),
            const Gap(12),
            Wrap(
              alignment: WrapAlignment.end,
              children: [
                TextButton(onPressed: Get.back, child: Text('cancel'.tr)),
                TextButton(
                  onPressed: () => Get.back(result: true),
                  child: Text('openSystemSettings'.tr),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
