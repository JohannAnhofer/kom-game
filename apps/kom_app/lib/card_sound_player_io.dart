import 'package:audioplayers/audioplayers.dart';

import 'taunt_voice.dart' show gameAudioContext;

/// Jede Aufnahme behält ihren eigenen, fertig geladenen Player. So kommt der
/// Ton ohne Verzögerung, und schnelle Züge schneiden einander nicht ab.
final Map<String, Future<AudioPlayer>> _players = {};

/// Später passt ein Geräusch nicht mehr zu dem, was zu sehen ist.
const _tooLate = Duration(milliseconds: 400);

Future<void> prepareSound(String file) => _player(file);

Future<void> playSound(String file) async {
  final waited = Stopwatch()..start();
  final player = await _player(file);
  if (waited.elapsed > _tooLate) return;
  await player.stop();
  await player.resume();
}

Future<AudioPlayer> _player(String file) async {
  final loading = _players[file] ??= _load(file);
  try {
    return await loading;
  } catch (_) {
    // Beim nächsten Mal noch einmal versuchen.
    if (identical(_players[file], loading)) _players.remove(file);
    rethrow;
  }
}

Future<AudioPlayer> _load(String file) async {
  // Niemand braucht die Position, und auf Android meldet dieser Modus kein
  // Ende: Die Abfrage liefe sonst ewig.
  final player = AudioPlayer()..positionUpdater = null;
  try {
    await player.setPlayerMode(PlayerMode.lowLatency);
    await player.setAudioContext(
      gameAudioContext(AndroidContentType.sonification),
    );
    await player.setReleaseMode(ReleaseMode.stop);
    await player.setSource(AssetSource('sounds/$file.mp3'));
    return player;
  } catch (_) {
    player.dispose().ignore();
    rethrow;
  }
}
