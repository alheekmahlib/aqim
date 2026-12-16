part of '../../whats_new.dart';

/// ملاحظة واحدة يتقدمها نجم ثماني (۞) مرسوم لا محرف: خط cairo لا يحوي ۞
/// فيظهر بخط احتياطي يختلف من جهاز لآخر.
class WhatsNewNoteRow extends StatelessWidget {
  const WhatsNewNoteRow({super.key, required this.text});

  final String text;

  static const double _fontSize = 15.5;
  static const double _lineHeight = 1.65;
  static const double _markerSize = 12;

  @override
  Widget build(BuildContext context) {
    // يتوسط النجم السطر الأول من النص.
    const markerTop = (_fontSize * _lineHeight - _markerSize) / 2;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: markerTop),
            child: CustomPaint(
              size: const Size.square(_markerSize),
              painter: _EightPointStarPainter(
                color: context.theme.colorScheme.surface,
              ),
            ),
          ),
          const Gap(14),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontFamily: AppFonts.current,
                fontSize: _fontSize,
                fontWeight: FontWeight.w500,
                height: _lineHeight,
                color: context.theme.canvasColor.withValues(alpha: .92),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// مربعان متراكبان بزاوية 45°: النجمة الثمانية التي يُرسم بها ۞.
class _EightPointStarPainter extends CustomPainter {
  const _EightPointStarPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final half = size.shortestSide / 2 * 0.71;
    final paint = Paint()..color = color;
    final square = Rect.fromCenter(
      center: Offset.zero,
      width: half * 2,
      height: half * 2,
    );
    canvas
      ..save()
      ..translate(center.dx, center.dy)
      ..drawRect(square, paint)
      ..rotate(0.7853981633974483)
      ..drawRect(square, paint)
      ..restore();
  }

  @override
  bool shouldRepaint(_EightPointStarPainter old) => old.color != color;
}
