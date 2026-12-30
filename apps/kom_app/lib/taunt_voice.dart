import 'package:audioplayers/audioplayers.dart';
import 'package:card_core/card_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Sprüche, zu denen es eine Aufnahme `assets/taunts/<name>.mp3` gibt. Alle
/// anderen stehen nur in der Sprechblase.
const recordedTaunts = {
  Taunt.holz,
  Taunt.oma,
  Taunt.angst,
  Taunt.alles,
  Taunt.ueben,
  Taunt.zittern,
  Taunt.profi,
  Taunt.schlaf,
  Taunt.krone,
  Taunt.meister,
  Taunt.autogramm,
  Taunt.abwarten,
  Taunt.rache,
  Taunt.glueck,
  Taunt.gemischt,
  Taunt.klappe,
  Taunt.respekt,
};

/// Spricht die Sprüche am Tisch. Tests setzen eine stumme Stimme ein.
TauntVoice tauntVoice = TauntVoice.recorded();

/// Spricht Sprüche nacheinander, damit eine schnelle Antwort niemandem ins
/// Wort fällt. Während einer spricht, wartet höchstens der neueste.
class TauntVoice {
  TauntVoice(this._play);

  /// Spielt die Aufnahmen auf diesem Gerät ab.
  TauntVoice.recorded() : _play = _playRecording;

  /// Spielt eine Aufnahme ab und ist fertig, wenn sie zu Ende ist.
  final Future<void> Function(Taunt) _play;

  /// Länger dauert keine Aufnahme. Hängt eine, geht es mit der nächsten weiter,
  /// sonst bliebe die Stimme bis zum Neustart der App stumm.
  static const patience = Duration(seconds: 8);

  Taunt? _next;
  bool _speaking = false;

  Future<void> say(Taunt taunt) async {
    if (!recordedTaunts.contains(taunt)) return;
    _next = taunt;
    if (_speaking) return;
    _speaking = true;
    for (var current = _next; current != null; current = _next) {
      _next = null;
      try {
        await _play(current).timeout(patience);
      } catch (e) {
        // Ohne Ton geht das Spiel genauso weiter.
        debugPrint('Spruch „${current.name}“ lässt sich nicht abspielen: $e');
      }
    }
    _speaking = false;
  }
}

/// Im Browser bleibt es ein einziger Player: Safari gibt den Ton nur für den
/// frei, der nach einem Antippen gestartet ist.
AudioPlayer? _webPlayer;

/// Musik aus anderen Apps läuft weiter, und auf dem iPhone gilt der
/// Stummschalter.
AudioContext gameAudioContext(AndroidContentType content) => AudioContext(
  android: AudioContextAndroid(
    contentType: content,
    usageType: AndroidUsageType.game,
    audioFocus: AndroidAudioFocus.none,
  ),
  iOS: AudioContextIOS(category: AVAudioSessionCategory.ambient),
);

Future<void> _playRecording(Taunt taunt) async {
  final path = 'taunts/${taunt.name}.mp3';
  final Source source;
  if (kIsWeb) {
    // Safari verlangt für Tondateien Teilabrufe, die der Gastgeber im WLAN
    // nicht anbietet. Darum die ganze Datei auf einmal laden.
    final data = await rootBundle.load('assets/$path');
    source = BytesSource(Uint8List.sublistView(data), mimeType: 'audio/mpeg');
  } else {
    source = AssetSource(path);
  }
  // Auf den Geräten bekommt jeder Spruch einen eigenen Player: Auf iPhone und
  // iPad räumt ein Player erst nach der Meldung „fertig“ auf und könnte dabei
  // eine Aufnahme verwerfen, die gerade neu geladen wird.
  final player = kIsWeb ? _webPlayer ??= AudioPlayer() : AudioPlayer();
  try {
    // Kein `timeout` mit `onTimeout` direkt auf `finished`: Dahinter steckt ein
    // `Future<AudioEvent>`, und ein leeres `onTimeout` bricht zur Laufzeit ab.
    final finished = player.onPlayerComplete.first;
    await Future.wait([
      player.play(source, ctx: gameAudioContext(AndroidContentType.speech)),
      finished,
    ], eagerError: true).timeout(const Duration(seconds: 6));
  } finally {
    if (!kIsWeb) player.dispose().ignore();
  }
}
