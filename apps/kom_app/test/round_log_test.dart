import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:kom_app/hosted_table_controller.dart';
import 'package:kom_app/app_settings.dart';
import 'package:kom_app/duel_controller.dart';
import 'package:kom_app/knockout_controller.dart';
import 'package:kom_app/krone_controller.dart';
import 'package:kom_app/praesident_controller.dart';
import 'package:kom_app/log_pdf.dart';
import 'package:kom_app/round_log.dart';
import 'package:kom_app/solo_controller.dart';
import 'package:kom_app/card_table_controller.dart';
import 'package:kom_app/theme.dart';
import 'package:kom_app/whist_controller.dart';
import 'package:kom_app/widgets/duel_table.dart';
import 'package:kom_app/widgets/praesident_table.dart';
import 'package:kom_app/widgets/knockout_table.dart';
import 'package:kom_app/widgets/krone_table.dart';
import 'package:kom_app/widgets/playing_card.dart';
import 'package:kom_app/widgets/solo_table.dart';
import 'package:kom_app/widgets/whist_table.dart';
import 'package:krone_core/krone_core.dart' as krone;
import 'package:material_ui/material_ui.dart';
import 'package:praesident_core/praesident_core.dart' as praesident;
import 'package:share_plus_platform_interface/share_plus_platform_interface.dart';
import 'package:whist_core/whist_core.dart' as whist;

import 'helpers.dart';

const _names = [
  'Johny',
  'Resi',
  'Franz',
  'Lisl',
  'Toni',
  'Vroni',
  'Sepp',
  'Gretl',
];

List<whist.SeatInfo> _seats(int count) => [
  for (final (p, name) in _names.take(count).indexed)
    whist.SeatInfo(
      name,
      p == 0 ? whist.SeatStatus.present : whist.SeatStatus.bot,
    ),
];

/// Eine Partie, in der alle Plätze von selbst spielen.
class _Match {
  _Match({
    required this.game,
    required this.table,
    required this.snapshot,
    required this.move,
    required this.nextRound,
  });

  final HostedTableController game;
  final Widget table;
  final Map<String, Object?> Function() snapshot;

  /// Der nächste Zug; `false`, wenn die Runde vorbei ist.
  final bool Function() move;
  final void Function() nextRound;

  void play(int moves) {
    for (var i = 0; i < moves && move(); i++) {}
    game.receive(snapshot());
  }

  void finish() {
    while (move()) {}
    game.receive(snapshot());
  }

  void deal() {
    nextRound();
    game.receive(snapshot());
  }
}

double _noPace() => 0;

_Match _whistMatch() {
  final match = whist.WhistMatch(random: Random(3))..startNextRound();
  whist.WhistSnapshot table() => whist.WhistSnapshot.of(match, _seats(4), 0);
  final game = WhistController(first: table(), send: (_) {}, pace: _noPace);
  return _Match(
    game: game,
    table: WhistTable(game: game, matchOverActions: const []),
    snapshot: () => table().toJson(),
    move: () {
      final p = match.toMove;
      if (p == null) return false;
      match.play(p, match.legalCards().first);
      return true;
    },
    nextRound: match.startNextRound,
  );
}

_Match _duelMatch() {
  final match = whist.DuelMatch(
    rules: const whist.WhistRules(target: 10),
    random: Random(3),
  )..startNextRound();
  whist.DuelSnapshot table() => whist.DuelSnapshot.of(match, _seats(2), 0);
  final game = DuelController(first: table(), send: (_) {}, pace: _noPace);
  return _Match(
    game: game,
    table: DuelTable(game: game, matchOverActions: const []),
    snapshot: () => table().toJson(),
    move: () {
      final p = match.toMove;
      if (p == null) return false;
      match.play(p, match.legalCards().first);
      return true;
    },
    nextRound: match.startNextRound,
  );
}

_Match _knockoutMatch() {
  final match = whist.KnockoutMatch(players: 7, random: Random(3))
    ..startNextRound();
  whist.KnockoutSnapshot table() =>
      whist.KnockoutSnapshot.of(match, _seats(7), 0);
  final game = KnockoutController(first: table(), send: (_) {}, pace: _noPace);
  return _Match(
    game: game,
    table: KnockoutTable(game: game, matchOverActions: const []),
    snapshot: () => table().toJson(),
    move: () {
      final p = match.toMove;
      if (p == null) return false;
      if (match.board.trump == null) {
        match.nameTrump(p, whist.Suit.hearts);
      } else if (match.board.mayHold(p)) {
        match.hold(p);
      } else {
        match.play(p, match.legalCards().first);
      }
      return true;
    },
    nextRound: match.startNextRound,
  );
}

