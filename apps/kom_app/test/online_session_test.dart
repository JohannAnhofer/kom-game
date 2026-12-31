import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kom_app/lan/lan_session.dart';
import 'package:kom_app/lan/table_player.dart';
import 'package:kom_app/card_table_controller.dart';
import 'package:kom_app/whist_controller.dart';
import 'package:kom_games/kom_games.dart';
import 'package:kom_server/kom_server.dart';
import 'package:praesident_core/praesident_core.dart';
import 'package:whist_core/whist_core.dart' show WhistRules;

Future<OnlineServer> _serve({int port = 0}) async {
  final server = await OnlineServer.open(
    address: InternetAddress.loopbackIPv4,
    port: port,
    // Hier spielen Programme, viel schneller als Menschen.
    limits: const ServerLimits(messagesPerSecond: 100000),
    pace: () => 0,
  );
  addTearDown(server.close);
  return server;
}

Uri _address(int port) => Uri.parse('ws://127.0.0.1:$port');

LanSession _open(int port, TableSetup setup) {
  final session = LanSession.openOnline(
    TablePlayer(
      name: 'Johny',
      token: 'johny',
      pace: () => 0,
      quickSelect: () => false,
    ),
    server: _address(port),
    setup: setup,
  );
  addTearDown(() => _leave(session));
  return session;
}

/// Verlässt den Tisch, falls das nicht schon passiert ist.
void _leave(LanSession session) {
  if (_left.add(session)) session.dispose();
}

final _left = <LanSession>{};

LanSession _join(int port, String code, String name) {
  final session = LanSession.joinOnline(
    TablePlayer(
      name: name,
      token: 'token-$name',
      pace: () => 0,
      quickSelect: () => false,
    ),
    server: _address(port),
    code: code,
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

/// Legt für alle [sessions] immer die erste erlaubte Karte.
void _autoPlay(List<LanSession> sessions) {
  final timer = Timer.periodic(const Duration(milliseconds: 1), (_) {
    for (final s in sessions.where((s) => !_left.contains(s))) {
      final g = s.game as WhistController?;
      if (g == null || g.stage != TableStage.yourTurn) continue;
      final card = g.playableCards.first;
      g
        ..toggle(card)
        ..toggle(card);
    }
  });
  addTearDown(timer.cancel);
}

void main() {
  // Die Testumgebung ersetzt sonst alle HTTP-Verbindungen.
  setUp(() => HttpOverrides.global = null);

  test('zwei Geräte spielen online, der Gastgeber führt', () async {
    final server = await _serve();
    // Bis 10 Punkte dauert die Partie immer mindestens zwei Runden.
    const setup = WhistSetup(rules: WhistRules(target: 10));
    final johny = _open(server.port, TableSetup(setup));
    await _until(() => johny.lobby != null, 'Tisch');
    expect(johny.leads, isTrue);
    expect(johny.code, hasLength(onlineCodeLength));
    final anna = _join(server.port, johny.code!, 'Anna');
    await _until(() => johny.lobby?.partner == 1, 'Anna');
    expect(anna.leads, isFalse);

    final both = [johny, anna];
    _autoPlay(both);
    johny.command(HostAction.start);
    await _until(
      () => both.every((s) => s.game?.stage == TableStage.roundOver),
      'Ende der Runde',
    );
    anna.game!.nextRound(); // ohne Wirkung
    await Future<void>.delayed(const Duration(milliseconds: 30));
    expect(anna.game!.stage, TableStage.roundOver);
    johny.game!.nextRound();
    await _until(
      () => both.every((s) => s.game?.stage != TableStage.roundOver),
      'nächste Runde',
    );

    // Geht der Gastgeber, kann Anna die Partie weiterführen.
    _leave(johny);
    await _until(() => anna.leads, 'Anna als Gastgeberin');
  });

  test('mitten in der Partie zurück auf den eigenen Platz', () async {
    final server = await _serve();
    final johny = _open(server.port, TableSetup(const WhistSetup()));
    await _until(() => johny.lobby != null, 'Tisch');
    final code = johny.code!;
    final anna = _join(server.port, code, 'Anna');
    await _until(() => johny.lobby?.people.length == 2, 'Anna');
    johny.command(HostAction.start);
    await _until(() => johny.game != null && anna.game != null, 'Partie');
    final hand = [...(johny.game! as WhistController).hand];
    _leave(johny);
    await _until(() => anna.leads, 'Johny ist weg');

    final back = LanSession.joinOnline(
      TablePlayer(
        name: 'Johny',
        token: 'johny',
        pace: () => 0,
        quickSelect: () => false,
      ),
      server: _address(server.port),
      code: code,
    );
    addTearDown(back.dispose);
    await _until(() => back.game != null, 'Rückkehr');
    expect(back.code, code);
    // Dieselben Karten, auch wenn die KI inzwischen gelegt hat.
    expect(hand, containsAll((back.game! as WhistController).hand));
  });

  test('nach einem Neustart des Servers ist der Tisch weg', () async {
    final server = await _serve();
    final johny = _open(server.port, TableSetup(const WhistSetup()));
    await _until(() => johny.lobby != null, 'Tisch');
    await server.close();
    await _until(() => johny.problem != null, 'Hinweis');
    expect(johny.problem, LanProblem.closed);
  });

  test('falscher Code, kein Server', () async {
    final server = await _serve();
    final lost = _join(server.port, '00000', 'Verirrt');
    await _until(() => lost.problem != null, 'Hinweis');
    expect(lost.problem, LanProblem.unknownTable);
    final port = server.port;
    await server.close();
    final late = _join(port, '00000', 'Spät');
    await _until(() => late.problem != null, 'Hinweis');
    expect(late.problem, LanProblem.unreachable);
  });
}
