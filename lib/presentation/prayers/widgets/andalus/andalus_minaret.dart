import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '/core/utils/helpers/andalus_tokens.dart';

/// منارة قرطبة قائمة في صحن النارنج: طبقات تضيق صعودًا، تضيء حجارة أركانها
/// ونوافذها من القاعدة إلى التفافيح بقدر ما مضى من الوقت.
class CordobaMinaret extends StatelessWidget {
  const CordobaMinaret({
    super.key,
    required this.palette,
    required this.progress,
    required this.towerCenter,
    required this.ground,
    required this.scale,
    this.animate = true,
    this.semanticLabel,
  });
  final AndalusPalette palette;

  /// ما مضى من الفترة (٠–١).
  final double progress;

  /// بُعد محور المنارة عن حافة النهاية (يسار الشاشة العربية)، وارتفاع الأرض
  /// التي تقف عليها من أعلى المساحة.
  final double towerCenter, ground;

  /// بكسلات وحدة الرسم.
  final double scale;

  /// المعاينات ساكنة: قد تكون مؤقتات الحركة موقوفة في موضعها.
  final bool animate;
  final String? semanticLabel;

  /// مقاس المنارة بوحدات الرسم.
  static const double towerHeight = 358, towerHalfWidth = 50;

  @override
  Widget build(BuildContext context) {
    final still =
        !animate || (MediaQuery.maybeDisableAnimationsOf(context) ?? false);
    final frame = _Frame(
      towerCenter: towerCenter,
      ground: ground,
      scale: scale,
      mirrored: Directionality.of(context) == TextDirection.ltr,
    );
    return Semantics(
      label: semanticLabel,
      image: semanticLabel != null,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // المشهد لا يتغيّر مع الثواني، فيُرسم مرة ويتحرك الضوء وحده.
          RepaintBoundary(
            child: CustomPaint(painter: _CourtyardPainter(palette, frame)),
          ),
          RepaintBoundary(
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: still ? progress : 0, end: progress),
              duration: still
                  ? Duration.zero
                  : const Duration(milliseconds: 1400),
              curve: Curves.easeOutCubic,
              builder: (_, value, _) =>
                  CustomPaint(painter: _LightPainter(palette, frame, value)),
            ),
          ),
        ],
      ),
    );
  }
}

/// ينقل الرسم إلى وحدات المنارة: الأصل عند منتصف قاعدتها، والصعود سالب.
@immutable
class _Frame {
  const _Frame({
    required this.towerCenter,
    required this.ground,
    required this.scale,
    required this.mirrored,
  });
  final double towerCenter, ground, scale;
  final bool mirrored;

  void enter(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    if (mirrored) {
      canvas.translate(size.width, 0);
      canvas.scale(-1, 1);
    }
    canvas.translate(towerCenter, ground);
    canvas.scale(scale);
  }

  /// المساحة كلها بوحدات المنارة.
  Rect bounds(Size size) => Rect.fromLTWH(
    -towerCenter / scale,
    -ground / scale,
    size.width / scale,
    size.height / scale,
  );

  @override
  bool operator ==(Object other) =>
      other is _Frame &&
      other.towerCenter == towerCenter &&
      other.ground == ground &&
      other.scale == scale &&
      other.mirrored == mirrored;

  @override
  int get hashCode => Object.hash(towerCenter, ground, scale, mirrored);
}

/// طبقة من المنارة: من [bottom] إلى [top] ارتفاعًا، ونصف عرضها [half].
class _Storey {
  const _Storey(this.bottom, this.top, this.half, this.cornice);
  final double bottom, top, half;

  /// سماكة الإفريز فوقها.
  final double cornice;

  /// الركن بين الوجه المضيء والوجه المظلل.
  double get corner => -half * .46;
  double get faceCenter => (corner + half) / 2;
}

/// أشكال المنارة، ثابتة لا تتغيّر مع الألوان فتُبنى مرة واحدة.
abstract final class _Tower {
  static const storeys = [
    _Storey(10, 158, 41, 10),
    _Storey(168, 226, 33, 8),
    _Storey(234, 275, 23.5, 7),
    _Storey(282, 304, 14, 5),
  ];
  static const domeBase = 309.0, domeRadius = 12.0;

