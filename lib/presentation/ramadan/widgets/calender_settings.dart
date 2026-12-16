import 'package:flutter/material.dart';
import 'package:gap/gap.dart';
import 'package:get/get.dart';

import '/core/utils/constants/extensions/convert_number_extension.dart';
import '/core/utils/constants/extensions/extensions.dart';
import '../../../../core/widgets/reactive_number_text.dart';
import '../events.dart';

import 'package:aqim/core/utils/helpers/app_fonts.dart';

class CalenderSettings extends StatelessWidget {
  const CalenderSettings({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4.0),
      margin: const EdgeInsets.symmetric(vertical: 8.0),
      decoration: BoxDecoration(
        border: Border.all(color: context.theme.colorScheme.surface, width: 1),
        borderRadius: const BorderRadius.all(Radius.circular(8)),
      ),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8.0, horizontal: 16.0),
        decoration: BoxDecoration(
          color: context.theme.colorScheme.secondaryContainer,
          borderRadius: const BorderRadius.all(Radius.circular(8)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              flex: 4,
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  'editHijriDay'.tr,
                  style: TextStyle(
                    fontFamily: AppFonts.current,
                    fontSize: 18,
                    color: context.theme.hintColor,
                  ),
                ),
              ),
            ),
            Expanded(
              flex: 4,
              child: Align(
                alignment: AlignmentDirectional.centerEnd,
                child: GetBuilder<EventController>(
                  builder: (eventCtrl) => Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ReactiveNumberText(
                        text: '${eventCtrl.adjustHijriDays.value}'
                            .convertNumbersToCurrentLang(),
                        style: TextStyle(
                          fontFamily: AppFonts.current,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: context.theme.colorScheme.inversePrimary
                              .withValues(alpha: .7),
                        ),
                      ),
                      const Gap(16),
                      Container(
                        height: 30,
                        width: 80,
                        decoration: BoxDecoration(
                          color: context.theme.colorScheme.surface,
                          borderRadius: const BorderRadius.all(
                            Radius.circular(8),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            SizedBox(
                              width: 30,
                              child: ElevatedButton(
                                onPressed: () => eventCtrl.increaseDay(),
                                style: ButtonStyle(
                                  padding: WidgetStateProperty.all(
                                    EdgeInsets.zero,
                                  ),
                                  elevation: WidgetStateProperty.all(0),
                                ),
                                child: Icon(
                                  Icons.add,
                                  size: 18,
                                  color: context.theme.canvasColor,
                                ),
                              ),
                            ),
                            context.vDivider(
                              height: 20,
                              color: context.theme.canvasColor,
                            ),
                            SizedBox(
                              width: 30,
                              child: ElevatedButton(
                                onPressed: () => eventCtrl.decreaseDay(),
                                style: ButtonStyle(
                                  padding: WidgetStateProperty.all(
                                    EdgeInsets.zero,
                                  ),
                                  elevation: WidgetStateProperty.all(0),
                                ),
                                child: Icon(
                                  Icons.remove,
                                  size: 18,
                                  color: context.theme.canvasColor,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
