import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../../../core/widgets/custom_switch_widget.dart';
import '../prayer_feature_settings_controller.dart';

import 'package:aqim/core/utils/helpers/app_fonts.dart';
import 'package:aqim/core/widgets/andalus/andalus_ui.dart';

/// Adds true disabled semantics without changing the shared legacy switch.
class PrayerFeatureToggle extends StatelessWidget {
  const PrayerFeatureToggle({
    super.key,
    required this.controller,
    required this.titleKey,
    required this.value,
    required this.enabled,
    required this.onChanged,
    this.color,
  });

  final PrayerFeatureSettingsController controller;
  final String titleKey;
  final bool value;
  final bool enabled;
  final Future<void> Function(bool) onChanged;

  /// Colors.transparent حين يكون المبدّل صفًا داخل بطاقة قائمة.
  final Color? color;

  @override
  Widget build(BuildContext context) => Semantics(
    label: titleKey.tr,
    toggled: value,
    enabled: enabled,
    onTap: enabled ? () => onChanged(!value) : null,
    child: ExcludeSemantics(
      child: IgnorePointer(
        ignoring: !enabled,
        child: Opacity(
          opacity: enabled ? 1 : .55,
          child: CustomSwitchWidget<PrayerFeatureSettingsController>(
            controller: controller,
            title: titleKey,
            continerColor: color,
            titleWidget: Padding(
              padding: const EdgeInsetsDirectional.only(end: 8),
              child: Text(
                titleKey.tr,
                style: TextStyle(
                  fontFamily: AppFonts.current,
                  fontSize: context.isAndalus ? 16 : 14,
                  fontWeight: FontWeight.bold,
                  color: Theme.of(context).colorScheme.inversePrimary,
                ),
              ),
            ),
            value: value,
            startPadding: color == null ? 12 : 0,
            endPadding: color == null ? 12 : 0,
            onChanged: onChanged,
          ),
        ),
      ),
    ),
  );
}
