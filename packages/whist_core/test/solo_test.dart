import 'dart:convert';
import 'dart:math';

import 'package:test/test.dart';
import 'package:whist_core/whist_core.dart';

const _pass = SoloCall.pass;
const _prop = SoloCall.prop;
const _cop = SoloCall.cop;
const _solo = SoloCall.solo;

/// Alle Karten einer Farbe, die höchste zuerst.
List<Card> _suit(Suit suit) =>
    whistSorted(whistDeck.where((c) => c.suit == suit)).reversed.toList();

/// Ein Stapel, bei dem Platz 1 bis 3 und zuletzt der Geber 0 diese Hände
/// bekommen. Die letzte Karte von [dealer] liegt auf.
List<Card> _deck(
        List<Card> one, List<Card> two, List<Card> three, List<Card> dealer) =>
    [
      for (var i = 0; i < 13; i++) ...[one[i], two[i], three[i], dealer[i]],
    ];

/// Jeder hat eine ganze Farbe; der Geber 0 hat Pik, und Pik liegt auf.
SoloMatch _suits() => SoloMatch(firstDealer: 0)
  ..deal(_deck(_suit(Suit.hearts), _suit(Suit.clubs), _suit(Suit.diamonds),
      _suit(Suit.spades)));

/// Beginnt mit Platz 1 und lässt jeden, der dran ist, das Nächste sagen.
void _calls(SoloMatch match, List<SoloCall> calls) {
  for (final call in calls) {
    match.call(match.toMove!, call);
  }
}

void _playOut(SoloMatch match, SoloBot Function(int seat) bot) {
  while (match.toMove != null) {
    final p = match.toMove!;
    bot(p).chooseMove(SoloView.of(match, p)).applyTo(match, p);
  }
}

/// Punkte je Runde, die [bot] gegen dreimal [other] holt.
double _average(int deals, SoloBot bot, SoloBot other) {
  final random = Random(5);
  var points = 0;
  for (var i = 0; i < deals; i++) {
    final match = SoloMatch(firstDealer: i ~/ 4 % 4, random: random)
      ..startNextRound();
    _playOut(match, (p) => p == i % 4 ? bot : other);
    points += match.scores[i % 4];
  }
  return points / deals;
}

