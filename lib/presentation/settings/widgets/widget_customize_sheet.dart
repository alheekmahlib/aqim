import 'dart:async';
import 'dart:math' as math;

import 'package:adhan/adhan.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:gap/gap.dart';
import 'package:get/get.dart';
import 'package:hijri_date/hijri_date.dart';
import 'package:intl/intl.dart' as intl;

import '/core/services/location/locations.dart';
import '/core/utils/constants/extensions/convert_number_extension.dart';
import '/core/utils/helpers/date_formatter.dart';
import '/core/widgets/home_widget/widget_appearance_service.dart';
import '/core/widgets/home_widget/widget_content_service.dart';
import '/presentation/prayers/prayers.dart';
import '/presentation/ramadan/events.dart';
import '../../controllers/theme_controller.dart';

import 'package:aqim/core/utils/helpers/app_fonts.dart';
import 'package:aqim/core/widgets/andalus/andalus_ui.dart';

/// صفحة «تخصيص الودجات»: محتوى كل مقاس (لنمط «مخصّص»)، والمظهر ولون التمييز لكل الودجات.
class WidgetCustomizeSheet extends StatefulWidget {
  const WidgetCustomizeSheet({super.key});

  @override
  State<WidgetCustomizeSheet> createState() => _WidgetCustomizeSheetState();
}

class _WidgetCustomizeSheetState extends State<WidgetCustomizeSheet> {
  WidgetSize _size = WidgetSize.small;
  late final Map<WidgetSize, WidgetLayout> _layouts = {
    for (final size in WidgetSize.values)
      size: WidgetContentService.layout(size),
  };
  WidgetDesign _design = WidgetAppearanceService.design;
  WidgetThemeMode _mode = WidgetAppearanceService.themeMode;
  WidgetAccent _accent = WidgetAppearanceService.accent;
  WidgetBackground _background = WidgetAppearanceService.background;
  WidgetFontSize _fontSize = WidgetAppearanceService.fontSize;
  int _hijriAdjust = EventController.instance.adjustHijriDays.value;
  late final Timer _ticker;

  WidgetLayout get _layout => _layouts[_size]!;

  bool get _appIsDark => ThemeController.instance.isDarkMode;

  bool get _appIsAndalus => ThemeController.instance.isAndalus;

  @override
  void initState() {
    super.initState();
    // العدّاد في المعاينة يتحرك كما في الودجت.
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker.cancel();
    super.dispose();
  }

  void _updateLayout(WidgetLayout layout) {
    setState(() => _layouts[_size] = layout);
    WidgetContentService.setLayout(_size, layout);
  }

  void _selectMain(WidgetMainElement main) {
    final items = _layout.items
        .where((item) => item.availableIn(_size, main))
        .toList();
    _updateLayout(WidgetLayout(main: main, items: items));
  }

  void _addItem(WidgetItem item) =>
      _updateLayout(_layout.copyWith(items: [..._layout.items, item]));

  void _removeItem(WidgetItem item) => _updateLayout(
    _layout.copyWith(items: _layout.items.where((i) => i != item).toList()),
  );

  void _reorder(int oldIndex, int newIndex) {
    final items = [..._layout.items];
    items.insert(newIndex, items.removeAt(oldIndex));
    _updateLayout(_layout.copyWith(items: items));
  }

  void _resetLayout() {
    setState(() => _layouts[_size] = WidgetLayout.fallback(_size));
    WidgetContentService.reset(_size);
  }

  void _selectDesign(WidgetDesign value) {
    setState(() => _design = value);
    WidgetAppearanceService.setDesign(
      value,
      appIsDark: _appIsDark,
      appIsAndalus: _appIsAndalus,
    );
  }

  void _selectMode(WidgetThemeMode mode) {
    setState(() => _mode = mode);
    WidgetAppearanceService.setThemeMode(mode,
      appIsDark: _appIsDark,
      appIsAndalus: _appIsAndalus,
    );
  }

  void _selectAccent(WidgetAccent accent) {
    setState(() => _accent = accent);
    WidgetAppearanceService.setAccent(accent,
      appIsDark: _appIsDark,
      appIsAndalus: _appIsAndalus,
    );
  }

  void _selectBackground(WidgetBackground value) {
    setState(() => _background = value);
    WidgetAppearanceService.setBackground(value,
      appIsDark: _appIsDark,
      appIsAndalus: _appIsAndalus,
    );
  }

  void _selectFontSize(WidgetFontSize value) {
    setState(() => _fontSize = value);
    WidgetAppearanceService.setFontSize(value,
      appIsDark: _appIsDark,
      appIsAndalus: _appIsAndalus,
    );
  }

  /// يوم واحد في كل لمسة، وحتى يومين في كل اتجاه: يكفي اختلاف بداية الشهر بين البلدان.
  static const _maxHijriAdjust = 2;

  void _stepHijriAdjust(int delta) {
    final events = EventController.instance;
    if ((events.adjustHijriDays.value + delta).abs() > _maxHijriAdjust) return;
    // يحفظ التعديل ويكتبه للودجات (HijriWidgetService) ويعيد رسمها.
    delta > 0 ? events.increaseDay() : events.decreaseDay();
    setState(() => _hijriAdjust = events.adjustHijriDays.value);
  }

