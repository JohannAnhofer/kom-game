import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:card_core/card_core.dart';
import 'package:kom_games/kom_games.dart';

import 'socket_link.dart';

/// Wie viel der Server zulässt und wie lange er Tische aufhebt.
class ServerLimits {
  const ServerLimits({
    this.tables = 500,
    this.connections = 2000,
    this.sweep = const Duration(seconds: 30),
    this.deserted = const Duration(minutes: 30),
    this.idle = const Duration(hours: 2),
    this.grace = const Duration(seconds: 20),
    this.hostGrace = const Duration(minutes: 1),
    this.introduction = const Duration(seconds: 10),
    this.messagesPerSecond = 10,
  });

  final int tables;
  final int connections;

  /// So oft wird nach alten Tischen gesehen. Ein Tisch, an den niemand mehr
  /// zurückwill, bleibt mindestens so lange.
  final Duration sweep;

  /// So lange bleibt ein Tisch, an dem gerade niemand verbunden ist.
  final Duration deserted;

  /// So lange bleibt ein Tisch, an dem niemand mehr etwas tut.
  final Duration idle;

  /// Siehe [TableHost.grace] und [TableHost.hostGrace].
  final Duration grace;
  final Duration hostGrace;

  /// So lange darf eine neue Verbindung stumm bleiben.
  final Duration introduction;

  /// So viele Nachrichten je Verbindung sind auf Dauer erlaubt, kurzzeitig
  /// das Vierfache auf einmal. Ein Mensch kommt nie in die Nähe.
  final int messagesPerSecond;
}

class _Table {
  _Table(this.host);
  final TableHost host;

  /// Letztes Lebenszeichen eines Spielers.
  final Stopwatch quiet = Stopwatch()..start();

  /// Läuft, solange niemand verbunden ist.
  final Stopwatch deserted = Stopwatch();
}

/// Nimmt Verbindungen aus dem Internet an und verteilt sie auf Tische.
///
/// Adressen:
/// - `/tische?setup=…` eröffnet einen Tisch, siehe [TableSetup.toJson]
/// - `/tische/CODE` setzt sich an einen Tisch
/// - `/` antwortet mit einer Zeile Text, zum Prüfen, ob der Server läuft
///
/// Alles liegt nur im Speicher: Nach einem Neustart sind die Tische weg, und
/// es darf nur ein Server zugleich laufen.
class OnlineServer {
  OnlineServer._(this._server, this._limits, this._pace, this._random) {
    _server.listen(
      (request) => unawaited(_onRequest(request)),
      onError: (Object _) {},
    );
    _sweeper = Timer.periodic(_limits.sweep, (_) => _sweep());
  }

  static Future<OnlineServer> open({
    Object? address,
    int port = 8080,
    ServerLimits limits = const ServerLimits(),
    double Function() pace = TableHost.normalPace,
    Random? random,
  }) async => OnlineServer._(
    await HttpServer.bind(address ?? InternetAddress.anyIPv4, port),
    limits,
    pace,
    random ?? Random.secure(),
  );

  static const _path = 'tische';

  final HttpServer _server;
  final ServerLimits _limits;
  final double Function() _pace;

  /// Auch für die Karten: Niemand soll sie vorhersagen können.
  final Random _random;
  final Map<String, _Table> _tables = {};
  int _connections = 0;
  late final Timer _sweeper;

  int get port => _server.port;
  int get tableCount => _tables.length;
  int get connectionCount => _connections;

  Future<void> _onRequest(HttpRequest request) async {
    try {
      final path = request.uri.pathSegments;
      if (!WebSocketTransformer.isUpgradeRequest(request)) {
        await _answer(
          request.response,
          path.isEmpty ? HttpStatus.ok : HttpStatus.notFound,
        );
        return;
      }
      if (path.isEmpty || path.length > 2 || path.first != _path) {
        await _answer(request.response, HttpStatus.notFound);
        return;
      }
      if (_connections >= _limits.connections) {
        await _answer(request.response, HttpStatus.serviceUnavailable);
        return;
      }
      final setup = request.uri.queryParameters['setup'];
      final socket = await WebSocketTransformer.upgrade(
        request,
        // Gepackt bräuchte jede Verbindung rund 250 KB Speicher, viel mehr als
        // der Tisch selbst.
        compression: CompressionOptions.compressionOff,
        maxPayloadLength: maxPlayerMessage,
      );
      _connections++;
      unawaited(
        // Auch eine abgerissene Verbindung ist zu Ende.
        socket.done
            .catchError((Object _) => null)
            .whenComplete(() => _connections--),
      );
      _seat(socket, code: path.elementAtOrNull(1), setup: setup);
    } on Exception {
      // Verbindung schon beim Aufbau abgebrochen.
    }
  }

  Future<void> _answer(HttpResponse response, int status) {
    response
      ..statusCode = status
      ..headers.contentType = ContentType.text;
    if (status == HttpStatus.ok) {
      response.write(
        'A Card of Magic: $tableCount Tische, $connectionCount Verbindungen\n',
      );
    }
    return response.close();
  }

  void _seat(WebSocket socket, {String? code, String? setup}) {
    final (table, problem) = code == null ? _openTable(setup) : _find(code);
    final link = SocketLink(
      socket,
      introduction: _limits.introduction,
      perSecond: _limits.messagesPerSecond,
      onMessage: () => table?.quiet.reset(),
    );
    if (table == null) {
      link
        ..send(RejectedMessage(problem!).toJson())
        ..close();
      return;
    }
    table.host.connect(link);
  }

  (_Table?, Rejection?) _find(String input) {
    final table = _tables[parseOnlineCode(input)];
    return (table, table == null ? Rejection.unknown : null);
  }

  (_Table?, Rejection?) _openTable(String? text) {
    final TableSetup setup;
    try {
      setup = TableSetup.fromJson(
        (jsonDecode(text ?? '') as Map).cast<String, Object?>(),
      );
    } on Object {
      // Die App hält sich an das Format, also ist sie neuer oder älter.
      return (null, Rejection.version);
    }
    if (_tables.length >= _limits.tables) return (null, Rejection.crowded);
    final code = _newCode();
    final table = _tables[code] = _Table(
      TableHost(
        size: setup.size,
        game: setup.game,
        grace: _limits.grace,
        hostGrace: _limits.hostGrace,
        pace: _pace,
        code: code,
        random: _random,
      ),
    );
    return (table, null);
  }

  String _newCode() {
    while (true) {
      final code = [
        for (var i = 0; i < onlineCodeLength; i++)
          codeAlphabet[_random.nextInt(codeAlphabet.length)],
      ].join();
      if (!_tables.containsKey(code)) return code;
    }
  }

  void _sweep() {
    _tables.removeWhere((_, table) {
      final host = table.host;
      if (!host.isDeserted) {
        table.deserted
          ..stop()
          ..reset();
      } else {
        table.deserted.start();
      }
      final over =
          table.quiet.elapsed >= _limits.idle ||
          table.deserted.elapsed >= _limits.deserted ||
          host.isAbandoned && table.quiet.elapsed >= _limits.sweep;
      if (over) host.close();
      return over;
    });
  }

  /// Schließt alle Tische und nimmt nichts mehr an.
  Future<void> close() async {
    _sweeper.cancel();
    for (final table in _tables.values) {
      table.host.close();
    }
    _tables.clear();
    await _server.close();
  }
}
