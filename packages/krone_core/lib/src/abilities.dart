import 'package:card_core/card_core.dart';

import 'rules.dart';

/// Art einer Fähigkeit.
enum KroneKind {
  attack('Angriff'),
  counter('Konter'),
  support('Unterstützung'),
  demand('Forderkarte'),
  all('Alles');

  const KroneKind(this.label);
  final String label;
}

/// Die Fähigkeiten der Karten, bisher die aus Pack 1. Name und Text sind frei
/// austauschbar, die Regeln stehen in `KroneRound`.
enum KroneAbility {
  goblin(
    'Kobold',
    KroneKind.support,
    'Ein Kobold zählt als zwei Buben, wenn du willst. Einer sticht also auch '
        'ein Paar.',
  ),
  juggler(
    'Gauklerin',
    KroneKind.support,
    'Du kannst die Gauklerin zu jeder anderen Höhe dazulegen. Dann zählt sie '
        'als eine Karte davon.',
  ),
  huntress(
    'Jägerin',
    KroneKind.attack,
    'Überspringe beliebig viele Spieler direkt nach dir. Sie sind in diesem '
        'Stich nicht mehr dran und in der Runde darauf gesperrt.',
  ),
  guard(
    'Wächterin',
    KroneKind.counter,
    'Die Wächterin und alle Karten, die du mit ihr legst, können nicht '
        'gestochen werden, auch nicht vom Drachen.',
  ),
  thief(
    'Diebin',
    KroneKind.support,
    'Am Ende des Stichs darfst du eine Karte daraus auf die Hand nehmen, egal '
        'von wem. Die Diebin selbst nur, wenn sie gestochen wurde.',
  ),
  judge(
    'Richter',
    KroneKind.counter,
    'Bestimme eine Karte und wirf den Achter-Würfel. So viele Runden lang darf '
        'sie niemand ausspielen. Bei Zahlen, Ass und 2 gilt das für alle Packs.',
  ),
  collector(
    'Zöllner',
    KroneKind.demand,
    'Nach einem Stich, wenn du als Erster dran bist: Gib den Zöllner einem '
        'Mitspieler. Du bekommst dafür seine höchste Karte, und ihre Fähigkeit '
        'ist erneuert.',
  ),
  revenant(
    'Wiedergänger',
    KroneKind.support,
    'Am Ende des Stichs darfst du ihn zurücknehmen, auch wenn er gestochen '
        'wurde. Hat ihn niemand gestochen, darfst du auch die Könige nehmen, die '
        'du mit ihm gelegt hast, und eine Karte der anderen.',
  ),
  giant(
    'Riese',
    KroneKind.counter,
    'Allein gelegt sticht der Riese beliebig viele Karten. Höher sein muss er '
        'trotzdem. Danach gilt weiter die Anzahl vom Anfang.',
  ),
  shifter(
    'Gestaltwandler',
    KroneKind.all,
    'Du kannst ihn als eine Karte legen, die in dieser Runde schon gespielt '
        'wurde, nur nicht als Joker. Hat sie eine Fähigkeit, bekommt er sie und '
        'darf dabei ein Joker bleiben.',
  ),
  jailer(
    'Kerkermeister',
    KroneKind.attack,
    'Bestimme einen Mitspieler und wirf den Sechser-Würfel. So viele Runden '
        'ist er gesperrt. Hast du keine Karten mehr, ist er sofort frei.',
  ),
  dragon(
    'Drache',
    KroneKind.counter,
    'Der Drache und die Joker, die du mit ihm legst, stechen auch Joker. Was '
        'die anderen in diesem Stich mit Fähigkeiten bewirkt haben, endet '
        'sofort. Du darfst ihn auch legen, wenn du gesperrt bist.',
  );

  const KroneAbility(this.label, this.kind, this.text);

  /// Name der Karte.
  final String label;
  final KroneKind kind;
  final String text;
}

/// Die Fähigkeit, die [card] von Haus aus hat; `null` bei Karten ohne
/// Fähigkeit.
KroneAbility? kroneAbilityOf(Card card) {
  if (kronePackOf(card) != 1) return null;
  return switch ((card.rank, card.suit)) {
    (Rank.jack, _) => KroneAbility.goblin,
    (Rank.queen, Suit.hearts) => KroneAbility.juggler,
    (Rank.queen, Suit.diamonds) => KroneAbility.huntress,
    (Rank.queen, Suit.clubs) => KroneAbility.guard,
    (Rank.queen, _) => KroneAbility.thief,
    (Rank.king, Suit.hearts) => KroneAbility.judge,
    (Rank.king, Suit.diamonds) => KroneAbility.collector,
    (Rank.king, Suit.clubs) => KroneAbility.revenant,
    (Rank.king, _) => KroneAbility.giant,
    (Rank.joker, _) => switch (card.id % cardsPerPack - 52) {
        0 => KroneAbility.shifter,
        1 => KroneAbility.jailer,
        _ => KroneAbility.dragon,
      },
    _ => null,
  };
}

/// Ob ein Verbot von [banned] auch [card] trifft. Zahlen, Ass und 2 sind in
/// allen Packs gleich, Bildkarten und Joker gibt es nur einmal.
bool kroneSameCard(Card banned, Card card) =>
    banned == card ||
    (_isPlainRank(card.rank) &&
        banned.rank == card.rank &&
        banned.suit == card.suit);

bool _isPlainRank(Rank rank) =>
    rank < Rank.jack || rank == Rank.ace || rank == Rank.two;
