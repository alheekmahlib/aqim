part of '../../qibla.dart';

/// Opens the style picker; a choice applies at once.
void showQiblaStyleSheet(BuildContext context) => context.customBottomSheet(
  textTitle: 'qiblaStyle',
  scrollChild: false,
  containerColor: Theme.of(context).colorScheme.primaryContainer,
  child: const QiblaStyleSheet(),
);

/// The bottom sheet that picks the Qibla style; a tap applies at once.
class QiblaStyleSheet extends StatelessWidget {
  const QiblaStyleSheet({super.key});

  /// Width and height of a tile in the grid, and the gaps between tiles.
  static const double _tileWidth = 124;
  static const double _tileHeight = 150;
  static const double _tileGap = 10;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final controller = QiblaController.instance;
      final scheme = Theme.of(context).colorScheme;
      // As many columns as fit, counted as the grid delegate counts them,
      // so the sheet is exactly as tall as its tiles.
      final columns =
          ((constraints.maxWidth - 2 * _tileGap + _tileGap) /
                  (_tileWidth + _tileGap))
              .ceil()
              .clamp(1, QiblaStyle.values.length);
      final rows = (QiblaStyle.values.length / columns).ceil();
      // Hint, restore button and breathing room; larger text needs more.
      final chrome = 96 + (MediaQuery.textScalerOf(context).scale(13) - 13) * 3;
      final height = rows * _tileHeight + (rows - 1) * _tileGap + chrome;
      return SizedBox(
        height: height.clamp(0, constraints.maxHeight),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(_tileGap, 0, _tileGap, 4),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text(
                  'qiblaStyleHint'.tr,
                  textAlign: TextAlign.center,
                  style: _qiblaTextStyle(context, 13, weight: FontWeight.w600),
                ),
              ),
              const Gap(8),
              Expanded(
                child: Obx(() {
                  final selected = controller.style.value;
                  return GridView(
                    padding: EdgeInsets.zero,
                    gridDelegate:
                        const SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: _tileWidth,
                          mainAxisExtent: _tileHeight,
                          crossAxisSpacing: _tileGap,
                          mainAxisSpacing: _tileGap,
                        ),
                    children: [
                      for (final style in QiblaStyle.values)
                        _QiblaStyleTile(
                          key: ValueKey('qibla-style-tile-${style.id}'),
                          style: style,
                          qiblaIndex: style.index,
                          selected: style == selected,
                          onPressed: () => controller.selectStyle(style),
                        ),
                    ],
                  );
                }),
              ),
              CustomButton(
                onPressed: controller.resetStyle,
                width: Get.width * .7,
                icon: Icons.restore,
                borderRadius: 12,
                horizontalPadding: 16.0,
                backgroundColor: context.panelColor(.1),
                iconWidget: FittedBox(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.restore, color: scheme.inversePrimary),
                      const Gap(8),
                      Text(
                        'qiblaStyleRestore'.tr,
                        style: _qiblaTextStyle(
                          context,
                          16,
                          weight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// One style in the picker: a scaled still, its name and a check when chosen.
class _QiblaStyleTile extends StatelessWidget {
  const _QiblaStyleTile({
    super.key,
    required this.style,
    required this.selected,
    required this.onPressed,
    required this.qiblaIndex,
  });

  final QiblaStyle style;
  final bool selected;
  final VoidCallback onPressed;
  final int qiblaIndex;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final accent = _QiblaPalette.of(context).accent;
    final radius = BorderRadius.circular(18);
    return Semantics(
      label: qiblaStyleTitle(context, style),
      button: true,
      selected: selected,
      excludeSemantics: true,
      onTap: onPressed,
      child: Material(
        color: context.isAndalus
            ? AndalusPalette.of(context).card
            : scheme.surface.withValues(alpha: selected ? .22 : .07),
        borderRadius: radius,
        child: InkWell(
          borderRadius: radius,
          onTap: onPressed,
          child: Container(
            padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
            decoration: BoxDecoration(
              borderRadius: radius,
              border: Border.all(
                color: selected
                    ? accent
                    : context.isAndalus
                    ? Colors.transparent
                    : scheme.inversePrimary.withValues(alpha: .16),
                width: selected ? 2 : 1,
              ),
            ),
            child: Stack(
              children: [
                Column(
                  children: [
                    Expanded(
                      child: Center(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: DashboardPanelPreview(
                            key: ValueKey('qibla-style-preview-${style.id}'),
                            child: SizedBox.square(
                              dimension: qiblaIndex == 2
                                  ? 550
                                  : qiblaIndex == 1
                                  ? 450
                                  : 400,
                              child: qiblaStylePreview(context, style),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Text(
                      qiblaStyleTitle(context, style),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: _qiblaTextStyle(context, 15),
                    ),
                  ],
                ),
                if (selected)
                  PositionedDirectional(
                    top: 2,
                    end: 2,
                    child: Container(
                      key: const ValueKey('qibla-style-selected'),
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: accent,
                      ),
                      child: Icon(
                        Icons.check_rounded,
                        size: 16,
                        color: context.theme.canvasColor,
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