  /// التفافيح الثلاث فوق القبة: ارتفاع المركز ونصف القطر.
  static const apples = [(329.0, 4.4), (338.5, 3.3), (346.0, 2.3)];
  static const tip = 356.0;

  /// عقد نعل الفرس: مركزه ونصف قطره وعتبته.
  static ui.Path horseshoe(double x, double center, double r, double sill) {
    const close = .54;
    final jamb = r * math.cos(close);
    return ui.Path()
      ..moveTo(x - jamb, -sill)
      ..lineTo(x - jamb, -center + r * math.sin(close))
      ..arcTo(
        Rect.fromCircle(center: Offset(x, -center), radius: r),
        math.pi - close,
        math.pi + 2 * close,
        false,
      )
      ..lineTo(x + jamb, -sill)
      ..close();
  }

  /// النوافذ على الوجه المضيء، ثم على المظلل: (المحور، المركز، نصف القطر،
  /// العتبة).
  static final List<(double, double, double, double)> front = () {
    final [a, b, c, d] = storeys;
    return [
      // باب في الأسفل، ونافذتان توأمان فوقه.
      (a.faceCenter, 44.0, 9.0, 10.0),
      (a.faceCenter - 8, 120.0, 6.2, 100.0),
      (a.faceCenter + 8, 120.0, 6.2, 100.0),
      (b.faceCenter - 10.9, 198.0, 3.9, 178.0),
      (b.faceCenter, 203.0, 5.8, 178.0),
      (b.faceCenter + 10.9, 198.0, 3.9, 178.0),
      (c.faceCenter, 257.0, 6.6, 239.0),
      (d.faceCenter, 294.0, 4.4, 284.0),
    ];
  }();

  static final List<(double, double, double, double)> side = () {
    final [a, b, c, _] = storeys;
    double mid(_Storey s) => (s.corner - s.half) / 2;
    return [
      (mid(a), 120.0, 4.6, 100.0),
      (mid(b), 200.0, 4.6, 178.0),
      (mid(c), 256.0, 3.2, 240.0),
    ];
  }();

  /// حجارة الأركان: صف طويل وصف قصير بالتناوب على حافتي الوجه المضيء.
  static final (ui.Path, ui.Path) quoins = () {
    final long = ui.Path(), short = ui.Path();
    for (final s in storeys) {
      final rows = ((s.top - s.bottom) / 7.4).round();
      final h = (s.top - s.bottom) / rows;
      final w = s.half * .15 + 3.4;
      for (var k = 0; k < rows; k++) {
        final path = k.isEven ? long : short;
        final width = k.isEven ? w : w * .62;
        final y = -s.bottom - h * (k + 1);
        path
          ..addRect(Rect.fromLTWH(s.corner, y, width, h))
          ..addRect(Rect.fromLTWH(s.half - width, y, width, h));
      }
    }
    return (long, short);
  }();

  static final ui.Path dome = ui.Path()
    ..addArc(
      Rect.fromCircle(
        center: const Offset(0, -domeBase - 2),
        radius: domeRadius,
      ),
      math.pi - .16,
      math.pi + .32,
    )
    ..close();
}

