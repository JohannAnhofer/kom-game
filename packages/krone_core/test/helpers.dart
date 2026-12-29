import 'dart:math';

import 'package:krone_core/krone_core.dart';

/// Sobald ein Test hier Karten aus Pack 10 holt, haben sie keine Fähigkeiten.
/// Nur `pack10_test.dart` tut das nicht.
final bool _plain = () {
  kroneBlankPack(10);
  return true;
}();

/// Die Karte aus Pack [pack], z. B. `c('♠D')` oder `c('Joker')`.
Card c(String name, {int pack = 10}) {
  assert(pack != 10 || _plain);
  return kroneDeck.firstWhere((c) => '$c' == name && kronePackOf(c) == pack);
}

/// Karten ohne Fähigkeit aus Pack 10, durch Leerzeichen getrennt.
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

/// Karten mit Fähigkeit aus Pack 1.
Card a(String name) => c(name, pack: 1);
final shifter = kroneDeck[52];
final jailer = kroneDeck[53];
final dragon = kroneDeck[54];
final goblin = a('♣B');
final juggler = a('♥D');
final huntress = a('♦D');
final guard = a('♣D');
final thief = a('♠D');
final judge = a('♥K');
final collector = a('♦K');
final revenant = a('♣K');
final giant = a('♠K');

/// Eine Runde, in der Platz 0 mit der Startkarte anspielt.
KroneRound newRound(List<List<Card>> hands, {int seed = 1}) => KroneRound(
      hands: [
        for (final (i, h) in hands.indexed)
          [...h, if (i == 0) c('♠D', pack: 2)],
      ],
      lastFinishOrder: null,
      random: Random(seed),
    );

/// Spielt einen Stich, den [leader] mit [card] beginnt und den alle passen.
void playTrick(KroneRound r, int leader, Card card) {
  r.lay(leader, [card]);
  while (r.toBeat != null && r.question == null) {
    r.pass(r.toMove!);
  }
}

/// Wer wegen einer Sperre nicht dran war.
List<int> lockedOut(KroneRound r) =>
    [for (final e in r.events.whereType<KroneSatOut>()) e.player];
