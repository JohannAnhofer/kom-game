import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show ImageProvider;
import 'package:kom_games/kom_games.dart';
import 'package:krone_core/krone_core.dart';
import 'package:praesident_core/praesident_core.dart';
import 'package:schnapsen_core/schnapsen_core.dart';
import 'package:whist_core/whist_core.dart';

import '../bluetooth/bluetooth.dart';
import '../card_table_controller.dart';
import '../contract_controller.dart';
import '../duel_controller.dart';
import '../knockout_controller.dart';
import '../krone_controller.dart';
import '../player_photo.dart';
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

  /// Nur online: Den Tisch gibt es nicht oder nicht mehr.
  unknownTable,

  /// Nur online: Der Server hat keinen Platz für einen weiteren Tisch.
  crowded,
}

/// Worüber die Geräte am gemeinsamen Tisch verbunden sind.
enum TableRoute { wifi, bluetooth, online }

/// Die eigene Teilnahme an einem gemeinsamen Tisch: hält die Verbindung und
/// reicht Stände an die Oberfläche weiter.
///
/// Im WLAN und über Bluetooth läuft der Tisch auf dem Gerät des Gastgebers,
/// online auf dem Server. Dort ist auch der Gastgeber nur verbunden, und seine
/// Rolle kann auf andere übergehen, siehe [leads].
class LanSession extends ChangeNotifier {
  /// Eröffnet einen Tisch auf diesem Gerät. Mit [watching] spielt es selbst
  /// nicht mit, sondern zeigt den Tisch für alle, z. B. auf dem Fernseher.
  LanSession.host({
    required this.name,
    required this.token,
    this.picture,
    required TableGame tableGame,
    required int size,
    required this.pace,
    required this.quickSelect,
    this._port = lanPort,
    Duration grace = const Duration(seconds: 20),
    double hostPace = 1,
    this.loadWeb = _loadWebBundle,
    this.watching = false,
    this._bluetooth,
  }) : _address = null,
       _setup = null,
       _tableId = null,
       route = _bluetooth == null ? TableRoute.wifi : TableRoute.bluetooth,
       joinTimeout = Duration.zero,
       host = TableHost(
         size: size,
         game: tableGame,
         grace: grace,
         pace: (() => hostPace),
         // Wer zuerst da war, hat auch die Tasten des Gastgebers.
         hostGrace: watching ? const Duration(minutes: 1) : null,
       ) {
    final (hostEnd, playerEnd) = localLinks();
    watching ? host!.watch(hostEnd) : host!.connect(hostEnd);
    _attach(playerEnd);
    unawaited(_openServer());
  }

  /// Setzt sich an den Tisch unter [address].
  LanSession.join({
    required this.name,
    required this.token,
    this.picture,
    required String address,
    required this.pace,
    required this.quickSelect,
    this._port = lanPort,
    this.joinTimeout = const Duration(seconds: 12),
  }) : _address = Uri(scheme: 'ws', host: address, port: _port),
       _setup = null,
       _tableId = null,
       _bluetooth = null,
       route = TableRoute.wifi,
       loadWeb = _loadWebBundle,
       watching = false,
       host = null {
    unawaited(_connect());
  }

  /// Setzt sich über Bluetooth an den Tisch mit der Kennung [tableId].
  LanSession.joinBluetooth({
    required this.name,
    required this.token,
    this.picture,
    required String this._tableId,
    required this.pace,
    required this.quickSelect,
    required Bluetooth this._bluetooth,
    this.joinTimeout = const Duration(seconds: 20),
  }) : _address = null,
       _setup = null,
       _port = 0,
       route = TableRoute.bluetooth,
       loadWeb = _loadWebBundle,
       watching = false,
       host = null {
    unawaited(_connect());
  }

  /// Eröffnet einen Tisch auf dem Online-Server.
  LanSession.openOnline({
    required this.name,
    required this.token,
    this.picture,
    required Uri server,
    required TableSetup this._setup,
    required this.pace,
    required this.quickSelect,
    this.joinTimeout = const Duration(seconds: 20),
  }) : _address = server,
       _port = 0,
       _tableId = null,
       _bluetooth = null,
       route = TableRoute.online,
       loadWeb = _loadWebBundle,
       watching = false,
       host = null {
    unawaited(_connect());
  }

