import 'dart:convert';
import 'dart:math';

import 'package:test/test.dart';
import 'package:whist_core/whist_core.dart';

Card c(Suit suit, Rank rank) =>
    whistDeck.firstWhere((c) => c.suit == suit && c.rank == rank);

const _full = KnockoutStanding.full;
const _grace = KnockoutStanding.grace;
const _out = KnockoutStanding.out;

/// Ein Stapel, der mit [first] beginnt.
List<Card> _deck(List<Card> first) =>
    [...first, ...whistDeck.where((c) => !first.contains(c))];

void _playRound(
  KnockoutMatch match,
  KnockoutBot Function(int seat) bot, {
  void Function()? check,
}) {
  while (match.toMove != null) {
    check?.call();
    final p = match.toMove!;
    bot(p).chooseMove(KnockoutView.of(match, p)).applyTo(match, p);
  }
}

/// Wie viele von [matches] Partien [bot] gegen drei [other] gewinnt.
int _wins(int matches, KnockoutBot bot, KnockoutBot other) {
  final random = Random(11);
  var wins = 0;
  for (var i = 0; i < matches; i++) {
    final match =
        KnockoutMatch(players: 4, firstDealer: i ~/ 4 % 4, random: random);
    while (match.phase != WhistPhase.matchOver) {
      match.startNextRound();
      _playRound(match, (p) => p == i % 4 ? bot : other);
    }
    if (match.winner == i % 4) wins++;
  }
  return wins;
}

/// Runde [round] mit drei Spielern, Geber ist Platz 0.
KnockoutMatch _resume({
  required int round,
  required List<KnockoutStanding> standing,
  List<int> lastTricks = const [3, 1, 1],
}) =>
    KnockoutMatch.resume(
      completedRounds: round - 1,
      lastDealer: 2,
      standing: standing,
      lastTricks: lastTricks,
      graceUsed: true,
    );

