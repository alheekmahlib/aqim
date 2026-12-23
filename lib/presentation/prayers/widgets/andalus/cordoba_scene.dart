import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '/core/utils/helpers/andalus_tokens.dart';

/// موضع المشهد في مساحته: [horizon] ارتفاع خط الأفق، و[scale] مقاس التصميم
/// (١ = عرض ٣٩٠ نقطة).
@immutable
class CordobaView {
  const CordobaView({required this.horizon, required this.scale});
  final double horizon, scale;

  @override
  bool operator ==(Object other) =>
      other is CordobaView && other.horizon == horizon && other.scale == scale;

  @override
  int get hashCode => Object.hash(horizon, scale);
}

/// أشكال البائكة بوحدة «المسافة بين عمودين»، تُبنى مرة واحدة. نقطة الأصل عند
/// قاعدة العقد الأوسط، والمحور الرأسي إلى أعلى.
class _Arcade {
  _Arcade._();

  /// العقد السفلي (نعل الفرس): مركزه ونصف قطره وعرض حجارته وانغلاقه.
  static const c1 = 1.50, r1 = .40, t1 = .145, close = .40;

  /// العقد العلوي وأعلى الجدار.
  static const c2 = 2.08, r2 = .40, top = 12.0;

  /// حلقة التقدّم على العقد الأمامي.
  static const ring0 = r1 + .004, ring1 = r1 + .094;
  static const stones = 31;

  /// لا يتجاوز العقد منتصف العمود المجاور.
  static double cap(double a, double r) =>
      math.min(r, .5 / math.max(.001, math.cos(a).abs()));

  static double stoneAngle(double k) =>
      -close + (math.pi + 2 * close) * k / stones;

  static final Map<int, _ArcadePaths> _cache = {};

  /// [reach] عدد العقود على كل جانب.
  static _ArcadePaths of(int reach) =>
      _cache.putIfAbsent(reach, () => _ArcadePaths(reach));
}

class _ArcadePaths {
  _ArcadePaths(int reach) {
    const c = _Arcade.close;
    List<Offset> arc(
      double cy,
      double r,
      double from,
      double to,
      int n, {
      bool capped = false,
    }) => [
      for (var i = 0; i <= n; i++)
        () {
          final a = from + (to - from) * i / n;
          final q = capped ? _Arcade.cap(a, r) : r;
          return Offset(math.cos(a) * q, cy + math.sin(a) * q);
        }(),
    ];

    final lower = [
      ...arc(_Arcade.c1, _Arcade.r1, -c, math.pi + c, 44),
      ...arc(
        _Arcade.c1,
        _Arcade.r1 + _Arcade.t1,
        math.pi + c,
        -c,
        44,
        capped: true,
      ),
    ];
    final upper = [
      const Offset(.502, _Arcade.top),
      const Offset(.502, _Arcade.c2),
      ...arc(_Arcade.c2, _Arcade.r2, 0, math.pi, 36),
      const Offset(-.502, _Arcade.c2),
      const Offset(-.502, _Arcade.top),
    ];
    // جدار مصمت فوق العقد الأمامي بدل عقده العلوي.
    final solid = [
      const Offset(.502, _Arcade.top),
      const Offset(.502, _Arcade.c1),
      ...arc(_Arcade.c1, _Arcade.r1 + .06, 0, math.pi, 44, capped: true),
      const Offset(-.502, _Arcade.c1),
      const Offset(-.502, _Arcade.top),
    ];
    // عمود نحيل ينفرج بسلاسة إلى العقد.
    final spring = _Arcade.c1 - _Arcade.r1 * math.sin(c);
    final spread = .5 - _Arcade.r1 * math.cos(c);
    const w = .048;
    final side = <Offset>[
      const Offset(w * 1.5, 0),
      const Offset(w * 1.5, .018),
      const Offset(w, .03),
      const Offset(w, 1.05),
      for (var i = 1; i <= 10; i++)
        Offset(
          w + (spread - w) * (i / 10) * (i / 10) * (3 - 2 * i / 10) * .96,
          1.05 + (spring - 1.05) * i / 10,
        ),
      Offset(spread, spring),
      Offset(.10, spring + .05),
      const Offset(.10, _Arcade.c2 + .01),
    ];
    final column = [
      for (final p in side) Offset(.5 + p.dx, p.dy),
      for (final p in side.reversed) Offset(.5 - p.dx, p.dy),
    ];

    for (var b = -reach - 1; b <= reach; b++) {
      _add(arcade, lower, b);
      _add(arcade, upper, b);
      _add(arcade, column, b);
      _add(front, lower, b);
      _add(front, solid, b);
      _add(front, column, b);
    }
    for (var b = -reach; b <= reach; b++) {
      _stones(arcadeStones, b, _Arcade.c1, _Arcade.r1, _Arcade.t1, c, 21);
      _stones(arcadeStones, b, _Arcade.c2, _Arcade.r2, .15, 0, 17);
      _stones(
        frontStones,
        b,
        _Arcade.c1,
        _Arcade.ring0,
        _Arcade.ring1 - _Arcade.ring0,
        c,
        _Arcade.stones,
      );
      rims.addArc(
        Rect.fromCircle(
          center: Offset(b.toDouble(), _Arcade.c1),
          radius: _Arcade.r1,
        ),
        -c,
        math.pi + 2 * c,
      );
    }
  }

