/// Stable identifiers are persisted; never use enum ordinals as storage keys.
enum QiblaStyle {
  classic('classic'),
  arc('arc'),
  orbit('orbit'),
  horizon('horizon'),
  digital('digital'),
  star('star');

  const QiblaStyle(this.id);

  /// The identifier stored for this style.
  final String id;

  /// The style shown until the user picks another one.
  static const QiblaStyle fallback = classic;

  /// Resolves a persisted [id], yielding [fallback] when it is unknown or absent.
  static QiblaStyle fromId(Object? id) => QiblaStyle.values.firstWhere(
    (style) => style.id == id,
    orElse: () => fallback,
  );
}
