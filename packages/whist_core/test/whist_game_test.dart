import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:test/test.dart';
import 'package:whist_core/whist_core.dart';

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
          expect(game, WhistGame.gameId);
          raw = body;
          final t = table = WhistSnapshot.fromJson(body);
          if (plays && t.toMove == 0) play(t.legalCards.first);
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
  WhistSnapshot? table;
  Map<String, Object?>? raw;

  void send(PlayerMessage m) => _link.send(m.toJson());
  void play(Card card) => send(
        WhistPlayMessage((table!.roundNumber, table!.events.length), card),
      );
}

TableHost _host() {
  final host = TableHost(
    size: 4,
    game: const WhistGame(
      settings: WhistRules(),
      createBot: WhistMediumBot.new,
    ),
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
  test('zwei Menschen spielen als Paar eine ganze Partie', () async {
    final host = _host();
    final anna = _Guest(host, 'Anna');
    final ben = _Guest(host, 'Ben');
    await _until(() => ben.lobby?.partner == 1);
    host
      ..resize(7) // Whist bleibt zu viert.
      ..start();
    expect(host.size, 4);
    var rounds = 0;
    while (anna.table?.phase != WhistPhase.matchOver) {
      await _until(() =>
          anna.table != null &&
          ben.table != null &&
          anna.table!.phase != WhistPhase.playing &&
          anna.table!.roundNumber > rounds &&
          ben.table!.events.length == anna.table!.events.length &&
          ben.table!.phase == anna.table!.phase);
      rounds = anna.table!.roundNumber;
      expect(anna.table!.seats[2].name, 'Ben');
      expect(ben.table!.seats[2].name, 'Anna');
      expect(ben.table!.scores, anna.table!.scores);
      host.nextRound();
    }
    expect(anna.table!.scores.reduce(max), greaterThanOrEqualTo(5));
  });

  test('der Gastgeber wählt seinen Partner', () async {
    final host = _host();
    final a = _Guest(host, 'Anna', plays: false);
    final b = _Guest(host, 'Ben', plays: false);
    final c = _Guest(host, 'Cleo', plays: false);
    await _until(() => a.lobby?.people.length == 3);
    host.choosePartner(2);
    await _until(() => a.lobby!.partner == 2);
    host.choosePartner(null);
    await _until(() => a.lobby!.partner == null);

    // Zu viert ist für die KI kein Platz mehr.
    final d = _Guest(host, 'Dora', plays: false);
    await _until(() => a.lobby!.people.length == 4);
    expect(a.lobby!.partner, 1);
    host.choosePartner(3);
    // Geht der gewählte Partner, rückt der erste Gast nach.
    d.send(const LeaveMessage());
    await _until(() => a.lobby!.people.length == 3 && a.lobby!.partner == 1);
    host
      ..choosePartner(2)
      ..start();
    await _until(() => [a, b, c].every((g) => g.table != null));
    expect(a.table!.seats.map((s) => s.name).toList(),
        ['Anna', 'Ben', 'Cleo', anything]);
    expect(a.table!.seats[3].status, SeatStatus.bot);
    expect(b.table!.seats[3].name, 'Anna');
  });

  test('niemand sieht fremde Karten oder kann falsch bedienen', () async {
    final host = _host();
    final guests = [
      for (final n in ['Anna', 'Ben', 'Cleo', 'Dora'])
        _Guest(host, n, plays: false),
    ];
    await _until(() => guests.last.lobby?.people.length == 4);
    host.start();
    await _until(() => guests.every((g) => g.table != null));
    final hands = {for (final g in guests) ...g.table!.hand};
    expect(hands, hasLength(52));
    expect(guests.first.raw!.keys, {
      'seats', 'rules', 'round', 'phase', 'scores', 'honourPoints', 'games',
      'dealer',
      'trump', //
      'hand', 'events', 'toMove',
    });

    final first = guests.firstWhere((g) => g.table!.toMove == 0);
    first.play(first.table!.legalCards.first);
    await _until(() => guests.every((g) => g.table!.events.length == 1));
    final second = guests.firstWhere((g) => g.table!.toMove == 0);
    final t = second.table!;
    for (final c in t.hand.toSet().difference(t.legalCards.toSet())) {
      second.play(c);
    }
    second.send(MoveMessage((t.roundNumber, 1), 'pass', const []));
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(second.table!.events, hasLength(1));
    second.play(t.legalCards.last);
    await _until(() => second.table!.events.length == 2);
  });
}
