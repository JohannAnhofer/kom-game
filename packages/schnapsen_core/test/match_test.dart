import 'dart:convert';
import 'dart:math';

import 'package:schnapsen_core/schnapsen_core.dart';
import 'package:test/test.dart';

const _suits = {
  'k': Suit.clubs,
  'p': Suit.spades,
  'h': Suit.hearts,
  'c': Suit.diamonds,
};
const _ranks = {
  'B': Rank.jack,
  'D': Rank.queen,
  'K': Rank.king,
  'X': Rank.ten,
  'A': Rank.ace,
};

/// „hA“ ist Herz Ass, „cX“ Karo Zehn.
Card card(String s) => schnapsenCard(_suits[s[0]]!, _ranks[s[1]]!);
List<Card> cards(String s) => s.split(' ').map(card).toList();

/// Platz 0 ist Vorhand. [talon] zählt die nächsten verdeckten Karten auf,
/// der Rest kommt danach.
SchnapsenMatch deal(
  String forehand,
  String rearhand,
  String turnUp, [
  String talon = '',
]) {
  final a = cards(forehand);
  final b = cards(rearhand);
  final next = talon.isEmpty ? <Card>[] : cards(talon);
  final used = {...a, ...b, card(turnUp), ...next};
  expect(used, hasLength(11 + next.length));
  return SchnapsenMatch(firstDealer: 1)
    ..deal([
      ...a.take(3),
      ...b.take(3),
      card(turnUp),
      ...a.skip(3),
      ...b.skip(3),
      ...next,
      ...schnapsenDeck.where((c) => !used.contains(c)),
    ]);
}

void play(SchnapsenMatch m, String moves) {
  for (final c in cards(moves)) {
    m.play(m.toMove!, c);
  }
}

