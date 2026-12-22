import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:praesident_core/praesident_core.dart' as core;

import '../app_settings.dart';
import '../game_controller.dart';
import '../game_setup.dart';
import '../theme.dart';
import '../widgets/hand_view.dart';
import '../widgets/playing_card.dart';
import '../widgets/table_view.dart';
import 'settings_screen.dart';

/// Eine Partie: Tisch mit Gegnern, eigene Hand und Tasten.
class GameScreen extends StatefulWidget {
  const GameScreen({
    super.key,
    required this.setup,
    this.resumeFrom,
    this.controller,
  });

  final GameSetup setup;
  final SavedGame? resumeFrom;

  /// Für Tests injizierbar.
  final GameController? controller;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  GameController? _controller;

  GameController get _game => _controller!;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _controller ??= widget.controller ?? _create(widget.resumeFrom);
  }

  GameController _create(SavedGame? resumeFrom) {
    final settings = SettingsScope.of(context);
    return GameController(
      widget.setup,
      resumeFrom: resumeFrom,
      pace: () => settings.pace.factor,
      quickSelect: () => settings.quickSelect,
      onRoundSaved: (saved) => settings.savedGame = saved,
    );
  }

  void _playAgain() {
    final old = _game;
    setState(() => _controller = _create(null));
    old.dispose();
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  void _tick() {
    if (SettingsScope.of(context).haptics) HapticFeedback.selectionClick();
  }

  void _thump() {
    if (SettingsScope.of(context).haptics) HapticFeedback.mediumImpact();
  }

  Future<void> _confirmLeave() async {
    final done = _game.match.phase == core.MatchPhase.roundOver
        ? _game.match.roundNumber
        : _game.match.roundNumber - 1;
    final leave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Partie verlassen?'),
        content: Text(
          done == 0
              ? 'Gespeichert wird nach jeder Runde. Diese erste Runde geht '
                    'verloren.'
              : 'Du kannst später mit Runde ${done + 1} weiterspielen.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Weiterspielen'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Verlassen'),
          ),
        ],
      ),
    );
    if (leave == true && mounted) Navigator.of(context).pop();
  }

  void _showScores() => showModalBottomSheet<void>(
    context: context,
    backgroundColor: KomColors.room,
    builder: (context) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const _Heading('Punktestand'),
            const SizedBox(height: 8),
            _ScoreTable(game: _game, byScore: true),
          ],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _game,
      builder: (context, _) {
        final over = _game.stage == TableStage.matchOver;
        return PopScope(
          canPop: over,
          onPopInvokedWithResult: (popped, _) {
            if (!popped) _confirmLeave();
          },
          child: Scaffold(
            body: SafeArea(
              child: LayoutBuilder(builder: (_, box) => _layout(box.biggest)),
            ),
          ),
        );
      },
    );
  }

  Widget _layout(Size size) {
    final hand = HandLayout.forScreen(size, size.width - 16);
    // Der Platz für die Hand bleibt während der Runde gleich, damit der
    // Tisch nicht springt.
    final handHeight = hand.heightFor(_game.dealtHandSize);
    final panel = _panel();
    return Column(
      children: [
        _TopBar(
          game: _game,
          onBack: () => Navigator.of(context).maybePop(),
          onScores: _showScores,
          onSettings: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
          ),
        ),
        Expanded(
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: TableView(
                    // Neue Partie, neuer Tisch.
                    key: ObjectKey(_game),
                    game: _game,
                  ),
                ),
              ),
              if (panel != null) Positioned.fill(child: panel),
            ],
          ),
        ),
        _ActionBar(
          game: _game,
          onPlay: () {
            _thump();
            _game.playSelected();
          },
          onPass: () {
            _tick();
            _game.pass();
          },
        ),
        HandView(
          game: _game,
          layout: hand,
          height: handHeight,
          onTap: (c) {
            _tick();
            _game.toggle(c);
          },
        ),
        const SizedBox(height: 8),
      ],
    );
  }

  /// Tafel über dem Tisch für Tausch und Wertung.
  Widget? _panel() => switch (_game.stage) {
    TableStage.returnCards ||
    TableStage.exchangeResult => _Panel(child: _ExchangePanel(game: _game)),
    TableStage.roundOver || TableStage.matchOver => _Panel(
      child: _ResultPanel(
        game: _game,
        onAgain: _playAgain,
        onHome: () => Navigator.of(context).pop(),
      ),
    ),
    _ => null,
  };
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.game,
    required this.onBack,
    required this.onScores,
    required this.onSettings,
  });

  final GameController game;
  final VoidCallback onBack;
  final VoidCallback onScores;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 44,
    child: Row(
      children: [
        IconButton(
          tooltip: 'Partie verlassen',
          onPressed: onBack,
          icon: const Icon(Icons.arrow_back),
        ),
        Expanded(
          child: Text(
            'Runde ${game.match.roundNumber} von ${game.match.settings.rounds}',
            textAlign: TextAlign.center,
            maxLines: 1,
            style: const TextStyle(
              fontFamily: displayFont,
              fontWeight: FontWeight.w600,
              fontSize: 20,
            ),
          ),
        ),
        IconButton(
          tooltip: 'Punktestand',
          onPressed: onScores,
          icon: const Icon(Icons.leaderboard_outlined),
        ),
        IconButton(
          tooltip: 'Einstellungen',
          onPressed: onSettings,
          icon: const Icon(Icons.tune),
        ),
      ],
    ),
  );
}

