import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:schnapsen_core/schnapsen_core.dart';
import 'package:test/test.dart';

class _Guest {
  _Guest(TableHost host, this.name, {this.plays = true}) {
    final (hostEnd, playerEnd) = localLinks();
    _link = playerEnd;
    host.connect(hostEnd);
    playerEnd.messages.listen((json) {
      final text = jsonEncode(json);
      switch (HostMessage.parse(jsonDecode(text) as Map<String, Object?>)) {
        case LobbyMessage(lobby: final l):
          lobby = l;
        case SnapshotMessage(:final game, :final body):
          expect(game, SchnapsenGame.gameId);
          raw = body;
          final t = table = SchnapsenSnapshot.fromJson(body);
          final board = SchnapsenBoard.after(t.turnUp, t.events);
          if (t.events.isEmpty) dealt = t.hand.toSet();
          expect(t.dealtHand.toSet(), dealt);
          if (!plays || t.toMove != 0) return;
          final jack = schnapsenCard(board.trump, Rank.jack);
          if (board.canClaim(0) && board.eyes(0) >= 66) {
            act(const SchnapsenMove.claim());
          } else if (board.canSwap && t.hand.contains(jack)) {
            act(SchnapsenMove.swap);
          } else if (board.canClose && t.events.length > 12) {
            act(SchnapsenMove.close);
          } else {
            act(
              SchnapsenMove.play(
                schnapsenLegal(
                  t.hand,
                  board.trick.firstOrNull?.card,
                  board.trump,
                  strict: board.strict,
                ).first,
              ),
            );
          }
        default:
          break;
      }
    });
    send(HelloMessage(name: name, token: name));
  }

  final String name;
  final bool plays;
  late final TableLink _link;
  LobbyView? lobby;
  SchnapsenSnapshot? table;
  Set<Card> dealt = const {};
  Map<String, Object?>? raw;

  void send(PlayerMessage m) => _link.send(m.toJson());
  void act(SchnapsenMove move) => send(
        SchnapsenMoveMessage((table!.roundNumber, table!.events.length), move),
      );
}

TableHost _host() {
  final host = TableHost(
    size: 2,
    game: const SchnapsenGame(createBot: SchnapsenMediumBot.new),
    pace: () => 0,
    random: Random(4),
  );
  addTearDown(host.close);
  return host;
}

Future<void> _until(bool Function() condition) async {
  final time = Stopwatch()..start();
  while (!condition()) {
    if (time.elapsed > const Duration(seconds: 20)) fail('Zeit abgelaufen');
    await Future<void>.delayed(const Duration(milliseconds: 1));
  }
}

void main() {
  for (final guests in [1, 2]) {
    test('eine ganze Partie mit $guests Menschen', () async {
      final host = _host();
      final anna = _Guest(host, 'Anna');
      final ben = guests == 2 ? _Guest(host, 'Ben') : null;
      await _until(() => anna.lobby?.people.length == guests);
      host
        ..resize(5) // Es bleibt beim Spiel zu zweit.
        ..start();
      expect(host.size, 2);
      var rounds = 0;
      while (anna.table?.phase != SchnapsenPhase.matchOver) {
        await _until(() =>
            anna.table != null &&
            anna.table!.phase != SchnapsenPhase.playing &&
            anna.table!.roundNumber > rounds &&
            (ben == null ||
                ben.table!.roundNumber == anna.table!.roundNumber &&
                    ben.table!.phase == anna.table!.phase));
        rounds = anna.table!.roundNumber;
        if (ben != null) {
          expect(ben.table!.scores, anna.table!.scores.reversed);
          expect(ben.table!.seats[1].name, 'Anna');
        }
        host.nextRound();
      }
      expect(anna.table!.scores.reduce(max), greaterThanOrEqualTo(7));
    });
  }

  test('fremde Karten bleiben geheim, unerlaubte Züge ohne Wirkung', () async {
    final host = _host();
    final guests = [
      for (final n in ['Anna', 'Ben']) _Guest(host, n, plays: false),
    ];
    await _until(() => guests.last.lobby?.people.length == 2);
    host.start();
    await _until(() => guests.every((g) => g.table != null));
    expect({for (final g in guests) ...g.table!.hand}, hasLength(10));
    expect(guests.first.raw!.keys, {
      'seats', 'round', 'phase', 'scores', 'dealer', 'turnUp', //
      'hand', 'events', 'toMove', 'talon',
    });
    expect(guests.first.table!.talon, isNull);

    final first = guests.firstWhere((g) => g.table!.toMove == 0);
    final second = guests.firstWhere((g) => g != first);
    first.act(SchnapsenMove.play(first.table!.hand.first));
    await _until(() => guests.every((g) => g.table!.events.length == 1));
    // Zudrehen und Tauschen geht nur beim Anspielen.
    second
      ..act(SchnapsenMove.close)
      ..act(SchnapsenMove.swap)
      ..act(SchnapsenMove.play(first.table!.hand.first))
      ..send(MoveMessage((1, 1), 'play', const []))
      ..send(MoveMessage((1, 1), 'pass', const []));
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(second.table!.events, hasLength(1));
    second.act(SchnapsenMove.play(second.table!.hand.first));
    await _until(() => guests.every((g) => g.table!.events.length == 5));
    for (final g in guests) {
      final drawn = g.table!.events.whereType<SchnapsenDrew>();
      expect(drawn.singleWhere((e) => e.player == 0).card, isNotNull);
      expect(drawn.singleWhere((e) => e.player == 1).card, isNull);
    }
  });
}
