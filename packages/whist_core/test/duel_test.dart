import 'dart:convert';
import 'dart:math';

import 'package:test/test.dart';
import 'package:whist_core/whist_core.dart';

Card c(Suit suit, Rank rank) =>
    whistDeck.firstWhere((c) => c.suit == suit && c.rank == rank);

const _seats = [
  SeatInfo('Johny', SeatStatus.present),
  SeatInfo('Resi', SeatStatus.bot),
];

/// Spielt eine Runde; [check] läuft vor jedem Zug.
void _playRound(
  DuelMatch match,
  List<DuelBot> bots, {
  void Function()? check,
}) {
  while (match.toMove != null) {
    check?.call();
    final p = match.toMove!;
    final card = bots[p].chooseCard(DuelView.of(match, p));
    expect(match.legalCards(), contains(card));
    match.play(p, card);
  }
}

/// Anteil der Runden, die [bot] gegen [other] gewinnt, jede Verteilung von
/// beiden Seiten.
double _wins(int deals, DuelBot bot, DuelBot other) {
  final random = Random(11);
  var wins = 0;
  for (var i = 0; i < deals; i++) {
    final deck = shuffled(whistDeck, random);
    for (final bots in [
      [bot, other],
      [other, bot],
    ]) {
      final match = DuelMatch()..deal(deck);
      _playRound(match, bots);
      if (match.board.tricks[bots.indexOf(bot)] > 6) wins++;
    }
  }
  return wins / deals / 2;
}

/// Stiche des Anspielenden bei bestem Spiel, stur ausprobiert.
int _bruteForce(List<Card> leader, List<Card> other, Suit trump) {
  if (leader.isEmpty) return 0;
  var best = 0;
  for (final lead in leader) {
    var worst = 99;
    for (final reply in whistLegal(other, lead.suit)) {
      final a = [...leader]..remove(lead);
      final b = [...other]..remove(reply);
      final tricks = whistBeats(reply, lead, trump)
          ? a.length - _bruteForce(b, a, trump)
          : 1 + _bruteForce(a, b, trump);
      worst = min(worst, tricks);
    }
    best = max(best, worst);
  }
  return best;
}

