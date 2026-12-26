import 'package:krone_core/krone_core.dart';

/// Die Karte aus Pack [pack], z. B. `c('♠D')` oder `c('Joker')`.
Card c(String name, {int pack = 4}) =>
    kroneDeck.firstWhere((c) => '$c' == name && kronePackOf(c) == pack);

/// Karten ohne Fähigkeit aus Pack 4, durch Leerzeichen getrennt.
List<Card> cs(String names) => [for (final n in names.split(' ')) c(n)];

/// Spielt [match] mit [bot] bis zum Ende der Runde.
void playRound(KroneMatch match, KroneBot bot, {void Function()? check}) {
  while (match.toMove != null) {
    check?.call();
    final p = match.toMove!;
    bot.chooseMove(KroneView.of(match, p)).applyTo(match, p);
  }
}

/// Beantwortet offene Fragen zum Tribut mit den ersten Karten.
void payTribute(KroneMatch match) {
  while (match.round.question?.isGift ?? false) {
    final count = match.round.question!.count;
    match.answer(match.toMove!, [for (var i = 0; i < count; i++) i]);
  }
}

/// Kürzere Züge für Tests: Karten ohne Fähigkeit oder in der einzigen
/// Bedeutung, die sie gerade haben.
extension Moves on KroneRound {
  void lay(int player, List<Card> cards, {int? size, Rank? rank, Card? as}) {
    final readings = situation(player).readings(cards).where(
          (r) =>
              (size == null || r.size == size) &&
              (rank == null || r.rank == rank) &&
              r.copied == as,
        );
    play(player, readings.firstOrNull ?? KronePlay.plain(cards));
  }

  /// Wählt in der offenen Frage die Karten oder Spieler [choice].
  void choose(List<Object> choice) => answer(toMove!, [
        for (final c in choice)
          c is Card
              ? question!.cards.indexOf(c)
              : question!.players.indexOf(c as int),
      ]);
}
