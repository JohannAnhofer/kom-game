import 'package:flutter_test/flutter_test.dart';
import 'package:kom_app/praesident_controller.dart';
import 'package:kom_app/card_table_controller.dart';
import 'package:kom_games/kom_games.dart';
import 'package:praesident_core/praesident_core.dart';

import 'helpers.dart';

/// Lässt Animationen und KI laufen, bis der Mensch etwas tun kann.
Future<void> _settle(WidgetTester tester, PraesidentController game) async {
  for (var i = 0; i < 2000 && game.stage == TableStage.watching; i++) {
    await tester.pump(const Duration(milliseconds: 1));
  }
  expect(game.stage, isNot(TableStage.watching));
}

/// Spielt für den Menschen, bis [until] eintritt.
Future<void> _playUntil(
  WidgetTester tester,
  PraesidentController game,
  bool Function() until,
) async {
  final helper = MediumBot();
  void select(List<Card> cards) {
    for (final c in cards) {
      if (!game.selected.contains(c)) game.toggle(c);
    }
    for (final c in game.selected.difference(cards.toSet())) {
      game.toggle(c);
    }
  }

  for (var i = 0; i < 1000; i++) {
    await _settle(tester, game);
    if (until()) return;
    switch (game.stage) {
      case TableStage.yourTurn:
        final play = game.legalPlays.firstOrNull;
        if (play == null) {
          game.pass();
        } else {
          select(play.cards);
          expect(game.selectedPlay, isNotNull);
          game.playSelected();
        }
      case TableStage.returnCards:
        select(helper.chooseReturnCards(game.hand, game.returnCount));
        game.returnSelected();
      case TableStage.exchangeResult:
        game.confirmExchange();
      case TableStage.roundOver:
        game.nextRound();
      case TableStage.watching || TableStage.exchanging || TableStage.matchOver:
        fail('unerwarteter Zustand ${game.stage}');
    }
    // Die Antwort der Tischleitung ist manchmal erst jetzt unterwegs.
    await tester.pump();
  }
  fail('Partie endet nicht');
}

void main() {
  testWidgets('spielt eine Partie zu Ende und speichert nach jeder Runde', (
    tester,
  ) async {
    final saves = <SavedPraesident?>[];
    final game = await LocalPraesident.open(
      setup: const PraesidentSetup(settings: RuleSettings(rounds: 3)),
      quickSelect: false,
      onRoundSaved: saves.add,
    );
    await _playUntil(tester, game, () => game.stage == TableStage.matchOver);
    expect(saves.map((s) => s?.completedRounds), [1, 2, null]);
    // Der abgespielte Stand stimmt am Ende mit dem Spielkern überein.
    for (var p = 0; p < 4; p++) {
      expect(game.places[p], game.table.lastFinishOrder!.indexOf(p));
      expect(game.handSizes[p], game.table.handSizes[p]);
    }
    game.dispose();
  });

  testWidgets('spielt auch gegen „Schwer“ mit allen Regel-Optionen', (
    tester,
  ) async {
    final game = await LocalPraesident.open(
      setup: const PraesidentSetup(
        players: 3,
        level: BotLevel.hard,
        settings: RuleSettings(
          packs: 1,
          rounds: 2,
          jokersAreWild: true,
          passIsFinal: false,
        ),
      ),
      quickSelect: false,
    );
    await _playUntil(tester, game, () => game.stage == TableStage.matchOver);
    game.dispose();
  });

  testWidgets('gespeicherte Partie geht mit der nächsten Runde weiter', (
    tester,
  ) async {
    SavedPraesident? saved;
    final first = await LocalPraesident.open(
      quickSelect: false,
      onRoundSaved: (s) => saved = s,
    );
    await _playUntil(tester, first, () => saved != null);
    first.dispose();

    final restored = SavedPraesident.fromJson(saved!.toJson());
    final second = await LocalPraesident.open(resumeFrom: restored);
    expect(second.roundNumber, 2);
    expect(second.scores, saved!.scores);
    second.dispose();
  });

  testWidgets('ein Tipp wählt beim Anspielen die ganze Gruppe', (tester) async {
    final game = await LocalPraesident.open(quickSelect: false);
    await _playUntil(
      tester,
      game,
      () => game.stage == TableStage.yourTurn && !game.canPass,
    );
    final single = game.hand.first;
    game.toggle(single);
    expect(game.selected, {single});
    game.dispose();

    final quick = await LocalPraesident.open();
    await _playUntil(tester, quick, () {
      if (quick.stage != TableStage.yourTurn || quick.canPass) return false;
      return quick.hand.any(
        (c) => quick.hand.where((o) => o.rank == c.rank).length > 1,
      );
    });
    final card = quick.hand.firstWhere(
      (c) => quick.hand.where((o) => o.rank == c.rank).length > 1,
    );
    final group = quick.hand.where((c) => c.rank == card.rank).toSet();
    quick.toggle(card);
    expect(quick.selected, group);
    // Ein zweiter Tipp nimmt nur diese Karte wieder heraus.
    quick.toggle(card);
    expect(quick.selected, group.difference({card}));
    quick.dispose();
  });

  testWidgets('ein Tipp wählt beim Bedienen genau die nötige Anzahl', (
    tester,
  ) async {
    final game = await LocalPraesident.open();
    int needed() => game.currentCombination?.size ?? 0;
    Iterable<Card> candidates() => game.hand.where(
      (c) =>
          game.playableCards.contains(c) &&
          game.hand.where((o) => o.rank == c.rank).length > needed(),
    );
    await _playUntil(
      tester,
      game,
      () =>
          game.stage == TableStage.yourTurn &&
          game.canPass &&
          candidates().isNotEmpty,
    );
    final card = candidates().first;
    game.toggle(card);
    expect(game.selected, hasLength(needed()));
    expect(game.selected, contains(card));
    expect(game.selectedPlay, isNotNull);
    game.toggle(card);
    expect(game.selected, isEmpty);
    game.dispose();
  });
}
