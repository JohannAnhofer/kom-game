import 'dart:async';

/// Eine Verbindung zwischen Tischleitung und Spieler, unabhängig vom
/// Transportweg (WLAN, später Internet oder Bluetooth).
///
/// Nachrichten sind JSON-Objekte. [messages] endet, wenn die Verbindung weg
/// ist.
abstract interface class TableLink {
  Stream<Map<String, Object?>> get messages;

  /// Ist die Verbindung schon zu, geht die Nachricht still verloren.
  void send(Map<String, Object?> message);

  void close();
}

/// Zwei direkt verbundene Enden: So sitzt der Gastgeber am eigenen Tisch,
/// ohne den Umweg über das Netz.
(TableLink, TableLink) localLinks() {
  final toHost = StreamController<Map<String, Object?>>();
  final toPlayer = StreamController<Map<String, Object?>>();
  void close() {
    toHost.close();
    toPlayer.close();
  }

  return (
    _LocalLink(toHost.stream, toPlayer, close),
    _LocalLink(toPlayer.stream, toHost, close),
  );
}

class _LocalLink implements TableLink {
  _LocalLink(this.messages, this._out, this._close);

  @override
  final Stream<Map<String, Object?>> messages;
  final StreamController<Map<String, Object?>> _out;
  final void Function() _close;

  @override
  void send(Map<String, Object?> message) {
    if (!_out.isClosed) _out.add(message);
  }

  @override
  void close() => _close();
}
