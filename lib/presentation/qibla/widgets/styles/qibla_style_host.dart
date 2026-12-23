part of '../../qibla.dart';

/// Renders the Qibla style the user selected.
///
/// The classic needle owns its compass stream and feedback, so it is returned
/// untouched. Every other style is fed by [QiblaController.trackedCompassEvents]
/// and drawn from a [QiblaReading] beneath the shared header.
class QiblaStyleHost extends StatelessWidget {
  const QiblaStyleHost({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = QiblaController.instance;
    return Obx(() {
      final style = controller.style.value;
      final definition = qiblaStyleDefinition(context, style);
      if (definition == null) return QiblaCompassWidget();
      // Built once here, so the header is rebuilt only when alignment changes.
      final header = Obx(
        () => HeaderCardWidget(aligned: controller.isAligned.value),
      );
      final canvas = StreamBuilder<CompassXEvent>(
        stream: controller.trackedCompassEvents,
        // The stream sends nothing while the phone is still (iOS), so start
        // from the newest reading instead of waiting for its next event.
        initialData: controller.lastCompassEvent,
        builder: (context, snapshot) => Obx(() {
          final qibla = controller.qiblaDirection.value;
          final event = snapshot.data;
          if (event == null || qibla == 0.0) {
            return const Center(child: CircularProgressIndicator.adaptive());
          }
          final reading = QiblaReading(
            bearing: qibla,
            heading: event.heading,
            accuracy: event.accuracy,
            shouldCalibrate: event.shouldCalibrate,
          );
          return Padding(
            padding: context.isAndalus
                ? const EdgeInsets.fromLTRB(16, 8, 16, 96)
                : const EdgeInsets.all(16),
            child: definition.present(context, reading),
          );
        }),
      );
      if (((style == QiblaStyle.orbit || style == QiblaStyle.horizon) &&
          context.isLandscape)) {
        return Stack(
          alignment: Alignment.center,
          children: [
            Align(alignment: AlignmentDirectional.topStart, child: header),
            canvas,
          ],
        );
      }
      return context.customOrientation(
        Column(
          children: [
            header,
            Expanded(child: canvas),
          ],
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: header),
            Expanded(child: canvas),
          ],
        ),
      );
    });
  }
}

/// The app-bar button that opens the style picker once a compass is known.
class QiblaStyleButton extends StatelessWidget {
  const QiblaStyleButton({super.key});

  @override
  Widget build(BuildContext context) => FutureBuilder<bool>(
    future: QiblaController.instance.checkCompassAvailability(),
    builder: (context, snapshot) {
      if (snapshot.data != true) return const SizedBox.shrink();
      final scheme = Theme.of(context).colorScheme;
      if (context.isAndalus) {
        return AndalusRoundButton(
          key: const ValueKey('customize-qibla-style'),
          icon: Icons.dashboard_customize_outlined,
          label: 'qiblaStyle'.tr,
          onPressed: () => showQiblaStyleSheet(context),
        );
      }
      return Padding(
        padding: const EdgeInsetsDirectional.only(end: 8),
        child: SizedBox(
          height: 35,
          child: Semantics(
            label: 'qiblaStyle'.tr,
            button: true,
            excludeSemantics: true,
            child: CustomButton(
              key: const ValueKey('customize-qibla-style'),
              onPressed: () => showQiblaStyleSheet(context),
              width: 40,
              iconSize: 24,
              horizontalPadding: 0.0,
              verticalPadding: 0.0,
              isCustomSvgColor: true,
              icon: Icons.dashboard_customize_outlined,
              svgColor: scheme.surface,
              borderColor: scheme.surface.withValues(alpha: .3),
            ),
          ),
        ),
      );
    },
  );
}