/// Eine Zeile zwischen Tisch und Hand: was zu tun ist und die Tasten dazu.
class _ActionBar extends StatelessWidget {
  const _ActionBar({
    required this.game,
    required this.onPlay,
    required this.onPass,
  });

  final GameController game;
  final VoidCallback onPlay;
  final VoidCallback onPass;

  String get _prompt {
    final message = game.message;
    if (message != null) return message;
    switch (game.stage) {
      case TableStage.returnCards:
        final n = game.returnCount;
        return n == 1 ? 'Wähle eine Karte' : 'Wähle $n Karten';
      case TableStage.yourTurn:
        final current = game.round!.currentCombination;
        if (current == null) return 'Du spielst an';
        final n = current.size;
        final over = rankName(current.rank);
        return n == 1 ? 'Eine Karte über $over' : '$n gleiche über $over';
      default:
        final p = game.active;
        if (p == null || p == GameController.human) return '';
        return '${game.nameOf(p)} ist dran';
    }
  }

  @override
  Widget build(BuildContext context) {
    final yourTurn = game.stage == TableStage.yourTurn;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 2),
      child: SizedBox(
        height: 48,
        child: Row(
          children: [
            Expanded(
              child: Semantics(
                liveRegion: true,
                child: Text(
                  _prompt,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 17,
                    height: 1.15,
                    fontWeight: yourTurn ? FontWeight.w700 : FontWeight.w400,
                    color: yourTurn ? KomColors.brass : KomColors.paper,
                  ),
                ),
              ),
            ),
            if (game.stage == TableStage.returnCards)
              FilledButton(
                onPressed: game.selected.length == game.returnCount
                    ? game.returnSelected
                    : null,
                child: const Text('Zurückgeben'),
              )
            else if (game.stage == TableStage.exchangeResult)
              FilledButton(
                onPressed: game.confirmExchange,
                child: const Text('Weiter'),
              )
            else ...[
              OutlinedButton(
                onPressed: game.canPass ? onPass : null,
                child: const Text('Passen'),
              ),
              const SizedBox(width: 10),
              FilledButton(
                onPressed: game.selectedPlay != null ? onPlay : null,
                child: const Text('Legen'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Center(
    child: Container(
      constraints: const BoxConstraints(maxWidth: 380),
      margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
      decoration: BoxDecoration(
        color: KomColors.room.withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: KomColors.brass, width: 1.5),
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(18),
        child: child,
      ),
    ),
  );
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    textAlign: TextAlign.center,
    style: const TextStyle(
      fontFamily: displayFont,
      fontWeight: FontWeight.w800,
      fontSize: 28,
      height: 1.1,
    ),
  );
}

class _ExchangePanel extends StatelessWidget {
  const _ExchangePanel({required this.game});
  final GameController game;

  @override
  Widget build(BuildContext context) {
    final settings = SettingsScope.of(context);
    final ex = game.exchange!;
    final titles = game.match.titles!;
    final you = settings.titleLabel(titles[GameController.human]);
    final receives = ex.to == GameController.human;
    final partner = receives ? ex.from : ex.to;
    final who =
        '${game.nameOf(partner)} (${settings.titleLabel(titles[partner])})';
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _Heading('Du bist $you'),
        const SizedBox(height: 12),
        if (receives) ...[
          _row('$who gibt dir:', ex.forcedCards),
          const SizedBox(height: 12),
          Text(
            ex.count == 1
                ? 'Gib eine beliebige Karte zurück.'
                : 'Gib ${ex.count} beliebige Karten zurück.',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 16),
          ),
        ] else ...[
          _row('Du gibst ab an $who:', ex.forcedCards),
          const SizedBox(height: 12),
          _row('Dafür bekommst du:', ex.returnedCards!),
        ],
      ],
    );
  }