_Match _soloMatch() {
  final match = whist.SoloMatch(random: Random(3))..startNextRound();
  whist.SoloSnapshot table() => whist.SoloSnapshot.of(match, _seats(4), 0);
  final game = SoloController(first: table(), send: (_) {}, pace: _noPace);
  return _Match(
    game: game,
    table: SoloTable(game: game, matchOverActions: const []),
    snapshot: () => table().toJson(),
    move: () {
      final p = match.toMove;
      if (p == null) return false;
      switch (match.board.step) {
        case whist.SoloStep.call:
          // Resi spielt immer Abondance.
          match.call(
            p,
            p == 1 && match.board.contract == null
                ? whist.SoloCall.abundance
                : whist.SoloCall.pass,
          );
        case whist.SoloStep.nameTrump:
          match.nameTrump(
            p,
            match.board.turnUp.suit == whist.Suit.hearts
                ? whist.Suit.spades
                : whist.Suit.hearts,
          );
        default:
          match.play(p, match.legalCards().first);
      }
      return true;
    },
    nextRound: match.startNextRound,
  );
}

_Match _praesidentMatch() {
  final match = praesident.Match(
    playerCount: 8,
    settings: const praesident.RuleSettings(packs: 4),
    random: Random(3),
  )..startNextRound();
  final bot = praesident.MediumBot();
  void exchange() {
    for (final ex in match.exchanges.toList()) {
      match.returnCards(
        ex.to,
        bot.chooseReturnCards(match.hand(ex.to), ex.count),
      );
    }
  }

  praesident.PraesidentSnapshot table() =>
      praesident.PraesidentSnapshot.of(match, _seats(8), 0);
  final game = PraesidentController(
    first: table(),
    send: (_) {},
    pace: _noPace,
  );
  return _Match(
    game: game,
    table: PraesidentTable(game: game, matchOverActions: const []),
    snapshot: () => table().toJson(),
    move: () {
      final round = match.round;
      if (round == null || match.checkRoundEnd()) return false;
      final p = round.toMove;
      final move = bot.chooseMove(praesident.PlayerView.fromRound(round, p));
      move.isPass ? round.pass(p) : round.play(p, move.cards!);
      return !match.checkRoundEnd();
    },
    nextRound: () {
      match.startNextRound();
      exchange();
    },
  );
}

_Match _kroneMatch([List<int> packs = const [1, 2, 3, 4, 5, 6, 7, 8]]) {
  final random = Random(3);
  final match = krone.KroneMatch(
    players: 6,
    rules: krone.KroneRules(packs: packs),
    random: random,
  )..startNextRound();
  final bot = krone.KroneEasyBot(random: random);
  krone.KroneSnapshot table() => krone.KroneSnapshot.of(match, _seats(6), 0);
  final game = KroneController(
    first: table(),
    send: (_) {},
    pace: _noPace,
    quickSelect: () => true,
  );
  return _Match(
    game: game,
    table: KroneTable(game: game, matchOverActions: const []),
    snapshot: () => table().toJson(),
    move: () {
      final p = match.toMove;
      if (p == null) return false;
      bot.chooseMove(krone.KroneView.of(match, p)).applyTo(match, p);
      return true;
    },
    nextRound: match.startNextRound,
  );
}

const _covered = 'verdeckt';

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 30; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Wartet, bis alles abgespielt ist.
Future<void> _playBack(WidgetTester tester, CardTableController game) async {
  await tester.pump();
  for (var i = 0; i < 20000 && game.stage == TableStage.watching; i++) {
    await tester.pump(const Duration(milliseconds: 1));
    if (game.pile.isEmpty && i > 5000) break;
  }
  await _settle(tester);
}

Future<void> _show(WidgetTester tester, Size size, Widget table) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    SettingsScope(
      settings: await testSettings(),
      child: MaterialApp(theme: komTheme(Cloth.petrol), home: table),
    ),
  );
  await _settle(tester);
}

Future<void> _openFromScores(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Punktestand'));
  await _settle(tester);
  await tester.ensureVisible(find.text('Protokoll'));
  await tester.tap(find.text('Protokoll'));
  await _settle(tester);
}

Future<void> _close(WidgetTester tester) async {
  await tester.tapAt(const Offset(5, 5));
  await _settle(tester);
}

/// Jede Karte im Protokoll, die eine Figur hat, zeigt sie auch.
void _expectFigures(WidgetTester tester) {
  final cards = tester
      .widgetList<PlayingCard>(
        find.descendant(
          of: find.byType(BottomSheet),
          matching: find.byType(PlayingCard),
        ),
      )
      .where((c) => krone.kroneAbilityOf(c.card as krone.Card) != null);
  expect(cards, isNotEmpty);
  for (final card in cards) {
    expect(card.figure?.picture, isNotNull, reason: '${card.card}');
  }
}

