import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:krone_core/krone_core.dart';
import 'package:krone_core/src/krone_outlook.dart';

/// Lässt die KI „Mittel“ so viele Sekunden lang Runden mit zufälligen Packs
/// spielen und schreibt auf, wie sie standen und wie sie ausgingen:
///
///     dart run tool/play_rounds.dart 60 1 runden1.bin
///
/// Die zweite Zahl ist der Seed. Daraus lernt `train.py`.
void main(List<String> args) {
  final time = Duration(seconds: int.parse(args[0]));
  final random = Random(int.parse(args[1]));
  final medium = KroneMediumBot();
  final easy = KroneEasyBot(random: random);
  final clock = Stopwatch()..start();
  final out = BytesBuilder();
  var rounds = 0;
  while (clock.elapsed < time) {
    final packs = [for (var i = 1; i <= kronePackCount; i++) i]
      ..shuffle(random);
    final players = 4 + (random.nextInt(5) * random.nextDouble()).round();
    final match = KroneMatch(
      players: players,
      rules: KroneRules(packs: packs.take(1 + random.nextInt(4))),
      random: random,
    )
      ..lastFinishOrder =
          ([for (var p = 0; p < players; p++) p]..shuffle(random))
      ..startNextRound();
    final seen = <(int, KroneOutlook)>[];
    int? last;
    while (match.toMove != null) {
      final p = match.toMove!;
      final round = match.round;
      final plays = round.question == null && !round.awaitsAlms;
      if (plays) {
        // Aus Sicht dessen, der gerade gelegt hat, wie später in der Suche.
        for (final viewer in {
          if (last != null) last,
          random.nextInt(players)
        }) {
          if (round.isPlaying(viewer) && random.nextBool()) {
            seen.add((viewer, KroneOutlook(round, viewer)));
          }
        }
        last = p;
      }
      // Ab und zu etwas Beliebiges, damit auch seltene Lagen vorkommen.
      final bot = random.nextInt(plays ? 12 : 20) == 0 ? easy : medium;
      bot.chooseMove(KroneView.of(match, p)).applyTo(match, p);
    }
    rounds++;
    final order = match.lastFinishOrder!;
    for (final (viewer, outlook) in seen) {
      out.add(
        _record(kronePlaceValue(order.indexOf(viewer), players), outlook),
      );
    }
  }
  File(args[2]).writeAsBytesSync(out.takeBytes());
  print('$rounds Runden');
}

/// Der Ausgang, wie viele Zahlen folgen, und jede mit ihrer Stelle.
Uint8List _record(double value, KroneOutlook outlook) {
  const little = Endian.little;
  final data = ByteData(8 + 6 * outlook.at.length)
    ..setFloat32(0, value, little)
    ..setUint32(4, outlook.at.length, little);
  for (var i = 0; i < outlook.at.length; i++) {
    data
      ..setUint16(8 + 6 * i, outlook.at[i], little)
      ..setFloat32(10 + 6 * i, outlook.values[i], little);
  }
  return data.buffer.asUint8List();
}
