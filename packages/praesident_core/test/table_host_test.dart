import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:praesident_core/praesident_core.dart';
import 'package:test/test.dart';

/// Ein Gast, dessen Nachrichten wie im Netz als JSON-Text laufen.
class _Guest {
  _Guest(this.host, this.name, {String? token, this.plays = true})
      : token = token ?? 'token-$name' {
    connect();
  }

  final TableHost host;
  final String name;
  final String token;

  /// Spielt selbstständig mit.
  bool plays;
  late TableLink link;
  final _helper = MediumBot();

  LobbyView? lobby;
  PraesidentSnapshot? table;
  Rejection? rejected;
  bool closed = false;
  final List<String> received = [];
  final List<(int, Taunt)> heard = [];

  void connect() {
    final (hostEnd, playerEnd) = localLinks();
    link = playerEnd;
    host.connect(hostEnd);
    playerEnd.messages.listen((json) {
      final text = jsonEncode(json);
      received.add(text);
      switch (HostMessage.parse(jsonDecode(text) as Map<String, Object?>)) {
        case LobbyMessage(lobby: final l):
          lobby = l;
          table = null;
        case SnapshotMessage(:final body):
          table = PraesidentSnapshot.fromJson(body);
          if (plays) act();
        case RejectedMessage(:final reason):
          rejected = reason;
        case SaidMessage(:final seat, :final taunt):
          heard.add((seat, taunt));
        case PhotoMessage():
          break;
        case ClosedMessage():
          closed = true;
      }
    });
    send(HelloMessage(name: name, token: token));
  }

  void send(PlayerMessage message) => link.send(
        jsonDecode(jsonEncode(message.toJson())) as Map<String, Object?>,
      );

  MoveTime get at => (table!.roundNumber, table!.events.length);

  void act() {
    final t = table!;
    if (t.returning.contains(0)) {
      final cards = _helper.chooseReturnCards(t.hand, t.exchange!.count);
      send(ReturnMessage(at, [for (final c in cards) c.id]));
    } else if (t.toMove == 0) {
      final plays = t.legalPlays;
      send(
        plays.isEmpty
            ? PassMessage(at)
            : PlayMessage(at, [for (final c in plays.first.cards) c.id]),
      );
    }
  }
}