  final ui.Path arcade = ui.Path();
  final ui.Path front = ui.Path();
  final ui.Path arcadeStones = ui.Path();
  final ui.Path frontStones = ui.Path();
  final ui.Path rims = ui.Path();

  /// كل الأشكال بدوران واحد كي يتحد تداخلها في التعبئة ولا يُفرَّغ.
  static void _add(ui.Path path, List<Offset> points, int bay) {
    var area = 0.0;
    for (var i = 0; i < points.length; i++) {
      final a = points[i], b = points[(i + 1) % points.length];
      area += a.dx * b.dy - b.dx * a.dy;
    }
    final shift = Offset(bay.toDouble(), 0);
    path.addPolygon([
      for (final p in area < 0 ? points.reversed : points) p + shift,
    ], true);
  }

  /// حجر بعد حجر على امتداد العقد.
  static void _stones(
    ui.Path path,
    int bay,
    double cy,
    double r0,
    double width,
    double phase,
    int n,
  ) {
    for (var k = 0; k < n; k += 2) {
      final a0 = -phase + (math.pi + 2 * phase) * k / n;
      final a1 = -phase + (math.pi + 2 * phase) * (k + 1) / n;
      _wedge(path, bay.toDouble(), cy, r0, r0 + width, a0, a1);
    }
  }

  static void _wedge(
    ui.Path path,
    double cx,
    double cy,
    double r0,
    double r1,
    double a0,
    double a1,
  ) {
    final n = math.max(4, ((a1 - a0) * 22).ceil());
    path.addPolygon([
      for (var j = 0; j <= n; j++)
        () {
          final a = a0 + (a1 - a0) * j / n;
          return Offset(cx + math.cos(a) * r0, cy + math.sin(a) * r0);
        }(),
      for (var j = n; j >= 0; j--)
        () {
          final a = a0 + (a1 - a0) * j / n;
          final r = _Arcade.cap(a, r1);
          return Offset(cx + math.cos(a) * r, cy + math.sin(a) * r);
        }(),
    ], true);
  }
}

/// يرسم المشهد كاملًا: بوائك متتابعة بمنظور ذي نقطة واحدة، وأرض تعكسها، وعقد
/// أمامي حجارته شريط تقدّم. رسم بحت بلا أي حالة.
class CordobaRenderer {
  const CordobaRenderer({
    required this.palette,
    required this.view,
    this.progress,
    this.camera = 0,
    this.mirrored = false,
  });
  final AndalusPalette palette;
  final CordobaView view;

  /// ما مضى من الفترة (٠–١)، أو null فلا شريط على العقد.
  final double? progress;

  /// إزاحة الناظر أفقيًا بوحدة البائكة.
  final double camera;

