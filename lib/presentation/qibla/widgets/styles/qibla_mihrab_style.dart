part of '../../qibla.dart';

/// بوصلة «أندلسي»: حلقة من حجارة العقد يمتد مرجانيها من اتجاه الهاتف
/// إلى القبلة ويقصر كلما اقتربت، وفي وسطها محراب يضيء عند المواجهة.
class QiblaMihrabStyle extends StatelessWidget {
  const QiblaMihrabStyle({
    super.key,
    required this.reading,
    this.hasCompass = true,
  });

  final QiblaReading reading;

  /// بلا بوصلة يثبت الشمال أعلى الحلقة، ويحمل المحراب زاوية القبلة منه.
  final bool hasCompass;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final side = math.min(
        math.min(constraints.maxWidth, 420.0),
        constraints.maxHeight * .8,
      );
      final turn = reading.turn;
      return Center(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _pointer(context, side),
              const Gap(6),
              _dial(context, side),
              const Gap(18),
              if (hasCompass) ...[
                Text(
                  turn == null ? 'qiblaAligned'.tr : _turnHint(turn),
                  textAlign: TextAlign.center,
                  style: andalusText(context, 22, bold: true),
                ),
                const Gap(2),
                Text(
                  'qiblaHeadingNow'.trParams({
                    'degrees': _localDegrees(reading.heading),
                  }),
                  textAlign: TextAlign.center,
                  style: andalusText(context, 15, muted: true),
                ),
              ],
            ],
          ),
        ),
      );
    },
  );

  /// علامة اتجاه الهاتف فوق الحلقة.
  Widget _pointer(BuildContext context, double side) => Container(
    width: side * .035,
    height: side * .035,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: hasCompass ? AndalusPalette.of(context).ink : Colors.transparent,
    ),
  );

  Widget _dial(BuildContext context, double side) {
    final p = AndalusPalette.of(context);
    final aligned = hasCompass && reading.isAligned;
    const thickness = .17;
    // منتصف سماكة الحلقة، ثم دائرة حروف الجهات داخلها.
    final band = side / 2 * (1 - thickness / 2);
    final letters = side / 2 * (1 - thickness - .13);
    final ink = aligned ? AndalusPalette.onCoral : p.ink;
    return AndalusRing(
      size: side,
      thickness: thickness,
      rotation: -reading.heading,
      sweep: aligned ? 360 : reading.offset,
      progress: 1,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          for (var i = 0; i < 4; i++)
            Transform.translate(
              offset: _polar(i * 90 - reading.heading, letters),
              child: Text(
                _cardinalLabel(i),
                style: andalusText(
                  context,
                  side * .042,
                  bold: true,
                  color: i == 0 ? p.accent : p.muted,
                ),
              ),
            ),
          HorseshoeArch(
            width: side * .46,
            height: side * .5,
            fill: aligned ? AndalusPalette.coral : p.card,
            alignment: const Alignment(0, .12),
            child: SizedBox(
              width: side * .36,
              child: aligned
                  ? const SizedBox().customSvgWithColor(
                      SvgPath.svgHomeKaaba,
                      height: side * .2,
                      color: ink,
                    )
                  : FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        _localDegrees(
                          hasCompass ? reading.degreesToTurn : reading.bearing,
                        ),
                        style: andalusText(
                          context,
                          side * .15,
                          bold: true,
                          color: ink,
                        ),
                      ),
                    ),
            ),
          ),
          Transform.translate(
            offset: _polar(reading.offset, band),
            child: Container(
              width: side * .15,
              height: side * .15,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: p.ink,
                border: Border.all(color: p.floor, width: 4),
              ),
              child: const SizedBox().customSvgWithColor(
                SvgPath.svgHomeKaaba,
                height: side * .07,
                color: p.floor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// ما يُعرض مكان البوصلة في الأجهزة التي لا تملكها.
class _AndalusNoCompass extends StatelessWidget {
  const _AndalusNoCompass();

  @override
  Widget build(BuildContext context) => Obx(() {
    final bearing = QiblaController.instance.qiblaDirection.value;
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 104),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              children: [
                SizedBox(
                  height: math.min(constraints.maxWidth, 420) + 40,
                  child: QiblaMihrabStyle(
                    hasCompass: false,
                    reading: QiblaReading(bearing: bearing, heading: 0),
                  ),
                ),
                const Gap(12),
                AndalusCard(
                  margin: EdgeInsets.zero,
                  title: 'qiblaDirectionForCity'.tr,
                  trailing: Text(
                    Location.instance.city,
                    style: andalusText(
                      context,
                      16,
                      bold: true,
                      color: AndalusPalette.of(context).accent,
                    ),
                  ),
                  child: Text(
                    'qiblaNoteForDesktop'.tr,
                    style: andalusText(context, 15, muted: true),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  });
}
