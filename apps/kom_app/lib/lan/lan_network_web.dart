import 'package:praesident_core/praesident_core.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import 'web_bundle.dart';
import 'web_socket_link.dart';

const bool canHost = false;

/// Seiten über https dürfen keine unverschlüsselten Verbindungen ins WLAN
/// aufbauen. Nur eine lokal gestartete Web-Version kann beitreten.
final bool canJoin = Uri.base.scheme == 'http';

/// Wie lange der Aufbau dauern darf, bestimmt hier der Browser.
Future<TableLink> connectTo(Uri address, {required Duration timeout}) async {
  final channel = WebSocketChannel.connect(address);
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
