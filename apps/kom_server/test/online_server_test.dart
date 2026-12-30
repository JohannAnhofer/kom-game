import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:kom_games/kom_games.dart';
import 'package:kom_server/kom_server.dart';
import 'package:praesident_core/praesident_core.dart';
import 'package:test/test.dart';

final _setup = TableSetup.praesident(
  const GameSetup(settings: RuleSettings(rounds: 2)),
);

/// Die Mitspieler hier ziehen viel schneller als Menschen.
const _fast = ServerLimits(messagesPerSecond: 100000);

Future<OnlineServer> _open([ServerLimits limits = _fast]) async {
  final server = await OnlineServer.open(
    address: InternetAddress.loopbackIPv4,
    port: 0,
    limits: limits,
    pace: () => 0,
  );
  addTearDown(server.close);
  return server;
}

/// Ein Mitspieler mit echter Verbindung.
class _Player {
  _Player(this.server, this.name);

  final OnlineServer server;
  final String name;
  final _helper = MediumBot();
  WebSocket? _socket;

  /// Spielt selbstständig mit.
  bool plays = true;
  LobbyView? lobby;
  TableSnapshot? table;
  bool leads = false;
  Rejection? rejected;
  final List<String> photos = [];
  bool ended = false;
  bool _dropped = false;

  Future<void> open([TableSetup? setup]) =>
      _connect('tische', jsonEncode((setup ?? _setup).toJson()));

  Future<void> join(String code) => _connect('tische/$code');

  Future<void> _connect(String path, [String? setup]) async {
    final uri = Uri(
      scheme: 'ws',
      host: '127.0.0.1',
      port: server.port,
      path: path,
      queryParameters: setup == null ? null : {'setup': setup},
    );
    final socket = _socket = await WebSocket.connect('$uri');
    addTearDown(drop);
    ended = _dropped = false;
    socket.listen(_receive, onDone: () => ended = _dropped = true);
    send(HelloMessage(name: name, token: 'token-$name'));
  }

  void _receive(Object? data) {
    final json = jsonDecode(data! as String) as Map<String, Object?>;
    switch (HostMessage.parse(json)) {
      case LobbyMessage(lobby: final l):
        lobby = l;
        table = null;
        leads = l.youLead;
      case SnapshotMessage(:final body, :final youLead):
        table = TableSnapshot.fromJson(body);
        leads = youLead;
        if (plays) _act();
      case RejectedMessage(:final reason):
        rejected = reason;
      case PhotoMessage(:final data):
        photos.add(data);
      case SaidMessage() || ClosedMessage():
        break;
    }
  }

