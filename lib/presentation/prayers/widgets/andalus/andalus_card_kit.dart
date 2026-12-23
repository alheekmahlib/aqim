part of '../../prayers.dart';

/// بطاقة الثيم الأندلسي: سطح واحد بزوايا ٢٦ وظل خفيف بلا إطار.
class AndalusCard extends StatelessWidget {
  const AndalusCard({
    super.key,
    required this.child,
    this.title,
    this.trailing,
    this.pinTrailing = false,
    this.padding = const EdgeInsets.all(18),
    this.onTap,
  });
  final Widget child;
  final String? title;
  final Widget? trailing;

  /// يبقى الجانبي في سطر العنوان مهما ضاق، للأزرار.
  final bool pinTrailing;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = AndalusPalette.of(context);
    const radius = BorderRadius.all(Radius.circular(26));
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: p.isDark
              ? null
              : const [
                  BoxShadow(
                    color: Color(0x12282846),
                    offset: Offset(0, 10),
                    blurRadius: 30,
                  ),
                ],
        ),
        child: Material(
          color: p.card,
          borderRadius: radius,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: padding,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (title != null) ...[
                    if (pinTrailing)
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              title!,
                              style: andalusText(context, 17, bold: true),
                            ),
                          ),
                          ?trailing,
                        ],
                      )
                    else
                      // ينزل الجانبي إلى سطر تالٍ حين لا يتسع له السطر.
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 12,
                        children: [
                          Text(
                            title!,
                            style: andalusText(context, 17, bold: true),
                          ),
                          ?trailing,
                        ],
                      ),
                    const Gap(12),
                  ],
                  child,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

TextStyle andalusText(
  BuildContext context,
  double size, {
  bool bold = false,
  bool muted = false,
  Color? color,
}) {
  final p = AndalusPalette.of(context);
  return dashboardText(
    context,
    size,
    color ?? (muted ? p.muted : p.ink),
  ).copyWith(
    fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
    height: size > 40 ? 1.12 : 1.35,
  );
}

/// عقد نعل الفرس: وحدة الشكل المتكررة في بطاقات الثيم.
class HorseshoeArch extends StatelessWidget {
  const HorseshoeArch({
    super.key,
    this.width,
    this.height,
    this.fill,
    this.stroke,
    this.child,
    this.alignment = Alignment.bottomCenter,
  });
  final double? width, height;
  final Color? fill, stroke;
  final Widget? child;
  final AlignmentGeometry alignment;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    height: height,
    child: CustomPaint(
      painter: _ArchPainter(fill, stroke),
      child: child == null ? null : Align(alignment: alignment, child: child),
    ),
  );
}

class _ArchPainter extends CustomPainter {
  const _ArchPainter(this.fill, this.stroke);
  final Color? fill, stroke;

  @override
  void paint(Canvas canvas, Size size) {
    const line = 2.0;
    final inset = stroke == null ? 0.0 : line / 2;
    final box = Rect.fromLTWH(
      inset,
      inset,
      size.width - inset * 2,
      size.height - inset * 2,
    );
    // الرأس دائرة نصف قطرها ١٧ في عرض ٣٤ فوق فتحة عرضها ٢٨؛ تتغير أطوال
    // الأرجل مع الارتفاع وتبقى الدائرة دائرة.
    final k = math.min(box.width / 34, box.height / 38);
    Offset at(double x, double y) =>
        Offset(box.center.dx + (x - 17) * k, box.top + y * k);
    final path = ui.Path()
      ..moveTo(at(3, 0).dx, box.bottom)
      ..lineTo(at(3, 26.6).dx, at(3, 26.6).dy)
      ..arcToPoint(
        at(31, 26.6),
        radius: Radius.circular(17 * k),
        largeArc: true,
      )
      ..lineTo(at(31, 0).dx, box.bottom)
      ..close();
    if (fill != null) canvas.drawPath(path, Paint()..color = fill!);
    if (stroke != null) {
      canvas.drawPath(
        path,
        Paint()
          ..color = stroke!
          ..style = PaintingStyle.stroke
          ..strokeWidth = line
          ..strokeJoin = StrokeJoin.round,
      );
    }
  }