  /// يبدأ التقدّم من اليسار في اللغات اليسارية.
  final bool mirrored;

  static const double _eye = .78, _z0 = 1.55, _focal = 434;
  static const int _layers = 6;
  static const double _zEnd = _z0 + _layers - .35;

  /// بكسلات وحدة البائكة عند العقد الأمامي، لتحويل السحب إلى حركة.
  static double frontUnit(double scale) => _focal * scale / _z0;

  double get _f => _focal * view.scale;

  double _depth(double z) => ((z - _z0) / (_zEnd - _z0 - .4)).clamp(0.0, 1.0);

  Color _tone(Color c, double z) =>
      Color.lerp(c, palette.far, math.pow(_depth(z), .72).toDouble())!;

  void paint(Canvas canvas, Size size) {
    paintScene(canvas, size);
    paintProgress(canvas, size);
  }

  void _enter(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    if (mirrored) {
      canvas.translate(size.width, 0);
      canvas.scale(-1, 1);
    }
  }

  /// شريط التقدّم وحده، وهو فوق كل ما في المشهد: خفيف فيُرسم كل إطار.
  void paintProgress(Canvas canvas, Size size) {
    if (progress == null) return;
    _enter(canvas, size);
    _at(canvas, size, _z0, 1, () => _progress(canvas, _f / _z0));
    canvas.restore();
  }

  /// كل ما عدا شريط التقدّم. ثقيل: ظلال وانعكاس وطبقات.
  void paintScene(Canvas canvas, Size size) {
    _enter(canvas, size);
    final p = palette;
    final floorY = view.horizon + _eye * _f / _zEnd;
    final floor = Rect.fromLTRB(0, floorY, size.width, size.height);
    canvas.drawRect(Offset.zero & size, Paint()..color = p.far);

    // الانعكاس، ثم لمعة الأرض فوقه، ثم المشهد نفسه.
    if (!floor.isEmpty && floor.height > 0) {
      canvas.save();
      canvas.clipRect(floor);
      _side(canvas, size, reflection: true);
      canvas.drawRect(
        floor,
        Paint()
          ..shader = ui.Gradient.linear(
            floor.topLeft,
            floor.bottomLeft,
            [
              Color.lerp(p.floor, p.far, .75)!.withValues(alpha: .55),
              Color.lerp(p.floor, p.far, .16)!.withValues(alpha: .80),
              p.floor.withValues(alpha: .95),
              p.floor,
            ],
            const [0, .13, .32, 1],
          ),
      );
      canvas.restore();
    }
    _side(canvas, size, reflection: false);
    canvas.restore();
  }

  /// يرسم [draw] بوحدات البائكة على عمق [z].
  void _at(Canvas canvas, Size size, double z, double m, VoidCallback draw) {
    final s = _f / z;
    canvas.save();
    canvas.translate(size.width / 2 - camera * s, view.horizon + _eye * s);
    canvas.scale(s, -m * s);
    draw();
    canvas.restore();
  }

