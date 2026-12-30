import 'package:flutter/foundation.dart';

import 'card_sound_player_web.dart'
    if (dart.library.io) 'card_sound_player_io.dart'
    as device;

/// Was am Tisch von den Karten zu hören ist, mit den Aufnahmen dazu:
/// `assets/sounds/<name>.mp3`. Gibt es mehrere, wechseln sie sich ab.
enum CardSound {
  shuffle(['shuffle'], quick: 'shuffle_quick'),
  deal(['deal'], quick: 'deal_quick'),

  /// Einzelne Karten kommen auf eine Hand.
  draw(['draw']),
  play(['play1', 'play2', 'play3']),
  collect(['collect1', 'collect2']);

  const CardSound(this.files, {this.quick});
  final List<String> files;

  /// Kürzere Aufnahme für schnelles Spiel.
  final String? quick;

  static Set<String> get allFiles => {
    for (final sound in values) ...[...sound.files, ?sound.quick],
  };
}

/// Die Geräusche der Karten. Tests setzen stumme ein.
CardSounds cardSounds = CardSounds.recorded();

class CardSounds {
  CardSounds(this._play, [this._prepare]);

  /// Spielt die Aufnahmen auf diesem Gerät ab.
  CardSounds.recorded() : this(device.playSound, device.prepareSound);

  final Future<void> Function(String file) _play;
  final Future<void> Function(String file)? _prepare;
  final Map<CardSound, int> _turn = {};

  /// Lädt alle Aufnahmen, damit die erste nicht zu spät kommt.
  Future<void> prepare() async {
    for (final file in CardSound.allFiles) {
      try {
        await _prepare?.call(file);
      } catch (e) {
        _report(file, e);
      }
    }
  }

  Future<void> play(CardSound sound, {bool quick = false}) async {
    final turn = _turn.update(sound, (n) => n + 1, ifAbsent: () => 0);
    final file = quick && sound.quick != null
        ? sound.quick!
        : sound.files[turn % sound.files.length];
    try {
      await _play(file);
    } catch (e) {
      _report(file, e);
    }
  }

  // Ohne Ton geht das Spiel genauso weiter.
  void _report(String file, Object error) =>
      debugPrint('Geräusch „$file“ lässt sich nicht abspielen: $error');
}
