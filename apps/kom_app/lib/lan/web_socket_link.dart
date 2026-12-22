import 'dart:async';
import 'dart:convert';

import 'package:praesident_core/praesident_core.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

/// Überträgt Tischnachrichten als JSON-Text über einen WebSocket.
class WebSocketLink implements TableLink {
  WebSocketLink(this._channel);

  /// Mehr braucht keine Nachricht; größere werden verworfen.
  static const _maxLength = 64 * 1024;

  final WebSocketChannel _channel;
  bool _closed = false;

  @override
  late final Stream<Map<String, Object?>> messages = _channel.stream
      .map(_decode)
      .where((m) => m != null)
      .cast<Map<String, Object?>>();

  static Map<String, Object?>? _decode(Object? data) {
    if (data is! String || data.length > _maxLength) return null;
    try {
      final json = jsonDecode(data);
      return json is Map<String, Object?> ? json : null;
    } on FormatException {
      return null;
    }
  }

  @override
  void send(Map<String, Object?> message) {
    if (_closed || _channel.closeCode != null) return;
    _channel.sink.add(jsonEncode(message));
  }

  @override
  void close() {
    if (_closed) return;
    _closed = true;
    unawaited(_channel.sink.close());
  }
}