  void _side(Canvas canvas, Size size, {required bool reflection}) {
    final p = palette;
    final m = reflection ? -1.0 : 1.0;
    _portal(canvas, size, m);

    for (var i = _layers - 1; i >= 0; i--) {
      final z = _z0 + i;
      final s = _f / z;
      final front = progress != null && i == 0;
      final reach = (size.width / 2 / s + camera.abs() + .5).ceil();
      final paths = _Arcade.of(reach);
      final shape = front ? paths.front : paths.arcade;
      final near = _tone(p.near, z);
      final edge = Color.lerp(near, p.shadow, .20 * (1 - _depth(z) * .6))!;

      if (!reflection) {
        // الظل ثم السماكة: نسخ متدرجة من الخلف إلى الأمام.
        _at(canvas, size, z + .09, m, () {
          canvas.drawPath(
            shape.shift(Offset(-p.light * .09, -.05)),
            Paint()
              ..color = p.shadow.withValues(alpha: p.shadowOpacity)
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, .085),
          );
          canvas.drawPath(shape, Paint()..color = edge);
        });
        final copies = s > 90 ? 7 : 3;
        for (var j = copies - 1; j > 0; j--) {
          _at(canvas, size, z + .09 * j / copies, m, () {
            canvas.drawPath(
              shape,
              Paint()..color = Color.lerp(edge, near, .35 * (1 - j / copies))!,
            );
          });
        }
      }

      _at(canvas, size, z, m, () {
        canvas.drawPath(
          shape,
          Paint()
            ..shader = ui.Gradient.linear(
              const Offset(0, 2.4),
              Offset.zero,
              [
                Color.lerp(near, p.shadow, .05)!,
                near,
                Color.lerp(near, p.far, .12)!,
              ],
              const [0, .45, 1],
            ),
        );
        canvas.drawPath(
          front ? paths.frontStones : paths.arcadeStones,
          Paint()..color = _tone(p.stone, z),
        );
        if (!reflection && s > 40) {
          canvas.drawPath(
            paths.rims,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = math.max(.6 / s, .006)
              ..color = Colors.white.withValues(
                alpha: p.rim * (1 - _depth(z) * .6),
              ),
          );
        }
      });
    }
  }

  /// البوابة المضيئة في اتجاه القبلة.
  void _portal(Canvas canvas, Size size, double m) {
    final p = palette;
    _at(canvas, size, _zEnd, m, () {
      canvas.drawRect(
        const Rect.fromLTRB(-60, 0, 60, 60),
        Paint()
          ..shader = ui.Gradient.radial(
            const Offset(0, 1.05),
            3,
            [
              p.portal.withValues(alpha: .95),
              p.portalGlow.withValues(alpha: .55),
              p.portalGlow.withValues(alpha: 0),
            ],
            const [0, .3, 1],
          ),
      );
      canvas.drawPath(
        ui.Path()
          ..addArc(
            Rect.fromCircle(center: const Offset(0, 1.18), radius: .483),
            -.42,
            math.pi + .84,
          )
          ..lineTo(-.36, 0)
          ..lineTo(.36, 0)
          ..close(),
        Paint()..color = p.portal,
      );
    });
  }

  void _progress(Canvas canvas, double s) {
    final done = progress!.clamp(0.0, 1.0) * _Arcade.stones;
    final end = _Arcade.stoneAngle(done);
    if (done > 0) {
      final band = ui.Path();
      _ArcadePaths._wedge(
        band,
        0,
        _Arcade.c1,
        _Arcade.ring0,
        _Arcade.ring1,
        _Arcade.stoneAngle(0),
        end,
      );
      canvas.drawPath(
        band,
        Paint()
          ..color = AndalusPalette.coral.withValues(alpha: .45)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, 7 / s),
      );
      canvas.drawPath(band, Paint()..color = const Color(0xffFF5C3C));
      final light = ui.Path();
      for (var k = 1; k < done; k += 2) {
        _ArcadePaths._wedge(
          light,
          0,
          _Arcade.c1,
          _Arcade.ring0,
          _Arcade.ring1,
          _Arcade.stoneAngle(k.toDouble()),
          _Arcade.stoneAngle(math.min(done, k + 1.0)),
        );
      }
      canvas.drawPath(light, Paint()..color = Colors.white);
    }

    // المؤشر عند «الآن».
    const middle = (_Arcade.ring0 + _Arcade.ring1) / 2;
    canvas.save();
    canvas.translate(
      math.cos(end) * middle,
      _Arcade.c1 + math.sin(end) * middle,
    );
    canvas.rotate(end);
    final marker = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset.zero,
        width: _Arcade.ring1 - _Arcade.ring0 + 12 * view.scale / s,
        height: 7 * view.scale / s,
      ),
      Radius.circular(3.5 * view.scale / s),
    );
    canvas.drawRRect(
      marker,
      Paint()
        ..color = Colors.black.withValues(alpha: .35)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 4 / s),
    );
    canvas.drawRRect(marker, Paint()..color = Colors.white);
    canvas.restore();
  }

  /// ما يغيّر المشهد نفسه؛ مقدار التقدّم ليس منه.
  Object get _sceneKey => (palette, view, progress != null, camera, mirrored);
}

