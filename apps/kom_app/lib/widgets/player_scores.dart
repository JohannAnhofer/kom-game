import 'package:card_core/card_core.dart' show tr;
import 'package:kom_games/kom_games.dart' show signed;
import 'package:material_ui/material_ui.dart';

import '../card_table_controller.dart';
import '../theme.dart';
import 'player_picture.dart';

/// Alle Spieler mit ihren Punkten, wenn jeder für sich zählt.
class PlayerScores extends StatelessWidget {
  const PlayerScores({
    super.key,
    required this.game,
    required this.scores,
    this.points,
    this.detail,
  });

  final CardTableController game;
  final List<int> scores;

  /// Was die Runde jedem gebracht hat.
  final List<int>? points;

  /// Steht klein neben dem Namen.
  final String Function(int player)? detail;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (final (p, score) in scores.indexed)
        ScoreRow(
          game: game,
          players: [p],
          padding: 4,
          children: [
            Expanded(
              child: Text.rich(
                TextSpan(
                  text: game.nameOf(p),
                  children: [
                    if (detail case final detail?)
                      TextSpan(
                        text: '  ${detail(p)}',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                  ],
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            if (points case final points?)
              Text(
                signed(points[p]),
                style: TextStyle(
                  fontSize: 16,
                  color: points[p] > 0 ? KomColors.brass : null,
                ),
              ),
            SizedBox(
              width: 72,
              child: Text(
                tr(
                  '${score < 0 ? '−${-score}' : score} Pkt.',
                  '${score < 0 ? '−${-score}' : score} pts',
                ),
                textAlign: TextAlign.right,
                style: const TextStyle(fontSize: 16),
              ),
            ),
          ],
        ),
    ],
  );
}

/// „Resi, Poldi und Du“.
String namesOf(CardTableController game, Iterable<int> players) {
  final names = [for (final p in players) game.nameOf(p)];
  if (names.length < 2) return names.join();
  final last = names.removeLast();
  return '${names.join(', ')}${tr(' und ', ' and ')}$last';
}

/// Wer mit den meisten Punkten die Partie gewinnt, als Satz.
String winnersOf(CardTableController game, List<int> scores) {
  final most = scores.reduce((a, b) => a > b ? a : b);
  final winners = [
    for (final (p, score) in scores.indexed)
      if (score == most) p,
  ];
  final names = namesOf(game, winners);
  if (winners.length == 1) {
    return winners.single == game.human
        ? tr('Du gewinnst die Partie', 'You win the game')
        : tr('$names gewinnt die Partie', '$names wins the game');
  }
  final verb = winners.contains(game.human)
      ? tr('gewinnt', 'win')
      : tr('gewinnen', 'win');
  return tr('$names $verb die Partie', '$names $verb the game');
}
