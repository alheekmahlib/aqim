part of '../../qibla.dart';

/// Builds a style from a compass reading.
typedef QiblaStyleBuilder =
    Widget Function(BuildContext context, QiblaReading reading);

/// The reading a style is previewed with: the Qibla is 27.3° to the right.
const QiblaReading _sampleReading = QiblaReading(bearing: 299.3, heading: 272);

/// The localized name of [style].
///
/// في «أندلسي» يحلّ المحراب محل الإبرة الكلاسيكية ويحمل اسم الثيم.
String qiblaStyleTitle(BuildContext context, QiblaStyle style) =>
    style == QiblaStyle.classic && context.isAndalus
    ? 'andalusMode'.tr
    : 'qiblaStyle_${style.id}'.tr;

/// تعريف الشكل المختار، أو null للإبرة الكلاسيكية التي ترسم نفسها.
QiblaStyleDefinition? qiblaStyleDefinition(
  BuildContext context,
  QiblaStyle style,
) => style == QiblaStyle.classic && context.isAndalus
    ? _mihrabDefinition
    : qiblaStyleRegistry[style];

final _mihrabDefinition = QiblaStyleDefinition(
  QiblaStyle.classic,
  (_, reading) => QiblaMihrabStyle(reading: reading),
);

/// How one reading-driven style is rendered.
class QiblaStyleDefinition {
  const QiblaStyleDefinition(this.style, this.builder);

  final QiblaStyle style;
  final QiblaStyleBuilder builder;

  /// Renders [reading] and describes it in one sentence for screen readers.
  Widget present(BuildContext context, QiblaReading reading) => Semantics(
    container: true,
    label: _readingSemantics(reading),
    child: builder(context, reading),
  );
}

/// The single presentation registry of the styles drawn from a [QiblaReading].
///
/// The classic needle is deliberately absent: it owns its own widget,
/// [QiblaCompassWidget], and compass stream. The picker shows it through
/// [QiblaClassicPreview] instead.
final qiblaStyleRegistry = <QiblaStyle, QiblaStyleDefinition>{
  QiblaStyle.arc: QiblaStyleDefinition(
    QiblaStyle.arc,
    (_, reading) => QiblaArcStyle(reading: reading),
  ),
  QiblaStyle.orbit: QiblaStyleDefinition(
    QiblaStyle.orbit,
    (_, reading) => QiblaOrbitStyle(reading: reading),
  ),
  QiblaStyle.horizon: QiblaStyleDefinition(
    QiblaStyle.horizon,
    (_, reading) => QiblaHorizonStyle(reading: reading),
  ),
  QiblaStyle.digital: QiblaStyleDefinition(
    QiblaStyle.digital,
    (_, reading) => QiblaDigitalStyle(reading: reading),
  ),
  QiblaStyle.star: QiblaStyleDefinition(
    QiblaStyle.star,
    (_, reading) => QiblaStarStyle(reading: reading),
  ),
};

/// A still of [style] for the picker.
Widget qiblaStylePreview(BuildContext context, QiblaStyle style) =>
    qiblaStyleDefinition(context, style)?.builder(context, _sampleReading) ??
    const QiblaClassicPreview();

/// A still of the classic needle, which only renders with a live compass.
///
/// It borrows the needle's own dial painter and SVG, so the picker shows the
/// real look without touching [QiblaCompassWidget].
class QiblaClassicPreview extends StatelessWidget {
  const QiblaClassicPreview({super.key});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final side = constraints.biggest.shortestSide;
      final theme = Theme.of(context).colorScheme;
      return Stack(
        alignment: Alignment.center,
        children: [
          SizedBox.square(
            dimension: side,
            child: Transform.rotate(
              angle: -_radians(_sampleReading.bearing),
              child: CustomPaint(
                painter: _CompassDialPainter(
                  ringColor: theme.primary.withValues(alpha: .15),
                  tickColor: theme.inversePrimary.withValues(alpha: .55),
                  textColor: theme.inversePrimary.withValues(alpha: .7),
                ),
              ),
            ),
          ),
          // The needle keeps the size ratio it has on the live screen.
          Transform.rotate(
            angle: _radians(_sampleReading.offset),
            child: const SizedBox().customSvg(
              qiblaList.first['qibla'] as String,
              height: side * 370 / 351,
            ),
          ),
        ],
      );
    },
  );
}
