import 'dart:convert';
import 'dart:typed_data';

/// Alle Dateien einer Web-Version in einem Stück, jede für sich mit gzip
/// gepackt. So kann der Gastgeber sie ohne Auspacken an Browser schicken.
///
/// Aufbau: 4 Byte Länge des Verzeichnisses, das Verzeichnis als JSON
/// (Pfad → [Beginn, Länge]), danach die gepackten Dateien.
class WebBundle {
  WebBundle._(this._bytes, this._start, this._index);

  factory WebBundle.parse(Uint8List bytes) {
    final length = ByteData.sublistView(bytes).getUint32(0);
    final start = 4 + length;
    final json = jsonDecode(
      utf8.decode(Uint8List.sublistView(bytes, 4, start)),
    );
    return WebBundle._(bytes, start, {
      for (final MapEntry(:key, :value) in (json as Map).entries)
        key as String: ((value as List)[0] as int, value[1] as int),
    });
  }

  /// Packt bereits mit gzip komprimierte Dateien zusammen.
  static Uint8List pack(Map<String, List<int>> gzipped) {
    final index = <String, List<int>>{};
    final body = BytesBuilder(copy: false);
    for (final MapEntry(key: path, value: data) in gzipped.entries) {
      index[path] = [body.length, data.length];
      body.add(data);
    }
    final header = utf8.encode(jsonEncode(index));
    return (BytesBuilder(copy: false)
          ..add(Uint8List(4)..buffer.asByteData().setUint32(0, header.length))
          ..add(header)
          ..add(body.takeBytes()))
        .takeBytes();
  }

  final Uint8List _bytes;
  final int _start;
  final Map<String, (int, int)> _index;

  /// Die mit gzip gepackte Datei zum Pfad einer Anfrage, sonst `null`.
  Uint8List? operator [](String path) {
    final entry = _index[path == '/' ? 'index.html' : path.substring(1)];
    if (entry == null) return null;
    final from = _start + entry.$1;
    return Uint8List.sublistView(_bytes, from, from + entry.$2);
  }
}

/// Dateityp für den Browser. Ohne den richtigen Typ lädt er WebAssembly nur
/// langsam oder gar nicht.
String contentTypeOf(String path) => switch (path.split('.').last) {
  '/' || 'html' => 'text/html; charset=utf-8',
  'js' => 'text/javascript; charset=utf-8',
  'json' => 'application/json; charset=utf-8',
  'wasm' => 'application/wasm',
  'png' => 'image/png',
  'webp' => 'image/webp',
  'mp3' => 'audio/mpeg',
  'ttf' => 'font/ttf',
  'otf' => 'font/otf',
  _ => 'application/octet-stream',
};