  /// Setzt sich an den Tisch mit dem Code [code] auf dem Online-Server.
  LanSession.joinOnline({
    required this.name,
    required this.token,
    this.picture,
    required Uri server,
    required String this.code,
    required this.pace,
    required this.quickSelect,
    this.joinTimeout = const Duration(seconds: 20),
  }) : _address = server,
       _setup = null,
       _port = 0,
       _tableId = null,
       _bluetooth = null,
       route = TableRoute.online,
       loadWeb = _loadWebBundle,
       watching = false,
       host = null {
    unawaited(_connect());
  }

  final String name;
  final String token;

  /// Das eigene Bild für die anderen, siehe [isPicture].
  final String? picture;
  final double Function() pace;
  final bool Function() quickSelect;

  /// Nur gesetzt, wenn der Tisch auf diesem Gerät läuft.
  final TableHost? host;
  bool get isHost => host != null;

  /// Dieses Gerät hat keinen Platz am Tisch und sieht keine Handkarten.
  final bool watching;

  final TableRoute route;

  /// Ob der Tisch auf dem Online-Server steht.
  bool get isOnline => route == TableRoute.online;

  /// Nur gesetzt, wenn dieser Tisch über Bluetooth läuft.
  final Bluetooth? _bluetooth;

  /// Der Tisch eines anderen, an den wir uns über Bluetooth setzen.
  final String? _tableId;

  /// Der Online-Server; `null` im WLAN.
  Uri? get server => isOnline ? _address : null;

  /// Ob dieser Spieler gerade der Gastgeber ist und die Partie startet.
  bool leads = false;

  /// Wohin verbunden wird: im WLAN das Gerät des Gastgebers, online der
  /// Server.
  final Uri? _address;

  /// Die Partie für einen Online-Tisch, den dieses Gerät eröffnet.
  final TableSetup? _setup;
  final int _port;

  /// So lange wird der erste Verbindungsaufbau wiederholt, z. B. solange
  /// iOS noch nach der Erlaubnis für das lokale Netzwerk fragt.
  final Duration joinTimeout;

  LobbyView? lobby;

  /// Fotos am Tisch nach ihrer Kennung, bei jedem neuen eine neue Liste.
  Map<String, ImageProvider> photos = const {};

  /// Die laufende Partie; `null` im Warteraum.
  HostedTable? game;

  /// Endgültiges Problem: Der Tisch ist für uns vorbei.
  LanProblem? problem;

  /// Verbindung gerade weg, wird aber laufend neu versucht.
  bool reconnecting = false;

  /// Code zum Beitreten, sobald der Tisch erreichbar ist.
  String? code;

  /// Adresse, unter der man im Browser mitspielen kann.
  String? browserUrl;

  /// Der Gastgeber ist in keinem WLAN.
  bool noNetwork = false;

  final Future<WebBundle?> Function() loadWeb;
  WebBundle? _web;

  TableLink? _link;

  /// Über diese Leitung ist das eigene Bild schon hinausgegangen.
  TableLink? _introducedOn;
  LanServer? _server;
  final _announcement = LanAnnouncement();
  Timer? _retry;
  bool _disposed = false;
  bool _opening = false;

  /// Der eigene Tisch wird gerade über Bluetooth angeboten.
  bool _offered = false;

  bool get _done => _disposed || problem != null;

  /// Port, unter dem der eigene Tisch erreichbar ist (für Tests).
  int? get serverPort => _server?.port;

  // --- Gastgeber -----------------------------------------------------------

