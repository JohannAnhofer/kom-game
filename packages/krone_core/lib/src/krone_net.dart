import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'krone_net_weights.dart';
import 'krone_outlook.dart';

/// Schätzt aus einem [KroneOutlook], wie viele Punkte die Runde noch bringt,
/// siehe `kronePlaceValue`.
///
/// Ein kleines neuronales Netz mit zwei Zwischenschichten. Gelernt hat es aus
/// vielen Runden der KI gegen sich selbst, siehe `tool/README.md`.
class KroneNet {
  /// Erst die Gewichte je Eingang, dann Grundwerte, dann die nächsten Schichten.
  KroneNet(this._weights) {
    if (_weights.length != _count) {
      throw ArgumentError(
        'Das Netz hat ${_weights.length} Gewichte statt $_count. Gibt es neue '
        'Fähigkeiten? Dann muss es neu lernen.',
      );
    }
  }

  /// Aus [text], den `tool/train.py` geschrieben hat: je zwei Bytes ein Gewicht
  /// mal [scale].
  factory KroneNet.decode(String text, double scale) {
    final bytes = ByteData.sublistView(base64.decode(text));
    return KroneNet(
      Float32List.fromList([
        for (var i = 0; i < bytes.lengthInBytes; i += 2)
          bytes.getInt16(i, Endian.little) / scale,
      ]),
    );
  }

  static final KroneNet learned =
      KroneNet.decode(kroneNetWeights, kroneNetScale);

  static const _wide = 32;
  static const _narrow = 16;
  static final int _inputs = KroneOutlook.length;
  static final int _count =
      _inputs * _wide + _wide + _wide * _narrow + _narrow + _narrow + 1;

  final Float32List _weights;

  double estimate(KroneOutlook outlook) {
    final base = _inputs * _wide;
    final first = _weights.sublist(base, base + _wide);
    for (var k = 0; k < outlook.at.length; k++) {
      final row = outlook.at[k] * _wide;
      final value = outlook.values[k];
      for (var i = 0; i < _wide; i++) {
        first[i] += value * _weights[row + i];
      }
    }
    final second = base + _wide;
    final bias = second + _wide * _narrow;
    final last = bias + _narrow;
    var sum = _weights[last + _narrow];
    for (var j = 0; j < _narrow; j++) {
      var x = _weights[bias + j];
      for (var i = 0; i < _wide; i++) {
        x += max(0.0, first[i]) * _weights[second + j * _wide + i];
      }
      sum += max(0.0, x) * _weights[last + j];
    }
    return sum;
  }
}
