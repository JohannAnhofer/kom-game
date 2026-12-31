import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kom_app/praesident_controller.dart';
import 'package:kom_app/lan/lan_network_io.dart';
import 'package:kom_app/lan/lan_session.dart';
import 'package:kom_app/lan/table_player.dart';
import 'package:kom_app/lan/table_code.dart';
import 'package:kom_app/lan/web_bundle.dart';
import 'package:kom_app/card_table_controller.dart';
import 'package:kom_app/whist_controller.dart';
import 'package:kom_games/kom_games.dart';
import 'package:praesident_core/praesident_core.dart';

const _setup = PraesidentSetup(settings: RuleSettings(rounds: 2));

PraesidentController _praesident(LanSession session) =>
    session.game! as PraesidentController;

LanSession _open({TableGame? game}) {
  final session = LanSession.host(
    TablePlayer(
      name: 'Johny',
      token: 'gastgeber',
      pace: () => 0,
      quickSelect: () => false,
    ),
    size: 4,
    tableGame: game ?? _setup.tableGame(),
    port: 0,
    hostPace: 0,
  );
  addTearDown(session.dispose);
  return session;
}

LanSession _join(int port, String name) {
  final session = LanSession.join(
    TablePlayer(
      name: name,
      token: 'token-$name',
      pace: () => 0,
      quickSelect: () => false,
    ),
    address: '127.0.0.1',
    port: port,
    joinTimeout: const Duration(milliseconds: 1500),
  );
  addTearDown(session.dispose);
  return session;
}

Future<void> _until(bool Function() condition, String what) async {
  final time = Stopwatch()..start();
  while (!condition()) {
    if (time.elapsed > const Duration(seconds: 15)) fail('Warte auf: $what');
    await Future<void>.delayed(const Duration(milliseconds: 2));
  }
}

/// Bedient einen Tisch wie ein Mensch, der auf die Tasten tippt.
void _autoPlay(LanSession session, {bool Function()? paused}) {
  final helper = MediumBot();
  PraesidentController? game;
  Timer? timer;
  timer = Timer.periodic(const Duration(milliseconds: 1), (_) {
    game = session.game as PraesidentController?;
    final g = game;
    if (g == null || (paused?.call() ?? false)) return;
    void select(Iterable<Card> cards) {
      for (final c in g.selected.toList()) {
        g.toggle(c);
      }
      cards.forEach(g.toggle);
    }

    switch (g.stage) {
      case TableStage.yourTurn:
        final plays = g.legalPlays;
        if (plays.isEmpty) {
          g.pass();
        } else {
          select(plays.first.cards);
          expect(g.selectedPlay, isNotNull);
          g.playSelected();
        }
      case TableStage.returnCards:
        select(helper.chooseReturnCards(g.hand, g.returnCount));
        g.returnSelected();
      case TableStage.exchangeResult:
        g.confirmExchange();
      default:
        break;
    }
  });
  addTearDown(timer.cancel);
}

/// Leitet Verbindungen weiter und kann sie wie ein WLAN-Ausfall kappen.
class _Relay {
  _Relay(this._server, this._target) {
    _server.listen((client) async {
      if (down) {
        client.destroy();
        return;
      }
      final host = await Socket.connect('127.0.0.1', _target);
      _sockets.addAll([client, host]);
      unawaited(client.cast<List<int>>().pipe(host).catchError((Object _) {}));
      unawaited(host.cast<List<int>>().pipe(client).catchError((Object _) {}));
    });
  }

  static Future<_Relay> to(int port) async =>
      _Relay(await ServerSocket.bind('127.0.0.1', 0), port);

  final ServerSocket _server;
  final int _target;
  final _sockets = <Socket>[];
  bool down = false;
  int get port => _server.port;

  void cut() {
    down = true;
    for (final s in _sockets) {
      s.destroy();
    }
    _sockets.clear();
  }
}

