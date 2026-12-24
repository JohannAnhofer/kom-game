import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:praesident_core/praesident_core.dart';
import 'package:schnapsen_core/schnapsen_core.dart';
import 'package:whist_core/whist_core.dart';

import '../card_table_controller.dart';
import '../game_setup.dart';
import '../contract_controller.dart';
import '../duel_controller.dart';
import '../knockout_controller.dart';
import '../schnapsen_controller.dart';
import '../solo_controller.dart';
import 'lan_controller.dart';
import 'lan_discovery.dart';
import 'lan_network.dart';
import 'table_code.dart';
import '../whist_controller.dart';
import 'web_bundle.dart';

/// Lädt die mitgelieferte Web-Version; `null`, wenn die App ohne sie gebaut
/// wurde.
Future<WebBundle?> _loadWebBundle() async {
  try {
    final data = await rootBundle.load('assets/browser/guest.bundle');
    return WebBundle.parse(Uint8List.sublistView(data));
  } catch (e) {
    debugPrint('Keine Web-Version für Mitspieler dabei: $e');
    return null;
  }
}

/// Warum es am gemeinsamen Tisch nicht weitergeht.
enum LanProblem {
  unreachable,
  portBusy,
  closed,
  version,
  full,
  running,
  elsewhere,
}

/// Die eigene Teilnahme an einem Tisch im WLAN, als Gastgeber oder Gast:
/// hält die Verbindung und reicht Stände an die Oberfläche weiter.
class LanSession extends ChangeNotifier {
  /// Eröffnet einen Tisch auf diesem Gerät.
  LanSession.host({
    required this.name,
    required this.token,
    required TableGame tableGame,
    required int size,
    required this.pace,
    required this.quickSelect,
    this._port = lanPort,
    Duration grace = const Duration(seconds: 20),
    double hostPace = 1,
    this.loadWeb = _loadWebBundle,
  }) : _address = null,
       joinTimeout = Duration.zero,
       host = TableHost(
         size: size,
         game: tableGame,
         grace: grace,
         pace: (() => hostPace),
       ) {
    final (hostEnd, playerEnd) = localLinks();
    host!.connect(hostEnd);
    _attach(playerEnd);
    unawaited(_openServer());
  }

  /// Setzt sich an den Tisch unter [address].
  LanSession.join({
    required this.name,
    required this.token,
    required this._address,
    required this.pace,
    required this.quickSelect,
    this._port = lanPort,
    this.joinTimeout = const Duration(seconds: 12),
  }) : loadWeb = _loadWebBundle,
       host = null {
    unawaited(_connect());
  }

  final String name;
  final String token;
  final double Function() pace;
  final bool Function() quickSelect;

  /// Nur beim Gastgeber gesetzt.
  final TableHost? host;
  bool get isHost => host != null;

  final String? _address;
  final int _port;

  /// So lange wird der erste Verbindungsaufbau wiederholt, z. B. solange
  /// iOS noch nach der Erlaubnis für das lokale Netzwerk fragt.
  final Duration joinTimeout;

  LobbyView? lobby;

  /// Die laufende Partie; `null` im Warteraum.
  HostedTable? game;

  /// Endgültiges Problem: Der Tisch ist für uns vorbei.
  LanProblem? problem;

  /// Verbindung gerade weg, wird aber laufend neu versucht.
  bool reconnecting = false;

  /// Code zum Beitreten, sobald der Tisch im WLAN erreichbar ist.
  String? code;

  /// Adresse, unter der man im Browser mitspielen kann.
  String? browserUrl;

  /// Der Gastgeber ist in keinem WLAN.
  bool noNetwork = false;

  final Future<WebBundle?> Function() loadWeb;
  WebBundle? _web;

  TableLink? _link;
  LanServer? _server;
  final _announcement = LanAnnouncement();
  Timer? _retry;
  bool _disposed = false;
  bool _opening = false;

  bool get _done => _disposed || problem != null;

  /// Port, unter dem der eigene Tisch erreichbar ist (für Tests).
  int? get serverPort => _server?.port;

  // --- Gastgeber -----------------------------------------------------------

  Future<void> _openServer() async {
    if (_opening || _done) return;
    _opening = true;
    try {
      _web ??= await loadWeb();
      _server = await LanServer.open(host!.connect, port: _port, web: _web);
    } on Exception catch (e) {
      debugPrint('Tisch lässt sich nicht öffnen: $e');
      _fail(LanProblem.portBusy);
      return;
    } finally {
      _opening = false;
    }
    if (_done) {
      await _server!.close();
      return;
    }
    await refreshAddress();
  }

  /// Ermittelt Adresse und Code neu, z. B. nach dem Wechsel des WLANs.
  Future<void> refreshAddress() async {
    final server = _server;
    if (server == null) return;
    final address = await localAddress();
    if (_done || server != _server) return;
    code = address == null ? null : encodeTableCode(address);
    browserUrl = address == null || _web == null
        ? null
        : 'http://$address:${server.port}';
    noNetwork = address == null;
    notifyListeners();
    await _announcement.stop();
    if (address != null && !_done) {
      await _announcement.start(
        lobby?.people.first.name ?? name,
        address,
        server.port,
      );
    }
    if (_done) await _announcement.stop();
  }

