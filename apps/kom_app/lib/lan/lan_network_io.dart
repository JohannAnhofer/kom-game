import 'dart:io';

import 'package:praesident_core/praesident_core.dart';
import 'package:web_socket_channel/io.dart';

import 'web_bundle.dart';
import 'web_socket_link.dart';

const bool canHost = true;
const bool canJoin = true;

/// So oft prüfen beide Seiten, ob die Verbindung noch lebt.
const _ping = Duration(seconds: 5);

Future<TableLink> connectTo(String host, int port) async {
  final channel = IOWebSocketChannel.connect(
    Uri(scheme: 'ws', host: host, port: port),
    pingInterval: _ping,
    connectTimeout: const Duration(seconds: 4),
  );
  await channel.ready;
  return WebSocketLink(channel);
}

/// Nimmt auf dem Handy des Gastgebers Verbindungen aus dem WLAN an.
class LanServer {
  LanServer._(this._server);

  /// Liefert Browsern die Web-Version aus [web], falls vorhanden.
  static Future<LanServer> open(
    void Function(TableLink) onConnect, {
    required int port,
    WebBundle? web,
  }) async {
    final server = await HttpServer.bind(InternetAddress.anyIPv4, port);
    server.listen((request) async {
      try {
        if (!WebSocketTransformer.isUpgradeRequest(request)) {
          await _serve(request, web);
          return;
        }
        final socket = await WebSocketTransformer.upgrade(request);
        socket.pingInterval = _ping;
        onConnect(WebSocketLink(IOWebSocketChannel(socket)));
      } on Exception {
        // Verbindung schon beim Aufbau abgebrochen.
      }
    }, onError: (Object _) {});
    return LanServer._(server);
  }

  static Future<void> _serve(HttpRequest request, WebBundle? web) async {
    final response = request.response;
    final path = request.uri.path;
    final head = request.method == 'HEAD';
    final file = (head || request.method == 'GET') && path.startsWith('/')
        ? (web?[path])
        : null;
    if (file == null) {
      response.statusCode = HttpStatus.notFound;
    } else {
      response.headers
        ..set(HttpHeaders.contentTypeHeader, contentTypeOf(path))
        ..set(HttpHeaders.contentEncodingHeader, 'gzip')
        // Nach einem Update des Gastgebers darf nichts Altes übrig bleiben.
        ..set(HttpHeaders.cacheControlHeader, 'no-store')
        ..contentLength = file.length;
      if (!head) response.add(file);
    }
    await response.close();
  }

  final HttpServer _server;

  int get port => _server.port;

  /// Nimmt nichts Neues mehr an; stehende Verbindungen laufen weiter.
  Future<void> close() => _server.close();
}

/// Die eigene Adresse im WLAN oder im eigenen Hotspot.
Future<String?> localAddress() async {
  final interfaces = await NetworkInterface.list(
    type: InternetAddressType.IPv4,
  );
  return pickLanAddress([
    for (final i in interfaces)
      for (final a in i.addresses) (i.name, a.address),
  ]);
}

/// Wählt aus Paaren von Schnittstelle und IPv4-Adresse die wahrscheinlichste
/// WLAN-Adresse. VPN und Mobilfunk haben oft auch private Adressen, dort
/// erreichen die Mitspieler das Handy aber nicht.
String? pickLanAddress(List<(String, String)> candidates) {
  int rank((String, String) candidate) {
    final (name, address) = candidate;
    final parts = [for (final p in address.split('.')) int.parse(p)];
    final private =
        parts[0] == 10 ||
        (parts[0] == 172 && parts[1] >= 16 && parts[1] < 32) ||
        (parts[0] == 192 && parts[1] == 168);
    final tunnel = RegExp(
      r'^(utun|tun|tap|ppp|ipsec|wg|pdp_ip|rmnet|ccmni|docker|veth|vEthernet)',
    ).hasMatch(name);
    final wifi = RegExp(
      r'^(en0$|wlan|swlan|ap|bridge100|wi-?fi|wlp)',
      caseSensitive: false,
    ).hasMatch(name);
    return (tunnel ? 0 : 4) + (private ? 2 : 0) + (wifi ? 1 : 0);
  }

  // Mindestens eine private Adresse außerhalb eines Tunnels.
  final usable = candidates.where((c) => rank(c) >= 6).toList()
    ..sort((a, b) => rank(b) - rank(a));
  return usable.firstOrNull?.$2;
}