/// المشهد المتحرّك: السحب الأفقي يحرّك زاوية النظر ثم تعود، والتقدّم ينتقل
/// بنعومة. وما لم تتحرك الزاوية يُرسم المشهد مرة واحدة ويُعاد عرضه، ويتحرك
/// شريط التقدّم فوقه، فلا يثقل التمرير.
class CordobaScene extends StatefulWidget {
  const CordobaScene({
    super.key,
    required this.palette,
    required this.view,
    this.progress,
    this.settled = true,
    this.interactive = true,
    this.semanticLabel,
  });
  final AndalusPalette palette;
  final CordobaView view;
  final double? progress;

  /// هل ثبتت الألوان؟ أثناء انتقالها يُرسم كل إطار مباشرة.
  final bool settled;
  final bool interactive;
  final String? semanticLabel;

  @override
  State<CordobaScene> createState() => _CordobaSceneState();
}

class _CordobaSceneState extends State<CordobaScene>
    with TickerProviderStateMixin {
  static const _maxCamera = .34;
  late final AnimationController _camera = AnimationController(
    vsync: this,
    lowerBound: -_maxCamera,
    upperBound: _maxCamera,
    value: 0,
  );
  late final AnimationController _fill = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );
  late Tween<double> _progress;
  final _StillImage _cache = _StillImage();
  late final AppLifecycleListener _lifecycle;
  bool _dragging = false;

  @override
  void initState() {
    super.initState();
    _progress = Tween(begin: 0, end: widget.progress ?? 0);
    // قد تضيع الصورة المحفوظة مع سياق الرسم حين يكون التطبيق في الخلفية.
    _lifecycle = AppLifecycleListener(
      onResume: () {
        _cache.clear();
        if (mounted) setState(() {});
      },
    );
  }

  bool get _reduceMotion =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_fill.isDismissed) _runFill();
  }

  @override
  void didUpdateWidget(CordobaScene old) {
    super.didUpdateWidget(old);
    if (old.progress != widget.progress) {
      _progress = Tween(
        begin: _currentProgress(old.progress),
        end: widget.progress ?? 0,
      );
      _fill.value = 0;
      _runFill();
    }
  }

  void _runFill() {
    // المعاينات ساكنة: قد تكون مؤقتات الحركة موقوفة في موضعها.
    if (_reduceMotion || widget.progress == null || !widget.interactive) {
      _fill.value = 1;
    } else {
      _fill.forward();
    }
  }

  double _currentProgress(double? target) =>
      target == null ? 0 : _progress.transform(_eased);

  double get _eased => Curves.easeOutCubic.transform(_fill.value);

  void _release() {
    _dragging = false;
    if (_reduceMotion) {
      _camera.value = 0;
    } else {
      _camera.animateTo(
        0,
        duration: const Duration(milliseconds: 700),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _camera.dispose();
    _fill.dispose();
    _cache.clear();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mirrored = Directionality.of(context) == TextDirection.ltr;
    final ratio = MediaQuery.devicePixelRatioOf(context);
    final scene = RepaintBoundary(
      child: AnimatedBuilder(
        animation: Listenable.merge([_camera, _fill]),
        builder: (context, _) => CustomPaint(
          size: Size.infinite,
          painter: _ScenePainter(
            CordobaRenderer(
              palette: widget.palette,
              view: widget.view,
              progress: widget.progress == null
                  ? null
                  : _progress.transform(_eased),
              camera: _camera.value,
              mirrored: mirrored,
            ),
            _cache,
            ratio,
            still:
                widget.settled &&
                !_dragging &&
                !_camera.isAnimating,
          ),
        ),
      ),
    );
    return Semantics(
      label: widget.semanticLabel,
      image: widget.semanticLabel != null,
      child: !widget.interactive
          ? scene
          : GestureDetector(
              behavior: HitTestBehavior.opaque,
              onHorizontalDragStart: (_) => _dragging = true,
              onHorizontalDragUpdate: (d) {
                final sign = mirrored ? 1 : -1;
                _camera.value +=
                    sign *
                    d.delta.dx /
                    CordobaRenderer.frontUnit(widget.view.scale);
              },
              onHorizontalDragEnd: (_) => _release(),
              onHorizontalDragCancel: _release,
              child: scene,
            ),
    );
  }
}

/// رسم ثقيل ساكن يُنفَّذ مرة ويُعرض صورةً ما بقي [scene] كما هو، فلا يُعاد في كل
/// إطار تمرير.
class StillScenePaint extends StatefulWidget {
  const StillScenePaint({
    super.key,
    required this.scene,
    required this.paint,
    this.settled = true,
  });

  /// كل ما يغيّر الرسم.
  final Object scene;
  final void Function(Canvas canvas, Size size) paint;

  /// أثناء انتقال الألوان يُرسم كل إطار مباشرة.
  final bool settled;

  @override
  State<StillScenePaint> createState() => _StillScenePaintState();
}

class _StillScenePaintState extends State<StillScenePaint> {
  final _StillImage _cache = _StillImage();
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onResume: () {
        _cache.clear();
        if (mounted) setState(() {});
      },
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _cache.clear();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      size: Size.infinite,
      painter: _StillPainter(
        widget.scene,
        widget.paint,
        _cache,
        MediaQuery.devicePixelRatioOf(context),
        still: widget.settled,
      ),
    ),
  );
}

