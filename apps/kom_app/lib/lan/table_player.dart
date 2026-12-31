/// Wie sich ein Mensch an einen gemeinsamen Tisch setzt.
class TablePlayer {
  const TablePlayer({
    required this.name,
    required this.token,
    this.picture,
    this.pace = _normal,
    this.quickSelect = _always,
  });

  /// So sehen ihn die anderen.
  final String name;

  /// Kennung seines Geräts, damit er nach einem Abbruch seinen Platz
  /// zurückbekommt.
  final String token;

  /// Sein Bild für die anderen, siehe `isPicture`.
  final String? picture;

  /// Tempo der Anzeige.
  final double Function() pace;

  /// Ein Tipp wählt gleich alle passenden Karten eines Rangs.
  final bool Function() quickSelect;

  static double _normal() => 1;
  static bool _always() => true;
}
