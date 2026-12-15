import 'package:flutter/material.dart';
import 'package:gap/gap.dart';
import 'package:get/get.dart';

import '/core/utils/constants/extensions/convert_number_extension.dart';
import '/core/widgets/home_widget/widget_appearance_service.dart';
import '/presentation/prayers/prayers.dart';
import '../../controllers/theme_controller.dart';

/// صفحة «مظهر الودجات»: المظهر ولون التمييز لكل ودجات أقم، مع معاينة حيّة.
class WidgetAppearanceSheet extends StatefulWidget {
  const WidgetAppearanceSheet({super.key});

  @override
  State<WidgetAppearanceSheet> createState() => _WidgetAppearanceSheetState();
}

class _WidgetAppearanceSheetState extends State<WidgetAppearanceSheet> {
  WidgetThemeMode _mode = WidgetAppearanceService.themeMode;
  WidgetAccent _accent = WidgetAppearanceService.accent;

  bool get _appIsDark => ThemeController.instance.isDarkMode;

  void _selectMode(WidgetThemeMode mode) {
    setState(() => _mode = mode);
    WidgetAppearanceService.setThemeMode(mode, appIsDark: _appIsDark);
  }

  void _selectAccent(WidgetAccent accent) {
    setState(() => _accent = accent);
    WidgetAppearanceService.setAccent(accent, appIsDark: _appIsDark);
  }

  @override
  Widget build(BuildContext context) {
    final resolved = WidgetAppearanceService.resolvedTheme(
      _mode,
      appIsDark: _appIsDark,
    );
    final previewIsDark = switch (resolved) {
      'dark' => true,
      'light' => false,
      _ => MediaQuery.platformBrightnessOf(context) == Brightness.dark,
    };

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Gap(8),
          Center(
            child: _WidgetPreview(isDark: previewIsDark, accent: _accent),
          ),
          const Gap(24),
          _SectionTitle('widgetThemeTitle'.tr),
          const Gap(8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final mode in WidgetThemeMode.values)
                _ChoiceChip(
                  label: mode.labelKey.tr,
                  selected: mode == _mode,
                  onTap: () => _selectMode(mode),
                ),
            ],
          ),
          const Gap(24),
          _SectionTitle('widgetAccentTitle'.tr),
          const Gap(8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              for (final accent in WidgetAccent.values)
                _AccentSwatch(
                  accent: accent,
                  isDark: previewIsDark,
                  selected: accent == _accent,
                  onTap: () => _selectAccent(accent),
                ),
            ],
          ),
          const Gap(24),
          Text(
            'widgetAppearanceNote'.tr,
            style: TextStyle(
              fontSize: 13,
              fontFamily: 'cairo',
              height: 1.5,
              color: context.theme.colorScheme.inversePrimary.withValues(
                alpha: .7,
              ),
            ),
          ),
          const Gap(32),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: TextStyle(
      fontSize: 15,
      fontFamily: 'cairo',
      fontWeight: FontWeight.bold,
      color: context.theme.colorScheme.inversePrimary,
    ),
  );
}

class _ChoiceChip extends StatelessWidget {
  const _ChoiceChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = context.theme.colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: selected
                ? scheme.inversePrimary
                : scheme.surface.withValues(alpha: .3),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: scheme.inversePrimary.withValues(alpha: .25),
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 14,
              fontFamily: 'cairo',
              fontWeight: selected ? FontWeight.bold : FontWeight.normal,
              color: selected ? scheme.primaryContainer : scheme.inversePrimary,
            ),
          ),
        ),
      ),
    );
  }
}

class _AccentSwatch extends StatelessWidget {
  const _AccentSwatch({
    required this.accent,
    required this.isDark,
    required this.selected,
    required this.onTap,
  });

  final WidgetAccent accent;
  final bool isDark;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ring = context.theme.colorScheme.inversePrimary;
    return Semantics(
      button: true,
      selected: selected,
      label: accent.labelKey.tr,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: Column(
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: 44,
                height: 44,
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: selected ? ring : Colors.transparent,
                    width: 2,
                  ),
                ),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isDark ? accent.dark : accent.light,
                  ),
                ),
              ),
              const Gap(4),
              Text(
                accent.labelKey.tr,
                style: TextStyle(
                  fontSize: 13,
                  fontFamily: 'cairo',
                  fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                  color: ring,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// نسخة من الودجت الصغيرة بالنمط القياسي، بألوان WidgetPalette في WidgetTheme.swift.
class _WidgetPreview extends StatelessWidget {
  const _WidgetPreview({required this.isDark, required this.accent});

  final bool isDark;
  final WidgetAccent accent;

  @override
  Widget build(BuildContext context) {
    final background = isDark
        ? const Color(0xFF001A23)
        : const Color(0xFFF4F6F2);
    final primary = isDark ? const Color(0xFFF2F5F1) : const Color(0xFF0B1F24);
    final secondary = isDark
        ? const Color(0xFFA9BDB5)
        : const Color(0xFF4A5F62);
    final accentColor = isDark ? accent.dark : accent.light;

    final adhan = AdhanController.instance;
    final next = adhan.getPrayerDetails(isNextPrayer: true);
    final current = adhan.getPrayerDetails(isNextPrayer: false);
    final fraction = _fraction(current.prayerTime, next.prayerTime);

    return Semantics(
      label: 'widgetAppearance'.tr,
      excludeSemantics: true,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        width: 170,
        height: 170,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(28),
          // تفصل المعاينة الداكنة عن خلفية الصفحة حين يكون التطبيق داكناً.
          border: Border.all(color: primary.withValues(alpha: .12)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: .18),
              blurRadius: 18,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.nightlight_outlined, size: 18, color: accentColor),
            const Spacer(),
            Text(
              next.prayerName.isEmpty ? '—' : next.prayerName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.bold,
                height: 1.2,
                color: primary,
              ),
            ),
            Text(
              (next.prayerDisplayTime ?? '').convertNumbersToCurrentLang(),
              style: TextStyle(fontSize: 15, height: 1.3, color: secondary),
            ),
            const Gap(12),
            ClipRRect(
              borderRadius: BorderRadius.circular(2),
              child: LinearProgressIndicator(
                value: fraction,
                minHeight: 4,
                backgroundColor: primary.withValues(alpha: isDark ? .14 : .1),
                valueColor: AlwaysStoppedAnimation(accentColor),
              ),
            ),
          ],
        ),
      ),
    );
  }

  double _fraction(DateTime? start, DateTime? end) {
    if (start == null || end == null || !end.isAfter(start)) return 0;
    final now = DateTime.now();
    final total = end.difference(start).inSeconds;
    final elapsed = now.difference(start).inSeconds.clamp(0, total);
    return elapsed / total;
  }
}
