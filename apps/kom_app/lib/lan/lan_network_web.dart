import 'package:praesident_core/praesident_core.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import 'web_bundle.dart';
import 'web_socket_link.dart';

const bool canHost = false;

/// Seiten über https dürfen keine unverschlüsselten Verbindungen ins WLAN
/// aufbauen. Nur eine lokal gestartete Web-Version kann beitreten.
final bool canJoin = Uri.base.scheme == 'http';

Future<TableLink> connectTo(String host, int port) async {
  final channel = WebSocketChannel.connect(
    Uri(scheme: 'ws', host: host, port: port),
  );
  await channel.ready;
  return WebSocketLink(channel);
}

class LanServer {
  static Future<LanServer> open(
    void Function(TableLink) onConnect, {
    required int port,
    WebBundle? web,
  }) => throw UnsupportedError('Im Browser kann man keinen Tisch eröffnen');

  int get port => throw UnsupportedError('');
  Future<void> close() async {}
}

Future<String?> localAddress() async => null;
