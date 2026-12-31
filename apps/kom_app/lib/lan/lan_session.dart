import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:card_core/card_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show ImageProvider;
import 'package:kom_games/kom_games.dart';

import '../bluetooth/bluetooth.dart';
import '../game_tables.dart';
import '../hosted_table_controller.dart';
import '../player_photo.dart';
import 'lan_discovery.dart';
import 'lan_network.dart';
import 'table_code.dart';
import 'table_player.dart';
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
  LanSession._(
    this.player,
    this.route, {
    this.host,
    this.watching = false,
    this._address,
    this._setup,
    this.code,
    this._tableId,
    this._bluetooth,
    this._port = lanPort,
    this.joinTimeout = Duration.zero,
    this._loadWeb = _loadWebBundle,
  });

  /// Eröffnet einen Tisch auf diesem Gerät. Mit [watching] spielt es selbst
  /// nicht mit, sondern zeigt den Tisch für alle, z. B. auf dem Fernseher.
  factory LanSession.host(
    TablePlayer player, {
    required TableGame tableGame,
    required int size,
    int port = lanPort,
    Duration grace = const Duration(seconds: 20),
    double hostPace = 1,
    Future<WebBundle?> Function() loadWeb = _loadWebBundle,
    bool watching = false,
    Bluetooth? bluetooth,
  }) => LanSession._(
    player,
    bluetooth == null ? TableRoute.wifi : TableRoute.bluetooth,
    host: TableHost(
      size: size,
      game: tableGame,
      grace: grace,
      pace: () => hostPace,
      // Wer zuerst da war, hat auch die Tasten des Gastgebers.
      hostGrace: watching ? const Duration(minutes: 1) : null,
    ),
    watching: watching,
    port: port,
    loadWeb: loadWeb,
    bluetooth: bluetooth,
  ).._open();

  /// Setzt sich an den Tisch unter [address].
  factory LanSession.join(
    TablePlayer player, {
    required String address,
    int port = lanPort,
    Duration joinTimeout = const Duration(seconds: 12),
  }) => LanSession._(
    player,
    TableRoute.wifi,
    address: Uri(scheme: 'ws', host: address, port: port),
    joinTimeout: joinTimeout,
  ).._connect();

  /// Setzt sich über Bluetooth an den Tisch mit der Kennung [tableId].
  factory LanSession.joinBluetooth(
    TablePlayer player, {
    required String tableId,
    required Bluetooth bluetooth,
    Duration joinTimeout = const Duration(seconds: 20),
  }) => LanSession._(
    player,
    TableRoute.bluetooth,
    tableId: tableId,
    bluetooth: bluetooth,
    joinTimeout: joinTimeout,
  ).._connect();

  /// Eröffnet einen Tisch auf dem Online-Server.
  factory LanSession.openOnline(
    TablePlayer player, {
    required Uri server,
    required TableSetup setup,
    Duration joinTimeout = const Duration(seconds: 20),
  }) => LanSession._(
    player,
    TableRoute.online,
    address: server,
    setup: setup,
    joinTimeout: joinTimeout,
  ).._connect();

  /// Setzt sich an den Tisch mit dem Code [code] auf dem Online-Server.
  factory LanSession.joinOnline(
    TablePlayer player, {
    required Uri server,
    required String code,
    Duration joinTimeout = const Duration(seconds: 20),
  }) => LanSession._(
    player,
    TableRoute.online,
    address: server,
    code: code,
    joinTimeout: joinTimeout,
  ).._connect();

  /// Setzt sich an den eigenen Tisch und lässt die anderen herein.
  void _open() {
    final (hostEnd, playerEnd) = localLinks();
    watching ? host!.watch(hostEnd) : host!.connect(hostEnd);
    _attach(playerEnd);
    unawaited(_openServer());
  }

  /// Der Mensch vor diesem Gerät.
  final TablePlayer player;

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
  HostedTableController? game;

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

  final Future<WebBundle?> Function() _loadWeb;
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
        await bluetooth.open(player.name, host!.connect);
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
      _web ??= await _loadWeb();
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
        watching ? player.name : lobby?.people.first.name ?? player.name,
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
    if (watching) return;
    link.send(HelloMessage(name: player.name, token: player.token).toJson());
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
          game = _openTable(id, body);
          if (game == null) {
            _fail(LanProblem.version);
            return;
          }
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
    final own = player.picture;
    if (own == null || !lobby.takesPictures || _introducedOn == _link) return;
    _introducedOn = _link;
    if (!watching) _link?.send(PictureMessage(own).toJson());
  }

  /// Eine Taste des Gastgebers.
  void command(HostAction action, [int? value]) =>
      _link?.send(HostCommand(action, value).toJson());

  HostedTableController? _openTable(String id, Map<String, Object?> body) =>
      openTable(
        id,
        body,
        send: (m) => _link?.send(m.toJson()),
        onNextRound: () {
          if (leads) command(HostAction.nextRound);
        },
        watching: watching,
        // Langsamer als der Gastgeber darf die Anzeige nicht laufen.
        pace: () => min(1, player.pace()),
        quickSelect: player.quickSelect,
      );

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