  /// طريقة الوصول إلى إعداد الودجت تختلف بين الأنظمة، وكذلك ما يتحكم فيه النظام.
  bool get _isAndroid => WidgetAppearanceService.supportsClearBackground;

  /// نص التلميح بحسب النظام: `<key>` لـ iOS، و`<key>Android`، و`<key>Mac`.
  String _platformHint(String key) {
    if (_isAndroid) return '${key}Android'.tr;
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.macOS) {
      return '${key}Mac'.tr;
    }
    return key.tr;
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
    final andalus = _design.isAndalus(appIsAndalus: _appIsAndalus);
    final available = WidgetItem.values
        .where(
          (item) =>
              item.availableIn(_size, _layout.main) &&
              !_layout.items.contains(item),
        )
        .toList();
    final free = _size.capacity - _layout.usedWeight;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Gap(8),
          _ChoiceRow(
            children: [
              for (final size in WidgetSize.values)
                _ChoiceChip(
                  label: size.labelKey.tr,
                  selected: size == _size,
                  onTap: () => setState(() => _size = size),
                ),
            ],
          ),
          const Gap(16),
          Center(
            child: _WidgetPreview(
              size: _size,
              layout: _layout,
              isDark: previewIsDark,
              andalus: andalus,
              accent: _accent,
              background: _background,
              fontScale: _fontSize.scale,
            ),
          ),
          const Gap(12),
          _Hint(_platformHint('widgetCustomHint')),
          const Gap(20),
          _SectionTitle('widgetDesignTitle'.tr),
          const Gap(8),
          _ChoiceRow(
            children: [
              for (final design in WidgetDesign.values)
                _ChoiceChip(
                  label: design.labelKey.tr,
                  selected: design == _design,
                  onTap: () => _selectDesign(design),
                ),
            ],
          ),
          const Gap(20),
          _SectionTitle('widgetFontTitle'.tr),
          const Gap(8),
          _ChoiceRow(
            children: [
              for (final font in WidgetFontSize.values)
                _ChoiceChip(
                  label: font.labelKey.tr,
                  selected: font == _fontSize,
                  onTap: () => _selectFontSize(font),
                ),
            ],
          ),
          const Gap(8),
          _Hint('widgetFontHint'.tr),
          const Gap(20),
          _SectionTitle('widgetMainTitle'.tr),
          const Gap(8),
          _ChoiceRow(
            children: [
              for (final main in WidgetMainElement.values)
                _ChoiceChip(
                  label: main.labelKey.tr,
                  selected: main == _layout.main,
                  onTap: () => _selectMain(main),
                ),
            ],
          ),
          const Gap(20),
          Row(
            children: [
              Expanded(child: _SectionTitle('widgetItemsTitle'.tr)),
              Text(
                'widgetItemsCount'.trParams({
                  'used': '${_layout.usedWeight}',
                  'total': '${_size.capacity}',
                }).convertNumbersToCurrentLang(),
                style: TextStyle(
                  fontSize: 13,
                  fontFamily: AppFonts.current,
                  color: context.theme.colorScheme.inversePrimary.withValues(
                    alpha: .7,
                  ),
                ),
              ),
            ],
          ),
          const Gap(8),
          if (_layout.items.isNotEmpty)
            ReorderableListView(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              buildDefaultDragHandles: false,
              onReorderItem: _reorder,
              children: [
                for (final (index, item) in _layout.items.indexed)
                  _ItemTile(
                    key: ValueKey(item),
                    label: item.labelKey.tr,
                    selected: true,
                    enabled: true,
                    onTap: () => _removeItem(item),
                    dragIndex: index,
                  ),
              ],
            ),
          if (available.isNotEmpty) ...[
            const Gap(12),
            _SectionTitle('widgetItemsMore'.tr, small: true),
            const Gap(6),
            for (final item in available)
              _ItemTile(
                key: ValueKey('add_${item.name}'),
                label: item.labelKey.tr,
                selected: false,
                enabled: item.weight <= free,
                onTap: () => _addItem(item),
              ),
            if (free < 1) ...[const Gap(4), _Hint('widgetItemsFull'.tr)],
          ],
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: _resetLayout,
              icon: Icon(
                Icons.restart_alt,
                color: context.theme.colorScheme.inversePrimary,
              ),
              label: Text(
                'widgetResetLayout'.tr,
                style: TextStyle(
                  fontFamily: AppFonts.current,
                  color: context.theme.colorScheme.inversePrimary,
                ),
              ),
            ),
          ),
          const Gap(16),
          _SectionTitle('widgetThemeTitle'.tr),
          const Gap(8),
          _ChoiceRow(
            children: [
              for (final mode in WidgetThemeMode.values)
                _ChoiceChip(
                  label: mode.labelKey.tr,
                  selected: mode == _mode,
                  onTap: () => _selectMode(mode),
                ),
            ],
          ),
          // للتصميم الأندلسي لونه المرجاني الثابت.
          if (!andalus) ...[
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
          ],
          if (_isAndroid) ...[
            const Gap(24),
            _SectionTitle('widgetBackgroundTitle'.tr),
            const Gap(8),
            _ChoiceRow(
              children: [
                for (final background in WidgetBackground.values)
                  _ChoiceChip(
                    label: background.labelKey.tr,
                    selected: background == _background,
                    onTap: () => _selectBackground(background),
                  ),
              ],
            ),
          ],
          const Gap(24),
          _SectionTitle('editHijriDay'.tr),
          const Gap(8),
          _HijriAdjustRow(
            date: _PreviewData.hijriDate(_hijriAdjust),
            adjust: _hijriAdjust,
            canDecrease: _hijriAdjust > -_maxHijriAdjust,
            canIncrease: _hijriAdjust < _maxHijriAdjust,
            onStep: _stepHijriAdjust,
          ),
          const Gap(4),
          _Hint('widgetHijriAdjustHint'.tr),
          const Gap(24),
          _Hint(_platformHint('widgetAppearanceNote')),
          const Gap(32),
        ],
      ),
    );
  }
}