  @override
  bool shouldRepaint(_ArchPainter old) =>
      old.fill != fill || old.stroke != stroke;
}

/// شريط بحجارة متعاقبة كحجارة العقد. المقاطع نِسَب من عرضه (٠–١) من بداية السطر.
class AndalusStoneBar extends StatelessWidget {
  const AndalusStoneBar({
    super.key,
    required this.segments,
    this.height = 16,
    this.stone = 9,
    this.marker,
  });
  final List<(double, double)> segments;
  final double height, stone;

  /// موضع «الآن» إن وُجد.
  final double? marker;

  @override
  Widget build(BuildContext context) {
    final p = AndalusPalette.of(context);
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _StoneBarPainter(
          segments,
          stone,
          marker,
          p.track,
          p.ink,
          Directionality.of(context),
        ),
      ),
    );
  }
}

class _StoneBarPainter extends CustomPainter {
  const _StoneBarPainter(
    this.segments,
    this.stone,
    this.marker,
    this.track,
    this.ink,
    this.direction,
  );
  final List<(double, double)> segments;
  final double stone;
  final double? marker;
  final Color track, ink;
  final TextDirection direction;

  @override
  void paint(Canvas canvas, Size size) {
    if (direction == TextDirection.rtl) {
      canvas.translate(size.width, 0);
      canvas.scale(-1, 1);
    }
    final radius = Radius.circular(math.min(8, size.height / 2));
    final box = RRect.fromRectAndRadius(Offset.zero & size, radius);
    canvas.drawRRect(box, Paint()..color = track);
    canvas.save();
    canvas.clipRRect(box);
    final coral = Paint()..color = AndalusPalette.coral;
    final light = Paint()..color = AndalusPalette.coralStone;
    for (final (from, to) in segments) {
      final start = from.clamp(0.0, 1.0) * size.width;
      final end = to.clamp(0.0, 1.0) * size.width;
      if (end <= start) continue;
      canvas.save();
      canvas.clipRRect(
        RRect.fromLTRBR(
          start,
          0,
          math.max(end, start + 4),
          size.height,
          const Radius.circular(4),
        ),
      );
      final count = (math.max(end - start, 4) / stone).ceil();
      for (var k = 0; k < count; k++) {
        canvas.drawRect(
          Rect.fromLTWH(start + k * stone, 0, stone, size.height),
          k.isEven ? coral : light,
        );
      }
      canvas.restore();
    }
    canvas.restore();
    if (marker != null) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(
              (marker!.clamp(0.0, 1.0) * size.width).clamp(2, size.width - 2),
              size.height / 2,
            ),
            width: 4,
            height: size.height + 10,
          ),
          const Radius.circular(2),
        ),
        Paint()..color = ink,
      );
    }
  }

  @override
  bool shouldRepaint(_StoneBarPainter old) =>
      old.marker != marker ||
      old.track != track ||
      old.ink != ink ||
      old.direction != direction ||
      old.stone != stone ||
      !_sameSegments(old.segments, segments);

  static bool _sameSegments(
    List<(double, double)> a,
    List<(double, double)> b,
  ) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

/// يفتح تفاصيل الصلاة (الأذان والتنبيهات) كما في القائمة المعتادة، أو null في
/// المعاينات التي لا تحمل اسم الصلاة.
VoidCallback? _prayerDetailsAction(BuildContext context, PrayerTimeView p) {
  final title = p.legacy['title'];
  if (title is! String) return null;
  return () => context.customBottomSheet(
    textTitle: 'prayerDetails'.tr,
    containerColor: Theme.of(context).colorScheme.primaryContainer,
    child: PrayerDetails(prayerName: title),
  );
}