class _CourtyardPainter extends CustomPainter {
  const _CourtyardPainter(this.p, this.frame);
  final AndalusPalette p;
  final _Frame frame;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    canvas.save();
    frame.enter(canvas, size);
    final box = frame.bounds(size);
    _sky(canvas, box);
    _hills(canvas, box);
    _gallery(canvas, box);
    _trees(canvas, box);
    _floor(canvas, box);
    _tower(canvas);
    canvas.restore();
  }

  Color get _leaf => Color.lerp(p.far, p.shadow, p.isDark ? .42 : .34)!;

  void _sky(Canvas canvas, Rect box) {
    canvas.drawRect(
      box,
      Paint()
        ..shader = ui.Gradient.linear(
          box.topCenter,
          Offset(box.center.dx, 0),
          [
            Color.lerp(p.floor, p.far, p.isDark ? .35 : .85)!,
            Color.lerp(p.floor, p.far, p.isDark ? .75 : .42)!,
            Color.lerp(p.floor, p.far, p.isDark ? 1 : .22)!,
          ],
          const [0, .55, 1],
        ),
    );
    // وهج السماء خلف المنارة.
    const sun = Offset(16, -196);
    canvas.drawCircle(
      sun,
      170,
      Paint()
        ..shader = ui.Gradient.radial(sun, 170, [
          (p.isDark ? p.portalGlow : p.portal).withValues(
            alpha: p.isDark ? .20 : .85,
          ),
          (p.isDark ? p.portalGlow : p.portal).withValues(alpha: 0),
        ]),
    );
    if (p.isDark) {
      final random = math.Random(8);
      for (var i = 0; i < 34; i++) {
        canvas.drawCircle(
          Offset(
            box.left + random.nextDouble() * box.width,
            box.top + random.nextDouble() * (-box.top - 90),
          ),
          .5 + random.nextDouble() * .7,
          Paint()
            ..color = Colors.white.withValues(
              alpha: .18 + random.nextDouble() * .4,
            ),
        );
      }
    }
  }

  void _hills(Canvas canvas, Rect box) {
    final path = ui.Path()..moveTo(box.left, 0);
    for (var x = box.left; x <= box.right + 8; x += 8) {
      path.lineTo(x, -66 - 9 * math.sin(x / 61 + 1) - 5 * math.sin(x / 27));
    }
    path
      ..lineTo(box.right + 8, 0)
      ..close();
    canvas.drawPath(
      path,
      Paint()..color = Color.lerp(p.far, p.floor, p.isDark ? .30 : .38)!,
    );
  }

  static const _bay = 31.0, _wall = 47.0;

  /// الرواق المحيط بالصحن: عقود متتابعة فوقها سقف قرميد.
  void _gallery(Canvas canvas, Rect box) {
    final wall = Rect.fromLTRB(box.left, -_wall, box.right, 0);
    canvas.drawRect(
      wall,
      Paint()
        ..shader = ui.Gradient.linear(wall.topCenter, wall.bottomCenter, [
          p.near,
          Color.lerp(p.near, p.far, .22)!,
        ]),
    );
    final openings = ui.Path(), stones = ui.Path();
    final first = (box.left / _bay).floor();
    for (var i = first; i * _bay < box.right + _bay; i++) {
      final x = i * _bay + 9;
      openings.addPath(_Tower.horseshoe(x, 23, 11, 0), Offset.zero);
      const n = 13, close = .54;
      for (var k = 0; k < n; k += 2) {
        final a0 = math.pi - close + (math.pi + 2 * close) * k / n;
        const sweep = (math.pi + 2 * close) / n;
        final c = Offset(x, -23);
        stones
          ..arcTo(Rect.fromCircle(center: c, radius: 15), a0, sweep, true)
          ..arcTo(
            Rect.fromCircle(center: c, radius: 11),
            a0 + sweep,
            -sweep,
            false,
          )
          ..close();
      }
    }
    canvas.drawPath(
      stones,
      Paint()
        ..color = Color.lerp(
          p.stone,
          AndalusPalette.coral,
          p.isDark ? .22 : .3,
        )!,
    );
    canvas.drawPath(
      openings,
      Paint()
        ..shader = ui.Gradient.linear(const Offset(0, -34), Offset.zero, [
          Color.lerp(p.far, p.shadow, p.isDark ? .5 : .20)!,
          Color.lerp(p.far, p.floor, p.isDark ? .4 : .25)!,
        ]),
    );

    final roof = Rect.fromLTRB(box.left, -_wall - 13, box.right, -_wall + 1);
    final tile = Color.lerp(
      p.near,
      AndalusPalette.coral,
      p.isDark ? .30 : .38,
    )!;
    canvas.drawRect(
      roof.shift(const Offset(0, 3)),
      Paint()
        ..color = p.shadow.withValues(alpha: p.shadowOpacity * .6)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.4),
    );
    canvas.drawRect(roof, Paint()..color = tile);
    final ridges = ui.Path();
    for (var x = (box.left / 5.2).floor() * 5.2; x < box.right; x += 5.2) {
      ridges.addRRect(
        RRect.fromLTRBR(
          x,
          roof.top,
          x + 2.7,
          roof.bottom,
          const Radius.circular(1.3),
        ),
      );
    }
    canvas.drawPath(
      ridges,
      Paint()..color = Color.lerp(tile, p.near, p.isDark ? .22 : .42)!,
    );
  }

  void _trees(Canvas canvas, Rect box) {
    _cypress(canvas, -62, 128, 11);
    _cypress(canvas, 72, 148, 12.5);
    _cypress(canvas, 97, 96, 9.5);
    _cypress(canvas, box.right - 26, 104, 10);
    for (var x = 128.0; x < box.right - 44; x += 47) {
      _orange(canvas, x);
    }
  }

  void _cypress(Canvas canvas, double x, double height, double half) {
    ui.Path side(double sign, double inner) => ui.Path()
      ..moveTo(x, -height)
      ..cubicTo(
        x + sign * half * .62,
        -height * .93,
        x + sign * half * 1.12,
        -height * .52,
        x + sign * half * .92,
        -height * .16,
      )
      ..cubicTo(
        x + sign * half * .86,
        -8,
        x + sign * half * .5,
        -4,
        x + inner * .4,
        -4,
      )
      ..quadraticBezierTo(x + inner, -height * .4, x, -height)
      ..close();
    canvas.drawRect(
      Rect.fromLTRB(x - 1.3, -6, x + 1.3, 1),
      Paint()..color = Color.lerp(_leaf, p.shadow, .4)!,
    );
    canvas.drawPath(
      side(1, 0),
      Paint()..color = Color.lerp(_leaf, p.near, p.isDark ? .10 : .20)!,
    );
    // حد الظل منحنٍ فتستدير الشجرة.
    canvas.drawPath(side(-1, half * .3), Paint()..color = _leaf);
  }

  /// شجرة نارنج: تاج مستدير وثمر مرجاني.
  void _orange(Canvas canvas, double x) {
    canvas.drawRect(
      Rect.fromLTRB(x - 1.2, -12, x + 1.2, 1),
      Paint()..color = Color.lerp(_leaf, p.shadow, .4)!,
    );
    final crown = Rect.fromCenter(
      center: Offset(x, -20),
      width: 27,
      height: 23,
    );
    canvas.drawOval(
      crown,
      Paint()
        ..shader = ui.Gradient.radial(crown.center + const Offset(5, -6), 18, [
          Color.lerp(_leaf, p.near, p.isDark ? .16 : .34)!,
          _leaf,
        ]),
    );
    final fruit = Paint()
      ..color = AndalusPalette.coral.withValues(alpha: p.isDark ? .85 : 1);
    for (final o in const [
      Offset(-7, -19),
      Offset(-1, -26),
      Offset(6, -21),
      Offset(1, -15),
    ]) {
      canvas.drawCircle(Offset(x, 0) + o, 1.35, fruit);
    }
  }

  void _floor(Canvas canvas, Rect box) {
    final floor = Rect.fromLTRB(box.left, 0, box.right, box.bottom);
    if (floor.height <= 0) return;
    canvas.drawRect(
      floor,
      Paint()
        ..shader = ui.Gradient.linear(
          floor.topCenter,
          Offset(floor.center.dx, math.min(floor.bottom, 46)),
          [Color.lerp(p.floor, p.far, .30)!, p.floor],
        ),
    );
    canvas.drawOval(
      const Rect.fromLTRB(-58, -4, 66, 9),
      Paint()
        ..color = p.shadow.withValues(alpha: p.shadowOpacity)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
    );
  }

  // ---- المنارة ----

  Color get _lit => p.isDark
      ? Color.lerp(Color.lerp(p.near, p.far, .45)!, Colors.white, .24)!
      : p.near;
  Color get _shade => p.isDark
      ? Color.lerp(p.near, p.far, .34)!
      : Color.lerp(Color.lerp(p.near, p.far, .62)!, p.shadow, .10)!;

  void _tower(Canvas canvas) {
    // ظل المنارة على السماء خلفها، فتنفصل عنها بنعومة.
    final outline = ui.Path();
    for (final s in _Tower.storeys) {
      outline.addRect(Rect.fromLTRB(-s.half, -s.top, s.half, -s.bottom));
    }
    canvas.drawPath(
      outline.shift(const Offset(-5, 5)),
      Paint()
        ..color = p.shadow.withValues(alpha: p.shadowOpacity * .8)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9),
    );

    _crown(canvas);
    for (final s in _Tower.storeys.reversed) {
      _storey(canvas, s);
    }
    _block(canvas, 0, 10, 46);
    _openings(canvas);
  }

  /// كتلة ذات وجهين: مضيء إلى جهة العدّاد ومظلل خلفه.
  void _block(Canvas canvas, double bottom, double top, double half) {
    final corner = -half * .46;
    final face = Rect.fromLTRB(corner, -top, half, -bottom);
    canvas.drawRect(
      Rect.fromLTRB(-half, -top, corner + .3, -bottom),
      Paint()
        ..shader = ui.Gradient.linear(Offset(-half, 0), Offset(corner, 0), [
          Color.lerp(_shade, p.shadow, .10)!,
          _shade,
        ]),
    );
    canvas.drawRect(
      face,
      Paint()
        ..shader = ui.Gradient.linear(face.topRight, face.bottomLeft, [
          _lit,
          Color.lerp(_lit, p.far, p.isDark ? .10 : .16)!,
        ]),
    );
  }

  void _storey(Canvas canvas, _Storey s) {
    _block(canvas, s.bottom, s.top, s.half);
    final (long, short) = _Tower.quoins;
    canvas.save();
    canvas.clipRect(Rect.fromLTRB(-s.half, -s.top, s.half, -s.bottom));
    canvas.drawPath(
      long,
      Paint()
        ..color = p.isDark
            ? Color.lerp(_lit, p.near, .5)!
            : Color.lerp(p.stone, p.far, .34)!,
    );
    canvas.drawPath(short, Paint()..color = Color.lerp(p.stone, _lit, .4)!);
    // ظل الإفريز على ما تحته.
    canvas.drawRect(
      Rect.fromLTRB(-s.half, -s.top, s.half, -s.top + 9),
      Paint()
        ..shader =
            ui.Gradient.linear(Offset(0, -s.top), Offset(0, -s.top + 9), [
              p.shadow.withValues(alpha: p.shadowOpacity * .75),
              p.shadow.withValues(alpha: 0),
            ]),
    );
    canvas.restore();
    _merlons(canvas, s.top + s.cornice, s.half + 6);
    _block(canvas, s.top, s.top + s.cornice * .45, s.half + 3);
    _block(canvas, s.top + s.cornice * .45, s.top + s.cornice, s.half + 6);
    final edge = -s.top - s.cornice;
    canvas.drawLine(
      Offset(-(s.half + 6) * .46, edge + .4),
      Offset(s.half + 6, edge + .4),
      Paint()
        ..strokeWidth = .9
        ..color = Colors.white.withValues(alpha: p.isDark ? .28 : .95),
    );
  }

  /// شرفات مسنّنة كشرفات الجامع.
  void _merlons(Canvas canvas, double y, double half) {
    final width = half > 30 ? 7.6 : 5.4;
    final height = width * .86;
    void row(double from, double to, Color color) {
      final n = math.max(1, ((to - from) / width).round());
      final w = (to - from) / n;
      final path = ui.Path();
      for (var i = 0; i < n; i++) {
        final c = from + w * (i + .5);
        for (var step = 0; step < 3; step++) {
          final h = w * (.44 - step * .14);
          path.addRect(
            Rect.fromLTRB(
              c - h,
              -y - height * (step + 1) / 3,
              c + h,
              -y - height * step / 3 + .3,
            ),
          );
        }
      }
      canvas.drawPath(path, Paint()..color = color);
    }

    final corner = -half * .46;
    row(-half, corner, _shade);
    row(corner, half, Color.lerp(_lit, p.far, p.isDark ? .06 : .08)!);
  }

  void _crown(Canvas canvas) {
    canvas.drawPath(
      _Tower.dome,
      Paint()
        ..shader = ui.Gradient.linear(
          const Offset(-_Tower.domeRadius, 0),
          const Offset(_Tower.domeRadius, 0),
          [Color.lerp(_shade, p.shadow, .1)!, _lit],
          const [.12, .72],
        ),
    );
    final metal = p.isDark
        ? Color.lerp(_lit, Colors.white, .2)!
        : Color.lerp(p.far, p.shadow, .38)!;
    canvas.drawLine(
      const Offset(0, -_Tower.domeBase - 12),
      const Offset(0, -_Tower.tip),
      Paint()
        ..strokeWidth = 1.3
        ..strokeCap = StrokeCap.round
        ..color = metal,
    );
    for (final (y, r) in _Tower.apples) {
      canvas.drawCircle(Offset(0, -y), r, Paint()..color = metal);
    }
  }

  void _openings(Canvas canvas) {
    for (final (x, c, r, sill) in _Tower.side) {
      canvas.drawPath(
        _Tower.horseshoe(x, c, r, sill),
        Paint()..color = Color.lerp(_shade, p.shadow, .34)!,
      );
    }
    for (final (x, c, r, sill) in _Tower.front) {
      // طوق العقد ثم فتحته.
      canvas.drawPath(
        _Tower.horseshoe(x, c, r * 1.26 + .5, sill),
        Paint()
          ..color = p.isDark
              ? Color.lerp(_lit, p.near, .4)!
              : Color.lerp(p.stone, p.far, .28)!,
      );
      canvas.drawPath(
        _Tower.horseshoe(x, c, r, sill),
        Paint()
          ..shader = ui.Gradient.linear(Offset(0, -c - r), Offset(0, -sill), [
            Color.lerp(p.far, p.shadow, p.isDark ? .62 : .52)!,
            Color.lerp(p.far, p.shadow, p.isDark ? .40 : .24)!,
          ]),
      );
    }
  }

  @override
  bool shouldRepaint(_CourtyardPainter old) =>
      !identical(old.p, p) || old.frame != frame;
}

