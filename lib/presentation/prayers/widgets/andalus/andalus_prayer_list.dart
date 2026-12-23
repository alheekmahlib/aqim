part of '../../prayers.dart';

/// قائمة المواقيت في بطاقة واحدة: أيقونة في عقد، فالاسم والإقامة، فالوقت؛
/// والصف الجاري مرجاني.
class AndalusPrayerList extends StatelessWidget {
  const AndalusPrayerList({
    super.key,
    required this.prayers,
    required this.current,
    this.margin = EdgeInsets.zero,
    this.onTap,
  });
  final List<Map<String, dynamic>> prayers;
  final int current;
  final EdgeInsetsGeometry margin;
  final ValueChanged<int>? onTap;

  @override
  Widget build(BuildContext context) {
    final showIqama = AdhanController.instance.state.showIqamaTimes.value;
    return AndalusCard(
      margin: margin,
      padding: const EdgeInsets.all(8),
      child: Column(
        children: [
          for (final (i, prayer) in prayers.indexed)
            _row(context, i, prayer, showIqama),
        ],
      ),
    );
  }

  Widget _row(
    BuildContext context,
    int index,
    Map<String, dynamic> prayer,
    bool showIqama,
  ) {
    final p = AndalusPalette.of(context);
    final active = index == current;
    final ink = active ? AndalusPalette.onCoral : p.ink;
    final iqama = prayer['iqamaTime'];
    return Material(
      color: active ? AndalusPalette.coral : Colors.transparent,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap == null ? null : () => onTap!(index),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            children: [
              HorseshoeArch(
                width: 34,
                height: 38,
                fill: active ? AndalusPalette.onCoral : p.stone,
                alignment: const Alignment(0, .1),
                child: Icon(
                  prayer['icon'] as IconData? ?? Icons.access_time,
                  size: 19,
                  color: active ? AndalusPalette.coral : p.accent,
                ),
              ),
              const Gap(14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${prayer['title'] ?? ''}'.tr,
                      style: andalusText(context, 16, bold: true, color: ink),
                    ),
                    if (showIqama && iqama != null)
                      ReactiveNumberText(
                        text: '${'iqama'.tr} $iqama',
                        style: andalusText(
                          context,
                          14,
                          color: active ? ink : p.muted,
                        ),
                      ),
                  ],
                ),
              ),
              const Gap(8),
              ReactiveNumberText(
                text: '${prayer['time'] ?? ''}',
                style: andalusText(context, 18, bold: true, color: ink),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
