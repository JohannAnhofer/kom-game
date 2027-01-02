import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:card_core/card_core.dart' as core;

import '../card_table_controller.dart';
import 'motion.dart';
import 'playing_card.dart';

/// Wie die Handkarten auf Reihen verteilt und gefächert werden.
class HandLayout {
  HandLayout(this.width, this.cardWidth);

  /// Passend zur Bildschirmgröße; [width] ist die verfügbare Breite.
  factory HandLayout.forScreen(Size screen, double width) =>
      HandLayout(width, (screen.shortestSide * 0.148).clamp(48, 84));

  final double width;
  final double cardWidth;

  static const _groupGap = 6.0;
  static const liftHeight = 14.0;

  /// So viel muss von einer verdeckten Karte sichtbar bleiben.
  double get _minStep => cardWidth * 0.36;
  double get cardHeight => cardWidth * cardAspect;
  double get _rowStep => cardWidth * 0.86;

  /// Reihen, die für [count] Karten nötig sind (höchstens 3).
  int rowsFor(int count) {
    for (var rows = 1; rows < 3; rows++) {
      final perRow = (count / rows).ceil();
      final gaps = min(perRow, 14 / rows) * _groupGap;
      if (cardWidth + (perRow - 1) * _minStep + gaps <= width) return rows;
    }
    return 3;
  }

  double heightFor(int count) =>
      liftHeight + cardHeight + (rowsFor(count) - 1) * _rowStep;

  /// Linke obere Ecke jeder Karte der sortierten [hand] in einer Fläche der
  /// Höhe [height]. Karten mit gleichem Schlüssel [groupOf] bleiben in einer
  /// Reihe. Die Zahl der Reihen richtet sich nach [size] Karten.
  Map<core.TableCard, Offset> positions(
    List<core.TableCard> hand,
    double height, {
    required Object Function(core.TableCard) groupOf,
    int? size,
  }) {
    if (hand.isEmpty) return const {};
    final groups = <List<core.TableCard>>[];
    for (final c in hand) {
      if (groups.isEmpty || groupOf(groups.last.first) != groupOf(c)) {
        groups.add([]);
      }
      groups.last.add(c);
    }
    final rowCount = rowsFor(size ?? hand.length);
    final rows = List.generate(rowCount, (_) => <List<core.TableCard>>[]);
    var before = 0;
    for (final g in groups) {
      final middle = before + g.length / 2;
      final row = (middle * rowCount / hand.length).floor();
      rows[min(row, rowCount - 1)].add(g);
      before += g.length;
    }
    final result = <core.TableCard, Offset>{};
    for (var r = 0; r < rowCount; r++) {
      final row = rows[r];
      final cards = row.fold(0, (sum, g) => sum + g.length);
      if (cards == 0) continue;
      final gaps = (row.length - 1) * _groupGap;
      final step = cards == 1
          ? 0.0
          : min(cardWidth * 0.62, (width - cardWidth - gaps) / (cards - 1));
      var x = (width - cardWidth - gaps - step * (cards - 1)) / 2;
      final y = height - cardHeight - (rowCount - 1 - r) * _rowStep;
      for (final g in row) {
        for (final c in g) {
          result[c] = Offset(x, y);
          x += step;
        }
        x += _groupGap;
      }
    }
    return result;
  }
}

/// Die eigene Hand, gruppiert und gefächert.
class HandView extends StatefulWidget {
  const HandView({
    super.key,
    required this.game,
    required this.layout,
    required this.height,
    required this.onTap,
    this.onInspect,
  });

  final CardTableController game;
  final HandLayout layout;
  final double height;
  final void Function(core.TableCard) onTap;

  /// Langer Druck auf eine Karte mit Figur.
  final void Function(core.TableCard)? onInspect;

  @override
  State<HandView> createState() => _HandViewState();
}

class _HandViewState extends State<HandView> {
  CardTableController get game => widget.game;
  HandLayout get layout => widget.layout;
  double get height => widget.height;
  void Function(core.TableCard) get onTap => widget.onTap;

