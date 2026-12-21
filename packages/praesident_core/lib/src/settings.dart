/// Einstellbare Regeln einer Partie.
///
/// Die Standardwerte entsprechen den mit Johny abgestimmten Regeln
/// (Stand 20.12.2026).
class RuleSettings {
  const RuleSettings({
    this.packs = 2,
    this.jokersAreWild = false,
    this.passIsFinal = true,
    this.rounds = 10,
    this.autoPassWhenUnable = true,
  });

  /// Anzahl Päckchen zu je 55 Karten.
  final int packs;

  /// Option (standardmäßig aus): Joker dürfen in Kombinationen jeden Rang
  /// ersetzen. Ohne diese Option ist der Joker nur die höchste Karte und
  /// kann nur mit anderen Jokern kombiniert werden.
  final bool jokersAreWild;

  /// Wer passt, ist bis zum Ende des Stichs draußen (Standard).
  /// Mit `false` darf man später im selben Stich wieder einsteigen.
  final bool passIsFinal;

  /// Anzahl Runden einer Partie.
  final int rounds;

  /// Spieler ohne erlaubten Zug passen automatisch.
  final bool autoPassWhenUnable;

  /// Vorgeschlagene Päckchenzahl für [players] Spieler (≈ 27 Karten pro Hand).
  static int suggestedPacks(int players) {
    if (players <= 4) return 2;
    if (players <= 6) return 3;
    return 4;
  }

  RuleSettings copyWith({
    int? packs,
    bool? jokersAreWild,
    bool? passIsFinal,
    int? rounds,
    bool? autoPassWhenUnable,
  }) =>
      RuleSettings(
        packs: packs ?? this.packs,
        jokersAreWild: jokersAreWild ?? this.jokersAreWild,
        passIsFinal: passIsFinal ?? this.passIsFinal,
        rounds: rounds ?? this.rounds,
        autoPassWhenUnable: autoPassWhenUnable ?? this.autoPassWhenUnable,
      );
}