  Future<void> _openServer() async {
    if (_opening || _done) return;
    _opening = true;
    final bluetooth = _bluetooth;
    if (bluetooth != null) {
      final again = _offered;
      _offered = true;
      try {
        await bluetooth.open(name, host!.connect);
      } on Exception catch (e) {
        debugPrint('Tisch lässt sich nicht anbieten: $e');
        // Stand er schon, geht es weiter, sobald Bluetooth wieder an ist.
        if (!again) _fail(LanProblem.portBusy);
      } finally {
        _opening = false;
      }
      return;
    }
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
        watching ? name : lobby?.people.first.name ?? name,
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
    if (_bluetooth != null) {
      await _openServer();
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

  Uri get _target {
    final address = _address!;
    if (!isOnline) return address;
    final code = this.code;
    return address.replace(
      pathSegments: [
        ...address.pathSegments.where((s) => s.isNotEmpty),
        'tische',
        ?code,
      ],
      queryParameters: code == null
          ? {'setup': jsonEncode(_setup!.toJson())}
          : null,
    );
  }

  Future<void> _connect() async {
    if (_done || _connecting || _link != null) return;
    _retry?.cancel();
    _connecting = true;
    try {
      final link = await switch (_bluetooth) {
        final bluetooth? => bluetooth.join(
          _tableId!,
          timeout: const Duration(seconds: 8),
        ),
        null => connectTo(
          _target,
          timeout: Duration(seconds: isOnline ? 10 : 4),
        ),
      };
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
    if (!watching) link.send(HelloMessage(name: name, token: token).toJson());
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
        leads = l.youLead;
        // Ab jetzt führt jede neue Verbindung an genau diesen Tisch.
        if (isOnline) code = l.code;
        _introduce(l);
        _endGame();
      case SnapshotMessage(game: final id, :final body, :final youLead):
        reconnecting = false;
        leads = youLead;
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
      case PhotoMessage(:final id, :final data):
        photos = {...photos, id: ?imageOfPicture(data)};
      case SaidMessage(:final seat, :final taunt):
        game?.taunts.say(seat, taunt);
        return;
      case RejectedMessage(:final reason):
        _fail(switch (reason) {
          Rejection.version => LanProblem.version,
          Rejection.full => LanProblem.full,
          Rejection.running => LanProblem.running,
          Rejection.elsewhere => LanProblem.elsewhere,
          Rejection.unknown => LanProblem.unknownTable,
          Rejection.crowded => LanProblem.crowded,
        });
        return;
      case ClosedMessage():
        _fail(LanProblem.closed);
        return;
    }
    notifyListeners();
  }

  void _introduce(LobbyView lobby) {
    final own = picture;
    if (own == null || !lobby.takesPictures || _introducedOn == _link) return;
    _introducedOn = _link;
    if (!watching) _link?.send(PictureMessage(own).toJson());
  }

  /// Eine Taste des Gastgebers.
  void command(HostAction action, [int? value]) =>
      _link?.send(HostCommand(action, value).toJson());

  HostedTable _createTable(
    GameKind kind,
    String id,
    Map<String, Object?> body,
  ) {
    void send(PlayerMessage m) => _link?.send(m.toJson());
    void nextRound() {
      if (leads) command(HostAction.nextRound);
    }

    return switch (kind) {
      GameKind.praesident => LanController(
        first: parseMessage(() => TableSnapshot.fromJson(body)),
        send: send,
        onNextRound: nextRound,
        watching: watching,
        pace: pace,
        quickSelect: quickSelect,
      ),
      GameKind.whist when id == DuelGame.gameId => DuelController(
        first: DuelSnapshot.fromJson(body),
        send: send,
        onNextRound: nextRound,
        watching: watching,
        pace: () => min(1, pace()),
      ),
      GameKind.whist when id == KnockoutGame.gameId => KnockoutController(
        first: KnockoutSnapshot.fromJson(body),
        send: send,
        onNextRound: nextRound,
        watching: watching,
        pace: () => min(1, pace()),
      ),
      GameKind.whist when id == SoloGame.gameId => SoloController(
        first: SoloSnapshot.fromJson(body),
        send: send,
        onNextRound: nextRound,
        watching: watching,
        pace: () => min(1, pace()),
      ),
      GameKind.whist => WhistController(
        first: WhistSnapshot.fromJson(body),
        send: send,
        onNextRound: nextRound,
        watching: watching,
        // Langsamer als der Gastgeber darf die Anzeige nicht laufen.
        pace: () => min(1, pace()),
      ),
      GameKind.schnapsen when id != SchnapsenGame.gameId => ContractController(
        first: ContractSnapshot.fromJson(body),
        send: send,
        onNextRound: nextRound,
        watching: watching,
        pace: () => min(1, pace()),
      ),
      GameKind.schnapsen => SchnapsenController(
        first: SchnapsenSnapshot.fromJson(body),
        send: send,
        onNextRound: nextRound,
        watching: watching,
        pace: () => min(1, pace()),
      ),
      GameKind.krone => KroneController(
        first: KroneSnapshot.fromJson(body),
        send: send,
        onNextRound: nextRound,
        watching: watching,
        pace: () => min(1, pace()),
        quickSelect: quickSelect,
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
    if (_offered) _bluetooth!.close(host!.connect);
    _offered = false;
    if (_connecting) _bluetooth?.stopJoining();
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
