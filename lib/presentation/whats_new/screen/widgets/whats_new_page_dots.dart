part of '../../whats_new.dart';

/// موضع الصفحة الحالية بين الإصدارات؛ لا يظهر إلا مع أكثر من إصدار.
class WhatsNewPageDots extends StatelessWidget {
  const WhatsNewPageDots({
    super.key,
    required this.count,
    required this.current,
  });

  final int count;
  final int current;

  @override
  Widget build(BuildContext context) {
    final color = context.theme.colorScheme.surface;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < count; i++)
          AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOut,
            margin: const EdgeInsetsDirectional.only(end: 6),
            width: i == current ? 20 : 6,
            height: 6,
            decoration: BoxDecoration(
              color: i == current ? color : color.withValues(alpha: .35),
              borderRadius: BorderRadius.circular(3),
            ),
          ),
      ],
    );
  }
}