void main() {
  test('je 13 Karten, eine offene Karte bestimmt den Trumpf', () {
    final deck = shuffled(whistDeck, Random(2));
    final match = DuelMatch(firstDealer: 1)..deal(deck);
    expect(match.dealer, 1);
    expect(match.toMove, 0);
    expect(match.hand(0), hasLength(13));
    expect(match.hand(1), hasLength(13));
    expect(match.board.trumpCard, deck[26]);
    expect(match.board.stock, 26);
  });

  test('der Gewinner nimmt die offene Karte, der andere die verdeckte', () {
    final deck = shuffled(whistDeck, Random(4));
    final match = DuelMatch(firstDealer: 1)..deal(deck);
    match.play(0, match.legalCards().first);
    match.play(1, match.legalCards().first);
    final drew = match.events.last as DuelDrew;
    expect(match.toMove, drew.player);
    expect(match.hand(drew.player), contains(deck[26]));
    expect(match.hand(1 - drew.player), contains(deck[27]));
    expect(match.board.open, deck[28]);
    expect(match.board.stock, 24);
    // Stiche mit Stapel zählen nicht.
    expect(match.board.tricks, [0, 0]);
  });

  test('verdeckte Karten bleiben geheim, das Austeilen ist rekonstruierbar',
      () {
    final deck = shuffled(whistDeck, Random(6));
    final match = DuelMatch(firstDealer: 1)..deal(deck);
    final dealt = [match.hand(0).toSet(), match.hand(1).toSet()];
    final bot = DuelMediumBot();
    _playRound(match, [bot, bot], check: () {
      for (var seat = 0; seat < 2; seat++) {
        final snapshot = DuelSnapshot.fromJson(
          DuelSnapshot.of(match, _seats, seat).toJson(),
        );
        expect(snapshot.dealtHand.toSet(), dealt[seat]);
        for (final e in snapshot.events.whereType<DuelDrew>()) {
          // Bis zum Ende der Runde kennt nur, wer den Stich verloren hat, die
          // verdeckte Karte.
          final playing = match.phase == WhistPhase.playing;
          expect(e.hidden == null, playing && e.player == 0);
        }
      }
    });
  });

  test('gewertet werden 13 Stiche, einer punktet', () {
    final match = DuelMatch(random: Random(5));
    final bot = DuelMediumBot();
    var previous = 1;
    while (match.phase != WhistPhase.matchOver) {
      final before = match.scores[0] + match.scores[1];
      match.startNextRound();
      expect(match.dealer, 1 - previous);
      previous = match.dealer;
      _playRound(match, [bot, bot]);
      final tricks = match.board.tricks;
      expect(tricks[0] + tricks[1], 13);
      expect(
          match.scores[0] + match.scores[1] - before, tricks.reduce(max) - 6);
    }
    expect(match.scores.where((s) => s >= 5), hasLength(1));
  });

  test('unerlaubte Züge werden abgelehnt und ändern nichts', () {
    final match = DuelMatch(firstDealer: 1, random: Random(1))
      ..startNextRound();
    final illegal = throwsA(isA<IllegalMoveException>());
    expect(() => match.play(1, match.hand(1).first), illegal);
    expect(() => match.play(0, match.hand(1).first), illegal);
    final suits = match.hand(1).map((c) => c.suit).toSet();
    final lead = match.hand(0).firstWhere((c) => suits.contains(c.suit));
    match.play(0, lead);
    final wrong = match.hand(1).firstWhere((c) => c.suit != lead.suit);
    expect(() => match.play(1, wrong), illegal);
    expect(match.events, hasLength(1));
  });

  test('Fortsetzen: nächster Geber, Punkte, falsche Werte', () {
    DuelMatch resume(int rounds, int dealer, List<int> scores) =>
        DuelMatch.resume(
          rules: const WhistRules(),
          completedRounds: rounds,
          lastDealer: dealer,
          scores: scores,
        );
    final match = resume(2, 1, [4, 1])..startNextRound();
    expect(match.roundNumber, 3);
    expect(match.dealer, 0);
    expect(match.scores, [4, 1]);
    expect(() => resume(0, 0, [0, 0]), throwsArgumentError);
    expect(() => resume(1, 2, [0, 0]), throwsArgumentError);
    expect(() => resume(1, 0, [5, 0]), throwsArgumentError);
    expect(() => resume(1, 0, [1]), throwsArgumentError);
  });

  test('„Mittel“ ist deutlich besser als „Leicht“', () {
    expect(_wins(200, DuelMediumBot(), DuelEasyBot(random: Random(2))),
        greaterThan(0.75));
  });

  test('„Schwer“ ist deutlich besser als „Mittel“', () {
    expect(
      _wins(25, DuelHardBot(random: Random(3), deals: 100), DuelMediumBot()),
      greaterThan(0.6),
    );
  });

  test('ohne Stapel spielt „Schwer“ fehlerfrei', () {
    final bot = DuelHardBot(random: Random(1), deals: 1);
    for (var seed = 0; seed < 40; seed++) {
      final match = DuelMatch()..deal(shuffled(whistDeck, Random(seed)));
      final medium = DuelMediumBot();
      while (match.board.tricks[0] + match.board.tricks[1] < 8 ||
          match.board.trick.isNotEmpty) {
        final p = match.toMove!;
        match.play(p, medium.chooseCard(DuelView.of(match, p)));
      }
      final leader = match.toMove!;
      final before = match.board.tricks[leader];
      final possible = _bruteForce(
        match.hand(leader),
        match.hand(1 - leader),
        match.board.trump,
      );
      _playRound(match, [bot, bot]);
      expect(match.board.tricks[leader] - before, possible, reason: '$seed');
    }
  });

  test('„Mittel“ kämpft nur um gute offene Karten', () {
    DuelView view(Card open) => DuelView(
          seat: 0,
          trumpCard: open,
          hand: [c(Suit.hearts, Rank.three), c(Suit.hearts, Rank.queen)],
          events: [DuelPlayed(1, c(Suit.hearts, Rank.nine))],
        );
    // Die offene Karte ist Trumpf, Herz nicht.
    final bot = DuelMediumBot();
    expect(bot.chooseCard(view(c(Suit.clubs, Rank.ace))).rank, Rank.queen);
    final later = DuelView(
      seat: 0,
      trumpCard: c(Suit.clubs, Rank.ace),
      hand: [c(Suit.hearts, Rank.three), c(Suit.hearts, Rank.queen)],
      events: [
        DuelPlayed(1, c(Suit.spades, Rank.ace)),
        DuelPlayed(0, c(Suit.spades, Rank.four)),
        const DuelTrickWon(1),
        DuelDrew(1,
            hidden: c(Suit.hearts, Rank.three),
            next: c(Suit.diamonds, Rank.two)),
        DuelPlayed(1, c(Suit.hearts, Rank.nine)),
      ],
    );
    expect(bot.chooseCard(later).rank, Rank.three);
  });

  test('ein Gast spielt am Tisch gegen die KI und sieht nur, was er darf',
      () async {
    final host = TableHost(
      size: 2,
      game: const DuelGame(
        settings: WhistRules(),
        createBot: DuelMediumBot.new,
      ),
      pace: () => 0,
      random: Random(4),
    );
    addTearDown(host.close);
    final (hostEnd, playerEnd) = localLinks();
    DuelSnapshot? table;
    playerEnd.messages.listen((json) {
      final text = jsonEncode(json);
      final message =
          HostMessage.parse(jsonDecode(text) as Map<String, Object?>);
      if (message is LobbyMessage) host.start();
      if (message is! SnapshotMessage) return;
      expect(message.game, DuelGame.gameId);
      final t = table = DuelSnapshot.fromJson(message.body);
      if (t.phase == WhistPhase.roundOver) host.nextRound();
      if (t.toMove != 0) return;
      final board = DuelBoard.after(t.trumpCard, t.events);
      final card = whistLegal(t.hand, board.trick.firstOrNull?.card.suit).first;
      final at = (t.roundNumber, t.events.length);
      // Der falsche Zug bleibt ohne Wirkung.
      playerEnd
        ..send(MoveMessage(at, 'pass', const []).toJson())
        ..send(WhistPlayMessage(at, card).toJson());
    });
    host.connect(hostEnd);
    playerEnd.send(const HelloMessage(name: 'Anna', token: 'a').toJson());
    final time = Stopwatch()..start();
    while (table?.phase != WhistPhase.matchOver) {
      if (time.elapsed > const Duration(seconds: 20)) fail('Zeit abgelaufen');
      await Future<void>.delayed(const Duration(milliseconds: 1));
    }
    expect(table!.scores.reduce(max), greaterThanOrEqualTo(5));
  });
}
