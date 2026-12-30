import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:card_core/card_core.dart';

/// Größte Nachricht, die ein Spieler schicken darf: sein Foto. Die längsten
/// Züge brauchen nur einen Bruchteil davon.
const int maxPlayerMessage = maxPhotoLength + 1024;

/// Die Verbindung zu einem Gerät übers Internet.
///
/// Anders als im WLAN kann hier jeder anklopfen. Wer zu viel schickt oder
/// sich nicht vorstellt, fliegt deshalb hinaus.
class SocketLink implements TableLink {
  SocketLink(
    this._socket, {
    required this.onMessage,
    required Duration introduction,
    required this.perSecond,
  }) {
    _socket.pingInterval = const Duration(seconds: 10);
    _silence = Timer(introduction, close);
  }

  final WebSocket _socket;

  /// Siehe `ServerLimits.messagesPerSecond`.
  final int perSecond;
  int get _burst => perSecond * 4;

  /// Meldet jedes Lebenszeichen des Spielers.
  final void Function() onMessage;

  late final Timer _silence;
  final Stopwatch _clock = Stopwatch()..start();
  late double _allowance = _burst.toDouble();
  bool _closed = false;

  @override
  late final Stream<Map<String, Object?>> messages = _socket
      .where(_withinLimit)
      .map((data) => decodeLinkText(data, maxLength: maxPlayerMessage))
      .where((m) => m != null)
      .cast<Map<String, Object?>>()
      .map((message) {
        _silence.cancel();
        onMessage();
        return message;
      });

  bool _withinLimit(Object? _) {
    if (_closed) return false;
    final earned = _clock.elapsedMicroseconds / 1e6 * perSecond;
    _clock.reset();
    _allowance = (_allowance + earned).clamp(0, _burst) - 1;
    if (_allowance >= 0) return true;
    close();
    return false;
  }

  @override
  void send(Map<String, Object?> message) {
    if (_closed || _socket.readyState != WebSocket.open) return;
    _socket.add(jsonEncode(message));
  }

  @override
  void close() {
    if (_closed) return;
    _closed = true;
    _silence.cancel();
    unawaited(_socket.close().catchError((Object _) {}));
  }
}