/// ما أضاء من المنارة حتى الآن، والمؤشر عند أعلاه.
class _LightPainter extends CustomPainter {
  const _LightPainter(this.p, this.frame, this.progress);
  final AndalusPalette p;
  final _Frame frame;
  final double progress;

  static const _coral = Color(0xffFF5C3C);

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    canvas.save();
    frame.enter(canvas, size);
    final level = progress.clamp(0.0, 1.0) * _Tower.tip;

    canvas.save();
    canvas.clipRect(Rect.fromLTRB(-90, -level, 90, 0));
    final (long, short) = _Tower.quoins;
    canvas.drawPath(
      long,
      Paint()
        ..color = AndalusPalette.coral.withValues(alpha: .45)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );
    canvas.drawPath(long, Paint()..color = _coral);
    canvas.drawPath(short, Paint()..color = AndalusPalette.coralStone);
    if (level > _Tower.domeBase) {
      canvas.drawPath(
        _Tower.dome,
        Paint()
          ..shader = ui.Gradient.linear(
            const Offset(-_Tower.domeRadius, 0),
            const Offset(_Tower.domeRadius, 0),
            const [Color(0xffD9432A), Color(0xffFF7A5C)],
          ),
      );
      canvas.drawLine(
        const Offset(0, -_Tower.domeBase - 12),
        const Offset(0, -_Tower.tip),
        Paint()
          ..strokeWidth = 1.3
          ..color = _coral,
      );
      for (final (y, r) in _Tower.apples) {
        canvas.drawCircle(Offset(0, -y), r, Paint()..color = _coral);
      }
    }
    // النوافذ التي بلغها الضوء.
    for (final (x, c, r, sill) in [..._Tower.front, ..._Tower.side]) {
      final path = _Tower.horseshoe(x, c, r, sill);
      canvas.drawPath(
        path,
        Paint()
          ..color = AndalusPalette.coral.withValues(alpha: .5)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3.5),
      );
      canvas.drawPath(
        path,
        Paint()
          ..shader = ui.Gradient.linear(Offset(0, -c - r), Offset(0, -sill), [
            const Color(0xffFFE9CF),
            const Color(0xffFFA77F),
          ]),
      );
    }
    canvas.restore();

    _marker(canvas, level);
    canvas.restore();
  }

  void _marker(Canvas canvas, double level) {
    var from = -_Tower.storeys.first.half * .46, to = 46.0;
    for (final s in _Tower.storeys) {
      if (level >= s.bottom) {
        from = s.corner;
        to = s.half;
      }
    }
    if (level > _Tower.domeBase) {
      from = -4;
      to = 4;
    }
    final marker = RRect.fromLTRBR(
      from - 4,
      -level - 1.9,
      to + 4,
      -level + 1.9,
      const Radius.circular(1.9),
    );
    canvas.drawRRect(
      marker.shift(const Offset(0, 1)),
      Paint()
        ..color = Colors.black.withValues(alpha: .35)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.4),
    );
    canvas.drawRRect(marker, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(_LightPainter old) =>
      old.progress != progress || !identical(old.p, p) || old.frame != frame;
}
