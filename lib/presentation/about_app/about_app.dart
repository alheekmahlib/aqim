import 'package:flutter/material.dart';
import 'package:gap/gap.dart';
import 'package:get/get.dart';

import '../../../core/utils/constants/extensions/extensions.dart';
import '../../../core/widgets/animated_drawing_widget.dart';
import '../../core/widgets/app_bar_widget.dart';
import 'about_app_text.dart';
import 'user_options.dart';
import 'package:aqim/core/widgets/andalus/andalus_ui.dart';

class AboutApp extends StatelessWidget {
  const AboutApp({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: context.theme.colorScheme.primaryContainer,
      child: Scaffold(
        backgroundColor:
            context.isAndalus
                ? context.theme.colorScheme.primaryContainer
                : context.theme.colorScheme.surface.withValues(alpha: .1),
        body: SafeArea(
          bottom: !context.isAndalus,
          child: Container(
            color: context.theme.colorScheme.primaryContainer,
            child: Column(
              children: [
                const AppBarWidget(withBackButton: true, title: 'aboutApp'),
                Flexible(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16.0),
                    child: context.customOrientation(
                      ListView(
                        children: [
                          Gap(context.isAndalus ? 24 : 64),
                          AnimatedDrawingWidget(
                              opacity: 1,
                              width: Get.width * .6,
                              height: Get.width * .3),
                          Gap(context.isAndalus ? 32 : 64),
                          const AboutAppText(),
                          const Gap(16),
                          const UserOptions(),
                          const Gap(32),
                        ],
                      ),
                      Row(
                        children: [
                          Expanded(
                            flex: 4,
                            child: AnimatedDrawingWidget(
                                opacity: 1,
                                width: Get.width * .4,
                                height: Get.width * .2),
                          ),
                          const Gap(32),
                          const Expanded(
                            flex: 4,
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Expanded(
                                  child: Center(
                                    child: SingleChildScrollView(
                                        child: Column(
                                      children: [
                                        AboutAppText(),
                                        Gap(16),
                                        UserOptions(),
                                      ],
                                    )),
                                  ),
                                ),
                              ],
                            ),
                          )
                        ],
                      ),
                    ),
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