void _expectText(List<Object> texts) {
  for (final text in texts) {
    final finder = text is Pattern && text is! String
        ? find.textContaining(text)
        : find.text(text as String);
    expect(finder, findsWidgets, reason: '$text');
  }
}

void _playFirst(PraesidentController game) {
  game.selected
    ..clear()
    ..addAll(game.legalPlays.first.cards);
  game.playSelected();
}

void main() {
  final cases =
      <
        String,
        ({
          _Match Function() match,
          int moves,
          List<Object> during,
          List<Object> after,
        })
      >{
        'Whist': (
          match: _whistMatch,
          moves: 14,
          during: ['1. und 2. Stich: $_covered', '3. Stich', '4. Stich'],
          after: ['1. Stich', '13. Stich', RegExp('^Trumpf .*Stiche: ihr')],
        ),
        'Whist zu zweit': (
          match: _duelMatch,
          moves: 9,
          during: [
            '1. bis 3. Stich: $_covered',
            '4. Stich',
            '5. Stich',
            RegExp('nimmst? '),
          ],
          after: [
            '1. Stich',
            '26. Stich',
            'Stapel leer: Ab hier zählen die Stiche',
          ],
        ),
        'Knock-out-Whist': (
          match: _knockoutMatch,
          moves: 24,
          during: ['1. und 2. Stich: $_covered', '3. Stich', 'Aufgedeckt'],
          after: ['1. Stich', '7. Stich'],
        ),
        'Solo-Whist': (
          match: _soloMatch,
          moves: 18,
          during: [
            'Resi: Abondance',
            'Du: Passe',
            RegExp('^Resi bestimmt Trumpf '),
            RegExp('^Abondance: Resi'),
          ],
          after: ['1. Stich', RegExp('(Gewonnen|Verloren)\$')],
        ),
        'Präsident': (
          match: _praesidentMatch,
          moves: 40,
          during: [RegExp('Stich.*: $_covered\$')],
          after: ['1. Stich', RegExp('^Gepasst: '), RegExp('^Fertig: ')],
        ),
        'Kingsrush': (
          match: _kroneMatch,
          moves: 40,
          during: [RegExp('Stich.*: $_covered\$')],
          after: ['1. Stich', RegExp('^Gepasst: '), RegExp('^Fertig: ')],
        ),
        'Kingsrush mit Orten': (
          match: () => _kroneMatch(const [6]),
          moves: 40,
          during: [RegExp('Stich.*: $_covered\$')],
          after: [
            '1. Stich',
            RegExp('bleibt vor .* liegen'),
            RegExp('^Fertig: '),
          ],
        ),
      };
  for (final MapEntry(key: name, value: test) in cases.entries) {
    for (final size in const [Size(320, 568), Size(390, 844), Size(844, 390)]) {
      testWidgets('$name bei ${size.width.toInt()} Breite', (tester) async {
        final match = test.match();
        await _show(tester, size, match.table);
        match.play(test.moves);
        await _playBack(tester, match.game);
        await _openFromScores(tester);
        expect(find.text('Protokoll Runde 1'), findsOneWidget);
        _expectText([
          ...test.during,
          'Ältere Stiche bleiben bis zum Ende der Runde verdeckt.',
        ]);
        expect(tester.takeException(), isNull);
        await _close(tester);

        match.finish();
        await _playBack(tester, match.game);
        expect(match.game.stage, TableStage.roundOver);
        await tester.tap(find.text('Protokoll'));
        await _settle(tester);
        _expectText(test.after);
        expect(find.textContaining(_covered), findsNothing);
        if (match.game is KroneController) _expectFigures(tester);
        expect(tester.takeException(), isNull);
        await _close(tester);

        // In der nächsten Runde lässt sich noch zurückblättern.
        match.deal();
        await _settle(tester);
        await _openFromScores(tester);
        expect(find.text('Protokoll Runde 2'), findsOneWidget);
        await tester.tap(find.byTooltip('Vorige Runde'));
        await _settle(tester);
        expect(find.text('Protokoll Runde 1'), findsOneWidget);
        _expectText(test.after);
        expect(find.textContaining(_covered), findsNothing);
        expect(tester.takeException(), isNull);
        await _close(tester);
        match.game.dispose();
      });
    }
  }

  // Das Plugin merkt sich beim ersten Teilen, mit wem es spricht.
  final platform = FakeShare();
  setUpAll(() => SharePlatform.instance = platform);
  for (final MapEntry(key: name, value: test) in cases.entries) {
    testWidgets('$name als PDF teilen', (tester) async {
      platform
        ..shared.clear()
        ..fails = false;
      final match = test.match();
      await _show(tester, const Size(320, 568), match.table);
      match.finish();
      await _playBack(tester, match.game);
      await tester.tap(find.text('Protokoll'));
      await _settle(tester);
      expect(find.text('Alle Runden'), findsNothing);
      await tapShare(tester, 'Als PDF teilen');
      await _close(tester);

      match
        ..deal()
        ..play(test.moves);
      await _playBack(tester, match.game);
      await _openFromScores(tester);
      await tapShare(tester, 'Alle Runden');
      expect(tester.takeException(), isNull);

      final game = name.replaceFirst(' mit Orten', '');
      expect(
        [for (final p in platform.shared) p.fileNameOverrides!.single],
        ['Protokoll $game Runde 1.pdf', 'Protokoll $game.pdf'],
      );
      for (final params in platform.shared) {
        expect(params.sharePositionOrigin!.isEmpty, isFalse);
        final file = params.files!.single;
        expect(file.mimeType, 'application/pdf');
        final bytes = (await tester.runAsync(file.readAsBytes))!;
        expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
      }

      platform.fails = true;
      await tapShare(tester, 'Als PDF teilen');
      expect(
        find.text('Das Teilen hat nicht geklappt. Versuch es noch einmal.'),
        findsOneWidget,
      );
      await _close(tester);
      match.game.dispose();
    });
  }

  testWidgets('auch ein sehr langer Stich passt ins PDF', (tester) async {
    final cards = [
      for (final (i, suit) in praesident.Suit.values.indexed)
        praesident.Card(i, praesident.Rank.five, suit),
    ];
    final log = RoundLog(1, (p) => _names[p]);
    for (var i = 0; i < 80; i++) {
      log
        ..play(i % 8, cards)
        ..openTrick.details.add('Zeile $i');
    }
    log.win(0);
    final pdf = await tester.runAsync(
      () => roundLogPdf(
        game: 'Präsident',
        you: '',
        time: DateTime(2026),
        rounds: [log],
      ),
    );
    expect(String.fromCharCodes(pdf!.take(5)), '%PDF-');
  });

  testWidgets('zu zweit bleibt geheim, was der Gegner zieht', (tester) async {
    final match = _duelMatch();
    final game = match.game as DuelController;
    await _show(tester, const Size(390, 844), match.table);
    match.play(8);
    await _playBack(tester, game);
    Iterable<whist.DuelDrew> won() => game.playedRounds.first.events
        .whereType<whist.DuelDrew>()
        .where((e) => e.player == 0);
    expect(won(), isNotEmpty);
    expect(won().every((e) => e.hidden == null), isTrue);
    match.finish();
    await _playBack(tester, game);
    expect(won().every((e) => e.hidden != null), isTrue);
    game.dispose();
  });

  testWidgets('allein mit der KI steht der ganze eigene Tausch da', (
    tester,
  ) async {
    final game = await LocalPraesident.open();
    var exchanges = 0;
    for (var i = 0; i < 200000 && game.roundNumber < 8; i++) {
      await tester.pump(const Duration(milliseconds: 1));
      switch (game.stage) {
        case TableStage.yourTurn:
          game.legalPlays.isEmpty || i.isEven && game.canPass
              ? game.pass()
              : _playFirst(game);
        case TableStage.returnCards:
          game.sortedHand.take(game.returnCount).toList().forEach(game.toggle);
          final given = game.selected.toList();
          expect(game.roundLogs.last.opening, hasLength(1));
          game.returnSelected();
          await tester.pump();
          final [_, (text, cards)] = game.roundLogs.last.opening;
          expect(text, 'Du gibst zurück');
          expect(cards, given);
          exchanges++;
        case TableStage.exchangeResult:
          final [(text, _), _] = game.roundLogs.last.opening;
          expect(text, 'Du gibst ab');
          game.confirmExchange();
          exchanges++;
        case TableStage.roundOver:
          final log = game.roundLogs.last;
          expect(log.round, game.roundNumber);
          expect(log.isOver, isTrue);
          // Jede gelegte Karte steht genau einmal da.
          final played = [
            for (final trick in log.course.whereType<LogTrick>())
              for (final (_, cards) in trick.plays) ...cards,
          ];
          expect(played, [
            for (final e
                in game.table.events.whereType<praesident.PlayedEvent>())
              ...e.combination.cards,
          ]);
          game.nextRound();
        default:
      }
    }
    expect(game.roundNumber, 8);
    expect(exchanges, isPositive);
    game.dispose();
  });
}