void main() {
  test('20 Karten mit 120 Augen', () {
    expect(schnapsenDeck.toSet(), hasLength(20));
    expect(
      schnapsenDeck.fold(0, (sum, c) => sum + schnapsenEyes(c.rank)),
      120,
    );
    for (final (i, c) in schnapsenDeck.indexed) {
      expect(c.id, i);
    }
  });

  test('der Zehner sticht den König, das Ass den Zehner', () {
    bool beats(String a, String b) =>
        schnapsenBeats(card(a), card(b), Suit.hearts);
    expect(beats('pX', 'pK'), isTrue);
    expect(beats('pX', 'pA'), isFalse);
    expect(beats('hB', 'pA'), isTrue);
    expect(beats('kA', 'pB'), isFalse);
  });

  test('mit offenem Talon ist alles erlaubt, der Stichgewinner zieht zuerst',
      () {
    final m = deal('pB pX kB kD cB', 'pD pA hB cD cK', 'hA', 'cX kX');
    play(m, 'pB');
    expect(m.legalCards(), hasLength(5));
    play(m, 'pD');
    expect(m.board.eyes(1), 5);
    expect(m.toMove, 1);
    expect(m.hand(1), contains(card('cX')));
    expect(m.hand(0), contains(card('kX')));
    expect(m.board.talon, 8);
  });

  test('was der Gegner zieht, bleibt geheim, außer der offenen Karte', () {
    final m = SchnapsenMatch(random: Random(3))..startNextRound();
    while (m.toMove != null && m.board.talon > 0) {
      m.play(m.toMove!, m.legalCards().first);
    }
    expect(m.board.talon, 0);
    for (final seat in [0, 1]) {
      final drawn = m
          .eventsFor(seat)
          .whereType<SchnapsenDrew>()
          .where((e) => e.player != seat)
          .map((e) => e.card);
      expect(drawn.where((c) => c != null && c != m.board.trumpCard), isEmpty);
    }
    expect(m.events.whereType<SchnapsenDrew>().last.card, m.board.trumpCard);
  });

  test('nach der Runde sind Gezogenes und Talon offen', () {
    final m = SchnapsenMatch(random: Random(3))..startNextRound();
    m.play(m.toMove!, m.legalCards().first);
    m.play(m.toMove!, m.legalCards().first);
    const seats = [
      SeatInfo('Johny', SeatStatus.present),
      SeatInfo('Resi', SeatStatus.bot),
    ];
    SchnapsenSnapshot sent(int seat) => SchnapsenSnapshot.fromJson(
          (jsonDecode(jsonEncode(SchnapsenSnapshot.of(m, seats, seat))) as Map)
              .cast(),
        );
    expect(sent(0).talon, isNull);
    while (!m.board.canClaim(m.toMove!)) {
      m.play(m.toMove!, m.legalCards().first);
    }
    m.claim(m.toMove!);
    for (final seat in [0, 1]) {
      final table = sent(seat);
      final drawn = table.events.whereType<SchnapsenDrew>();
      expect(drawn.where((e) => e.card == null), isEmpty);
      expect(table.talon, hasLength(m.board.talon));
      expect(table.talon!.last, m.board.trumpCard);
      final known = [
        ...drawn.map((e) => e.card!),
        ...table.talon!,
      ];
      expect(known.toSet(), hasLength(10));
    }
  });

  test('ein verdeckt gezogener Bube bleibt auch nach dem Tausch geheim', () {
    final m = deal('pB pX kB kD cB', 'pD pA hD cD cK', 'hA', 'hB kX');
    play(m, 'pB pD');
    m.swap(1);
    final drawn = m.eventsFor(0).whereType<SchnapsenDrew>().toList();
    expect(drawn.first.card, isNull);
    expect(drawn.last.card, card('kX'));
    // Die KI kommt damit zurecht.
    play(m, 'cD');
    SchnapsenHardBot(random: Random(1)).chooseMove(SchnapsenView.of(m, 0));
  });

  group('Farb- und Stichzwang', () {
    List<Card> legal(String hand, String led) => schnapsenLegal(
          cards(hand),
          card(led),
          Suit.hearts,
          strict: true,
        );
    test('erst stechen in der Farbe', () {
      expect(legal('pB pA hA kD', 'pK'), cards('pA'));
    });
    test('sonst die Farbe zugeben, auch mit Trumpf auf der Hand', () {
      expect(legal('pB pD hA kD', 'pK'), cards('pB pD'));
    });
    test('sonst trumpfen', () {
      expect(legal('hB hA kD', 'pK'), cards('hB hA'));
    });
    test('sonst alles', () {
      expect(legal('kD cA', 'pK'), cards('kD cA'));
    });
  });

  group('Bube tauschen', () {
    test('nur beim Anspielen und mit dem Buben', () {
      final m = deal('hB pX kB kD cB', 'pD pA hD cD cK', 'hA');
      expect(() => m.swap(1), throwsA(isA<IllegalMoveException>()));
      m.swap(0);
      expect(m.hand(0), contains(card('hA')));
      expect(m.hand(0), isNot(contains(card('hB'))));
      expect(m.board.trumpCard, card('hB'));
      expect(m.toMove, 0);
      expect(() => m.swap(0), throwsA(isA<IllegalMoveException>()));
    });
    test('nicht nach dem Zudrehen und nicht auf eine Karte', () {
      final m = deal('hB pX kB kD cB', 'pD pA hD cD cK', 'hA')..close(0);
      expect(() => m.swap(0), throwsA(isA<IllegalMoveException>()));
      final n = deal('pB pX kB kD cB', 'hB pA hD cD cK', 'hA');
      play(n, 'pB');
      expect(() => n.swap(1), throwsA(isA<IllegalMoveException>()));
      expect(() => n.close(1), throwsA(isA<IllegalMoveException>()));
    });
  });

  group('Ansagen', () {
    test('zählen erst mit einem Stich', () {
      final m = deal('hK hD kB kD cB', 'pD pA hB cD cK', 'hX', 'cX kX');
      play(m, 'hD');
      expect(m.board.waitingMeld(0), 40);
      expect(m.board.eyes(0), 0);
      play(m, 'cD');
      expect(m.board.eyes(0), 46);
    });
    test('ohne Stich zählen sie nicht für 66', () {
      final m = deal('kK kD hK hD cB', 'kA kX pA pX cX', 'hB', 'pB pD');
      play(m, 'kD kA'); // 20 angesagt, der Gegner sticht
      play(m, 'pA pD');
      expect(m.board.waitingMeld(0), 20);
      expect(m.board.eyes(0), 0);
    });
    test('beim Ausspielen auf eine Karte gibt es keine Ansage', () {
      final m = deal('kB pX kX kA cB', 'hK hD hB cD cK', 'hX');
      play(m, 'kB hD');
      expect(m.events.whereType<SchnapsenPlayed>().last.meld, 0);
    });
    test('mit einem Stich lassen sich Paar und 66 zugleich ansagen', () {
      final m = deal('hA hK hD kA kX', 'cK pX cA pB kB', 'hB');
      play(m, 'kX pX kA cK'); // 20 + 15 Augen
      expect(m.board.eyes(0), 35);
      expect(
          () => m.claim(0, card('kX')), throwsA(isA<IllegalMoveException>()));
      m.claim(0, card('hD'));
      expect(m.phase, SchnapsenPhase.roundOver);
      expect(m.board.result!.ending, SchnapsenEnding.goal);
      expect(m.scores, [3, 0]); // Der Gegner hat keinen Stich.
    });
  });

  group('66 melden', () {
    test('nur beim Anspielen und mit einem Stich, sonst läuft es weiter', () {
      final m = deal('hA hK hD kA kX', 'cK pX cA pB kB', 'hB');
      expect(() => m.claim(0), throwsA(isA<IllegalMoveException>()));
      play(m, 'kX');
      expect(() => m.claim(1), throwsA(isA<IllegalMoveException>()));
      play(m, 'pX kA cK hD'); // 20 + 15 + 40
      expect(m.board.eyes(0), 75);
      expect(m.phase, SchnapsenPhase.playing);
      play(m, 'pB');
      m.claim(0);
      expect(m.board.result!.ending, SchnapsenEnding.goal);
      expect(m.scores, [3, 0]);
    });
    test('wer sich verzählt, schenkt dem Gegner 2 Punkte, ohne Stich 3', () {
      final m = deal('hA hK hD kA kX', 'cK pX cA pB kB', 'hB');
      play(m, 'kX pX');
      m.claim(0);
      expect(m.board.result!.ending, SchnapsenEnding.claimFailed);
      expect(m.board.result!.winner, 1);
      expect(m.scores, [0, 3]);
      final n = deal('pB pX kB kD cB', 'pD pA hB cD cK', 'hA', 'cX kX');
      play(n, 'pB pD');
      while (n.board.tricks.contains(0)) {
        n.play(n.toMove!, n.legalCards().first);
      }
      final p = n.toMove!;
      expect(n.board.eyes(p), lessThan(66));
      n.claim(p);
      expect(n.scores[1 - p], 2);
    });
    test('jeder behält seine Stiche', () {
      final m = deal('hA hK hD kA kX', 'cK pX cA pB kB', 'hB');
      play(m, 'kX pX kA cK');
      expect(m.board.taken, [
        [cards('kX pX'), cards('kA cK')],
        isEmpty,
      ]);
    });
    test('nach dem letzten Stich zählt es ohne Melden', () {
      final random = Random(2);
      var high = 0;
      for (var i = 0; i < 300; i++) {
        final m = SchnapsenMatch(random: random)..startNextRound();
        while (m.toMove != null) {
          m.play(m.toMove!, m.legalCards().first);
        }
        final result = m.board.result!;
        expect(result.ending, SchnapsenEnding.lastTrick);
        expect(m.hand(0), isEmpty);
        if (m.board.eyes(result.winner) >= 66) {
          high++;
        } else {
          expect(result.points, 1);
        }
      }
      expect(high, greaterThan(20));
    });
  });

  group('Zudrehen', () {
    test('danach wird nicht gezogen und es gilt Stichzwang', () {
      final m = deal('hA hK hD kA kX', 'cK pX cA kD kB', 'hB')..close(0);
      play(m, 'kA');
      expect(m.legalCards(), cards('kB kD')..sort((a, b) => b.id - a.id));
      play(m, 'kB');
      expect(m.hand(0), hasLength(4));
      expect(m.board.talon, 10);
    });
    test('bis zum Rundenende bleibt der Talon liegen, auch für die Bots', () {
      final random = Random(4);
      final bots = [
        SchnapsenMediumBot(),
        SchnapsenHardBot(random: random, deals: 2),
      ];
      var rounds = 0;
      while (rounds < 60) {
        final m = SchnapsenMatch(random: random, firstDealer: rounds % 2)
          ..startNextRound();
        while (m.toMove != null && m.board.closedBy == null) {
          final close = m.board.canClose && random.nextInt(3) == 0;
          close ? m.close(m.toMove!) : m.play(m.toMove!, m.legalCards()[0]);
        }
        if (m.toMove == null) continue;
        rounds++;
        final before = m.events.length;
        final talon = m.board.talon;
        final left = {...m.hand(0), ...m.hand(1)};
        while (m.toMove != null) {
          final p = m.toMove!;
          final hand = m.hand(p);
          final led = m.board.trick.firstOrNull?.card;
          final move = bots[p].chooseMove(SchnapsenView.of(m, p))
            ..applyTo(m, p);
          if (led == null || move.action != SchnapsenAction.play) continue;
          final same = hand.where((c) => c.suit == led.suit);
          final higher =
              same.where((c) => schnapsenBeats(c, led, m.board.trump));
          final trumps = hand.where((c) => c.suit == m.board.trump);
          final allowed = [higher, same, trumps, hand]
              .firstWhere((choice) => choice.isNotEmpty);
          expect(allowed, contains(move.card));
        }
        final after = m.events.skip(before);
        expect(after.whereType<SchnapsenDrew>(), isEmpty);
        expect(m.board.talon, talon);
        expect(
          left.containsAll(
            after.whereType<SchnapsenPlayed>().map((e) => e.card),
          ),
          isTrue,
        );
      }
    });
    test('gewertet wird der Gegner, wie er beim Zudrehen stand', () {
      final m = deal('cB hA hK hD kA', 'cX pX cA kD kB', 'hB', 'pB pD');
      play(m, 'cB cX'); // Der Gegner hat einen Stich mit 12 Augen.
      play(m, 'kB kA');
      m.close(0);
      play(m, 'hD');
      expect(m.board.eyes(0), 53);
      play(m, m.legalCards().map(_name).first);
      while (m.board.eyes(0) < 66) {
        m.play(m.toMove!, m.legalCards().last);
      }
      m.claim(0);
      expect(m.board.result!.winner, 0);
      expect(m.scores, [2, 0]);
    });
    test('wer es nicht schafft, schenkt 3 Punkte ohne Stich des Gegners', () {
      final m = deal('kB pB cB kD pD', 'kA pA cA kX pX', 'hB')..close(0);
      while (m.toMove != null) {
        m.play(m.toMove!, m.legalCards().first);
      }
      final result = m.board.result!;
      expect(result.winner, 1);
      expect(result.ending, SchnapsenEnding.closeFailed);
      expect(m.scores, [0, 3]);
    });
    test('mit nur einer verdeckten Karte nicht mehr', () {
      final m = SchnapsenMatch(random: Random(5));
      do {
        if (m.phase == SchnapsenPhase.matchOver) fail('nie so weit gekommen');
        if (m.phase == SchnapsenPhase.roundOver) m.startNextRound();
        m.play(m.toMove!, m.legalCards().first);
      } while (m.toMove == null || m.board.talon != 2);
      expect(m.board.canSwap, isTrue);
      expect(() => m.close(m.toMove!), throwsA(isA<IllegalMoveException>()));
    });
  });

  test('zufällige Partien gehen immer auf', () {
    final random = Random(9);
    final endings = <SchnapsenEnding>{};
    for (var i = 0; i < 400; i++) {
      final m = SchnapsenMatch(random: random, firstDealer: i % 2);
      while (m.phase != SchnapsenPhase.matchOver) {
        final before = [...m.scores];
        final dealer = m.dealer;
        m.startNextRound();
        expect(m.dealer, 1 - dealer);
        while (m.toMove != null) {
          final p = m.toMove!;
          if (m.board.canClose && random.nextInt(20) == 0) m.close(p);
          if (m.board.canClaim(p) && random.nextInt(10) == 0) {
            m.claim(p);
            break;
          }
          final legal = m.legalCards();
          m.play(p, legal[random.nextInt(legal.length)]);
          if (m.toMove != null) {
            // Vor jedem Stich haben beide gleich viele Karten.
            final [a, b] = [m.hand(0).length, m.hand(1).length];
            expect((a - b).abs(), m.board.trick.length);
          }
        }
        final result = m.board.result!;
        endings.add(result.ending);
        expect(result.points, inInclusiveRange(1, 3));
        final eyes = m.board.eyes(result.winner);
        if (result.ending == SchnapsenEnding.goal) {
          expect(eyes, greaterThanOrEqualTo(66));
        }
        if (result.ending == SchnapsenEnding.lastTrick && eyes < 66) {
          expect(result.points, 1);
        }
        expect(
          m.scores[result.winner],
          before[result.winner] + result.points,
        );
        expect(m.scores[1 - result.winner], before[1 - result.winner]);
        expect(
            SchnapsenBoard.after(m.turnUp, m.events).eyes(0), m.board.eyes(0));
      }
    }
    expect(endings, hasLength(4));
  });

  test('Fortsetzen prüft die Werte', () {
    SchnapsenMatch resume(List<int> scores) => SchnapsenMatch.resume(
          completedRounds: 2,
          lastDealer: 1,
          scores: scores,
        );
    expect((resume([3, 1])..startNextRound()).dealer, 0);
    expect(() => resume([7, 0]), throwsArgumentError);
    expect(() => resume([1]), throwsArgumentError);
  });
}

String _name(Card c) =>
    _suits.keys.elementAt(c.suit.index) +
    _ranks.keys.elementAt(schnapsenStrength(c.rank));