void main() {
  final illegal = throwsA(isA<IllegalMoveException>());

  test('erste Runde: 7 Karten, die aufgedeckte Karte ist Trumpf', () {
    for (var players = 2; players <= 7; players++) {
      final deck = shuffled(whistDeck, Random(players));
      final match = KnockoutMatch(players: players, firstDealer: 1)..deal(deck);
      expect(match.dealer, 1);
      expect(match.toMove, 2 % players);
      expect(match.board.trump, deck[players * 7].suit);
      for (var p = 0; p < players; p++) {
        expect(match.hand(p), hasLength(7));
      }
    }
    expect(() => KnockoutMatch(players: 8), throwsArgumentError);
    expect(() => KnockoutMatch(players: 1), throwsArgumentError);
  });

  test('ganze Partien: weniger Karten, Gnadenkarte nur beim ersten Mal', () {
    final random = Random(3);
    final bot = KnockoutEasyBot(random: random);
    var graces = 0;
    for (var i = 0; i < 300; i++) {
      final players = 2 + i % 6;
      final match = KnockoutMatch(players: players, random: random);
      while (match.phase != WhistPhase.matchOver) {
        final before = [...match.standing];
        final graceUsed = match.graceUsed;
        match.startNextRound();
        final start = match.start;
        expect(start.handSize, 8 - match.roundNumber);
        for (var p = 0; p < players; p++) {
          expect(
            match.hand(p),
            hasLength(switch (before[p]) {
              _full => start.handSize,
              _grace => 1,
              _out => 0,
            }),
          );
        }
        if (match.roundNumber > 1) {
          expect(
              match.lastTricks[start.chooser!], match.lastTricks.reduce(max));
          expect(match.toMove, start.chooser);
        }
        _playRound(match, (_) => bot, check: () {
          final p = match.toMove!;
          expect(match.hand(p), hasLength(match.board.cardsLeft[p]));
        });
        expect(match.lastTricks.reduce((a, b) => a + b), start.handSize);
        for (var p = 0; p < players; p++) {
          final expected = before[p] == _out
              ? _out
              : match.lastTricks[p] > 0
                  ? _full
                  : graceUsed || start.isLast
                      ? _out
                      : _grace;
          expect(match.standing[p], expected);
          if (expected == _grace) graces++;
        }
      }
      expect(match.standing.where((s) => s.isIn), hasLength(1));
      expect(match.winner, match.standing.indexWhere((s) => s.isIn));
      expect(match.roundNumber, lessThanOrEqualTo(7));
    }
    expect(graces, greaterThan(50));
  });

  test('Gnadenkarte: aufheben, stechen, danach spielt der Nächste an', () {
    // Dritte Karte im Stapel ist die Gnadenkarte von Platz 2.
    final match = _resume(round: 5, standing: [_full, _full, _grace])
      ..deal(_deck([
        c(Suit.hearts, Rank.ace),
        c(Suit.hearts, Rank.four),
        c(Suit.clubs, Rank.three),
        c(Suit.spades, Rank.ace),
        c(Suit.hearts, Rank.king),
        c(Suit.hearts, Rank.three),
        c(Suit.diamonds, Rank.two),
      ]));
    expect(match.dealer, 0);
    expect(match.toMove, 0);
    expect(() => match.play(0, match.hand(0).first), illegal);
    expect(() => match.hold(0), illegal);
    match.nameTrump(0, Suit.spades);
    expect(() => match.nameTrump(1, Suit.hearts), illegal);
    expect(() => match.hold(1), illegal);

    match.play(1, c(Suit.hearts, Rank.ace));
    match.hold(2);
    expect(match.board.trick, hasLength(1));
    match.play(0, c(Suit.hearts, Rank.king));
    expect(match.board.tricks, [0, 1, 0]);

    match.play(1, c(Suit.hearts, Rank.four));
    // Keine Herz auf der Hand, also darf sie auch trumpfen.
    match.play(2, c(Suit.spades, Rank.ace));
    match.play(0, c(Suit.hearts, Rank.three));
    expect(match.board.tricks, [0, 1, 1]);
    // Platz 2 hat keine Karte mehr zum Anspielen.
    expect(match.toMove, 0);
    match.play(0, c(Suit.diamonds, Rank.two));
    match.play(1, c(Suit.clubs, Rank.three));
    expect(match.lastTricks, [1, 1, 1]);
    expect(match.standing, [_full, _full, _full]);
  });

  test('im letzten Stich muss die Gnadenkarte gelegt werden', () {
    final match = _resume(round: 6, standing: [_full, _full, _grace])
      ..deal(whistDeck)
      ..nameTrump(0, Suit.clubs)
      ..play(1, whistDeck[0])
      ..hold(2)
      ..play(0, whistDeck[3]);
    while (match.toMove != 2) {
      match.play(match.toMove!, match.legalCards().first);
    }
    expect(() => match.hold(2), illegal);
    match.play(2, match.hand(2).single);
    expect(match.phase, isNot(WhistPhase.playing));
  });

  test('wer mit der Gnadenkarte anspielen müsste, darf sie aufheben', () {
    final match = KnockoutMatch.resume(
      completedRounds: 4,
      lastDealer: 2,
      standing: [_full, _grace, _full],
      lastTricks: [2, 0, 1],
      graceUsed: true,
    )..deal(whistDeck);
    match.nameTrump(0, Suit.hearts);
    expect(match.toMove, 1);
    match.hold(1);
    expect(match.toMove, 2);
    match.play(2, match.hand(2).first);
    match.play(0, match.legalCards().first);
    expect(match.board.trick, isEmpty);
    expect(match.board.tricks[1], 0);
  });

  test('bei Gleichstand entscheidet das Los über den Trumpf', () {
    final choosers = <int>{};
    for (var seed = 0; seed < 20; seed++) {
      final match = KnockoutMatch.resume(
        completedRounds: 3,
        lastDealer: 0,
        standing: [_full, _full, _out],
        lastTricks: [2, 2, 0],
        graceUsed: true,
        random: Random(seed),
      )..startNextRound();
      expect(match.start.tied, [0, 1]);
      expect(match.dealer, 1);
      choosers.add(match.start.chooser!);
    }
    expect(choosers, {0, 1});
  });

  test('Fortsetzen lehnt falsche Werte ab', () {
    KnockoutMatch resume({
      int rounds = 2,
      int dealer = 0,
      List<KnockoutStanding> standing = const [_full, _full, _out],
      List<int> tricks = const [4, 2, 0],
      bool graceUsed = true,
    }) =>
        KnockoutMatch.resume(
          completedRounds: rounds,
          lastDealer: dealer,
          standing: standing,
          lastTricks: tricks,
          graceUsed: graceUsed,
        );
    expect(resume().roundNumber, 2);
    expect(() => resume(rounds: 0), throwsArgumentError);
    expect(() => resume(rounds: 7), throwsArgumentError);
    expect(() => resume(dealer: 3), throwsArgumentError);
    expect(() => resume(standing: [_full, _out, _out]), throwsArgumentError);
    expect(() => resume(standing: [_full, _grace, _out], graceUsed: false),
        throwsArgumentError);
    expect(() => resume(tricks: [4, 2]), throwsArgumentError);
    expect(() => resume(tricks: [0, 0, 0]), throwsArgumentError);
  });

  test('„Mittel“ ist besser als „Leicht“', () {
    expect(_wins(2000, KnockoutMediumBot(), KnockoutEasyBot(random: Random(2))),
        greaterThan(630));
  });

  test('„Schwer“ hält sich an die Regeln und gewinnt seinen Anteil', () {
    expect(
      _wins(80, KnockoutHardBot(random: Random(3), deals: 100),
          KnockoutMediumBot()),
      greaterThan(18),
    );
  });

  test('die Gnadenkarte wird für sichere Stiche gelegt', () {
    KnockoutView view(Card own, Card led) => KnockoutView(
          seat: 0,
          start: const KnockoutStart(
            handSize: 4,
            dealer: 0,
            handSizes: [1, 4, 4],
            graceUsed: true,
            chooser: 1,
          ),
          hand: [own],
          events: [
            const KnockoutTrumpNamed(1, Suit.spades),
            KnockoutPlayed(1, led),
            KnockoutPlayed(2, c(Suit.hearts, Rank.two)),
          ],
        );
    final bot = KnockoutMediumBot();
    final led = c(Suit.hearts, Rank.ten);
    expect(bot.chooseMove(view(c(Suit.hearts, Rank.king), led)),
        isA<KnockoutPlay>());
    expect(bot.chooseMove(view(c(Suit.hearts, Rank.nine), led)),
        isA<KnockoutHold>());
  });

  test('am Tisch: niemand sieht fremde Karten, Ausgeschiedene schauen zu',
      () async {
    final host = TableHost(
      size: 5,
      game: const KnockoutGame(createBot: KnockoutMediumBot.new),
      pace: () => 0,
      random: Random(4),
    );
    addTearDown(host.close);
    final (hostEnd, playerEnd) = localLinks();
    KnockoutSnapshot? table;
    var trumps = 0;
    playerEnd.messages.listen((json) {
      final text = jsonEncode(json);
      final message =
          HostMessage.parse(jsonDecode(text) as Map<String, Object?>);
      if (message is LobbyMessage) host.start();
      if (message is! SnapshotMessage) return;
      expect(message.game, KnockoutGame.gameId);
      expect(message.body.keys, {
        'seats', 'round', 'phase', 'standing', 'graceUsed', 'handSize', //
        'dealer', 'handSizes', 'graceWasUsed', 'turnUp', 'chooser', 'tied',
        'hand', 'events', 'toMove',
      });
      final t = table = KnockoutSnapshot.fromJson(message.body);
      if (t.phase == WhistPhase.roundOver) host.nextRound();
      if (t.toMove != 0) return;
      final board = KnockoutBoard.after(t.start, t.events);
      expect(board.toMove, 0);
      expect(t.hand, hasLength(board.cardsLeft[0]));
      final at = (t.roundNumber, t.events.length);
      void send(KnockoutMove m) =>
          playerEnd.send(KnockoutMoveMessage(at, m).toJson());
      if (board.trump == null) {
        trumps++;
        // Ohne gültige Farbe passiert nichts.
        playerEnd.send(
          MoveMessage(at, KnockoutMoveMessage.trumpName, const [9]).toJson(),
        );
        send(KnockoutTrump(t.hand.first.suit));
      } else {
        send(KnockoutPlay(whistLegal(t.hand, board.led).last));
      }
    });
    host.connect(hostEnd);
    playerEnd.send(const HelloMessage(name: 'Anna', token: 'a').toJson());
    final time = Stopwatch()..start();
    for (var game = 0; game < 10; game++) {
      while (table?.phase != WhistPhase.matchOver) {
        if (time.elapsed > const Duration(seconds: 20)) fail('Zeit abgelaufen');
        await Future<void>.delayed(const Duration(milliseconds: 1));
      }
      expect(table!.standing.where((s) => s.isIn), hasLength(1));
      table = null;
      host.backToLobby();
    }
    expect(trumps, greaterThan(3));
  });
}
