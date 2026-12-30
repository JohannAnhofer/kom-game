import 'dart:io';
import 'dart:typed_data';

/// Packt die Nachrichten einer Leitung. Das Gedächtnis bleibt über alle
/// erhalten: Zwei Spielstände hintereinander sind fast gleich, vom zweiten
/// bleibt darum kaum etwas übrig.
class Packer {
  final _filter = RawZLibFilter.deflateFilter(raw: true);

  List<int>? _next() => _filter.processed(end: false);

  Uint8List pack(Uint8List data) {
    _filter.process(data, 0, data.length);
    final packed = BytesBuilder(copy: false);
    for (var p = _next(); p != null; p = _next()) {
      packed.add(p);
    }
    return packed.takeBytes();
  }
}

/// Das Gegenstück zu [Packer]: braucht alle Nachrichten in ihrer Reihenfolge.
class Unpacker {
  Unpacker({required this.maxLength});

  /// Längere Nachrichten sind ein Fehler, auch wenn sie gepackt klein waren.
  final int maxLength;
  final _filter = RawZLibFilter.inflateFilter(raw: true);

  List<int>? _next() => _filter.processed(end: false);

  Uint8List unpack(Uint8List data) {
    _filter.process(data, 0, data.length);
    final text = BytesBuilder(copy: false);
    for (var p = _next(); p != null; p = _next()) {
      text.add(p);
      if (text.length > maxLength) {
        throw const FormatException('Nachricht zu lang');
      }
    }
    return text.takeBytes();
  }
}
