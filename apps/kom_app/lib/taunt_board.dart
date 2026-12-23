import 'dart:async';

import 'package:card_core/card_core.dart';
import 'package:flutter/foundation.dart';

/// Ein Spruch, der gerade zu sehen ist. Jeder ist ein eigenes Objekt, damit
/// derselbe Text zweimal hintereinander als neu erkannt wird.
class ShownTaunt {
  ShownTaunt(this.taunt);
  final Taunt taunt;
}

/// Die Sprüche, die gerade am Tisch stehen, höchstens einer je Platz.
///
/// Meldet Änderungen selbst, damit für eine Sprechblase nicht der ganze Tisch
/// neu gebaut wird.
class TauntBoard extends ChangeNotifier {
  final Map<int, ShownTaunt> _shown = {};
  final Map<int, Timer> _timers = {};
  bool _disposed = false;

  /// Was [player] gerade sagt.
  ShownTaunt? of(int player) => _shown[player];

  void say(int player, Taunt taunt) {
    if (_disposed) return;
    _shown[player] = ShownTaunt(taunt);
    _timers[player]?.cancel();
    _timers[player] = Timer(_readingTime(taunt), () {
      _shown.remove(player);
      notifyListeners();
    });
    notifyListeners();
  }

  /// Hängt nicht vom Spieltempo ab: Lesen dauert immer gleich lang.
  static Duration _readingTime(Taunt taunt) =>
      Duration(milliseconds: 2200 + 35 * taunt.text.length);

  @override
  void dispose() {
    _disposed = true;
    for (final timer in _timers.values) {
      timer.cancel();
    }
    super.dispose();
  }
}