TableHost _host({
  int size = 4,
  int seed = 7,
  RuleSettings rules = const RuleSettings(rounds: 3),
  Duration grace = const Duration(seconds: 20),
  Duration? hostGrace,
}) {
  final host = TableHost(
    size: size,
    game: PraesidentGame(settings: rules, createBot: MediumBot.new),
    grace: grace,
    hostGrace: hostGrace,
    pace: () => 0,
    random: Random(seed),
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
  test('ein unlesbarer Stand ist ein Formatfehler', () {
    for (final body in <Map<String, Object?>>[
      {},
      {'rules': 'x'},
    ]) {
      expect(() => PraesidentSnapshot.fromJson(body), throwsFormatException);
    }
  });

  test('zwei Menschen und zwei KI spielen eine ganze Partie', () async {
    final host = _host();
    final anna = _Guest(host, 'Anna');
    final ben = _Guest(host, 'Ben');
    await _until(() => ben.lobby?.people.length == 2);
    expect(ben.lobby!.you, 1);
    expect(ben.lobby!.size, 4);

    host.start();
    for (var round = 1; round <= 3; round++) {
      await _until(
        () =>
            anna.table?.roundNumber == round &&
            anna.table!.lastFinishOrder != null &&
            ben.table!.phase != MatchPhase.playing &&
            ben.table!.phase != MatchPhase.exchange,
      );
      final a = anna.table!;
      final b = ben.table!;
      // Jeder sieht sich selbst auf Platz 0, der Rest ist gedreht.
      expect(a.seats.map((s) => s.name).take(2), ['Anna', 'Ben']);
      expect(b.seats.first.name, 'Ben');
      expect(b.seats.last.name, 'Anna');
      expect(b.scores.first, a.scores[1]);
      expect(b.scores.last, a.scores.first);
      host.nextRound();
    }
    expect(anna.table!.phase, MatchPhase.matchOver);
    expect(anna.table!.scores.reduce((x, y) => x + y), 15);

    host.backToLobby();
    await _until(() => anna.table == null && ben.table == null);
    expect(anna.lobby!.people, hasLength(2));
  });

  test('alle Regel-Optionen laufen auch am gemeinsamen Tisch', () async {
    for (final rules in const [
      RuleSettings(rounds: 2, jokersAreWild: true, passIsFinal: false),
      RuleSettings(rounds: 2, oneTurnPerTrick: true),
    ]) {
      final host = _host(size: 5, rules: rules);
      final guests = [for (final n in 'ABCDE'.split('')) _Guest(host, n)];
      await _until(() => guests.last.lobby?.people.length == 5);
      host.start();
      await _until(() => guests.last.table?.phase == MatchPhase.roundOver);
      host.nextRound();
      await _until(() => guests.last.table?.phase == MatchPhase.matchOver);
    }
  });

  test('niemand bekommt fremde Handkarten geschickt', () async {
    final host = _host(size: 3);
    final anna = _Guest(host, 'Anna', plays: false);
    final ben = _Guest(host, 'Ben', plays: false);
    await _until(() => ben.lobby?.people.length == 2);
    host.start();
    await _until(() => anna.table != null && ben.table != null);
    final a = anna.table!;
    final b = ben.table!;
    expect(a.hand.toSet().intersection(b.hand.toSet()), isEmpty);
    expect(a.handSizes[1], b.hand.length);
    final json = jsonDecode(anna.received.last) as Map<String, Object?>;
    expect((json['body']! as Map).keys, {
      'seats', 'rules', 'round', 'phase', 'scores', 'order', 'hand', //
      'handSizes', 'exchange', 'returning', 'events', 'toMove',
    });
    expect(ben.received.join(), isNot(contains(anna.token)));
  });

  test('unerlaubte, überholte und kaputte Nachrichten ändern nichts', () async {
    final host = _host(size: 3);
    final guests = [
      for (final n in ['Anna', 'Ben', 'Cleo']) _Guest(host, n, plays: false),
    ];
    await _until(() => guests.last.lobby?.people.length == 3);
    host.start();
    await _until(() => guests.every((g) => g.table != null));
    final active = guests.firstWhere((g) => g.table!.toMove == 0);
    final other = guests.firstWhere((g) => g.table!.toMove != 0);
    final card = active.table!.hand.first.id;

    other.send(PlayMessage(other.at, [other.table!.hand.first.id]));
    active
      ..send(PassMessage(active.at)) // beim Anspielen verboten
      ..send(PlayMessage(active.at, [other.table!.hand.first.id]))
      ..send(PlayMessage(active.at, [card, card]))
      ..send(PlayMessage(active.at, const []))
      ..send(PlayMessage((1, 5), [card]))
      ..send(ReturnMessage(active.at, [card]));
    for (final broken in <Map<String, Object?>>[
      {},
      {'type': 'move'},
      {
        'type': 'move',
        'action': 'play',
        'round': 1,
        'events': 0,
        'cards': 'alle'
      },
      {
        'type': 'move',
        'action': 'play',
        'round': 1,
        'events': 0,
        'cards': ['x'],
      },
      {'type': 'gibtsnicht'},
      {
        'type': 'move',
        'action': 'gibtsnicht',
        'round': 1,
        'events': 0,
        'cards': <int>[],
      },
    ]) {
      active.link.send(broken);
    }
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(active.table!.events, isEmpty);
    expect(active.table!.toMove, 0);

    active.send(PlayMessage(active.at, [card]));
    await _until(() => other.table!.events.isNotEmpty);
    expect((other.table!.events.first as PlayedEvent).combination.cards, [
      isA<Card>().having((c) => c.id, 'id', card),
    ]);
  });

  test('Sprüche kommen bei allen an, aber nicht zu schnell', () async {
    final host = _host(size: 3);
    final guests = [
      for (final n in ['Anna', 'Ben', 'Cleo']) _Guest(host, n, plays: false),
    ];
    final [anna, ben, cleo] = guests;
    await _until(() => cleo.lobby?.people.length == 3);
    ben.send(const TauntMessage(Taunt.oma)); // im Warteraum ohne Wirkung
    await Future<void>.delayed(const Duration(milliseconds: 5));
    host.start();
    await _until(() => guests.every((g) => g.table != null));
    ben
      ..send(const TauntMessage(Taunt.holz))
      ..send(const TauntMessage(Taunt.profi))
      ..link.send({'type': 'taunt', 'taunt': 'frei getippt'});
    cleo.send(const TauntMessage(Taunt.rache));
    await _until(() => guests.every((g) => g.heard.length == 2));
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(anna.heard, [(1, Taunt.holz), (2, Taunt.rache)]);
    expect(ben.heard, [(0, Taunt.holz), (1, Taunt.rache)]);
    expect(cleo.heard, [(2, Taunt.holz), (0, Taunt.rache)]);
  });

  test('die KI antwortet manchmal auf einen Spruch', () async {
    var replies = 0;
    for (var i = 0; i < 20; i++) {
      final host = _host(seed: i);
      final anna = _Guest(host, 'Anna', plays: false);
      await _until(() => anna.lobby != null);
      host.start();
      await _until(() => anna.table != null);
      anna.send(const TauntMessage(Taunt.klappe));
      await _until(() => anna.heard.isNotEmpty);
      await Future<void>.delayed(const Duration(milliseconds: 5));
      expect(anna.heard.first, (0, Taunt.klappe));
      for (final (seat, taunt) in anna.heard.skip(1)) {
        replies++;
        expect(seat, isNot(0));
        expect(taunt, isNot(Taunt.klappe));
      }
      host.close();
    }
    expect(replies, inInclusiveRange(1, 20));
  });

  test('nach einem Abbruch gibt es den Platz samt Karten zurück', () async {
    final host = _host();
    final anna = _Guest(host, 'Anna', plays: false);
    final ben = _Guest(host, 'Ben', plays: false);
    await _until(() => ben.lobby?.people.length == 2);
    host.start();
    await _until(() => ben.table != null);
    final before = ben.table!.hand;

    ben.link.close();
    await _until(() => anna.table!.seats[1].status == SeatStatus.away);
    ben
      ..table = null
      ..connect();
    await _until(() => ben.table != null);
    expect(ben.table!.hand.toSet().difference(before.toSet()), isEmpty);
    await _until(() => anna.table!.seats[1].status == SeatStatus.present);
  });

  test('eine zweite Verbindung desselben Geräts löst die erste ab', () async {
    final host = _host();
    final first = _Guest(host, 'Anna');
    await _until(() => first.lobby != null);
    final second = _Guest(host, 'Anna');
    await _until(() => second.lobby != null);
    expect(first.rejected, Rejection.elsewhere);
    expect(host.peopleCount, 1);
  });

  test('für Abwesende spielt nach der Wartezeit die KI', () async {
    final host = _host(grace: const Duration(milliseconds: 30));
    final anna = _Guest(host, 'Anna');
    final ben = _Guest(host, 'Ben', plays: false);
    await _until(() => ben.lobby?.people.length == 2);
    host.start();
    await _until(() => ben.table != null);
    ben.link.close();
    await _until(() => anna.table!.phase == MatchPhase.roundOver);
    expect(anna.table!.seats[1].status, SeatStatus.replaced);

    ben.connect();
    await _until(() => anna.table!.seats[1].status == SeatStatus.present);
  });

  test('wer geht, wird sofort durch die KI ersetzt', () async {
    final host = _host();
    final anna = _Guest(host, 'Anna');
    final ben = _Guest(host, 'Ben', plays: false);
    await _until(() => ben.lobby?.people.length == 2);
    host.start();
    await _until(() => ben.table != null);
    ben.send(const LeaveMessage());
    await _until(() => anna.table!.phase == MatchPhase.roundOver);
  });

  test('Warteraum: Namen, volle Tische, laufende Partien', () async {
    final host = _host(size: 3);
    final a = _Guest(host, '  Maximiliane-Theresia ', token: 'a');
    final b = _Guest(host, 'maximiliane-', token: 'b');
    final c = _Guest(host, '\n\u0000', token: 'c');
    await _until(() => c.lobby?.people.length == 3);
    expect(c.lobby!.people.map((p) => p.name), [
      'Maximiliane-',
      'maximilian 2',
      'Gast',
    ]);

    final late = _Guest(host, 'Zu spät');
    await _until(() => late.rejected != null);
    expect(late.rejected, Rejection.full);

    // Wer im Warteraum geht, macht den Platz frei.
    b.send(const LeaveMessage());
    await _until(() => a.lobby!.people.length == 2);
    host.resize(1);
    await _until(() => a.lobby!.size == 3);
    host.resize(6);
    await _until(() => a.lobby!.size == 6);
    expect(rulesFromJson(a.lobby!.rules).packs, 3);

    host.start();
    final later = _Guest(host, 'Später');
    await _until(() => later.rejected != null);
    expect(later.rejected, Rejection.running);

    final (hostEnd, old) = localLinks();
    host.connect(hostEnd);
    final answer = old.messages.first;
    old.send(
      const HelloMessage(version: 0, name: 'Alt', token: 'alt').toJson(),
    );
    expect(
      HostMessage.parse(await answer),
      isA<RejectedMessage>().having(
        (m) => m.reason,
        'reason',
        Rejection.version,
      ),
    );

    host.close();
    await _until(() => a.closed && c.closed);
  });

  test('ein Tisch ohne eigenen Platz: Der Fernseher schaut nur zu', () async {
    final host = _host(hostGrace: const Duration(milliseconds: 30));
    final (hostEnd, screen) = localLinks();
    LobbyView? lobby;
    SnapshotMessage? table;
    final heard = <(int, Taunt)>[];
    var closed = false;
    screen.messages.listen((json) {
      switch (HostMessage.parse(json)) {
        case LobbyMessage(lobby: final l):
          lobby = l;
          table = null;
        case final SnapshotMessage m:
          table = m;
        case SaidMessage(:final seat, :final taunt):
          heard.add((seat, taunt));
        case PhotoMessage():
          break;
        case RejectedMessage():
          fail('abgelehnt');
        case ClosedMessage():
          closed = true;
      }
    });
    host.watch(hostEnd);
    await _until(() => lobby != null);
    expect(lobby!.people, isEmpty);
    expect(lobby!.you, LobbyView.watcher);
    expect(lobby!.youLead, isTrue);
    // Ohne Gäste geht es nicht los.
    host.start();
    expect(host.isPlaying, isFalse);

    // Der erste Gast darf auch starten. Geht er, wird sein Platz frei.
    final anna = _Guest(host, 'Anna');
    final ben = _Guest(host, 'Ben');
    await _until(() => ben.lobby?.people.length == 2);
    expect(anna.lobby!.youLead, isTrue);
    anna.link.close();
    await _until(() => lobby!.people.length == 1);
    expect(ben.lobby!.youLead, isTrue);
    final cora = _Guest(host, 'Cora');
    await _until(() => lobby!.people.length == 2);

    ben.send(const HostCommand(HostAction.start));
    await _until(() => cora.table != null && table != null);
    PraesidentSnapshot shown() => PraesidentSnapshot.fromJson(table!.body);
    expect(table!.youLead, isTrue);
    expect(shown().hand, isEmpty);
    // Für den Fernseher ist nichts gedreht.
    expect(shown().seats.map((s) => s.name).take(2), ['Ben', 'Cora']);
    cora.send(const TauntMessage(Taunt.oma));
    await _until(() => heard.isNotEmpty);
    expect(heard.first, (1, Taunt.oma));

    // Auch ohne den ersten Gast geht es weiter, und danach wird aufgeräumt.
    ben.send(const LeaveMessage());
    for (var round = 1; round <= 3; round++) {
      await _until(
        () =>
            shown().roundNumber == round &&
            shown().phase != MatchPhase.playing &&
            shown().phase != MatchPhase.exchange,
      );
      expect(shown().exchange, isNull);
      host.nextRound();
    }
    cora.link.close();
    await _until(() => host.isDeserted);
    host.backToLobby();
    await _until(() => table == null);
    expect(lobby!.people, isEmpty);

    host.close();
    await _until(() => closed);
  });
}
