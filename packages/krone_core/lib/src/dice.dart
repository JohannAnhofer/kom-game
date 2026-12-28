import 'dart:math';

/// Die Würfel des Spiels.
enum Die {
  d4(4),
  d6(6),
  d8(8),
  d20(20);

  const Die(this.sides);
  final int sides;

  /// Eine Augenzahl von 1 bis [sides].
  int roll(Random random) => random.nextInt(sides) + 1;
}

/// Der Würfel für das Verlies: der kleinste, der bei [players] Spielern jeden
/// treffen kann.
Die kroneDungeonDie(int players) =>
    Die.values.firstWhere((d) => d.sides >= players);