  void _act() {
    final t = table!;
    final at = (t.roundNumber, t.events.length);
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

  void send(PlayerMessage message) => raw(jsonEncode(message.toJson()));
  void raw(String text) {
    if (!_dropped) _socket!.add(text);
  }

  void host(HostAction action, [int? value]) =>
      send(HostCommand(action, value));
  Future<void> drop() {
    _dropped = true;
    return _socket!.close();
  }
}

Future<void> _until(bool Function() condition, String what) async {
  final time = Stopwatch()..start();
  while (!condition()) {
    if (time.elapsed > const Duration(seconds: 15)) fail('Warte auf: $what');
    await Future<void>.delayed(const Duration(milliseconds: 2));
  }
}

/// Setzt [names] an einen neuen Tisch.
Future<List<_Player>> _seated(OnlineServer server, List<String> names) async {
  final players = [for (final n in names) _Player(server, n)];
  await players.first.open();
  await _until(() => players.first.lobby != null, 'Warteraum');
  for (final p in players.skip(1)) {
    await p.join(players.first.lobby!.code!);
    await _until(() => p.lobby != null, p.name);
  }
  await _until(
    () => players.every((p) => p.lobby!.people.length == names.length),
    'alle',
  );
  return players;
}

void main() {
  test('eine ganze Partie über den Tischcode', () async {
    final server = await _open();
    final [anna, ben, cleo] = await _seated(server, ['Anna', 'Ben', 'Cleo']);
    final code = anna.lobby!.code!;
    expect(parseOnlineCode(code), code);
    expect(cleo.lobby!.code, code);
    expect([anna.leads, ben.leads, cleo.leads], [true, false, false]);

    // Nur der Gastgeber darf einstellen und starten.
    ben
      ..host(HostAction.start)
      ..host(HostAction.resize, 8);
    anna.host(HostAction.resize, 5);
    await _until(() => ben.lobby!.size == 5, 'fünf Plätze');
    expect(ben.table, isNull);
    anna.host(HostAction.start);
    final all = [anna, ben, cleo];
    await _until(
      () => all.every((p) => p.table?.phase == MatchPhase.roundOver),
      'Ende der Runde',
    );
    ben.host(HostAction.nextRound);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(ben.table!.roundNumber, 1);
    anna.host(HostAction.nextRound);
    await _until(
      () => all.every((p) => p.table?.phase == MatchPhase.matchOver),
      'Ende der Partie',
    );
    anna.host(HostAction.lobby);
    await _until(() => cleo.table == null, 'Warteraum');
  });

  test('Tische sind voneinander getrennt', () async {
    final server = await _open();
    final [anna, ben] = await _seated(server, ['Anna', 'Ben']);
    final [cleo, dora] = await _seated(server, ['Cleo', 'Dora']);
    expect(server.tableCount, 2);
    expect(anna.lobby!.code, isNot(cleo.lobby!.code));
    anna.host(HostAction.start);
    await _until(() => ben.table != null, 'Partie');
    expect(dora.table, isNull);
    expect(dora.lobby!.people.map((p) => p.name), ['Cleo', 'Dora']);
  });

  test('alle Spiele lassen sich eröffnen', () async {
    final server = await _open();
    for (final setup in [
      for (final v in WhistVariant.values)
        TableSetup.whist(WhistSetup(variant: v, level: BotLevel.hard)),
      for (final n in [2, 3, 4])
        TableSetup.schnapsen(SchnapsenSetup(players: n, level: BotLevel.hard)),
      TableSetup.krone(KroneSetup(level: BotLevel.hard)),
    ]) {
      final anna = _Player(server, 'Anna')..plays = false;
      await anna.open(setup);
      await _until(() => anna.lobby != null, 'Warteraum');
      expect(anna.lobby!.game, setup.game.id);
      expect(anna.lobby!.size, setup.size);
      expect(anna.lobby!.hasPartners, setup.game.hasPartners);
    }
  });

  test('unbekannter Code, fremde Version, voller Server', () async {
    final server = await _open(const ServerLimits(tables: 1));
    final lost = _Player(server, 'Verirrt');
    await lost.join('00000');
    await _until(() => lost.ended, 'Absage');
    expect(lost.rejected, Rejection.unknown);

    final old = _Player(server, 'Alt');
    await old._connect('tische', '{"game":"mau-mau","setup":{}}');
    await _until(() => old.ended, 'Absage');
    expect(old.rejected, Rejection.version);

    final anna = _Player(server, 'Anna');
    await anna.open();
    await _until(() => anna.lobby != null, 'Warteraum');
    // Kleinschreibung und verwechselte Zeichen schaden nicht.
    final ben = _Player(server, 'Ben');
    await ben.join(anna.lobby!.code!.toLowerCase().replaceAll('0', 'o'));
    await _until(() => ben.lobby != null, 'Ben');
    final late = _Player(server, 'Spät');
    await late.open();
    await _until(() => late.ended, 'Absage');
    expect(late.rejected, Rejection.crowded);
  });

  test('geht der Gastgeber, übernimmt der Nächste', () async {
    final server = await _open();
    final [anna, ben, cleo] = await _seated(server, ['Anna', 'Ben', 'Cleo']);
    anna.send(const LeaveMessage());
    await _until(() => ben.leads, 'Ben als Gastgeber');
    expect(ben.lobby!.people.map((p) => p.name), ['Ben', 'Cleo']);
    ben.host(HostAction.start);
    await _until(() => cleo.table?.phase == MatchPhase.roundOver, 'Runde');
    ben.send(const LeaveMessage());
    await _until(() => cleo.leads, 'Cleo als Gastgeberin');
    cleo.host(HostAction.nextRound);
    await _until(() => cleo.table?.phase == MatchPhase.matchOver, 'Partie');
  });

  test('ein kurzer Ausfall kostet weder Platz noch Rolle', () async {
    final server = await _open(
      const ServerLimits(hostGrace: Duration(milliseconds: 200)),
    );
    final [anna, ben] = await _seated(server, ['Anna', 'Ben']);
    final code = anna.lobby!.code!;
    anna.plays = ben.plays = false;
    anna.host(HostAction.start);
    await _until(() => ben.table != null && anna.table != null, 'Partie');
    final hand = {...anna.table!.hand};

    await anna.drop();
    await _until(
      () =>
          ben.table!.seats.last.status != SeatStatus.present ||
          ben.table!.seats.any((s) => s.status == SeatStatus.away),
      'Ausfall',
    );
    expect(ben.leads, isFalse);
    anna.table = null;
    await anna.join(code);
    await _until(() => anna.table != null, 'Rückkehr');
    expect(anna.leads, isTrue);
    expect(anna.table!.hand.toSet().difference(hand), isEmpty);

    await anna.drop();
    await _until(() => ben.leads, 'Ben als Gastgeber');
    await anna.join(code);
    await _until(() => !anna.ended && !anna.leads, 'Rückkehr als Gast');
  });

  test('verlassene Tische verschwinden', () async {
    final server = await _open(
      const ServerLimits(
        sweep: Duration(milliseconds: 20),
        deserted: Duration(milliseconds: 300),
        messagesPerSecond: 100000,
      ),
    );
    final [anna, ben] = await _seated(server, ['Anna', 'Ben']);
    anna.host(HostAction.start);
    await _until(() => ben.table != null, 'Partie');
    await anna.drop();
    await ben.drop();
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(server.tableCount, 1);
    await _until(() => server.tableCount == 0, 'Aufräumen');
    expect(server.connectionCount, 0);

    final cleo = _Player(server, 'Cleo');
    await cleo.open();
    await _until(() => cleo.lobby != null, 'Warteraum');
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(server.tableCount, 1);
    cleo.send(const LeaveMessage());
    await _until(() => server.tableCount == 0, 'leerer Tisch');
  });

  test('das größte erlaubte Foto kommt bei den anderen an', () async {
    final server = await _open(const ServerLimits());
    final [anna, ben] = await _seated(server, ['Anna', 'Ben']);
    final photo = base64Encode([
      0xFF, 0xD8, 0xFF, //
      ...List.filled(maxPhotoLength * 3 ~/ 4 - 3, 5),
    ]);
    expect(photo, hasLength(maxPhotoLength));
    anna.send(PictureMessage(photo));
    await _until(() => ben.photos.isNotEmpty, 'Foto');
    expect(ben.photos.single, photo);
    expect(anna.ended, isFalse);
  });

  test('Störer fliegen hinaus', () async {
    final server = await _open(
      const ServerLimits(introduction: Duration(milliseconds: 100)),
    );
    final [anna, ben] = await _seated(server, ['Anna', 'Ben']);
    for (var i = 0; i < 200; i++) {
      ben.raw('{}');
    }
    await _until(() => ben.ended, 'zu viele Nachrichten');
    final cleo = _Player(server, 'Cleo');
    await cleo.join(anna.lobby!.code!);
    await _until(() => cleo.lobby != null, 'Cleo');
    cleo.raw('x' * 100000);
    await _until(() => cleo.ended, 'zu große Nachricht');

    final silent = await WebSocket.connect(
      'ws://127.0.0.1:${server.port}/tische/${anna.lobby!.code}',
    );
    await silent.drain<void>().timeout(const Duration(seconds: 5));
    expect(anna.ended, isFalse);
  });

  test('ohne WebSocket gibt es nur eine Zeile Text', () async {
    final server = await _open();
    final client = HttpClient();
    addTearDown(client.close);
    Future<HttpClientResponse> get(String path) async =>
        (await client.get('127.0.0.1', server.port, path)).close();
    final home = await get('/');
    expect(home.statusCode, HttpStatus.ok);
    expect(await utf8.decodeStream(home), contains('0 Tische'));
    final other = await get('/tische');
    expect(other.statusCode, HttpStatus.notFound);
    await other.drain<void>();
  });
}
