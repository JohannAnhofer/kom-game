import 'dart:js_interop';

import 'package:flutter/services.dart';
import 'package:web/web.dart' as web;

/// Ein einziger Ausgang für alle Geräusche: Ist er nach dem ersten Antippen
/// frei, erlaubt der Browser auch die Töne der anderen Spieler.
final web.AudioContext _output = _open();

final Map<String, Future<web.AudioBuffer>> _buffers = {};

/// Später passt ein Geräusch nicht mehr zu dem, was zu sehen ist.
const _tooLate = Duration(milliseconds: 400);

web.AudioContext _open() {
  final output = web.AudioContext();
  final unlock = ((web.Event _) {
    if (output.state != 'running') output.resume().toDart.ignore();
  }).toJS;
  for (final event in ['pointerup', 'touchend', 'click', 'keydown']) {
    web.window.addEventListener(event, unlock, true.toJS);
  }
  return output;
}

Future<void> prepareSound(String file) => _buffer(file);

Future<void> playSound(String file) async {
  final waited = Stopwatch()..start();
  final buffer = await _buffer(file);
  if (_output.state != 'running') {
    // Vor dem ersten Antippen bleibt das offen; dann entfällt der Ton, statt
    // später mit allen anderen auf einmal zu kommen.
    await _output.resume().toDart.timeout(_tooLate, onTimeout: () => null);
  }
  if (_output.state != 'running' || waited.elapsed > _tooLate) return;
  _output.createBufferSource()
    ..buffer = buffer
    ..connect(_output.destination)
    ..start();
}

Future<web.AudioBuffer> _buffer(String file) async {
  final loading = _buffers[file] ??= _load(file);
  try {
    return await loading;
  } catch (_) {
    // Beim nächsten Mal noch einmal versuchen.
    if (identical(_buffers[file], loading)) _buffers.remove(file);
    rethrow;
  }
}

Future<web.AudioBuffer> _load(String file) async {
  final data = await rootBundle.load('assets/sounds/$file.mp3');
  // Eine Kopie, denn das Entpacken nimmt den Speicher an sich.
  final bytes = Uint8List.fromList(Uint8List.sublistView(data));
  return _output.decodeAudioData(bytes.buffer.toJS).toDart;
}