class _StillPainter extends CustomPainter {
  _StillPainter(
    this.scene,
    this.draw,
    this.cache,
    this.ratio, {
    required this.still,
  });
  final Object scene;
  final void Function(Canvas canvas, Size size) draw;
  final _StillImage cache;
  final double ratio;
  final bool still;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    if (!still) return draw(canvas, size);
    cache.paint(canvas, scene, size, ratio, draw);
  }

  @override
  bool shouldRepaint(_StillPainter old) =>
      old.still != still ||
      old.scene != scene ||
      old.ratio != ratio ||
      cache._image == null;
}

/// صورة واحدة لآخر مشهد ساكن.
class _StillImage {
  ui.Image? _image;
  Object? _key;

  void paint(
    Canvas canvas,
    Object scene,
    Size size,
    double ratio,
    void Function(Canvas canvas, Size size) draw,
  ) {
    final image = _obtain(scene, size, ratio, draw);
    canvas.drawImageRect(
      image,
      Offset.zero & Size(image.width.toDouble(), image.height.toDouble()),
      Offset.zero & Size(image.width / ratio, image.height / ratio),
      Paint()..filterQuality = FilterQuality.low,
    );
  }

  ui.Image _obtain(
    Object scene,
    Size size,
    double ratio,
    void Function(Canvas canvas, Size size) draw,
  ) {
    final key = (scene, size, ratio);
    final cached = _image;
    if (cached != null && _key == key) return cached;
    final recorder = ui.PictureRecorder();
    draw(Canvas(recorder)..scale(ratio), size);
    final picture = recorder.endRecording();
    final image = picture.toImageSync(
      (size.width * ratio).ceil(),
      (size.height * ratio).ceil(),
    );
    picture.dispose();
    clear();
    _key = key;
    return _image = image;
  }

  void clear() {
    _image?.dispose();
    _image = null;
    _key = null;
  }
}

class _ScenePainter extends CustomPainter {
  _ScenePainter(this.renderer, this.cache, this.ratio, {required this.still});
  final CordobaRenderer renderer;
  final _StillImage cache;
  final double ratio;
  final bool still;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    if (!still) return renderer.paint(canvas, size);
    cache.paint(canvas, renderer._sceneKey, size, ratio, renderer.paintScene);
    renderer.paintProgress(canvas, size);
  }

  @override
  bool shouldRepaint(_ScenePainter old) =>
      old.still != still ||
      old.renderer._sceneKey != renderer._sceneKey ||
      old.renderer.progress != renderer.progress ||
      old.ratio != ratio ||
      cache._image == null;
}