void main() {
  final illegal = throwsA(isA<IllegalMoveException>());

  test('ganze Partien: Punkte ergeben null, nur gespielte Runden zählen', () {
    final random = Random(3);
    final bot = SoloEasyBot(random: random);
    final seen = <SoloCall>{};
    var thrownIn = 0;
    for (var i = 0; i < 200; i++) {
      final match = SoloMatch(
        rules: SoloRules(rounds: SoloRules.lengths[i % 3]),
        firstDealer: i % 4,
        random: random,
      );
      while (match.phase != MatchPhase.matchOver) {
        final completed = match.completedRounds;
        match.startNextRound();
        final board = match.board;
        expect(match.dealer, (i + match.roundNumber - 1) % 4);
        expect(match.toMove, board.eldest);
        while (match.toMove != null) {
          final p = match.toMove!;
          final calling = board.step == SoloStep.call;
          expect(board.options.isNotEmpty, calling);
          bot.chooseMove(SoloView.of(match, p)).applyTo(match, p);
          expect(match.openHand != null, board.isOpen);
        }
        expect(match.scores.reduce((a, b) => a + b), 0);
        if (board.isThrownIn) {
          thrownIn++;
          expect(match.completedRounds, completed);
          expect(board.points, [0, 0, 0, 0]);
          continue;
        }
        final contract = board.contract!;
        seen.add(contract);
        expect(match.completedRounds, completed + 1);
        expect(board.partner != null, contract == _prop);
        expect(
          board.made,
          contract.isMisere
              ? board.attackTricks == 0
              : board.attackTricks >= contract.goal,
        );
      }
      expect(match.completedRounds, match.rules.rounds);
    }
    expect(thrownIn, greaterThan(5));
    expect(seen, containsAll([_prop, _solo, SoloCall.misere]));
  });

  group('Ansage', () {
    test('alle passen: es wird neu gegeben und zählt nicht', () {
      final match = _suits();
      _calls(match, [_pass, _pass, _pass, _pass]);
      expect(match.board.isThrownIn, isTrue);
      expect(match.phase, MatchPhase.roundOver);
      expect(match.completedRounds, 0);
      match.startNextRound();
      expect((match.roundNumber, match.dealer), (2, 1));
    });

    test('Vorschlag und Mitgehen: links vom Geber spielt aus', () {
      final match = _suits();
      _calls(match, [_pass, _prop]);
      expect(match.board.options, isNot(contains(_prop)));
      _calls(match, [_cop]);
      expect(match.board.options, isNot(contains(_cop)));
      _calls(match, [_pass]);
      final board = match.board;
      expect((board.contract, board.bidder, board.partner), (_prop, 2, 3));
      expect(board.trump, Suit.spades);
      expect(match.toMove, 1);
      expect([for (var p = 0; p < 4; p++) board.together(p, 2)],
          [false, false, true, true]);
    });

    test('nur links vom Geber darf nach dem Passen noch mitgehen', () {
      final match = _suits();
      _calls(match, [_pass, _pass, _prop, _pass]);
      expect(match.toMove, 1);
      expect(match.board.options, [_pass, _cop]);
      expect(() => match.call(1, _solo), illegal);
      _calls(match, [_cop]);
      expect((match.board.bidder, match.board.partner), (3, 1));
      expect(match.board.step, SoloStep.play);
    });

    test('ohne Partner darf man höher ansagen oder zusammenwerfen', () {
      for (final last in [_pass, _solo]) {
        final match = _suits();
        _calls(match, [_pass, _pass, _pass, _prop, _pass]);
        expect(match.toMove, 0);
        expect(match.board.options, isNot(contains(_cop)));
        _calls(match, [last]);
        expect(match.board.isThrownIn, last == _pass);
        expect(match.board.bidder, last == _pass ? null : 0);
      }
    });

    test('wer überboten wird, darf höher gehen, Partner lösen sich', () {
      final match = _suits();
      _calls(match, [_prop, _cop, _solo, _pass]);
      expect(match.board.partner, isNull);
      expect(match.toMove, 1);
      expect(match.board.options.first, _pass);
      expect(match.board.options[1], SoloCall.misere);
      _calls(match, [_pass, SoloCall.misere, _pass]);
      expect((match.board.contract, match.board.bidder), (SoloCall.misere, 2));
      expect(match.board.trump, Suit.none);
      expect(match.toMove, 1);
    });

    test('Abondance: eigener Trumpf, aber nicht die aufgedeckte Farbe', () {
      final match = _suits();
      _calls(match, [SoloCall.abundance, _pass, _pass, _pass]);
      expect((match.board.step, match.toMove), (SoloStep.nameTrump, 1));
      expect(() => match.play(1, match.hand(1).first), illegal);
      expect(() => match.nameTrump(1, Suit.spades), illegal);
      expect(() => match.nameTrump(1, Suit.none), illegal);
      expect(() => match.nameTrump(2, Suit.hearts), illegal);
      match.nameTrump(1, Suit.hearts);
      while (match.toMove != null) {
        match.play(match.toMove!, match.legalCards().first);
      }
      // Nach neun Stichen ist es entschieden.
      expect(match.board.tricks, [0, 9, 0, 0]);
      expect(match.scores, [-3, 9, -3, -3]);
    });

    test('falsche Ansagen sind verboten', () {
      final match = _suits();
      expect(() => match.call(2, _pass), illegal);
      expect(() => match.call(1, _cop), illegal);
      _calls(match, [SoloCall.slam]);
      expect(match.board.options, [_pass]);
      expect(() => match.call(2, _solo), illegal);
    });
  });

  group('Ergebnis', () {
    test('Schlemm: der Spieler spielt aus, ohne Trumpf', () {
      final match = _suits();
      _calls(match, [_pass, _pass, SoloCall.slam, _pass]);
      expect((match.toMove, match.board.trump), (3, Suit.none));
      while (match.toMove != null) {
        match.play(match.toMove!, match.legalCards().first);
      }
      expect(match.board.tricks, [0, 0, 0, 13]);
      expect(match.scores, [-6, -6, -6, 18]);
    });

    test('Solo verloren: jeder Gegner bekommt einen Punkt', () {
      final match = _suits();
      _calls(match, [_solo, _pass, _pass, _pass]);
      while (match.toMove != null) {
        match.play(match.toMove!, match.legalCards().first);
      }
      // Der Geber hat nur Trumpf. Nach neun Stichen fehlt die Möglichkeit.
      expect(match.board.tricksDone, 9);
      expect(match.scores, [1, -3, 1, 1]);
    });

    test('Vorschlag gewonnen: beide bekommen einen Punkt', () {
      final match = _suits();
      _calls(match, [_prop, _pass, _pass, _cop]);
      while (match.toMove != null) {
        match.play(match.toMove!, match.legalCards().first);
      }
      expect(match.board.attackTricks, 8);
      expect(match.scores, [1, 1, -1, -1]);
    });

    test('Misère endet mit dem ersten eigenen Stich', () {
      final match = _suits();
      _calls(match, [SoloCall.misere, _pass, _pass, _pass]);
      for (var i = 0; i < 4; i++) {
        match.play(match.toMove!, match.legalCards().first);
      }
      expect(match.board.made, isFalse);
      expect(match.scores, [2, -6, 2, 2]);
    });

    test('offene Misère: die Hand liegt erst nach dem ersten Stich offen', () {
      final match = _suits();
      _calls(match, [_pass, SoloCall.openMisere, _pass, _pass]);
      const seats = [
        SeatInfo('a', SeatStatus.present),
        SeatInfo('b', SeatStatus.present),
        SeatInfo('c', SeatStatus.present),
        SeatInfo('d', SeatStatus.present),
      ];
      expect(SoloSnapshot.of(match, seats, 0).openHand, isNull);
      for (var i = 0; i < 4; i++) {
        match.play(match.toMove!, match.legalCards().first);
      }
      final view = SoloSnapshot.fromJson(
        (jsonDecode(jsonEncode(SoloSnapshot.of(match, seats, 0).toJson()))
                as Map)
            .cast(),
      );
      expect(view.openHand, match.hand(2));
      expect(view.openHand, hasLength(12));
      while (match.toMove != null) {
        match.play(match.toMove!, match.legalCards().first);
      }
      expect(match.scores, [-4, -4, 12, -4]);
    });
  });

  test('Fortsetzen lehnt falsche Werte ab', () {
    SoloMatch resume({
      int completed = 3,
      int dealer = 1,
      List<int> scores = const [3, -1, -1, -1],
    }) =>
        SoloMatch.resume(
          rules: const SoloRules(rounds: 4),
          completedRounds: completed,
          lastDealer: dealer,
          scores: scores,
        );
    final match = resume()..startNextRound();
    expect((match.roundNumber, match.dealer, match.scores[0]), (4, 2, 3));
    expect(() => resume(completed: 4), throwsArgumentError);
    expect(() => resume(dealer: 4), throwsArgumentError);
    expect(() => resume(scores: [1, 0, 0, 0]), throwsArgumentError);
    expect(() => resume(scores: [0, 0]), throwsArgumentError);
    expect(() => SoloRules.fromJson({'rounds': 5}), throwsFormatException);
  });

  test('„Mittel“ ist besser als „Leicht“', () {
    expect(_average(4000, SoloMediumBot(), SoloEasyBot(random: Random(2))),
        greaterThan(0.2));
  });

  test('„Schwer“ hält sich an die Regeln und ist besser als „Mittel“', () {
    expect(
      _average(400, SoloHardBot(random: Random(3), deals: 60), SoloMediumBot()),
      greaterThan(0.05),
    );
  });

  test('die KI erkennt sichere Ansagen und spielt sie nach Hause', () {
    for (final bot in [SoloMediumBot(), SoloHardBot(random: Random(1))]) {
      final match = _suits();
      _playOut(match, (_) => bot);
      // Der Geber hat alle 13 Trümpfe; wer nur eine Farbe hat, kann dagegen
      // höchstens den Schlemm ansagen.
      expect(match.board.made, isTrue);
    }
  });

  test('am Tisch: niemand sieht fremde Karten', () async {
    final host = TableHost(
      size: 4,
      game: const SoloGame(
        settings: SoloRules(rounds: 4),
        createBot: SoloMediumBot.new,
      ),
      pace: () => 0,
      random: Random(4),
    );
    addTearDown(host.close);
    final (hostEnd, playerEnd) = localLinks();
    SoloSnapshot? table;
    playerEnd.messages.listen((json) {
      final message = HostMessage.parse(
        jsonDecode(jsonEncode(json)) as Map<String, Object?>,
      );
      if (message is LobbyMessage) host.start();
      if (message is! SnapshotMessage) return;
      expect(message.game, SoloGame.gameId);
      expect(message.body.keys, {
        'seats', 'rules', 'round', 'completed', 'phase', 'scores', 'dealer', //
        'turnUp', 'hand', 'openHand', 'events', 'toMove',
      });
      final t = table = SoloSnapshot.fromJson(message.body);
      final view = SoloView(
        seat: 0,
        dealer: t.dealer,
        turnUp: t.turnUp,
        hand: t.hand,
        openHand: t.openHand,
        events: t.events,
      );
      expect(t.openHand != null, view.board.isOpen);
      if (t.phase == MatchPhase.roundOver) host.nextRound();
      if (t.toMove != 0) return;
      expect(view.board.toMove, 0);
      final at = (t.roundNumber, t.events.length);
      // Eine unbekannte Ansage ändert nichts.
      playerEnd.send(
        MoveMessage(at, SoloMoveMessage.callName, const [99]).toJson(),
      );
      playerEnd.send(
        SoloMoveMessage(at, SoloMediumBot().chooseMove(view)).toJson(),
      );
    });
    host.connect(hostEnd);
    playerEnd.send(const HelloMessage(name: 'Anna', token: 'a').toJson());
    final time = Stopwatch()..start();
    for (var game = 0; game < 10; game++) {
      while (table?.phase != MatchPhase.matchOver) {
        if (time.elapsed > const Duration(seconds: 20)) fail('Zeit abgelaufen');
        await Future<void>.delayed(const Duration(milliseconds: 1));
      }
      expect(table!.completedRounds, 4);
      table = null;
      host.backToLobby();
    }
  });
}