// MARK: - عناصر الصفحة

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text, {this.small = false});

  final String text;
  final bool small;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: TextStyle(
      fontSize: small ? 13 : 15,
      fontFamily: AppFonts.current,
      fontWeight: FontWeight.bold,
      color: context.theme.colorScheme.inversePrimary.withValues(
        alpha: small ? .7 : 1,
      ),
    ),
  );
}

class _Hint extends StatelessWidget {
  const _Hint(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: TextStyle(
      fontSize: 13,
      fontFamily: AppFonts.current,
      height: 1.5,
      color: context.theme.colorScheme.inversePrimary.withValues(alpha: .7),
    ),
  );
}

class _ChoiceRow extends StatelessWidget {
  const _ChoiceRow({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) =>
      Wrap(spacing: 8, runSpacing: 8, children: children);
}

/// تاريخ اليوم الهجري وزرّا تعديله.
class _HijriAdjustRow extends StatelessWidget {
  const _HijriAdjustRow({
    required this.date,
    required this.adjust,
    required this.canDecrease,
    required this.canIncrease,
    required this.onStep,
  });

  final String date;
  final int adjust;
  final bool canDecrease;
  final bool canIncrease;
  final ValueChanged<int> onStep;

  @override
  Widget build(BuildContext context) {
    final color = context.theme.colorScheme.inversePrimary;
    final value = adjust == 0
        ? '0'
        : '${adjust > 0 ? '+' : '−'}${adjust.abs()}';
    Widget step(IconData icon, int delta, bool enabled) => IconButton(
      onPressed: enabled ? () => onStep(delta) : null,
      icon: Icon(icon, size: 20),
      color: color,
      disabledColor: color.withValues(alpha: .3),
      constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
      tooltip: '${'editHijriDay'.tr} ${delta > 0 ? '+1' : '−1'}',
    );
    return Row(
      children: [
        Expanded(
          child: Text(
            date,
            style: TextStyle(
              fontSize: 15,
              fontFamily: AppFonts.current,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ),
        step(Icons.remove, -1, canDecrease),
        SizedBox(
          width: 32,
          child: Text(
            value.convertNumbersToCurrentLang(),
            textAlign: TextAlign.center,
            textDirection: TextDirection.ltr,
            style: TextStyle(
              fontSize: 15,
              fontFamily: AppFonts.current,
              color: color,
            ),
          ),
        ),
        step(Icons.add, 1, canIncrease),
      ],
    );
  }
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
                ? (context.isAndalus
                    ? AndalusPalette.coral
                    : scheme.inversePrimary)
                : context.panelColor(.3),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: scheme.inversePrimary.withValues(alpha: .25),
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 14,
              fontFamily: AppFonts.current,
              fontWeight: selected ? FontWeight.bold : FontWeight.normal,
              color: selected
                  ? (context.isAndalus
                      ? AndalusPalette.onCoral
                      : scheme.primaryContainer)
                  : scheme.inversePrimary,
            ),
          ),
        ),
      ),
    );
  }
}

/// عنصر في القائمة: المختار يُحذف بالنقر ويُسحب من مقبضه، والمتاح يُضاف بالنقر.
class _ItemTile extends StatelessWidget {
  const _ItemTile({
    super.key,
    required this.label,
    required this.selected,
    required this.enabled,
    required this.onTap,
    this.dragIndex,
  });

  final String label;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;
  final int? dragIndex;

