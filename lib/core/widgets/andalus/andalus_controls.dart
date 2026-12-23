part of 'andalus_ui.dart';

/// سطوح الثيم الأندلسي للصفحات المشتركة بين الثيمات: بغيره تعود القيمة
/// المعتادة كما هي، فلا يتغير شكل الثيمات الأخرى.
extension AndalusSurfaces on BuildContext {
  bool get isAndalus => andalusTokens != null;

  /// خلفية بطاقة أو صف كانت لون الثيم بشفافية [alpha].
  Color panelColor(double alpha) => isAndalus
      ? AndalusPalette.of(this).card
      : Theme.of(this).colorScheme.surface.withValues(alpha: alpha);

  /// إطار أو فاصل كان لون الثيم بشفافية [alpha].
  Color panelLine(double alpha) => isAndalus
      ? AndalusPalette.of(this).track
      : Theme.of(this).colorScheme.surface.withValues(alpha: alpha);

  double panelRadius(double classic) =>
      isAndalus ? math.max(classic, 18) : classic;

  /// أيقونة أو نص مميّز كان بلون الثيم الأساسي، وهو في الأندلسي لون الشريط
  /// الداكن فلا يُقرأ فوق البطاقات الداكنة.
  Color get panelAccent => isAndalus
      ? AndalusPalette.of(this).accent
      : Theme.of(this).colorScheme.primary;

  /// لون التمييز فوق شاشة البداية الداكنة.
  Color get splashAccent =>
      isAndalus ? AndalusPalette.coral : Theme.of(this).colorScheme.surface;

  /// عناوين المجموعات مائلة في الثيمات المعتادة، والمائل يشوّه الخط العربي.
  FontStyle get panelSlant => isAndalus ? FontStyle.normal : FontStyle.italic;
}

/// زر دائري فوق أرضية الصفحة: رجوع، إغلاق، تخصيص.
class AndalusRoundButton extends StatelessWidget {
  const AndalusRoundButton({
    super.key,
    this.icon,
    this.child,
    required this.onPressed,
    this.label,
    this.size = 44,
    this.color,
  }) : assert(icon != null || child != null);
  final IconData? icon;
  final Widget? child;
  final VoidCallback onPressed;
  final String? label;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final p = AndalusPalette.of(context);
    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: color ?? p.card,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          child: SizedBox.square(
            dimension: size,
            child: Center(
              child: child ?? Icon(icon, size: size * .48, color: p.ink),
            ),
          ),
        ),
      ),
    );
  }
}

/// ترويسة كل صفحة: عنوانها في بداية السطر، وزر الرجوع قبله إن وُجد.
class AndalusPageHeader extends StatelessWidget {
  const AndalusPageHeader({
    super.key,
    required this.title,
    this.onBack,
    this.trailing,
  });
  final String title;
  final VoidCallback? onBack;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: Row(
        children: [
          if (onBack != null) ...[
            AndalusRoundButton(
              icon: Icons.arrow_back_ios_new_rounded,
              label: MaterialLocalizations.of(context).backButtonTooltip,
              onPressed: onBack!,
            ),
            const Gap(12),
          ],
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: andalusText(context, 26, bold: true),
              ),
            ),
          ),
          if (trailing != null) ...[const Gap(12), trailing!],
        ],
      ),
    ),
  );
}

/// إطار النوافذ السفلية: مقبض وعنوان في بداية السطر، ورجوع في الصفحات الفرعية.
class AndalusSheetFrame extends StatelessWidget {
  const AndalusSheetFrame({
    super.key,
    required this.child,
    this.title,
    this.titleChild,
    this.onBack,
  });
  final Widget child;
  final String? title;
  final Widget? titleChild;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final p = AndalusPalette.of(context);
    return Material(
      color: p.floor,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Gap(10),
          Container(
            width: 44,
            height: 5,
            decoration: BoxDecoration(
              color: p.muted.withValues(alpha: .4),
              borderRadius: BorderRadius.circular(3),
            ),
          ),
          if (titleChild != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
              child: titleChild,
            )
          else if (title != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
              child: Row(
                children: [
                  if (onBack != null) ...[
                    AndalusRoundButton(
                      icon: Icons.arrow_back_ios_new_rounded,
                      label: MaterialLocalizations.of(
                        context,
                      ).backButtonTooltip,
                      onPressed: onBack!,
                    ),
                    const Gap(12),
                  ] else
                    const Gap(4),
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(
                        title!,
                        style: andalusText(context, 22, bold: true),
                      ),
                    ),
                  ),
                ],
              ),
            )
          else
            const Gap(12),
          Flexible(child: child),
          Gap(16 + MediaQuery.paddingOf(context).bottom),
        ],
      ),
    );
  }
}

