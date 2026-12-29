import 'dart:math';

import 'package:kom_games/kom_games.dart';
import 'package:krone_core/krone_core.dart';
import 'package:test/test.dart';

void main() {
  test('„Schwer“ rechnet bei Kingsrush in einem eigenen Isolate', () async {
    final match = KroneMatch(
      players: 4,
      rules: KroneRules(packs: const [1, 3], rounds: 3),
      random: Random(2),
    )..startNextRound();
    final bot = BotLevel.hard.createKrone();
    var plays = 0;
    var answers = 0;
    while (match.toMove != null && (plays < 12 || answers < 4)) {
      final p = match.toMove!;
      match.round.question == null ? plays++ : answers++;
      final view = KroneView.of(match, p, sketched: bot.looksAhead);
      (await thinkKroneInBackground(bot, view)).applyTo(match, p);
    }
    expect(answers, greaterThan(0));
  });
}