  int? _round;

  /// Die Karten werden erst noch gemischt.
  bool _shuffling = false;

  @override
  void initState() {
    super.initState();
    _noteRound();
  }

  @override
  void didUpdateWidget(HandView old) {
    super.didUpdateWidget(old);
    _noteRound();
  }

  /// Nur wer am Beginn der Runde ausgeteilt bekommt, wartet auf das Mischen.
  void _noteRound() {
    _shuffling = game.isDealing && game.roundNumber != _round;
    _round = game.roundNumber;
  }

  VoidCallback? _inspect(core.TableCard card) => switch (widget.onInspect) {
    final inspect?
        when game.figureOf(card) != null || tarockPicture(card) != null =>
      () => inspect(card),
    _ => null,
  };

  @override
  Widget build(BuildContext context) {
    final hand = game.sortedHand;
    final positions = layout.positions(
      hand,
      height,
      groupOf: game.handGroup,
      size: game.handSpace,
    );
    final canSelect = game.canSelect;
    final playable = game.playableCards;
    final round = game.roundNumber;
    return SizedBox(
      width: layout.width,
      height: height,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (final (i, c) in hand.indexed)
            AnimatedPositioned(
              key: ValueKey((round, c.id)),
              duration: motion(context, 220),
              curve: Curves.easeOutCubic,
              left: positions[c]!.dx,
              top:
                  positions[c]!.dy -
                  (game.selected.contains(c) ? HandLayout.liftHeight : 0),
              child: _DealtCard(
                order: i / hand.length,
                afterShuffle: _shuffling,
                child: Semantics(
                  button: canSelect,
                  selected: game.selected.contains(c),
                  label: [cardName(c), ?game.figureOf(c)?.name].join(', '),
                  onTap: canSelect ? () => onTap(c) : null,
                  onLongPress: _inspect(c),
                  child: GestureDetector(
                    // Schon beim Berühren, nicht erst beim Loslassen: Das
                    // fühlt sich deutlich direkter an.
                    onTapDown: canSelect ? (_) => onTap(c) : null,
                    onLongPress: _inspect(c),
                    excludeFromSemantics: true,
                    child: PlayingCard(
                      card: c,
                      width: layout.cardWidth,
                      selected: game.selected.contains(c),
                      dimmed:
                          game.stage == TableStage.yourTurn &&
                          !playable.contains(c),
                      fresh: game.freshCards.contains(c),
                      figure: game.figureOf(c),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Lässt eine neu ausgeteilte Karte vom Tisch in die Hand gleiten.
class _DealtCard extends StatefulWidget {
  const _DealtCard({
    required this.order,
    required this.afterShuffle,
    required this.child,
  });

  /// 0 = erste Karte, 1 = letzte Karte.
  final double order;

  /// Die Karte kommt erst nach dem Mischen.
  final bool afterShuffle;
  final Widget child;

  @override
  State<_DealtCard> createState() => _DealtCardState();
}

class _DealtCardState extends State<_DealtCard> {
  static const _dealMs = 650;

  // Gilt für den ganzen Weg, auch wenn sich die Hand inzwischen ändert.
  late final int _waitMs = widget.afterShuffle
      ? core.tableShuffleTime.inMilliseconds
      : 0;
  late final Curve _curve = () {
    final start = _waitMs + widget.order * 0.6 * _dealMs;
    final total = _waitMs + _dealMs;
    return Interval(
      start / total,
      (start + 0.4 * _dealMs) / total,
      curve: Curves.easeOutCubic,
    );
  }();

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 1, end: 0),
    duration: motion(context, _waitMs + _dealMs),
    curve: _curve,
    builder: (_, t, child) => Transform.translate(
      offset: Offset(0, -160 * t),
      child: t == 0 ? child : Opacity(opacity: 1 - t, child: child),
    ),
    child: widget.child,
  );
}