void main() {
  // Die Testumgebung ersetzt sonst alle HTTP-Verbindungen.
  setUp(() => HttpOverrides.global = null);

  test('drei Geräte spielen über echte Verbindungen eine Partie', () async {
    final host = _open();
    await _until(() => host.serverPort != null, 'offener Tisch');
    final anna = _join(host.serverPort!, 'Anna');
    await _until(() => host.lobby?.people.length == 2, 'Anna');
    final ben = _join(host.serverPort!, 'Ben');
    await _until(() => ben.lobby?.people.length == 3, 'Ben');

    final all = [host, anna, ben];
    all.forEach(_autoPlay);
    host.host!.start();
    await _until(
      () => all.every((s) => s.game?.stage == TableStage.roundOver),
      'Ende der ersten Runde',
    );
    expect(ben.game!.nameOf(0), 'Du');
    expect(ben.game!.nameOf(2), 'Johny');
    for (final s in all) {
      final g = _praesident(s);
      for (var p = 0; p < 4; p++) {
        expect(g.places[p], g.lastFinishOrder!.indexOf(p));
      }
    }

    host.game!.nextRound();
    await _until(
      () => all.every((s) => s.game?.stage == TableStage.matchOver),
      'Ende der Partie',
    );
    expect(_praesident(anna).scores.first, _praesident(host).scores[1]);

    host.host!.backToLobby();
    await _until(() => ben.game == null, 'Warteraum');
  });

  test('der Fernseher leitet den Tisch und sieht keine Handkarten', () async {
    final tv = LanSession.host(
      TablePlayer(
        name: 'Apple TV',
        token: 'fernseher',
        pace: () => 0,
        quickSelect: () => false,
      ),
      size: 4,
      tableGame: _setup.tableGame(),
      port: 0,
      hostPace: 0,
      watching: true,
    );
    await _until(() => tv.serverPort != null, 'offener Tisch');
    expect(tv.lobby!.people, isEmpty);
    final anna = _join(tv.serverPort!, 'Anna');
    final ben = _join(tv.serverPort!, 'Ben');
    await _until(() => tv.lobby?.people.length == 2, 'Anna und Ben');
    [anna, ben].forEach(_autoPlay);

    final hands = <int>{};
    tv.addListener(() => hands.add(tv.game?.hand.length ?? 0));
    tv.command(HostAction.start);
    final all = [tv, anna, ben];
    await _until(
      () => all.every((s) => s.game?.stage == TableStage.roundOver),
      'Ende der ersten Runde',
    );
    tv.game!.nextRound();
    await _until(
      () => all.every((s) => s.game?.stage == TableStage.matchOver),
      'Ende der Partie',
    );
    expect(hands, {0});
    final names = [for (var p = 0; p < 4; p++) tv.game!.nameOf(p)];
    expect(names, containsAll(['Anna', 'Ben']));
    expect(names, isNot(contains('Du')));
    expect(
      _praesident(anna).scores.first,
      _praesident(tv).scores[names.indexOf('Anna')],
    );

    tv.command(HostAction.lobby);
    await _until(() => anna.game == null && tv.game == null, 'Warteraum');
    tv.dispose();
    await _until(() => anna.problem == LanProblem.closed, 'Tisch zu');
  });

  test('zwei Geräte spielen Whist als Paar', () async {
    final host = _open(game: const WhistSetup().tableGame());
    await _until(() => host.serverPort != null, 'offener Tisch');
    final anna = _join(host.serverPort!, 'Anna');
    await _until(() => host.lobby?.partner == 1, 'Anna');
    host.host!.start();
    final all = [host, anna];
    final timer = Timer.periodic(const Duration(milliseconds: 1), (_) {
      for (final s in all) {
        final g = s.game as WhistController?;
        if (g == null) continue;
        if (g.stage == TableStage.yourTurn) {
          final card = g.playableCards.first;
          g
            ..toggle(card)
            ..toggle(card);
        }
        g.nextRound();
      }
    });
    addTearDown(timer.cancel);
    await _until(
      () => all.every((s) => s.game?.stage == TableStage.matchOver),
      'Ende der Partie',
    );
    final a = host.game! as WhistController;
    final b = anna.game! as WhistController;
    expect(a.nameOf(2), 'Anna');
    expect(b.nameOf(2), 'Johny');
    expect(a.scores, b.scores);
    expect(a.tricks, b.tricks);
    expect(a.tricks.first + a.tricks.last, 13);
  });

  test('nach einem WLAN-Ausfall geht die Partie weiter', () async {
    final host = _open();
    await _until(() => host.serverPort != null, 'offener Tisch');
    final relay = await _Relay.to(host.serverPort!);
    final anna = _join(relay.port, 'Anna');
    await _until(() => anna.lobby != null, 'Anna');
    var hold = true;
    _autoPlay(host);
    _autoPlay(anna, paused: () => hold);
    host.host!.start();
    await _until(
      () => anna.game?.stage == TableStage.yourTurn,
      'Annas ersten Zug',
    );
    final hand = anna.game!.hand;

    relay.cut();
    await _until(() => anna.reconnecting, 'Abbruch');
    await _until(() => host.game!.noteOf(1) == 'offline', 'Anzeige');
    relay.down = false;
    await _until(() => !anna.reconnecting, 'neue Verbindung');
    await _until(
      () => anna.game!.stage == TableStage.yourTurn,
      'Annas Zug nach dem Ausfall',
    );
    expect(anna.game!.hand, hand);
    expect(host.game!.noteOf(1), isNull);

    hold = false;
    await _until(
      () => anna.game!.stage == TableStage.roundOver,
      'Ende der Runde',
    );
  });

  test('der Tisch bleibt nach einer Pause der Gastgeber-App offen', () async {
    final host = _open();
    await _until(() => host.serverPort != null, 'offener Tisch');
    final anna = _join(host.serverPort!, 'Anna');
    await _until(() => host.lobby?.people.length == 2, 'Anna');
    await host.resumed();
    expect(anna.lobby, isNotNull);
    expect(host.lobby!.people, hasLength(2));
    final ben = _join(host.serverPort!, 'Ben');
    await _until(() => ben.lobby?.people.length == 3, 'Ben');
  });

  test('Schließen, Verlassen und falsche Adressen', () async {
    final host = _open();
    await _until(() => host.serverPort != null, 'offener Tisch');
    final port = host.serverPort!;
    final anna = _join(port, 'Anna');
    await _until(() => host.lobby?.people.length == 2, 'Anna');
    final ben = LanSession.join(
      TablePlayer(
        name: 'Ben',
        token: 'ben',
        pace: () => 0,
        quickSelect: () => false,
      ),
      address: '127.0.0.1',
      port: port,
    );
    await _until(() => host.lobby?.people.length == 3, 'Ben');
    ben.dispose();
    await _until(() => host.lobby?.people.length == 2, 'Ben ist weg');

    host.host!.close();
    await _until(() => anna.problem != null, 'Schließen');
    expect(anna.problem, LanProblem.closed);

    final free = await ServerSocket.bind('127.0.0.1', 0);
    final unused = free.port;
    await free.close();
    final lost = _join(unused, 'Verirrt');
    await _until(() => lost.problem != null, 'Fehlermeldung');
    expect(lost.problem, LanProblem.unreachable);
  });

  test('der Gastgeber liefert Browsern die Web-Version', () async {
    final web = WebBundle.parse(
      WebBundle.pack({
        'index.html': gzip.encode(utf8.encode('<p>Präsident</p>')),
        'canvaskit/canvaskit.wasm': gzip.encode([0, 97, 115, 109]),
      }),
    );
    final server = await LanServer.open((_) {}, port: 0, web: web);
    addTearDown(server.close);
    final client = HttpClient();
    addTearDown(client.close);
    Future<HttpClientResponse> get(String path, [String method = 'GET']) async {
      final request = await client.open(method, '127.0.0.1', server.port, path);
      return request.close();
    }

    final page = await get('/');
    expect(page.headers.contentType?.mimeType, 'text/html');
    expect(await utf8.decodeStream(page), '<p>Präsident</p>');
    final wasm = await get('/canvaskit/canvaskit.wasm');
    expect(wasm.headers.contentType?.mimeType, 'application/wasm');
    expect(await wasm.expand((b) => b).toList(), [0, 97, 115, 109]);
    for (final path in ['/gibtsnicht', '/..%2Findex.html', '//']) {
      final missing = await get(path);
      expect(missing.statusCode, HttpStatus.notFound, reason: path);
      await missing.drain<void>();
    }
    final head = await get('/', 'HEAD');
    expect(head.statusCode, HttpStatus.ok);
    expect(await head.isEmpty, isTrue);
    final post = await get('/', 'POST');
    expect(post.statusCode, HttpStatus.notFound);
    await post.drain<void>();
  });

  test('Tischcodes', () {
    expect(encodeTableCode('192.168.1.23'), hasLength(4));
    for (final ip in [
      '192.168.0.0',
      '192.168.1.23',
      '192.168.255.255',
      '10.0.0.7',
      '172.20.10.1',
      '255.255.255.255',
    ]) {
      expect(decodeTableCode(encodeTableCode(ip)), ip);
    }
    expect(decodeTableCode(' 10.0.0.7 '), '10.0.0.7');
    expect(decodeTableCode('o0-1l'), decodeTableCode('0011'));
    for (final wrong in ['', 'ABC', 'ABCDE', 'UUUU', '300.1.1.1', 'ZZZZ']) {
      expect(decodeTableCode(wrong), isNull, reason: wrong);
    }
  });

  test('Adresse im WLAN statt VPN oder Mobilfunk', () {
    expect(
      pickLanAddress([
        ('utun4', '10.8.0.2'),
        ('pdp_ip0', '10.120.3.4'),
        ('en0', '192.168.1.23'),
      ]),
      '192.168.1.23',
    );
    expect(
      pickLanAddress([('rmnet0', '10.1.1.1'), ('swlan0', '192.168.43.1')]),
      '192.168.43.1',
    );
    expect(pickLanAddress([('pdp_ip0', '10.120.3.4')]), isNull);
    expect(pickLanAddress([('en2', '169.254.3.4')]), isNull);
  });
}