  /// Nach einer Pause der App nimmt iOS keine neuen Verbindungen mehr an,
  /// darum wird der Tisch neu geöffnet. Karten und Plätze bleiben erhalten.
  Future<void> resumed() async {
    if (_done) return;
    if (!isHost) {
      if (reconnecting) unawaited(_connect());
      return;
    }
    final old = _server;
    if (old == null) return;
    _server = null;
    await old.close();
    await _openServer();
  }

  // --- Verbindung ----------------------------------------------------------

  final Stopwatch _joining = Stopwatch()..start();
  bool _connecting = false;

  Future<void> _connect() async {
    if (_done || _connecting || _link != null) return;
    _retry?.cancel();
    _connecting = true;
    try {
      final link = await connectTo(_address!, _port);
      if (_done) {
        link.close();
        return;
      }
      _attach(link);
    } on Object catch (e) {
      debugPrint('Tisch nicht erreichbar: $e');
      _tryAgain();
    } finally {
      _connecting = false;
    }
  }

  void _attach(TableLink link) {
    _link = link;
    link.messages.listen(
      (json) {
        if (!identical(link, _link) || _done) return;
        try {
          _onMessage(HostMessage.parse(json));
        } on FormatException catch (e) {
          debugPrint('$e');
        }
      },
      onError: (Object _) {},
      onDone: () {
        if (!identical(link, _link)) return;
        _link = null;
        _tryAgain();
      },
    );
    link.send(HelloMessage(name: name, token: token).toJson());
  }

  void _tryAgain() {
    if (_done || isHost) return;
    final neverSeated = lobby == null && game == null;
    if (neverSeated && _joining.elapsed >= joinTimeout) {
      _fail(LanProblem.unreachable);
      return;
    }
    if (!neverSeated) {
      reconnecting = true;
      notifyListeners();
    }
    _retry?.cancel();
    _retry = Timer(const Duration(seconds: 1), _connect);
  }

  void _onMessage(HostMessage message) {
    switch (message) {
      case LobbyMessage(lobby: final l):
        reconnecting = false;
        lobby = l;
        _endGame();
      case SnapshotMessage(game: final id, :final body):
        reconnecting = false;
        final running = game;
        if (running != null) {
          running.receive(body);
        } else {
          final kind = GameKind.byId(id);
          if (kind == null) {
            _fail(LanProblem.version);
            return;
          }
          game = _createTable(kind, id, body);
        }
      case SaidMessage(:final seat, :final taunt):
        game?.taunts.say(seat, taunt);
        return;
      case RejectedMessage(:final reason):
        _fail(switch (reason) {
          Rejection.version => LanProblem.version,
          Rejection.full => LanProblem.full,
          Rejection.running => LanProblem.running,
          Rejection.elsewhere => LanProblem.elsewhere,
        });
        return;
      case ClosedMessage():
        _fail(LanProblem.closed);
        return;
    }
    notifyListeners();
  }

  HostedTable _createTable(
    GameKind kind,
    String id,
    Map<String, Object?> body,
  ) {
    void send(PlayerMessage m) => _link?.send(m.toJson());
    return switch (kind) {
      GameKind.praesident => LanController(
        first: parseMessage(() => TableSnapshot.fromJson(body)),
        send: send,
        onNextRound: host?.nextRound,
        pace: pace,
        quickSelect: quickSelect,
      ),
      GameKind.whist when id == DuelGame.gameId => DuelController(
        first: DuelSnapshot.fromJson(body),
        send: send,
        onNextRound: host?.nextRound,
        pace: () => min(1, pace()),
      ),
      GameKind.whist when id == KnockoutGame.gameId => KnockoutController(
        first: KnockoutSnapshot.fromJson(body),
        send: send,
        onNextRound: host?.nextRound,
        pace: () => min(1, pace()),
      ),
      GameKind.whist when id == SoloGame.gameId => SoloController(
        first: SoloSnapshot.fromJson(body),
        send: send,
        onNextRound: host?.nextRound,
        pace: () => min(1, pace()),
      ),
      GameKind.whist => WhistController(
        first: WhistSnapshot.fromJson(body),
        send: send,
        onNextRound: host?.nextRound,
        // Langsamer als der Gastgeber darf die Anzeige nicht laufen.
        pace: () => min(1, pace()),
      ),
      GameKind.schnapsen when id != SchnapsenGame.gameId => ContractController(
        first: ContractSnapshot.fromJson(body),
        send: send,
        onNextRound: host?.nextRound,
        pace: () => min(1, pace()),
      ),
      GameKind.schnapsen => SchnapsenController(
        first: SchnapsenSnapshot.fromJson(body),
        send: send,
        onNextRound: host?.nextRound,
        pace: () => min(1, pace()),
      ),
    };
  }

  void _endGame() {
    final old = game;
    game = null;
    // Erst freigeben, wenn die Oberfläche die Partie nicht mehr zeigt.
    if (old != null) scheduleMicrotask(old.dispose);
  }

  void _fail(LanProblem reason) {
    if (_done) return;
    problem = reason;
    _shutDown();
    notifyListeners();
  }

  void _shutDown() {
    _retry?.cancel();
    final link = _link;
    _link = null;
    host?.close();
    link?.close();
    unawaited(_server?.close());
    unawaited(_announcement.stop());
  }

  /// Verlässt den Tisch; beim Gastgeber ist er damit für alle zu.
  @override
  void dispose() {
    if (!_done && !isHost) _link?.send(const LeaveMessage().toJson());
    _disposed = true;
    _shutDown();
    game?.dispose();
    super.dispose();
  }
}