  @override
  Widget build(BuildContext context) {
    final color = context.theme.colorScheme.inversePrimary;
    final action = (selected ? 'widgetItemRemove' : 'widgetItemAdd').tr;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Opacity(
        opacity: enabled ? 1 : .4,
        child: Material(
          color: context.panelColor(selected ? .35 : .15),
          borderRadius: BorderRadius.circular(14),
          clipBehavior: Clip.antiAlias,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Row(
              children: [
                Expanded(
                  // زرّ واحد يُقرأ «إضافة الشروق» أو «حذف الشروق»؛ مقبض السحب خارجه.
                  child: Semantics(
                    button: true,
                    enabled: enabled,
                    label: '$action $label',
                    excludeSemantics: true,
                    child: InkWell(
                      onTap: enabled ? onTap : null,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 48),
                        child: Row(
                          children: [
                            const Gap(12),
                            Icon(
                              selected
                                  ? Icons.remove_circle
                                  : Icons.add_circle_outline,
                              size: 22,
                              color: color,
                            ),
                            const Gap(10),
                            Expanded(
                              child: Text(
                                label,
                                style: TextStyle(
                                  fontSize: 15,
                                  fontFamily: AppFonts.current,
                                  color: color,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                if (dragIndex != null)
                  ReorderableDragStartListener(
                    index: dragIndex!,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Icon(
                        Icons.drag_handle,
                        color: color.withValues(alpha: .7),
                        semanticLabel: '${'widgetItemReorder'.tr} $label',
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
                  fontFamily: AppFonts.current,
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

// MARK: - المعاينة

/// نسخة من نمط «مخصّص» (CustomWidgetViews.swift) بألوان WidgetPalette في WidgetTheme.swift.
class _WidgetPreview extends StatelessWidget {
  const _WidgetPreview({
    required this.size,
    required this.layout,
    required this.isDark,
    required this.accent,
    this.andalus = false,
    this.background = WidgetBackground.solid,
    this.fontScale = 1,
  });

  final WidgetSize size;
  final WidgetLayout layout;
  final bool isDark;
  final WidgetAccent accent;

  /// بشكل AndalusWidgetViews.swift وWidgetAndalus.kt.
  final bool andalus;

  /// أرضية أندرويد: شفافيتها ولمعة الزجاج كما في WidgetSettings.kt وwidget_glass.xml.
  final WidgetBackground background;

  /// الحجم المطلوب؛ تنزل المعاينة عنه حتى يتسع لها المقاس كما تفعل الودجت.
  final double fontScale;

  static const _fontStep = .05;

  Iterable<double> get _fontScales sync* {
    for (var s = fontScale; s > 1 + _fontStep / 2; s -= _fontStep) {
      yield s;
    }
    yield fontScale < 1 ? fontScale : 1;
  }

  Size get _dimensions => switch (size) {
    WidgetSize.small => const Size(170, 170),
    WidgetSize.medium => const Size(360, 170),
    WidgetSize.large => const Size(360, 378),
  };

  @override
  Widget build(BuildContext context) {
    final palette = andalus
        ? _Palette.andalus(isDark: isDark)
        : _Palette(isDark: isDark, accent: accent);
    final data = _PreviewData.load();
    final dimensions = _dimensions;
    return Semantics(
      label: 'widgetCustomize'.tr,
      excludeSemantics: true,
      child: FittedBox(
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          width: dimensions.width,
          height: dimensions.height,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: background == WidgetBackground.glass
                ? null
                : palette.background.withValues(alpha: background.alpha),
            gradient: background == WidgetBackground.glass
                ? LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color.alphaBlend(
                        Colors.white.withValues(alpha: .18),
                        palette.background.withValues(alpha: background.alpha),
                      ),
                      palette.background.withValues(alpha: background.alpha),
                    ],
                  )
                : palette.sky != null && background == WidgetBackground.solid
                ? LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [palette.sky!, palette.background],
                  )
                : null,
            borderRadius: BorderRadius.circular(28),
            // تفصل المعاينة الداكنة عن خلفية الصفحة حين يكون التطبيق داكناً،
            // وحافة الزجاج الفاتحة كما في widget_glass.xml.
            border: Border.all(
              color: background == WidgetBackground.glass
                  ? Colors.white.withValues(alpha: .28)
                  : palette.primary.withValues(alpha: .12),
            ),
            boxShadow: background == WidgetBackground.transparent
                ? null
                : [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: .18),
                      blurRadius: 18,
                      offset: const Offset(0, 6),
                    ),
                  ],
          ),
          child: DefaultTextStyle(
            style: TextStyle(color: palette.primary, height: 1.25),
            child: data == null
                ? const SizedBox.shrink()
                : AndalusScope(
                    // حجارة الشريط تأخذ ألوانها من هنا.
                    palette: AndalusPalette.byPeriod[isDark
                        ? AndalusPeriod.isha
                        : AndalusPeriod.asr]!,
                    child: _FirstFit(
                    children: [
                      for (final scale in _fontScales)
                        MediaQuery(
                          data: MediaQuery.of(
                            context,
                          ).copyWith(textScaler: TextScaler.linear(scale)),
                          child: _PreviewBody(
                            size: size,
                            layout: layout,
                            palette: palette,
                            data: data,
                            fontScale: scale,
                          ),
                        ),
                    ],
                  ),
                  ),
          ),
        ),
      ),
    );
  }
}

/// يعرض أول ابن يتسع له الارتفاع، وإلا فالأخير مصغّراً حتى يتسع؛ نظير ViewThatFits
/// في ودجات iOS.
class _FirstFit extends MultiChildRenderObjectWidget {
  const _FirstFit({required super.children});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderFirstFit();
}

class _FirstFitParentData extends ContainerBoxParentData<RenderBox> {}

class _RenderFirstFit extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _FirstFitParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _FirstFitParentData> {
  RenderBox? _shown;

  /// أقل من ١ حين لا يتسع حتى الأخير.
  double _scale = 1;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _FirstFitParentData) {
      child.parentData = _FirstFitParentData();
    }
  }

  @override
  void performLayout() {
    size = constraints.biggest;
    _shown = null;
    _scale = 1;
    for (var child = firstChild; child != null; child = childAfter(child)) {
      final height = child.getMaxIntrinsicHeight(size.width);
      final fits = height <= size.height;
      if (_shown == null && !fits && child == lastChild) {
        _shown = child;
        _scale = size.height / height;
        child.layout(BoxConstraints.tight(Size(size.width, height)));
        continue;
      }
      if (_shown == null && fits) _shown = child;
      child.layout(BoxConstraints.tight(size));
    }
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    if (child == _shown && _scale < 1) transform.multiply(_shrink);
  }

  /// التصغير حول منتصف العرض.
  Matrix4 get _shrink => Matrix4.identity()
    ..translateByDouble(size.width * (1 - _scale) / 2, 0, 0, 1)
    ..scaleByDouble(_scale, _scale, 1, 1);

  @override
  void paint(PaintingContext context, Offset offset) {
    final shown = _shown;
    if (shown == null) return;
    if (_scale == 1) {
      context.paintChild(shown, offset);
      return;
    }
    context.pushTransform(
      needsCompositing,
      offset,
      _shrink,
      (context, offset) => context.paintChild(shown, offset),
    );
  }

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    if (_shown case final shown?) visitor(shown);
  }
}

class _Palette {
  _Palette({required this.isDark, required WidgetAccent accent})
    : background = isDark ? const Color(0xFF001A23) : const Color(0xFFF4F6F2),
      primary = isDark ? const Color(0xFFF2F5F1) : const Color(0xFF0B1F24),
      secondary = isDark ? const Color(0xFFA9BDB5) : const Color(0xFF4A5F62),
      tertiary = isDark ? const Color(0xFF7F9690) : const Color(0xFF5F716D),
      accent = isDark ? accent.dark : accent.light,
      sky = null,
      stone = null;

  /// ألوان `AndalusPaint` في WidgetTheme.swift.
  _Palette.andalus({required this.isDark})
    : background = isDark ? const Color(0xFF101A20) : const Color(0xFFF9F4F2),
      primary = isDark ? const Color(0xFFFFFFFF) : const Color(0xFF17130F),
      secondary = isDark ? const Color(0xFFAEBFC6) : const Color(0xFF62544D),
      tertiary = isDark ? const Color(0xFF8FA2AA) : const Color(0xFF75665E),
      accent = isDark ? const Color(0xFFFF9A7D) : const Color(0xFFB83013),
      sky = isDark ? const Color(0xFF0E3640) : const Color(0xFFFFE3D6),
      stone = isDark ? const Color(0xFF33454F) : const Color(0xFFF3DDD2);

  final bool isDark;
  final Color background;
  final Color primary;
  final Color secondary;
  final Color tertiary;
  final Color accent;

  /// أعلى الأرضية وعقود الصلوات؛ في التصميم الأندلسي وحده.
  final Color? sky, stone;

  bool get isAndalus => stone != null;

  Color get track => primary.withValues(alpha: isDark ? .14 : .1);
  Color get highlight => accent.withValues(alpha: isDark ? .16 : .12);
}

class _PreviewTime {
  const _PreviewTime(this.name, this.time);

  final String name;
  final DateTime time;
}

/// بيانات اليوم من AdhanController كما تراها الودجت.
class _PreviewData {
  _PreviewData({
    required this.now,
    required this.prayers,
    required this.sunrise,
    required this.midnight,
    required this.lastThird,
    required this.next,
    required this.nextIndex,
    required this.intervalStart,
    required this.iqama,
    required this.headline,
    required this.headlineStart,
    this.ramadan,
  });

  final DateTime now;
  final List<_PreviewTime> prayers;
  final _PreviewTime sunrise;
  final _PreviewTime midnight;
  final _PreviewTime lastThird;
  final _PreviewTime next;
  final int nextIndex;
  final DateTime intervalStart;
  final DateTime iqama;

  /// الموعد الأبرز: الصلاة القادمة، أو الإفطار نهار رمضان، أو السحور ليلاً.
  final _PreviewTime headline;
  final DateTime headlineStart;
  final _PreviewRamadan? ramadan;

  static _PreviewData? load() {
    final adhan = AdhanController.instance;
    final times = adhan.state.prayerTimes;
    final sunnah = adhan.state.sunnahTimes;
    if (times == null || sunnah == null) return null;
    final now = DateTime.now();
    final offsets = adhan.state.iqamaOffsets;
    final prayers = [
      (Prayer.fajr, offsets.fajr),
      (Prayer.dhuhr, offsets.dhuhr),
      (Prayer.asr, offsets.asr),
      (Prayer.maghrib, offsets.maghrib),
      (Prayer.isha, offsets.isha),
    ];
    final adjust = EventController.instance.adjustHijriDays.value;
    final isRamadanDay = _hijriAt(now, adjust).hMonth == 9;
    final list = [
      for (final (prayer, _) in prayers)
        _PreviewTime(
          prayer == Prayer.maghrib && isRamadanDay
              ? 'ramadanMaghribName'.tr
              : adhan.prayerNameFromEnum(prayer).tr,
          times.timeForPrayer(prayer)!.toLocal(),
        ),
    ];
    var nextIndex = list.indexWhere((p) => p.time.isAfter(now));
    late _PreviewTime next;
    late DateTime start;
    if (nextIndex == -1) {
      nextIndex = 0;
      next = _PreviewTime(
        list[0].name,
        list[0].time.add(const Duration(days: 1)),
      );
      start = list[4].time;
    } else {
      next = list[nextIndex];
      start = nextIndex == 0
          ? list[4].time.subtract(const Duration(days: 1))
          : list[nextIndex - 1].time;
    }
    // قواعد وضع رمضان كما في RamadanMode.swift؛ المعاينة تعرضه مفعَّلاً كالافتراضي.
    final ramadan = _PreviewRamadan.at(
      now: now,
      fajr: list[0].time,
      maghrib: list[3].time,
      isha: list[4].time,
      adjust: adjust,
    );
    var headline = next;
    var headlineStart = start;
    switch (ramadan?.window) {
      case _RamadanWindow.fast:
        headline = list[3];
        headlineStart = list[0].time;
      case _RamadanWindow.night:
        headline = _PreviewTime('widgetSuhoor'.tr, next.time);
      case _RamadanWindow.evening || null:
        break;
    }
    return _PreviewData(
      now: now,
      prayers: list,
      sunrise: _PreviewTime('Sunrise'.tr, times.sunrise.toLocal()),
      midnight: _PreviewTime(
        'middleOfTheNight'.tr,
        sunnah.middleOfTheNight.toLocal(),
      ),
      lastThird: _PreviewTime(
        'lastThirdOfTheNight'.tr,
        sunnah.lastThirdOfTheNight.toLocal(),
      ),
      next: next,
      nextIndex: nextIndex,
      intervalStart: start,
      iqama: next.time.add(Duration(minutes: prayers[nextIndex].$2)),
      headline: headline,
      headlineStart: headlineStart,
      ramadan: ramadan,
    );
  }

  static HijriDate _hijriAt(DateTime day, int adjust) =>
      HijriDate.fromDate(DateTime(day.year, day.month, day.day + adjust));

  double get progress {
    final total = headline.time.difference(headlineStart).inSeconds;
    if (total <= 0) return 0;
    return (now.difference(headlineStart).inSeconds / total).clamp(0, 1);
  }

  /// «٥:٤٤ م»، و«حتى ٥:٤٥ ص» للسحور.
  String get headlineTime {
    final t = time(headline.time);
    return ramadan?.window == _RamadanWindow.night
        ? 'widgetUntilFormat'.tr.replaceAll('{t}', t)
        : t;
  }

  /// «١١ رمضان» نهاراً، و«ليلة ١٢ رمضان» بعد المغرب.
  String? get ramadanLabel {
    final r = ramadan;
    if (r == null) return null;
    final format = r.window == _RamadanWindow.fast
        ? 'widgetRamadanDayFormat'
        : 'widgetRamadanNightFormat';
    return format.tr
        .replaceAll('{n}', '${r.day}')
        .convertNumbersToCurrentLang();
  }

  bool get isInLastThird => now.isAfter(lastThird.time) && nextIndex == 0;

  String get countdown {
    final left = headline.time.difference(now);
    final h = left.inHours;
    final m = (left.inMinutes % 60).toString().padLeft(2, '0');
    final s = (left.inSeconds % 60).toString().padLeft(2, '0');
    return (h > 0 ? '$h:$m:$s' : '$m:$s').convertNumbersToCurrentLang();
  }

  static String time(DateTime t) =>
      DateFormatter.formatPrayerTime(t).convertNumbersToCurrentLang();

  String get hijri => hijriDate(EventController.instance.adjustHijriDays.value);

  /// تاريخ اليوم الهجري بعد تعديل المستخدم، كما تحسبه الودجت: اليوم الميلادي مزاحاً بالتعديل.
  static String hijriDate(int adjust) {
    final now = DateTime.now();
    final h = HijriDate.fromDate(
      DateTime(now.year, now.month, now.day + adjust),
    );
    return '${h.hDay} ${h.getLongMonthName().tr} ${h.hYear}'
        .convertNumbersToCurrentLang();
  }

  String get weekday =>
      intl.DateFormat('EEEE', Get.locale?.languageCode).format(now);

  String get gregorian => intl.DateFormat(
    'd MMMM',
    Get.locale?.languageCode,
  ).format(now).convertNumbersToCurrentLang();
}

enum _RamadanWindow { fast, evening, night }

/// نسخة المعاينة من RamadanState في الودجت.
class _PreviewRamadan {
  const _PreviewRamadan(this.window, this.day);

  final _RamadanWindow window;
  final int day;

  /// من مغرب آخر شعبان إلى مغرب آخر رمضان؛ ليلة العيد خارجه.
  static _PreviewRamadan? at({
    required DateTime now,
    required DateTime fajr,
    required DateTime maghrib,
    required DateTime isha,
    required int adjust,
  }) {
    if (now.isBefore(maghrib)) {
      final today = _PreviewData._hijriAt(now, adjust);
      if (today.hMonth != 9) return null;
      return _PreviewRamadan(
        now.isBefore(fajr) ? _RamadanWindow.night : _RamadanWindow.fast,
        today.hDay,
      );
    }
    final tomorrow = _PreviewData._hijriAt(
      DateTime(now.year, now.month, now.day + 1),
      adjust,
    );
    if (tomorrow.hMonth != 9) return null;
    return _PreviewRamadan(
      now.isBefore(isha) ? _RamadanWindow.evening : _RamadanWindow.night,
      tomorrow.hDay,
    );
  }
}

class _PreviewBody extends StatelessWidget {
  const _PreviewBody({
    required this.size,
    required this.layout,
    required this.palette,
    required this.data,
    required this.fontScale,
  });

  final WidgetSize size;
  final WidgetLayout layout;
  final _Palette palette;
  final _PreviewData data;
  final double fontScale;

  @override
  Widget build(BuildContext context) {
    switch (size) {
      case WidgetSize.small:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _main(compact: false),
            const Spacer(),
            for (final item in layout.items) ..._item(item, spacing: 4),
          ],
        );
      case WidgetSize.medium:
        final rows = layout.items.where((i) => !_isBlock(i)).toList();
        final blocks = layout.items.where(_isBlock).toList();
        final compact = blocks.contains(WidgetItem.prayers);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: blocks.isEmpty
              ? MainAxisAlignment.center
              : MainAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: _main(compact: compact)),
                if (rows.isNotEmpty) ...[
                  const Gap(12),
                  SizedBox(
                    width: 170,
                    child: Column(
                      children: [
                        for (final item in rows) ..._item(item, spacing: 4),
                      ],
                    ),
                  ),
                ],
              ],
            ),
            if (blocks.isEmpty)
              const SizedBox.shrink()
            else if (!compact)
              const Spacer()
            else
              const Gap(8),
            for (final item in blocks) ..._item(item, spacing: 8),
          ],
        );
      case WidgetSize.large:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _main(compact: false),
            for (final item in layout.items) ..._item(item, spacing: 8),
            const Spacer(),
          ],
        );
    }
  }

  bool _isBlock(WidgetItem item) =>
      item == WidgetItem.progress || item == WidgetItem.prayers;

  double get _nameSize => switch (size) {
    WidgetSize.small => 30,
    WidgetSize.medium => 30,
    WidgetSize.large => 34,
  };

  double get _timerSize => switch (size) {
    WidgetSize.small => 32,
    WidgetSize.medium => 40,
    WidgetSize.large => 48,
  };

  double get _rowSize => switch (size) {
    WidgetSize.small => 13,
    WidgetSize.medium => 14,
    WidgetSize.large => 15,
  };

  Widget _main({required bool compact}) {
    final secondary = TextStyle(fontSize: 13, color: palette.secondary);
    switch (layout.main) {
      case WidgetMainElement.next:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!compact)
              Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: Row(
                  children: [
                    Icon(
                      Icons.nightlight_outlined,
                      size: 14,
                      color: palette.accent,
                    ),
                    const Gap(6),
                    Text(
                      data.ramadanLabel ?? 'widgetNextLabel'.tr,
                      style: secondary,
                    ),
                  ],
                ),
              ),
            _fit(
              Text(
                data.headline.name,
                style: TextStyle(
                  fontSize: compact ? 24 : _nameSize,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Text(data.headlineTime, style: secondary.copyWith(fontSize: 15)),
          ],
        );
      case WidgetMainElement.countdown:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              [
                '${data.headline.name} ${data.headlineTime}',
                ?data.ramadanLabel,
              ].join(' · '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: secondary,
            ),
            _fit(
              Text(
                data.countdown,
                style: TextStyle(
                  fontSize: compact ? 28 : _timerSize,
                  fontWeight: FontWeight.w600,
                  color: palette.accent,
                ),
              ),
            ),
          ],
        );
      case WidgetMainElement.hijri:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(data.weekday, style: secondary),
            _fit(
              Text(
                data.hijri,
                style: TextStyle(
                  fontSize: (compact ? 24 : _nameSize) - 4,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Text(data.gregorian, style: secondary.copyWith(fontSize: 15)),
          ],
        );
    }
  }

  Widget _fit(Widget child) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: AlignmentDirectional.centerStart,
    child: child,
  );

  List<Widget> _item(WidgetItem item, {required double spacing}) {
    final widget = switch (item) {
      WidgetItem.progress => _bar(),
      WidgetItem.prayers =>
        size == WidgetSize.large ? _prayerRows() : _prayerCells(),
      WidgetItem.countdown => _row(
        Icons.hourglass_bottom,
        'widgetRemaining'.tr,
        data.countdown,
        valueColor: palette.accent,
      ),
      WidgetItem.hijri => _row(Icons.dark_mode_outlined, data.hijri, null),
      WidgetItem.date => _row(
        Icons.calendar_today_outlined,
        '${data.weekday} ${data.gregorian}',
        null,
      ),
      WidgetItem.sunrise => _row(
        Icons.wb_twilight,
        data.sunrise.name,
        _PreviewData.time(data.sunrise.time),
      ),
      WidgetItem.midnight => _row(
        Icons.dark_mode_outlined,
        data.midnight.name,
        _PreviewData.time(data.midnight.time),
      ),
      WidgetItem.lastThird => _row(
        Icons.nights_stay_outlined,
        data.lastThird.name,
        _PreviewData.time(data.lastThird.time),
        highlighted: data.isInLastThird,
      ),
      WidgetItem.iqama => _row(
        Icons.schedule,
        '${'iqama'.tr} ${data.next.name}',
        _PreviewData.time(data.iqama),
      ),
      WidgetItem.city =>
        Location.instance.city.isEmpty
            ? null
            : _row(Icons.location_on, Location.instance.city, null),
    };
    if (widget == null) return const [];
    return [Gap(spacing), widget];
  }

  Widget _row(
    IconData icon,
    String label,
    String? value, {
    Color? valueColor,
    bool highlighted = false,
  }) {
    final labelColor = highlighted ? palette.accent : palette.secondary;
    return Row(
      children: [
        Icon(icon, size: _rowSize * fontScale, color: palette.accent),
        const Gap(6),
        Expanded(
          child: _fit(
            Text(
              label,
              maxLines: 1,
              style: TextStyle(fontSize: _rowSize, color: labelColor),
            ),
          ),
        ),
        if (value != null)
          Text(
            value,
            style: TextStyle(
              fontSize: _rowSize,
              color: highlighted
                  ? palette.accent
                  : (valueColor ?? palette.primary),
            ),
          ),
      ],
    );
  }

  Widget _bar() => palette.isAndalus
      ? AndalusStoneBar(
          segments: [(0, data.progress)],
          height: 9,
          stone: 8,
        )
      : ClipRRect(
    borderRadius: BorderRadius.circular(2),
    child: LinearProgressIndicator(
      value: data.progress,
      minHeight: 4,
      backgroundColor: palette.track,
      valueColor: AlwaysStoppedAnimation(palette.accent),
    ),
  );

  Widget _prayerCells() => Row(
    children: [
      for (final (index, prayer) in data.prayers.indexed)
        Expanded(
          child: _cell(
            isNext: index == data.nextIndex,
            child: Column(
              children: [
                Text(
                  prayer.name,
                  maxLines: 1,
                  style: TextStyle(fontSize: 12, color: _prayerColor(index)),
                ),
                Text(
                  _PreviewData.time(prayer.time).split(' ').first,
                  style: TextStyle(fontSize: 15, color: _prayerColor(index)),
                ),
              ],
            ),
          ),
        ),
    ],
  );

  Widget _cell({required bool isNext, required Widget child}) {
    const margin = EdgeInsets.symmetric(horizontal: 2);
    if (!palette.isAndalus) {
      return Container(
        margin: margin,
        padding: const EdgeInsets.symmetric(vertical: 6),
        decoration: BoxDecoration(
          color: isNext ? palette.highlight : null,
          borderRadius: BorderRadius.circular(10),
        ),
        child: child,
      );
    }
    return Padding(
      padding: margin,
      child: HorseshoeArch(
        fill: isNext ? AndalusPalette.coral : palette.stone,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(6, 14, 6, 6),
          child: FittedBox(fit: BoxFit.scaleDown, child: child),
        ),
      ),
    );
  }

  Widget _prayerRows() => Column(
    children: [
      for (final (index, prayer) in data.prayers.indexed)
        Container(
          height: 24 * (1 + math.max(fontScale - 1, 0) * .5),
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: index != data.nextIndex
                ? null
                : palette.isAndalus
                ? AndalusPalette.coral
                : palette.highlight,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            children: [
              Text(
                prayer.name,
                style: TextStyle(fontSize: 15, color: _prayerColor(index)),
              ),
              const Spacer(),
              Text(
                _PreviewData.time(prayer.time),
                style: TextStyle(fontSize: 15, color: _prayerColor(index)),
              ),
            ],
          ),
        ),
    ],
  );

  Color _prayerColor(int index) {
    if (index == data.nextIndex) {
      return palette.isAndalus ? AndalusPalette.onCoral : palette.primary;
    }
    final passed = data.prayers[index].time.isBefore(data.now);
    return passed ? palette.tertiary : palette.primary;
  }
}