  Widget _row(String text, List<core.Card> cards) => Column(
    children: [
      Text(
        text,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 16),
      ),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        children: [for (final c in cards) PlayingCard(card: c, width: 52)],
      ),
    ],
  );
}

class _ResultPanel extends StatelessWidget {
  const _ResultPanel({
    required this.game,
    required this.onAgain,
    required this.onHome,
  });

  final GameController game;
  final VoidCallback onAgain;
  final VoidCallback onHome;

  @override
  Widget build(BuildContext context) {
    final match = game.match;
    final over = game.stage == TableStage.matchOver;
    final you = match.titles![GameController.human];
    final String heading;
    if (!over) {
      heading = 'Du bist ${SettingsScope.of(context).titleLabel(you)}';
    } else if (match.leaders.length > 1) {
      heading = 'Unentschieden';
    } else if (match.leaders.single == GameController.human) {
      heading = 'Du gewinnst die Partie';
    } else {
      heading = '${game.nameOf(match.leaders.single)} gewinnt die Partie';
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _Heading(heading),
        const SizedBox(height: 10),
        _ScoreTable(game: game, byScore: over),
        const SizedBox(height: 16),
        if (over)
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              OutlinedButton(onPressed: onHome, child: const Text('Zum Start')),
              const SizedBox(width: 10),
              FilledButton(
                onPressed: onAgain,
                child: const Text('Neue Partie'),
              ),
            ],
          )
        else
          FilledButton(
            onPressed: game.nextRound,
            child: const Text('Nächste Runde'),
          ),
      ],
    );
  }
}

/// Alle Spieler mit Titel und Punkten.
class _ScoreTable extends StatelessWidget {
  const _ScoreTable({required this.game, required this.byScore});

  final GameController game;

  /// Nach Punkten statt nach der letzten Platzierung sortieren.
  final bool byScore;

  @override
  Widget build(BuildContext context) {
    final settings = SettingsScope.of(context);
    final match = game.match;
    final titles = match.titles;
    final order = [
      ...match.lastFinishOrder ??
          [for (var p = 0; p < match.playerCount; p++) p],
    ];
    if (byScore) {
      final place = {for (final (i, p) in order.indexed) p: i};
      order.sort((a, b) {
        final byPoints = match.scores[b].compareTo(match.scores[a]);
        return byPoints != 0 ? byPoints : place[a]!.compareTo(place[b]!);
      });
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final p in order)
          Container(
            decoration: BoxDecoration(
              color: p == GameController.human
                  ? KomColors.brass.withValues(alpha: 0.18)
                  : null,
              borderRadius: BorderRadius.circular(6),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            child: Row(
              children: [
                SizedBox(
                  width: 58,
                  child: Text(
                    game.nameOf(p),
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    titles == null ? '' : settings.titleLabel(titles[p]),
                    style: const TextStyle(fontSize: 16),
                  ),
                ),
                if (!byScore && titles![p].points > 0)
                  Text(
                    '+${titles[p].points}',
                    style: const TextStyle(
                      fontSize: 16,
                      color: KomColors.brass,
                    ),
                  ),
                SizedBox(
                  width: 58,
                  child: Text(
                    match.scores[p] == 1 ? '1 Pkt.' : '${match.scores[p]} Pkt.',
                    textAlign: TextAlign.right,
                    style: const TextStyle(fontSize: 16),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