/// عنوان مجموعة داخل صفحة أو نافذة، في بداية السطر.
class AndalusSectionTitle extends StatelessWidget {
  const AndalusSectionTitle(this.title, {super.key});
  final String title;

  @override
  Widget build(BuildContext context) => Align(
    alignment: AlignmentDirectional.centerStart,
    child: Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(4, 14, 4, 8),
      child: Semantics(
        header: true,
        child: Text(title, style: andalusText(context, 16, bold: true)),
      ),
    ),
  );
}

/// أيقونة داخل عقد نعل الفرس: علامة الصفوف في الصفحات.
class AndalusArchIcon extends StatelessWidget {
  const AndalusArchIcon({
    super.key,
    this.icon,
    this.child,
    this.selected = false,
    this.size = 44,
  }) : assert(icon != null || child != null);
  final IconData? icon;
  final Widget? child;
  final bool selected;
  final double size;

  @override
  Widget build(BuildContext context) {
    final p = AndalusPalette.of(context);
    return HorseshoeArch(
      width: size * .9,
      height: size,
      fill: selected ? AndalusPalette.coral : p.stone,
      alignment: const Alignment(0, .1),
      child:
          child ??
          Icon(
            icon,
            size: size * .5,
            color: selected ? AndalusPalette.onCoral : p.accent,
          ),
    );
  }
}

/// صف قائمة: أيقونة في عقد، فعنوان ووصف، فجانبي أو سهم.
class AndalusRow extends StatelessWidget {
  const AndalusRow({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.onTap,
    this.margin = const EdgeInsets.only(bottom: 10),
    this.chevron = true,
    this.selected = false,
    this.color,
  });
  final String title;
  final String? subtitle;
  final Widget? leading, trailing;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry margin;
  final bool chevron;

  /// المختار مرجاني كله.
  final bool selected;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final p = AndalusPalette.of(context);
    final ink = selected ? AndalusPalette.onCoral : p.ink;
    return Semantics(
      button: onTap != null,
      selected: selected ? true : null,
      child: AndalusCard(
        margin: margin,
        color: selected ? AndalusPalette.coral : color,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        onTap: onTap,
        child: Row(
          children: [
            if (leading != null) ...[leading!, const Gap(14)],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: andalusText(context, 16, bold: true, color: ink),
                  ),
                  if (subtitle != null)
                    Text(
                      subtitle!,
                      style: andalusText(
                        context,
                        14,
                        color: selected ? ink : p.muted,
                      ),
                    ),
                ],
              ),
            ),
            if (trailing != null)
              Padding(
                padding: const EdgeInsetsDirectional.only(start: 12),
                child: trailing,
              )
            else if (onTap != null && chevron)
              Icon(
                Icons.chevron_right_rounded,
                textDirection: Directionality.of(context),
                color: selected ? ink : p.muted,
              ),
          ],
        ),
      ),
    );
  }
}

/// اختيار واحد من عدة خيارات متجاورة، والمختار مرجاني.
class AndalusSegments<T> extends StatelessWidget {
  const AndalusSegments({
    super.key,
    required this.values,
    required this.selected,
    required this.label,
    required this.onChanged,
    this.icon,
  });
  final List<T> values;
  final T selected;
  final String Function(T) label;
  final IconData Function(T)? icon;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = AndalusPalette.of(context);
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: p.track,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        children: [
          for (final value in values)
            Expanded(
              child: Semantics(
                button: true,
                selected: value == selected,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onChanged(value),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    height: 44,
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    decoration: BoxDecoration(
                      color: value == selected
                          ? AndalusPalette.coral
                          : AndalusPalette.coral.withValues(alpha: 0),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (icon != null) ...[
                            Icon(
                              icon!(value),
                              size: 20,
                              color: value == selected
                                  ? AndalusPalette.onCoral
                                  : p.ink,
                            ),
                            const Gap(6),
                          ],
                          Text(
                            label(value),
                            style: andalusText(
                              context,
                              14,
                              bold: true,
                              color: value == selected
                                  ? AndalusPalette.onCoral
                                  : p.ink,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// زر أساسي مرجاني، أو ثانوي بلون البطاقة.
class AndalusButton extends StatelessWidget {
  const AndalusButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.secondary = false,
    this.expand = false,
  });
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool secondary, expand;

  @override
  Widget build(BuildContext context) {
    final p = AndalusPalette.of(context);
    final ink = secondary ? p.ink : AndalusPalette.onCoral;
    return Material(
      color: secondary ? p.track : AndalusPalette.coral,
      borderRadius: BorderRadius.circular(24),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onPressed,
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
          child: Row(
            mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 20, color: ink),
                const Gap(8),
              ],
              Flexible(
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: andalusText(context, 16, bold: true, color: ink),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
