import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:card_core/card_core.dart';
import 'package:flutter/foundation.dart';

import 'packing.dart';

/// Überträgt Tischnachrichten über einen Bluetooth-Kanal.
///
/// Der Kanal liefert alle Bytes in ihrer Reihenfolge, aber in beliebigen
/// Stücken. Darum steht vor jeder gepackten Nachricht ihre Länge in vier
/// Bytes. Eine leere Nachricht ist ein Lebenszeichen.
class BluetoothLink implements TableLink {
  BluetoothLink({
    required this._write,
    required this._hangUp,
    this.heartbeat = const Duration(seconds: 5),
  }) {
    _heard.start();
    _beat = Timer.periodic(heartbeat, (_) => _check());
  }

  /// Wie im WLAN, siehe `WebSocketLink`.
  static const _maxLength = 64 * 1024;

  final void Function(Uint8List bytes) _write;
  final void Function() _hangUp;

  /// So oft melden sich beide Seiten. Nach drei stillen Runden gilt die
  /// Verbindung als verloren.
  final Duration heartbeat;

  late final Timer _beat;
  final _heard = Stopwatch();
  final _packer = Packer();
  final _unpacker = Unpacker(maxLength: _maxLength);
  final _messages = StreamController<Map<String, Object?>>();
  final _incoming = BytesBuilder();
  bool _closed = false;

  @override
  Stream<Map<String, Object?>> get messages => _messages.stream;

  @override
  void send(Map<String, Object?> message) {
    if (_closed) return;
    final packed = _packer.pack(utf8.encode(jsonEncode(message)));
    _write(_frame(packed));
  }

  static Uint8List _frame(Uint8List content) {
    final frame = Uint8List(4 + content.length);
    ByteData.sublistView(frame).setUint32(0, content.length);
    frame.setAll(4, content);
    return frame;
  }

  /// Bytes von der anderen Seite.
  void received(Uint8List bytes) {
    if (_closed) return;
    _heard.reset();
    _incoming.add(bytes);
    if (_incoming.length < 4) return;
    final all = _incoming.takeBytes();
    final view = ByteData.sublistView(all);
    var at = 0;
    try {
      while (all.length - at >= 4) {
        final length = view.getUint32(at);
        if (length > _maxLength) {
          throw const FormatException('Nachricht zu lang');
        }
        if (all.length - at - 4 < length) break;
        at += 4;
        if (length > 0) _open(Uint8List.sublistView(all, at, at + length));
        at += length;
        if (_closed) return;
      }
    } on Exception catch (e) {
      // Ab hier passt nichts mehr zusammen, nur eine neue Verbindung hilft.
      debugPrint('Bluetooth-Verbindung gestört: $e');
      close();
      return;
    }
    _incoming.add(Uint8List.sublistView(all, at));
  }

  void _open(Uint8List packed) {
    final text = utf8.decode(_unpacker.unpack(packed));
    final message = decodeLinkText(text, maxLength: _maxLength);
    if (message != null) _messages.add(message);
  }

  void _check() {
    if (_heard.elapsed >= heartbeat * 3) {
      close();
    } else {
      _write(_frame(Uint8List(0)));
    }
  }

  /// Die Verbindung ist weg.
  void gone() {
    if (_closed) return;
    _closed = true;
    _beat.cancel();
    unawaited(_messages.close());
  }

  /// Was schon geschickt ist, kommt noch an.
  @override
  void close() {
    if (_closed) return;
    gone();
    _hangUp();
  }
}
