import 'package:material_ui/material_ui.dart';
import 'package:praesident_core/praesident_core.dart' hide Card;

import '../game_controller.dart';
import '../widgets/playing_card.dart';

/// Spieltisch: Gegner oben, Stich in der Mitte, eigene Hand unten.
class GameScreen extends StatefulWidget {
  const GameScreen({super.key, required this.setup, this.controller});

  final GameSetup setup;

  /// Für Tests injizierbar.
  final GameController? controller;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  late final GameController _game =
      widget.controller ?? GameController(widget.setup);

  @override
  void dispose() {
    _game.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _game,
      builder: (context, _) {
        final match = _game.match;
        return Scaffold(
          backgroundColor: const Color(0xFF1B5E20),
          appBar: AppBar(
            title: Text(
              'Runde ${match.roundNumber} von ${match.settings.rounds}',
            ),
          ),
          body: SafeArea(
            child: Column(
              children: [
                _Opponents(game: _game),
                Expanded(child: _Table(game: _game)),
                if (_game.message != null)
                  Padding(
                    padding: const EdgeInsets.all(8),
                    child: Text(
                      _game.message!,
                      style: const TextStyle(color: Colors.amberAccent),
                    ),
                  ),
                _Hand(game: _game),
                _Actions(game: _game),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Opponents extends StatelessWidget {
  const _Opponents({required this.game});
  final GameController game;

  @override
  Widget build(BuildContext context) {
    final match = game.match;
    final round = match.round;
    final titles = match.titles;
    return SizedBox(
      height: 92,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.all(8),
        children: [
          for (var p = 1; p < match.playerCount; p++)
            _SeatChip(
              name: game.nameOf(p),
              cards: round?.handSize(p) ?? match.hand(p).length,
              score: match.scores[p],
              title: titles?[p].label,
              active: round?.toMove == p,
              passed: round?.hasPassed(p) ?? false,
              finishedPlace: round == null || !round.hasFinished(p)
                  ? null
                  : round.finishOrder.indexOf(p) + 1,
            ),
        ],
      ),
    );
  }
}

class _SeatChip extends StatelessWidget {
  const _SeatChip({
    required this.name,
    required this.cards,
    required this.score,
    required this.title,
    required this.active,
    required this.passed,
    required this.finishedPlace,
  });

  final String name;
  final int cards;
  final int score;
  final String? title;
  final bool active;
  final bool passed;
  final int? finishedPlace;

  @override
  Widget build(BuildContext context) {
    final status = finishedPlace != null
        ? 'fertig ($finishedPlace.)'
        : passed
        ? 'passt'
        : '$cards Karten';
    return Container(
      width: 120,
      margin: const EdgeInsets.only(right: 8),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.black26,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: active ? Colors.amberAccent : Colors.transparent,
          width: 2,
        ),
      ),
      child: DefaultTextStyle(
        style: const TextStyle(color: Colors.white, fontSize: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(name, style: const TextStyle(fontWeight: FontWeight.bold)),
            Text(status),
            Text(
              '$score Punkte${title == null ? '' : ' · $title'}',
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

class _Table extends StatelessWidget {
  const _Table({required this.game});
  final GameController game;

  @override
  Widget build(BuildContext context) {
    final match = game.match;
    final round = match.round;
    final current = round?.currentCombination;

    Widget center;
    if (match.phase == MatchPhase.roundOver ||
        match.phase == MatchPhase.matchOver) {
      center = _RoundSummary(game: game);
    } else if (current == null) {
      final who = round == null ? '' : game.nameOf(round.toMove);
      center = Text(
        match.phase == MatchPhase.exchange ? 'Kartentausch' : '$who spielt an',
        style: const TextStyle(color: Colors.white70, fontSize: 18),
      );
    } else {
      center = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Wrap(
            spacing: 4,
            children: [
              for (final c in current.cards) PlayingCard(card: c, width: 52),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'von ${game.nameOf(round!.lastPlayer!)} · '
            '${game.nameOf(round.toMove)} ist dran',
            style: const TextStyle(color: Colors.white70),
          ),
        ],
      );
    }

    return Row(
      children: [
        // Bei wenig Platz (Querformat) wird die Mitte verkleinert statt
        // abgeschnitten.
        Expanded(
          flex: 3,
          child: Center(
            child: FittedBox(fit: BoxFit.scaleDown, child: center),
          ),
        ),
        Expanded(
          flex: 2,
          child: Container(
            margin: const EdgeInsets.all(8),
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.black26,
              borderRadius: BorderRadius.circular(8),
            ),
            child: ListView(
              children: [
                for (final line in game.log)
                  Text(
                    line,
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _RoundSummary extends StatelessWidget {
  const _RoundSummary({required this.game});
  final GameController game;

  @override
  Widget build(BuildContext context) {
    final match = game.match;
    final order = match.lastFinishOrder!;
    final titles = match.titles!;
    final over = match.phase == MatchPhase.matchOver;
    return DefaultTextStyle(
      style: const TextStyle(color: Colors.white, fontSize: 15),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            over ? 'Partie vorbei' : 'Runde ${match.roundNumber} vorbei',
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          for (var i = 0; i < order.length; i++)
            Text(
              '${i + 1}. ${game.nameOf(order[i])} – '
              '${titles[order[i]].label} (${match.scores[order[i]]} Punkte)',
            ),
          const SizedBox(height: 12),
          if (over)
            Text('Sieger: ${match.leaders.map(game.nameOf).join(', ')}')
          else
            FilledButton(
              onPressed: game.nextRound,
              child: const Text('Nächste Runde'),
            ),
        ],
      ),
    );
  }
}

class _Hand extends StatelessWidget {
  const _Hand({required this.game});
  final GameController game;

  @override
  Widget build(BuildContext context) {
    final cards = game.hand;
    final canSelect = game.isHumanTurn || game.humanReturnCount > 0;
    // Die Hand darf höchstens ein Drittel des Bildschirms belegen und
    // scrollt sonst (wichtig im Querformat mit 27+ Karten).
    final maxHeight = MediaQuery.sizeOf(context).height * 0.32;
    return Container(
      color: Colors.black12,
      constraints: BoxConstraints(maxHeight: maxHeight),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: SingleChildScrollView(
        child: Wrap(
          spacing: 3,
          runSpacing: 0,
          alignment: WrapAlignment.center,
          children: [
            for (final c in cards)
              PlayingCard(
                card: c,
                selected: game.selected.contains(c),
                onTap: canSelect ? () => game.toggle(c) : null,
              ),
          ],
        ),
      ),
    );
  }
}

class _Actions extends StatelessWidget {
  const _Actions({required this.game});
  final GameController game;

  @override
  Widget build(BuildContext context) {
    final returnCount = game.humanReturnCount;
    if (returnCount > 0) {
      return Padding(
        padding: const EdgeInsets.all(8),
        child: FilledButton(
          onPressed: game.selected.length == returnCount
              ? game.returnSelected
              : null,
          child: Text('$returnCount Karte(n) zurückgeben'),
        ),
      );
    }
    final round = game.round;
    final myTurn = game.isHumanTurn;
    return Padding(
      padding: const EdgeInsets.all(8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          OutlinedButton(
            style: OutlinedButton.styleFrom(foregroundColor: Colors.white),
            onPressed: myTurn && round!.canPass ? game.pass : null,
            child: const Text('Passen'),
          ),
          const SizedBox(width: 16),
          FilledButton(
            onPressed: game.selectedPlay != null ? game.playSelected : null,
            child: const Text('Legen'),
          ),
        ],
      ),
    );
  }
}
