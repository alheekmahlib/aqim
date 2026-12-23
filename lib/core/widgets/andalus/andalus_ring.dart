part of 'andalus_ui.dart';

/// حلقة من حجارة العقد: المرجانية ما تمّ، والبقية حجارة صامتة. تبدأ من
/// [start] (درجة من الأعلى مع عقارب الساعة) وتمتد [sweep]، والسالب عكسها.
class AndalusRing extends StatelessWidget {
  const AndalusRing({
    super.key,
    required this.size,
    required this.progress,
    this.start = 0,
    this.sweep = 360,
    this.stones = 36,
    this.thickness = .16,
    this.rotation = 0,
    this.child,
  });

  /// ضلع المربع، وسماكة الحلقة نسبةً إلى نصف القطر.
  final double size, thickness;

  /// ما تمّ من ٠ إلى ١.
  final double progress;
  final double start, sweep;
  final int stones;

  /// دوران الحجارة كلها بالدرجات.
  final double rotation;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final p = AndalusPalette.of(context);
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(
        painter: _RingPainter(
          progress: progress.clamp(0.0, 1.0),
          start: start,
          sweep: sweep,
          stones: stones,
          thickness: thickness,
          rotation: rotation,
          stone: p.stone,
          gap: p.track,
        ),
        child: child == null ? null : Center(child: child),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter({
    required this.progress,
    required this.start,
    required this.sweep,
    required this.stones,
    required this.thickness,
    required this.rotation,
    required this.stone,
    required this.gap,
  });
  final double progress, start, sweep, thickness, rotation;
  final int stones;
  final Color stone, gap;

  @override
  void paint(Canvas canvas, Size size) {
    final outer = size.shortestSide / 2;
    final width = outer * thickness;
    final rect = Rect.fromCircle(
      center: size.center(Offset.zero),
      radius: outer - width / 2,
    );
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width;
    double rad(double degrees) => (degrees - 90) * math.pi / 180;

    final step = 360 / stones;
    for (var k = 0; k < stones; k++) {
      canvas.drawArc(
        rect,
        rad(k * step + rotation),
        step * math.pi / 180,
        false,
        paint..color = k.isEven ? stone : gap,
      );
    }
    if (progress <= 0) return;
    // المتمّ يُقصّ عند نهايته بدقة ولو في منتصف حجر.
    final total = sweep.abs() * progress;
    final sign = sweep.isNegative ? -1 : 1;
    for (var from = 0.0, k = 0; from < total; from += step, k++) {
      final length = math.min(step, total - from);
      canvas.drawArc(
        rect,
        rad(start + sign * from),
        sign * length * math.pi / 180,
        false,
        paint
          ..color = k.isEven ? AndalusPalette.coral : AndalusPalette.coralStone,
      );
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.progress != progress ||
      old.start != start ||
      old.sweep != sweep ||
      old.stones != stones ||
      old.thickness != thickness ||
      old.rotation != rotation ||
      old.stone != stone ||
      old.gap != gap;
}
