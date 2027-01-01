import 'dart:convert';
import 'dart:math';

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:kom_app/app_settings.dart';
import 'package:kom_app/card_table_controller.dart';
import 'package:kom_app/krone_controller.dart';
import 'package:kom_app/lan/lan_session.dart';
import 'package:kom_app/lan/table_player.dart';
import 'package:kom_app/main.dart';
import 'package:kom_app/screens/lan_table_screen.dart';
import 'package:kom_app/theme.dart';
import 'package:kom_app/widgets/die_view.dart';
import 'package:kom_app/widgets/krone_figures.dart';
import 'package:kom_app/widgets/krone_question.dart';
import 'package:kom_app/widgets/krone_table.dart';
import 'package:kom_app/widgets/playing_card.dart';
import 'package:kom_app/widgets/round_log_sheet.dart';
import 'package:kom_app/widgets/seat_view.dart';
import 'package:kom_games/kom_games.dart';
import 'package:krone_core/krone_core.dart' as core;
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

void _setSize(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<void> _tapText(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text));
  await tester.pumpAndSettle();
  await tester.tap(find.text(text));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
}

KroneController _game(WidgetTester tester) =>
    tester.widget<KroneTable>(find.byType(KroneTable)).game;

/// Beantwortet die offene Frage irgendwie. [turn] sorgt für Abwechslung.
void _fillIn(KroneController game, int turn) {
  final question = game.question!;
  switch (question.ask) {
    case core.KroneAsk.order:
      question.players.indexed.map((e) => e.$1).forEach(game.choose);
    case core.KroneAsk.deal:
      game
        ..choose(turn % question.cards.length)
        ..dealTo(turn % question.players.length);
    case core.KroneAsk.play:
      question.sets[turn % question.sets.length].forEach(game.choose);
    case core.KroneAsk.pair:
      final first = turn % question.cards.length;
      final rank = question.cards[first].rank;
      [
        for (final (i, c) in question.cards.indexed)
          if (c.rank == rank) i,
      ].take(2).forEach(game.choose);
    case core.KroneAsk.look:
      break;
    default:
      final needed = [
        for (final (i, c) in question.cards.indexed)
          if (question.need.contains(c)) i,
      ];
      final count = [
        question.players.length,
        question.options.length,
        question.cards.length,
      ].reduce(max);
      final order = [
        ...needed.take(1),
        for (var i = 0; i < count; i++)
          if (needed.isEmpty || (turn + i) % count != needed.first)
            (turn + i) % count,
      ];
      for (final i in order) {
        if (game.canAnswer) return;
        game.choose(i);
      }
  }
}

/// Spielt über die Oberfläche, bis die Runde vorbei ist.
Future<void> _playRound(WidgetTester tester) async {
  // Jede vierte Frage wird verneint. Wer den Wiedergänger immer zurücknimmt,
  // könnte sonst ewig mit ihm weiterspielen.
  var questions = 0;
  // Zu acht mit allen Packs dauert eine Runde gut eine Viertelstunde.
  for (var i = 0; i < 30000; i++) {
    final game = _game(tester);
    if (game.stage == TableStage.yourTurn) {
      expect(game.handSizes[0], game.hand.length);
    }
    switch (game.stage) {
      case TableStage.roundOver || TableStage.matchOver:
        await tester.pump(const Duration(milliseconds: 500));
        return;
      case TableStage.returnCards:
        expect(game.tribute!.to, 0);
        final card = game.hand.first;
        game.toggle(card);
        await tester.pump();
        expect(
          game.selected,
          game.hand.where((c) => c.rank == card.rank).toSet(),
        );
        await tester.tap(find.text('Schenken'));
      case TableStage.yourTurn when game.question != null:
        final question = game.question!;
        expect(find.text(kroneHeading(question)), findsWidgets);
        final (no, yes) = kroneAnswers(question);
        if (question.optional && no.isNotEmpty && ++questions % 4 == 0) {
          await tester.tap(find.text(no));
        } else {
          _fillIn(game, i);
          await tester.pump();
          expect(game.canAnswer, isTrue, reason: '${question.toJson()}');
          await tester.tap(find.text(yes));
        }
      case TableStage.yourTurn when game.readings.isNotEmpty:
        final reading = game.readings[i % game.readings.length];
        // „König“ steht auch als Titel bei einem Spieler.
        final button = find.descendant(
          of: find.byType(KroneReadingPanel),
          matching: find.text(
            KroneReadingPanel.label(reading, game.nameOfCard),
          ),
        );
        await tester.ensureVisible(button);
        await tester.tap(button);
      case TableStage.yourTurn:
        if (game.canPass && i % 5 == 0) {
          await tester.tap(find.text('Passen'));
        } else {
          game.toggle(game.playableCards.first);
          await tester.pump();
          expect(game.canPlay, isTrue);
          await tester.tap(find.text('Legen'));
        }
      default:
    }
    await tester.pump(const Duration(milliseconds: 100));
  }
  final game = _game(tester);
  fail(
    'Die Runde endet nicht: ${game.stage}, Hand ${game.hand}, '
    'Karten ${game.handSizes}, Frage ${game.question?.ability}, '
    'Verlauf ${game.log.reversed.take(8).toList()}',
  );
}

const _seats = [
  core.SeatInfo('Johny', core.SeatStatus.present),
  core.SeatInfo('Resi', core.SeatStatus.bot),
  core.SeatInfo('Franz', core.SeatStatus.bot),
  core.SeatInfo('Lisl', core.SeatStatus.bot),
];

/// Ein Tisch, an dem der Test alle Plätze spielt; der Mensch ist Platz 0.
class _FixedTable {
  _FixedTable(
    this.match, {
    this.quickSelect = true,
    this.asked,
    this.now = const {},
    this.pace = 0,
  });

  final core.KroneMatch match;
  final bool quickSelect;

  /// Eine Frage an den Menschen, die nicht aus der Partie kommt.
  final core.KroneQuestion? asked;

  /// Was sonst noch anders ist als in der Partie.
  final Map<String, Object?> now;
  final double pace;
  final List<core.MoveMessage> sent = [];
  late final game = KroneController(
    first: core.KroneSnapshot.fromJson({
      ..._snapshot.toJson(),
      'now': {..._snapshot.situation.toJson(), ...now},
      if (asked case final asked?) 'question': asked.toJson(),
    }),
    send: (m) => sent.add(m as core.MoveMessage),
    pace: () => pace,
    quickSelect: () => quickSelect,
  );

  core.KroneSnapshot get _snapshot => core.KroneSnapshot.of(match, _seats, 0);

  void update() => game.receive(_snapshot.toJson());

  /// Als Nächstes geschieht [event].
  void receiveWith(core.KroneEvent event, {core.KroneQuestion? question}) {
    final now = _snapshot.toJson();
    game.receive({
      ...now,
      'events': [...now['events']! as List, event.toJson()],
      if (question != null) 'question': question.toJson(),
    });
  }

  Future<void> show(WidgetTester tester) async {
    await tester.pumpWidget(
      SettingsScope(
        settings: await testSettings(),
        child: MaterialApp(
          theme: komTheme(Cloth.petrol),
          home: KroneTable(game: game, matchOverActions: const []),
        ),
      ),
    );
    await settle(tester);
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(tester.takeException(), isNull);
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    game.dispose();
  }
}

core.KroneMatch _resumed(List<int> order) => core.KroneMatch.resume(
  rules: core.KroneRules(packs: const [2]),
  completedRounds: 1,
  lastDealer: 3,
  scores: const [0, 0, 0, 0],
  lastFinishOrder: order,
  random: Random(1),
);

/// Eine neue Runde, in der der Tribut schon bezahlt ist.
core.KroneMatch _afterRound(List<int> order) {
  final match = _resumed(order)..startNextRound();
  while (match.round.question != null) {
    final count = match.round.question!.count;
    match.answer(match.toMove!, [for (var i = 0; i < count; i++) i]);
  }
  return match;
}

/// Eine Karte ohne Fähigkeit, z. B. `_plain('♠5')`.
core.Card _plain(String name) =>
    core.kroneDeck.firstWhere((c) => '$c' == name && core.kronePackOf(c) == 7);

core.Card _figure(core.KroneAbility ability) =>
    core.kroneDeck.firstWhere((c) => core.kroneAbilityOf(c) == ability);

/// Ein Tisch mit festen Karten: Der Mensch hat [figure] und spielt an.
_FixedTable _tableWith(
  core.KroneAbility figure, {
  String mine = '♠3 ♥3 ♦4',
  List<String> others = const ['♠5 ♥6 ♦7 ♣8', '♥5 ♦6 ♣7 ♠8', '♦5 ♣6 ♠7 ♥8'],
  bool collector = false,
  core.KroneQuestion? asked,
  double pace = 0,
}) {
  final hands = [
    [_figure(figure), ...mine.split(' ').map(_plain)],
    for (final hand in others) hand.split(' ').map(_plain).toList(),
  ];
  // Resi bekommt den Zöllner statt ihrer letzten Karte.
  if (collector) hands[1].last = _figure(core.KroneAbility.collector);
  final match =
      core.KroneMatch(
        players: 4,
        rules: core.KroneRules(packs: const [1, 2, 3]),
        firstDealer: 3,
        random: Random(3),
      )..deal([
        for (var i = 0; i < 4; i++)
          for (final hand in hands) hand[i],
        core.kroneDeck.firstWhere(core.isStartCard),
      ]);
  return _FixedTable(match, asked: asked, pace: pace);
}

/// Lisl hat [lead] ausgespielt, und der Mensch ist mit [mine] an der Reihe.
_FixedTable _tableAfter(
  String lead,
  List<core.Card> mine, {
  Map<String, Object?> now = const {},
  double pace = 0,
}) {
  final start = core.kroneDeck.firstWhere(core.isStartCard);
  final played = lead.split(' ').map(_plain).toList();
  final spare = core.kroneDeck
      .where((c) => core.kronePackOf(c) > 7 && core.kroneAbilityOf(c) == null)
      .iterator;
  final size = max(mine.length, played.length + 2);
  final hands = [
    for (final hand in [
      mine,
      <core.Card>[],
      <core.Card>[],
      [...played, start],
    ])
      [
        ...hand,
        for (var i = hand.length; i < size; i++) (spare..moveNext()).current,
      ],
  ];
  final match =
      core.KroneMatch(
        players: 4,
        rules: core.KroneRules(packs: const [1, 2, 3, 4, 5, 6]),
        firstDealer: 3,
        random: Random(3),
      )..deal([
        for (var i = 0; i < size; i++)
          for (final hand in hands) hand[i],
      ]);
  match.play(3, core.KronePlay.plain(played));
  return _FixedTable(match, now: now, pace: pace);
}

core.Card _figureOnHand(_FixedTable table) =>
    table.game.hand.firstWhere((c) => table.game.figureOf(c) != null);

void main() {
  for (final size in const [
    Size(320, 568),
    Size(390, 844),
    Size(844, 390),
    Size(820, 1180),
    Size(1376, 1032),
  ]) {
    for (final (players, packs) in const [
      (4, [4, 5]),
      (6, [2, 3]),
      (5, [6]),
      (4, [7, 8]),
      (4, [9, 10]),
      (8, [1, 2, 3, 4, 5, 6, 7, 8, 9, 10]),
    ]) {
      testWidgets('$size, $players Spieler: ganze Partie ohne Layoutfehler', (
        tester,
      ) async {
        _setSize(tester, size);
        final settings = await testSettings({
          'game': 'krone',
          'pace': 'fast',
          'kroneSetup': jsonEncode(
            KroneSetup(
              players: players,
              // Zu viert gewinnt der Mensch damit fast immer und verschenkt
              // Almosen, sonst gibt er meist Tribut.
              level: players == 4 ? BotLevel.easy : BotLevel.medium,
              rules: core.KroneRules(packs: packs, rounds: 3),
            ).toJson(),
          ),
        });
        await tester.pumpWidget(KomApp(settings: settings));
        await _tapText(tester, 'Neue Partie');
        await tester.pump();
        expect(find.byType(SeatView), findsNWidgets(players - 1));
        expect(find.text('Runde 1 von 3'), findsOneWidget);
        // Vorher wird noch gemischt.
        await tester.pump(core.tableShuffleTime * Pace.fast.factor);
        if (packs.contains(9)) {
          // Zuerst geht es um das Phantom und den Namenlosen.
          expect(find.text('Wer beginnt?'), findsNothing);
        } else if (packs.contains(2)) {
          expect(find.byType(DieView), findsNothing);
          expect(find.textContaining('mit der Startkarte'), findsOneWidget);
        } else {
          expect(find.byType(DieView), findsNWidgets(players));
          expect(find.text('Wer beginnt?'), findsOneWidget);
        }
        for (var round = 1; round <= 3; round++) {
          await _playRound(tester);
          expect(tester.takeException(), isNull);
          final game = _game(tester);
          final saved =
              (await AppSettings.load()).savedOf(GameKind.krone) as SavedKrone?;
          if (round == 3) {
            expect(game.stage, TableStage.matchOver);
            expect(saved, isNull);
            break;
          }
          expect(saved!.completedRounds, round);
          expect(saved.scores, game.scores);
          expect(saved.lastFinishOrder, game.lastFinishOrder);
          await _tapText(tester, 'Nächste Runde');
        }
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 3));
      });
    }
  }

  testWidgets('als König: Tribut sehen, eine ganze Höhe schenken', (
    tester,
  ) async {
    _setSize(tester, const Size(320, 568));
    final table = _FixedTable(_afterRound([0, 1, 2, 3]));
    await table.show(tester);
    final game = table.game;
    expect(find.text('Du bist König'), findsOneWidget);
    expect(find.text('Tribut von Lisl (Verstoßener):'), findsOneWidget);
    expect(game.givesAlms, isTrue);
    expect(game.freshCards, game.tribute!.cards!.toSet());
    expect(game.handSizes[0], game.hand.length);
    final card = game.hand.first;
    game.toggle(card);
    game.toggle(card);
    expect(game.selected, isEmpty);
    game.toggle(card);
    game.giveSelected();
    expect(table.sent.single.action, core.KroneMoveMessage.almsName);
    expect(table.sent.single.cards, [card.rank.index]);

    table.match.giveAlms(0, card.rank);
    table.update();
    await table.settle(tester);
    expect(game.stage, TableStage.exchanging);
    expect(find.text('Resi sucht Almosen aus'), findsOneWidget);
    expect(find.text('Du bist König'), findsNothing);
    table.match.giveAlms(1, table.match.round.hand(1).first.rank);
    table.update();
    await table.settle(tester);
    expect(game.handSizes, [
      for (var p = 0; p < 4; p++) table.match.round.hand(p).length,
    ]);
    expect(game.active, table.match.toMove);
    await table.close(tester);
  });

  testWidgets('als Verstoßener: Tribut und Almosen sehen', (tester) async {
    _setSize(tester, const Size(320, 568));
    final table = _FixedTable(_afterRound([1, 2, 3, 0]));
    await table.show(tester);
    expect(find.text('Dein Tribut an Resi (König):'), findsOneWidget);
    expect(find.textContaining('sucht gerade aus'), findsOneWidget);
    final gift = table.match.round.hand(1).first.rank;
    table.match.giveAlms(1, gift);
    table.update();
    await table.settle(tester);
    expect(find.text('Als Almosen bekommst du:'), findsOneWidget);
    expect(table.game.alms!.cards!.map((c) => c.rank).toSet(), {gift});
    // Hinter verdeckten Geschenken der anderen steckt nichts Lesbares.
    table.match.giveAlms(2, table.match.round.hand(2).first.rank);
    table.update();
    await table.settle(tester);
    final others = core.KroneSnapshot.of(
      table.match,
      _seats,
      0,
    ).events.whereType<core.KroneGift>().where((e) => !e.involves(0));
    expect(others, hasLength(2));
    expect(others.map((e) => e.cards), everyElement(isNull));
    await table.close(tester);
  });

  testWidgets('Tribut: Unter gleich hohen Karten sucht man selbst aus', (
    tester,
  ) async {
    _setSize(tester, const Size(320, 568));
    // Der Mensch ist Verstoßener, Lisl ist Hofnarr.
    final match = _resumed([1, 2, 3, 0]);
    final hands = [
      ['♠2', '♥A', '♠A', '♦A', '♠3'],
      ['♠4', '♥4', '♦4', '♣4', '♥3'],
      ['♠5', '♥5', '♦5', '♣5', '♦3'],
      ['♠K', '♥K', '♦6', '♣6', '♣3'],
    ];
    // Ausgeteilt wird ab dem linken Nachbarn des nächsten Gebers.
    match.deal([
      for (var i = 0; i < 5; i++)
        for (var p = 0; p < 4; p++)
          _plain(hands[(match.dealer + 2 + p) % 4][i]),
    ]);
    final table = _FixedTable(match);
    await table.show(tester);
    final game = table.game;
    expect(find.text('Dein Tribut'), findsOneWidget);
    expect(find.text('Welche Karte gibst du?'), findsOneWidget);
    expect(find.textContaining('Pik 2 ist dabei'), findsOneWidget);
    expect(find.text('Nein'), findsNothing);
    expect(game.canAnswer, isFalse);
    await tester.tap(find.bySemanticsLabel('Pik Ass').first);
    await tester.pump();
    final diamond = game.question!.cards.indexOf(_plain('♦A'));
    game.choose(diamond);
    expect(game.choices, {diamond});
    await tester.pump();
    await tester.tap(find.text('Geben'));
    expect(table.sent.last.cards, [diamond]);
    match.answer(0, table.sent.last.cards);
    table.update();
    await table.settle(tester);
    expect(game.tribute!.cards!.toSet(), {_plain('♠2'), _plain('♦A')});
    expect(find.text('Lisl sucht den Tribut aus'), findsOneWidget);
    match.answer(3, [0]);
    table.update();
    await table.settle(tester);
    expect(find.text('Resi sucht Almosen aus'), findsOneWidget);
    expect(find.text('Dein Tribut an Resi (König):'), findsOneWidget);
    expect(game.handSizes, [3, 7, 6, 4]);
    expect(tester.takeException(), isNull);
    await table.close(tester);
  });

  testWidgets('Karten einzeln wählen, wenn die Schnellauswahl aus ist', (
    tester,
  ) async {
    // Platz 0 ist König und bekommt damit in jedem Fall einen Zug.
    final match = _afterRound([0, 1, 2, 3]);
    match
      ..giveAlms(0, match.round.hand(0).first.rank)
      ..giveAlms(1, match.round.hand(1).first.rank);
    final bot = core.KroneMediumBot();
    while (match.toMove != 0) {
      final p = match.toMove!;
      bot.chooseMove(core.KroneView.of(match, p)).applyTo(match, p);
    }
    final table = _FixedTable(match, quickSelect: false);
    await table.show(tester);
    final game = table.game;
    expect(game.stage, TableStage.yourTurn);
    final card = game.playableCards.first;
    game.toggle(card);
    expect(game.selected, {card});
    expect(game.canPlay, (game.toBeat?.size ?? 1) == 1);
    await table.close(tester);
  });

  group('Fähigkeiten', () {
    void expectInStep(_FixedTable table) => expect(table.game.handSizes, [
      for (var p = 0; p < 4; p++) table.match.round.hand(p).length,
    ]);

    /// Schickt den letzten Zug des Menschen an die Partie.
    Future<void> carryOut(WidgetTester tester, _FixedTable table) async {
      final move = table.sent.last;
      switch (move.action) {
        case core.KroneMoveMessage.answerName:
          table.match.answer(0, move.cards);
        case core.KroneMoveMessage.playName:
          final [rank, size, copied, mimicked, ...ids] = move.cards;
          table.match.play(
            0,
            core.KronePlay(
              [for (final id in ids) core.kroneDeck[id]],
              rank: core.Rank.values[rank],
              size: size,
              copied: copied < 0 ? null : core.kroneDeck[copied],
              mimicked: mimicked < 0 ? null : core.kroneDeck[mimicked],
            ),
          );
      }
      table.update();
      await table.settle(tester);
    }

    Future<void> lay(WidgetTester tester, _FixedTable table) async {
      table.game.toggle(_figureOnHand(table));
      await tester.pump();
      await tester.tap(find.text('Legen'));
      await tester.pump();
    }

    testWidgets('ein Kobold: einfach oder doppelt?', (tester) async {
      _setSize(tester, const Size(320, 568));
      final table = _tableWith(core.KroneAbility.goblin);
      await table.show(tester);
      await lay(tester, table);
      expect(table.sent, isEmpty);
      expect(find.text('Wie legst du?'), findsOneWidget);
      await tester.tap(find.text('Zurück'));
      await tester.pump();
      expect(find.text('Wie legst du?'), findsNothing);
      await tester.tap(find.text('Legen'));
      await tester.pump();
      await tester.tap(find.text('2 × Bube'));
      await carryOut(tester, table);
      expect(table.match.round.toBeat, isNull);
      expect(table.match.round.spent, hasLength(1));
      expectInStep(table);
      await table.close(tester);
    });

    test('jede Bedeutung derselben Karten heißt anders', () {
      final cards = [
        for (final name in [
          'shifter',
          'doppelganger',
          'judge',
          'huntress',
          'goblin',
        ])
          _figure(core.KroneAbility.values.byName(name)),
      ];
      final situation = core.KroneSituation(
        copyable: [...cards.skip(2), _plain('♠8')],
        lastUsed: cards.sublist(2, 4),
      );
      for (final some in [
        cards.take(1),
        cards.take(2),
        cards.skip(1).take(1),
      ]) {
        final labels = situation
            .readings(some.toList())
            .map(KroneReadingPanel.label);
        expect(labels.length, greaterThan(1));
        expect(labels.toSet(), hasLength(labels.length));
      }
    });

    testWidgets('zwei Kobolde: Auch einer allein sticht ein Paar', (
      tester,
    ) async {
      final goblins = core.kroneDeck
          .where((c) => core.kroneAbilityOf(c) == core.KroneAbility.goblin)
          .take(2)
          .toList();
      final table = _tableAfter('♠5 ♥5', [...goblins, _plain('♠3')]);
      await table.show(tester);
      final game = table.game;
      game.toggle(goblins[0]);
      expect(game.selected, goblins.toSet());
      game.toggle(goblins[1]);
      expect(game.selected, {goblins[0]});
      expect(game.canPlay, isTrue);
      game.toggle(goblins[0]);
      expect(game.selected, isEmpty);
      await table.close(tester);
    });

    testWidgets('jede erlaubte Kombination lässt sich antippen', (
      tester,
    ) async {
      final figures = core.kroneDeck
          .where((c) => core.kroneAbilityOf(c) != null)
          .toList();
      core.Card figure(String name) =>
          figures.firstWhere((c) => core.kroneAbilityOf(c)!.name == name);
      final mine = [
        ...figures.where((c) => c.rank == core.Rank.jack).take(3),
        ...['♠B', '♥B', '♠K', '♥6', '♦6'].map(_plain),
        figure('juggler'),
        figure('giant'),
        figure('dragon'),
      ];
      final later = [
        figure('goblin'),
        ...figures
            .where((c) => core.kroneAbilityOf(c) == core.KroneAbility.skeleton)
            .take(3),
        figure('sailor'),
        figure('necromancer'),
        figure('willOWisp'),
        ...['♠B', '♠K', '♠2', 'Joker'].map(_plain),
      ];
      final pack5 = [
        figure('rogue'),
        figure('impostor'),
        figure('gangBoss'),
        ...['♥D', '♥6', '♦6', '♣9', '♥K', '♣A'].map(_plain),
      ];
      final [heart6, _, club9, _, _] = pack5.sublist(4);
      final mirror = figure('magicMirror');
      final belt = figure('strengthBelt');
      final states = <Map<String, Object?>>[
        {
          'mirrors': [
            [mirror.id, 2],
          ],
          'belts': [
            [belt.id, 1],
          ],
        },
        {
          'lifts': [
            [heart6.id, 3],
          ],
        },
        {'more': 2},
        {'fewer': 1},
        {
          'muted': [core.Suit.hearts.index],
        },
        {
          'sealed': [core.Rank.six.index],
        },
        {'only': club9.id},
        {'ladder': 1},
        {'ladder': 2},
      ];
      var checked = 0;
      for (final (lead, mine, now) in [
        for (final lead in ['♠5', '♠5 ♥5', '♠5 ♥5 ♦5', '♠5 ♥5 ♦5 ♣5'])
          for (final cards in [mine, later])
            (lead, cards, const <String, Object?>{}),
        for (final lead in ['♠5', '♠5 ♥5', '♠5 ♥5 ♦5'])
          for (final now in states) (lead, pack5, now),
      ]) {
        final table = _tableAfter(lead, mine, now: now);
        await table.show(tester);
        final game = table.game;
        for (var mask = 1; mask < 1 << mine.length; mask++) {
          final wanted = {
            for (final (i, c) in mine.indexed)
              if (mask & (1 << i) != 0) c,
          };
          if (game.situation.readings(wanted.toList()).isEmpty) continue;
          checked++;
          game.selected.clear();
          // So würde man es auch von Hand machen: antippen, was fehlt, dann
          // was zu viel ist.
          for (var taps = 0; taps < 12; taps++) {
            final next =
                wanted.difference(game.selected).firstOrNull ??
                game.selected.difference(wanted).firstOrNull;
            if (next == null) break;
            game.toggle(next);
          }
          expect(game.selected, wanted, reason: 'auf $lead, $now');
          expect(game.canPlay, isTrue);
        }
        await table.close(tester);
      }
      expect(checked, greaterThan(50));
    });

    testWidgets('jede neue Frage lässt sich am kleinsten Handy beantworten', (
      tester,
    ) async {
      final players = [for (var p = 1; p < 4; p++) p];
      final cards = core.kroneDeck
          .where((c) => core.kroneAbilityOf(c) != null)
          .toList();
      final few = cards.skip(20).take(6).toList();
      core.KroneQuestion ask(
        core.KroneAsk ask,
        core.KroneAbility? ability, {
        int on = 0,
        List<int> players = const [],
        List<core.Card> cards = const [],
        List<int> owners = const [],
        List<List<int>> sets = const [],
        List<List<int>> options = const [],
        int limit = 1,
        int count = 0,
        int? to,
        core.KroneAbility? cause,
        bool optional = true,
      }) => core.KroneQuestion(
        0,
        ask,
        ability,
        on: on,
        players: players,
        cards: cards,
        owners: owners,
        // Ist die Schatzkammer voll, geht es nur noch heraus.
        single: ask == core.KroneAsk.cards && limit > 0
            ? cards.toSet()
            : const {},
        sets: sets,
        options: options,
        limit: limit,
        count: count,
        to: to,
        cause: cause,
        optional: optional,
      );
      const poison = core.KroneAbility.curseWeaver;
      final owners = [1, 1, 2, 2, 3, 3];
      final questions = [
        ask(
          core.KroneAsk.cards,
          null,
          cards: few.take(2).toList(),
          options: [
            for (final c in few.take(2)) [core.kroneAbilityOf(c)!.index],
          ],
        ),
        ask(core.KroneAsk.player, poison, players: players),
        ask(
          core.KroneAsk.option,
          poison,
          options: const [
            [1, 4],
            [4, 5],
          ],
          optional: false,
        ),
        ask(
          core.KroneAsk.option,
          core.KroneAbility.figurehead,
          options: const [
            [1],
          ],
          to: 2,
          cause: core.KroneAbility.jailer,
        ),
        ask(
          core.KroneAsk.gift,
          core.KroneAbility.collector,
          cards: few,
          count: 1,
          to: 1,
          cause: core.KroneAbility.smuggler,
          optional: false,
        ),
        ask(
          core.KroneAsk.cards,
          core.KroneAbility.breakwater,
          cards: cards,
          limit: 2,
        ),
        ask(
          core.KroneAsk.discard,
          core.KroneAbility.loadmaster,
          cards: few,
          limit: 2,
        ),
        ask(
          core.KroneAsk.deal,
          core.KroneAbility.maelstrom,
          players: [0, ...players],
          cards: cards.take(12).toList(),
          owners: [for (var i = 0; i < 12; i++) i ~/ 3],
          limit: 0,
        ),
        ask(core.KroneAsk.order, core.KroneAbility.maelstrom, players: players),
        ask(
          core.KroneAsk.loot,
          core.KroneAbility.kraken,
          cards: few,
          owners: owners,
        ),
        ask(
          core.KroneAsk.oneEach,
          core.KroneAbility.reaper,
          cards: few,
          owners: owners,
        ),
        ask(
          core.KroneAsk.play,
          core.KroneAbility.siren,
          on: 2,
          cards: few,
          sets: const [
            [0],
            [0, 1],
          ],
        ),
        ask(
          core.KroneAsk.option,
          core.KroneAbility.siren,
          on: 2,
          options: [
            [8, 1, -1, -1],
            [8, 2, few.first.id, -1],
          ],
          optional: false,
        ),
        ask(
          core.KroneAsk.option,
          core.KroneAbility.willOWisp,
          options: [
            for (var r = 0; r < 12; r++) [r],
          ],
          optional: false,
        ),
        ask(
          core.KroneAsk.option,
          core.KroneAbility.ward,
          options: const [
            [0],
            [1],
          ],
        ),
        ask(
          core.KroneAsk.cards,
          core.KroneAbility.necromancer,
          cards: cards,
          to: 3,
        ),
        // Verdoppelt von der Schwarzmagierin.
        for (final ability in const [
          core.KroneAbility.collector,
          core.KroneAbility.siren,
        ])
          ask(core.KroneAsk.player, ability, players: players, limit: 2),
        ask(
          core.KroneAsk.cards,
          core.KroneAbility.necromancer,
          cards: cards,
          to: 3,
          limit: 2,
        ),
        ask(
          core.KroneAsk.loot,
          core.KroneAbility.kraken,
          cards: cards.take(12).toList(),
          owners: [for (var i = 0; i < 12; i++) 1 + i ~/ 4],
          limit: 2,
        ),
        ask(
          core.KroneAsk.gift,
          core.KroneAbility.maelstrom,
          cards: cards.take(20).toList(),
          count: 6,
          to: 1,
          optional: false,
        ),
        ask(
          core.KroneAsk.deal,
          core.KroneAbility.maelstrom,
          players: [0, ...players],
          cards: cards.take(24).toList(),
          owners: [for (var i = 0; i < 24; i++) i ~/ 6],
          limit: 0,
        ),
        // Pack 4 und 5.
        ask(
          core.KroneAsk.look,
          core.KroneAbility.spy,
          cards: core.kroneDeck.take(60).toList(),
          owners: [for (var i = 0; i < 60; i++) 1 + i ~/ 20],
        ),
        ask(core.KroneAsk.player, core.KroneAbility.gambler, players: players),
        ask(
          core.KroneAsk.pair,
          core.KroneAbility.shellGamer,
          cards: core.sortedCards(cards),
          limit: 2,
        ),
        ask(
          core.KroneAsk.option,
          core.KroneAbility.coiner,
          options: [
            for (var s = 0; s < 4; s++) [s],
          ],
        ),
        ask(
          core.KroneAsk.deal,
          core.KroneAbility.fence,
          players: [0, ...players],
          cards: cards.take(9).toList(),
          owners: List.filled(9, 0),
          limit: 0,
        ),
        ask(core.KroneAsk.cards, core.KroneAbility.graveRobber, cards: cards),
        ask(
          core.KroneAsk.cards,
          core.KroneAbility.stringPuller,
          cards: few.take(2).toList(),
          options: [
            for (final c in few.take(2)) [core.kroneAbilityOf(c)!.index],
          ],
          to: 2,
        ),
        for (final ability in const [
          core.KroneAbility.wingedShoes,
          core.KroneAbility.worldKey,
        ])
          ask(
            core.KroneAsk.option,
            ability,
            options: const [
              [1],
            ],
          ),
        for (final options in const [
          [
            [1],
          ],
          [
            [1],
            [2],
          ],
        ])
          ask(
            core.KroneAsk.option,
            core.KroneAbility.snakeDagger,
            options: options,
            to: 1,
          ),
        ask(
          core.KroneAsk.loot,
          core.KroneAbility.cornucopia,
          cards: cards.take(24).toList(),
          owners: [for (var i = 0; i < 24; i++) 1 + i ~/ 8],
          limit: 24,
        ),
        ask(core.KroneAsk.cards, core.KroneAbility.shackle, cards: cards),
        ask(core.KroneAsk.cards, core.KroneAbility.goldenScepter, cards: few),
        core.KroneQuestion(
          0,
          core.KroneAsk.cards,
          core.KroneAbility.lodestone,
          cards: few.take(3).toList(),
          owners: players,
          limit: 3,
        ),
        ask(
          core.KroneAsk.cards,
          core.KroneAbility.lodestone,
          cards: few.take(3).toList(),
          owners: players,
          limit: 2,
        ),
        ask(
          core.KroneAsk.option,
          core.KroneAbility.runeShield,
          options: const [
            [1],
          ],
          players: const [0],
          to: 2,
          cause: core.KroneAbility.jailer,
        ),
        ask(
          core.KroneAsk.option,
          core.KroneAbility.banSeal,
          options: [
            for (final r in core.Rank.values) [r.index],
          ],
        ),
        ask(
          core.KroneAsk.cards,
          core.KroneAbility.twinBlade,
          cards: cards,
          limit: 3,
        ),
        ask(
          core.KroneAsk.cards,
          core.KroneAbility.twinBlade,
          cards: cards,
          to: 2,
        ),
        // Pack 6.
        for (final ability in core.KroneAbility.values)
          if (ability.isPlace)
            ask(
              core.KroneAsk.option,
              ability,
              options: const [
                [1],
              ],
            ),
        for (final (ability, limit) in const [
          (core.KroneAbility.treasury, 0),
          (core.KroneAbility.treasury, 1),
          (core.KroneAbility.treasury, 4),
          (core.KroneAbility.monastery, 1),
          (core.KroneAbility.postStation, 1),
          (core.KroneAbility.postStation, 2),
          (core.KroneAbility.schemer, 1),
          (core.KroneAbility.schemer, 2),
        ])
          ask(core.KroneAsk.cards, ability, cards: cards, limit: limit),
        ask(
          core.KroneAsk.gift,
          core.KroneAbility.cook,
          cards: few,
          count: 1,
          to: 1,
          optional: false,
        ),
        for (final limit in const [1, 2])
          ask(
            core.KroneAsk.cards,
            core.KroneAbility.cook,
            cards: cards,
            limit: limit,
            to: 1,
          ),
        ask(
          core.KroneAsk.option,
          core.KroneAbility.courier,
          options: const [
            [1],
          ],
        ),
        for (var roll = 1; roll < 5; roll++)
          ask(
            core.KroneAsk.option,
            core.KroneAbility.tavern,
            options: [
              [0, roll],
            ],
          ),
        ask(
          core.KroneAsk.option,
          core.KroneAbility.tavern,
          options: const [
            [1],
            [2],
          ],
          optional: false,
        ),
        for (final options in const [
          [
            [0],
          ],
          [
            [1],
          ],
          [
            [0],
            [1],
          ],
        ]) ...[
          for (final limit in const [1, 2])
            ask(
              core.KroneAsk.option,
              core.KroneAbility.scholar,
              cards: [few.first],
              cause: core.kroneAbilityOf(few.first),
              options: options,
              limit: limit,
            ),
          ask(
            core.KroneAsk.option,
            core.KroneAbility.masterBuilder,
            options: options,
          ),
        ],
        for (final limit in const [1, 2])
          ask(
            core.KroneAsk.cards,
            core.KroneAbility.masterBuilder,
            cards: [
              _figure(core.KroneAbility.tavern),
              _figure(core.KroneAbility.dungeon),
              _figure(core.KroneAbility.cityWall),
            ],
            owners: const [0, 1, 3],
            limit: limit,
          ),
        // Pack 7.
        for (final ability in const [
          core.KroneAbility.gunner,
          core.KroneAbility.captain,
        ])
          for (final to in const [2, null])
            ask(
              core.KroneAsk.option,
              ability,
              options: const [
                [1],
              ],
              to: to,
            ),
        ask(
          core.KroneAsk.cards,
          core.KroneAbility.captain,
          cards: [
            _figure(core.KroneAbility.gunner),
            _figure(core.KroneAbility.lookout),
          ],
          owners: const [1, 3],
          optional: false,
        ),
        for (final hampered in const [0, 1])
          ask(
            core.KroneAsk.option,
            core.KroneAbility.seaDog,
            options: [
              [hampered],
            ],
          ),
        for (final ability in const [
          core.KroneAbility.caveIn,
          core.KroneAbility.goldVein,
          core.KroneAbility.mineLift,
        ])
          ask(
            core.KroneAsk.option,
            ability,
            options: const [
              [1],
            ],
            to: 2,
          ),
        for (final ability in const [
          core.KroneAbility.ricochet,
          core.KroneAbility.goldDwarf,
        ])
          ask(
            core.KroneAsk.option,
            ability,
            options: const [
              [1],
            ],
            to: ability == core.KroneAbility.ricochet ? 1 : null,
            cause: core.KroneAbility.jailer,
          ),
        for (final cause in const [core.KroneAbility.hotSpring, null])
          ask(
            core.KroneAsk.cards,
            core.KroneAbility.dinghy,
            cards: [
              _figure(core.KroneAbility.tavern),
              _figure(core.KroneAbility.dungeon),
            ],
            cause: cause,
            optional: false,
          ),
        for (final ability in const [
          core.KroneAbility.navigator,
          core.KroneAbility.mutineer,
          core.KroneAbility.mineRescue,
          core.KroneAbility.ironDwarf,
        ])
          ask(core.KroneAsk.cards, ability, cards: few),
        ask(
          core.KroneAsk.cards,
          core.KroneAbility.mutineer,
          cards: cards.take(40).toList(),
        ),
        ask(
          core.KroneAsk.option,
          core.KroneAbility.navigator,
          cards: [few.first],
          owners: const [2],
          options: const [
            [2],
            [-2],
          ],
          optional: false,
        ),
        for (final ability in const [
          core.KroneAbility.blackSpot,
          core.KroneAbility.echo,
          core.KroneAbility.leadDwarf,
        ])
          ask(core.KroneAsk.player, ability, players: players),
        // Pack 8.
        for (final count in const [1, 5])
          ask(
            core.KroneAsk.player,
            core.KroneAbility.ironDwarf,
            players: players,
            count: count,
          ),
        for (final ability in core.KroneAbility.values)
          if (ability.isStatue) ...[
            ask(
              core.KroneAsk.option,
              ability,
              options: const [
                [0],
                [1],
              ],
            ),
            ask(
              core.KroneAsk.cards,
              ability,
              cards: [_figure(ability)],
              to: 3,
              cause: core.KroneAbility.goldDwarf,
            ),
          ],
        ask(
          core.KroneAsk.option,
          core.KroneAbility.silverDwarf,
          options: [
            for (var i = 0; i < core.Rank.values.length; i++) [i],
          ],
          to: 1,
        ),
        for (final limit in const [1, 2])
          ask(
            core.KroneAsk.cards,
            core.KroneAbility.silverDwarf,
            cards: few.take(2).toList(),
            owners: const [1, 1],
            limit: limit,
            to: 1,
          ),
        // Pack 9 und 10.
        for (final (ability, options, optional) in const [
          (
            core.KroneAbility.midnight,
            [
              [4],
            ],
            true,
          ),
          (
            core.KroneAbility.sphinx,
            [
              [1],
              [3],
            ],
            false,
          ),
          (
            core.KroneAbility.phantom,
            [
              [1],
              [0],
            ],
            false,
          ),
          (
            core.KroneAbility.duelist,
            [
              [1],
            ],
            true,
          ),
          (
            core.KroneAbility.tallier,
            [
              [2, 0, 3],
              [0, 2, 3],
              [1, 1, 3],
            ],
            true,
          ),
        ])
          ask(
            core.KroneAsk.option,
            ability,
            options: options,
            optional: optional,
          ),
        // Der Namenlose steht mit seinem ganzen Text da.
        for (final mask in core.kroneMasks)
          ask(
            core.KroneAsk.option,
            core.KroneAbility.nameless,
            options: [
              [mask.index],
            ],
          ),
        ask(
          core.KroneAsk.option,
          core.KroneAbility.mindReader,
          options: const [
            [1],
          ],
          to: 2,
        ),
        ask(
          core.KroneAsk.option,
          core.KroneAbility.privyCouncil,
          cards: few.take(3).toList(),
          options: [
            [core.Rank.queen.index, 3],
          ],
          to: 1,
        ),
        ask(
          core.KroneAsk.order,
          core.KroneAbility.privyCouncil,
          players: players,
          to: 0,
        ),
        ask(
          core.KroneAsk.option,
          core.KroneAbility.moonTemple,
          cards: few.take(1).toList(),
          owners: const [2],
          options: const [
            [1],
            [-1],
          ],
          optional: false,
        ),
        ask(
          core.KroneAsk.option,
          core.KroneAbility.sunTemple,
          options: [
            for (var i = 0; i < core.Rank.jack.index; i++) [i],
            const [-1],
          ],
          to: 3,
        ),
        for (final ability in const [
          core.KroneAbility.blackCat,
          core.KroneAbility.sunTemple,
          core.KroneAbility.tyrant,
          core.KroneAbility.minotaur,
        ])
          ask(core.KroneAsk.player, ability, players: players),
        ask(
          core.KroneAsk.player,
          core.KroneAbility.tyrant,
          players: [0, ...players],
          cards: few.take(1).toList(),
          owners: const [2],
          to: 2,
        ),
        for (final ability in const [
          core.KroneAbility.mindReader,
          core.KroneAbility.moonTemple,
        ])
          ask(
            core.KroneAsk.cards,
            ability,
            cards: few.take(2).toList(),
            owners: const [2, 2],
          ),
        ask(
          core.KroneAsk.cards,
          core.KroneAbility.secretPassage,
          cards: few.take(2).toList(),
          to: 2,
          optional: false,
        ),
        for (final limit in const [1, 2]) ...[
          ask(
            core.KroneAsk.cards,
            core.KroneAbility.secretSociety,
            cards: few,
            limit: limit,
          ),
          ask(
            core.KroneAsk.cards,
            core.KroneAbility.seer,
            cards: cards,
            limit: limit,
          ),
        ],
        ask(core.KroneAsk.cards, core.KroneAbility.archmage, cards: cards),
        ask(core.KroneAsk.cards, core.KroneAbility.archmage, cards: few),
        ask(
          core.KroneAsk.cards,
          core.KroneAbility.conqueror,
          cards: few.take(2).toList(),
          options: [
            for (final c in few.take(2)) [core.kroneAbilityOf(c)!.index],
          ],
          to: 3,
        ),
        for (final (ability, to) in const [
          (core.KroneAbility.abyss, 1),
          (core.KroneAbility.moonTemple, 0),
          (core.KroneAbility.tyrant, 1),
          (core.KroneAbility.mindReader, 1),
          (core.KroneAbility.sunTemple, 1),
        ])
          ask(
            core.KroneAsk.gift,
            ability,
            cards: few,
            count: ability == core.KroneAbility.abyss ? 3 : 1,
            to: to,
            optional: false,
          ),
      ];
      _setSize(tester, const Size(320, 568));
      for (final question in questions) {
        final table = _tableWith(core.KroneAbility.jailer, asked: question);
        await table.show(tester);
        final game = table.game;
        expect(game.question!.ask, question.ask);
        final single =
            question.ask == core.KroneAsk.option &&
            question.options.length == 1;
        // Unverändert verteilen ist auch eine Antwort, ansehen sowieso.
        final deals =
            question.ask == core.KroneAsk.deal ||
            question.ask == core.KroneAsk.look;
        expect(game.canAnswer, single || deals);
        _fillIn(game, 1);
        await tester.pump();
        expect(game.canAnswer, isTrue, reason: kroneAsk(question, game.nameOf));
        expect(find.text(kroneAsk(question, game.nameOf)), findsOneWidget);
        await tester.tap(find.text(kroneAnswers(question).$2));
        final reply = table.sent.single.cards;
        expect(question.allows(reply), isTrue);
        if (question.ask == core.KroneAsk.order) expect(reply, [0, 1, 2]);
        await table.close(tester);
      }
    });

    testWidgets('Krake: beide von einem oder eine von jedem', (tester) async {
      final cards = ['♠A', '♥A', '♠K', '♥K', '♦A'].map(_plain).toList();
      final table = _tableWith(
        core.KroneAbility.kraken,
        asked: core.KroneQuestion(
          0,
          core.KroneAsk.loot,
          core.KroneAbility.kraken,
          cards: cards,
          owners: const [1, 1, 2, 2, 3],
        ),
      );
      await table.show(tester);
      final game = table.game;
      game
        ..choose(0)
        ..choose(2)
        ..choose(4);
      expect(game.choices, {0, 2, 4});
      // Zwei von Resi: Dann bleibt von den anderen nichts.
      game.choose(1);
      expect(game.choices, {0, 1});
      game.choose(3);
      expect(game.choices, {1, 3});
      await table.close(tester);
    });

    testWidgets('Krake doppelt: zwei von jedem oder alle von einem', (
      tester,
    ) async {
      final table = _tableWith(
        core.KroneAbility.kraken,
        asked: core.KroneQuestion(
          0,
          core.KroneAsk.loot,
          core.KroneAbility.kraken,
          cards: [
            '♠A', '♥A', '♦A', '♠K', '♥K', '♦K', //
          ].map(_plain).toList(),
          owners: const [1, 1, 1, 2, 2, 2],
          limit: 2,
        ),
      );
      await table.show(tester);
      final game = table.game;
      [0, 1, 3, 4].forEach(game.choose);
      expect(game.choices, {0, 1, 3, 4});
      // Drei von Resi: Dann bleibt von den anderen nichts.
      game.choose(2);
      expect(game.choices, {0, 1, 2});
      await table.close(tester);
    });

    testWidgets('Würfel, Wirkungen und offene Karten sind am Tisch zu sehen', (
      tester,
    ) async {
      _setSize(tester, const Size(320, 568));
      final table = _tableWith(core.KroneAbility.figurehead);
      await table.show(tester);
      await lay(tester, table);
      await carryOut(tester, table);
      while (table.match.round.toBeat != null) {
        table.match.pass(table.match.toMove!);
      }
      table.update();
      await table.settle(tester);
      expect(table.game.laidBy(0), [_figure(core.KroneAbility.figurehead)]);
      expect(table.game.pile, isEmpty);
      expect(find.text('Bei dir'), findsOneWidget);
      expect(find.text('Galionsfigur'), findsOneWidget);
      await table.close(tester);

      final warlock = _tableWith(core.KroneAbility.warlock);
      await warlock.show(tester);
      await lay(tester, warlock);
      await carryOut(tester, warlock);
      if (warlock.game.question != null) {
        expect(find.text('Welcher Würfel sagt was?'), findsOneWidget);
        warlock.game.choose(0);
        await tester.pump();
        await tester.tap(find.text('Fertig'));
        await carryOut(tester, warlock);
      }
      final shifted = warlock.match.round.events
          .whereType<core.KroneShifted>()
          .single;
      expect(
        find.text('Höhe +${shifted.amount}: ${shifted.rounds}'),
        findsOneWidget,
      );
      await warlock.close(tester);
    });

    testWidgets('jedes neue Ereignis ist am kleinsten Handy zu sehen', (
      tester,
    ) async {
      _setSize(tester, const Size(320, 568));
      final judge = _figure(core.KroneAbility.judge);
      final giant = _figure(core.KroneAbility.giant);
      final spy = _figure(core.KroneAbility.spy);
      final treasure = _figure(core.KroneAbility.pirateTreasure);
      final hearts = core.Suit.hearts.index;
      for (final (event, text, panel) in <(core.KroneEvent, String, String?)>[
        (
          const core.KroneCast(1, core.KroneAbility.gambler, 1, rounds: 1),
          'Es trifft Resi selbst',
          'Glücksspielerin',
        ),
        (
          const core.KroneCast(0, core.KroneAbility.gambler, 6, rounds: 4),
          'Du sperrst alle anderen',
          'Verdoppelt: 4 Runden',
        ),
        (
          core.KroneCast(
            2,
            core.KroneAbility.coiner,
            3,
            rounds: 3,
            value: hearts,
          ),
          'Herz zählt 3 Runden lang nicht für alle außer Franz',
          '3 Runden',
        ),
        (
          const core.KroneCast(
            0,
            core.KroneAbility.banSeal,
            1,
            rounds: 5,
            value: 0,
          ),
          '3 ist 5 Runden lang verboten für deine Mitspieler',
          '5 Runden',
        ),
        (
          const core.KroneCast(3, core.KroneAbility.cursedRing, 2, rounds: 2),
          'Lisl hat 2 Runden Zeit, den Unglücksring auszuspielen',
          'Unglücksring',
        ),
        (
          core.KroneCast(
            1,
            core.KroneAbility.shackle,
            2,
            rounds: 4,
            target: 0,
            card: judge,
          ),
          'Du darfst 4 Runden lang nur mit Richter legen',
          'Du: Richter',
        ),
        (
          core.KroneCast(
            0,
            core.KroneAbility.goldenScepter,
            1,
            card: _plain('♠9'),
          ),
          'Pik 9 von dir ist um 5 höher',
          'Um 5 höher',
        ),
        (
          core.KroneCast(
            0,
            core.KroneAbility.goldenScepter,
            2,
            target: 1,
            card: judge,
          ),
          'Richter von Resi ist um 2 höher',
          'Resi: Richter',
        ),
        (
          const core.KroneCast(1, core.KroneAbility.warBanner, 2, rounds: 2),
          'Resi legt 2 Runden lang bis zu zwei Karten mehr',
          'Kriegsbanner',
        ),
        (
          const core.KroneCast(0, core.KroneAbility.berserkerAxe, 1, rounds: 1),
          'Deine Karten sind eine Runde lang um vier höher',
          'eine Runde',
        ),
        (
          const core.KroneGiftsRolled(1, {0: 2, 2: 4, 3: 1}),
          'So viele Karten schenken die anderen Resi',
          'Füllhorn',
        ),
        (
          const core.KroneFeat(1, core.KroneAbility.spy),
          'Resi sieht die Karten der anderen',
          null,
        ),
        (
          const core.KroneFeat(0, core.KroneAbility.trapper),
          'Du stellst eine Falle auf',
          null,
        ),
        (
          core.KroneFeat(
            2,
            core.KroneAbility.shellGamer,
            cards: [judge, giant],
          ),
          'Franz vertauscht die Fähigkeiten von Richter und Riese',
          'Diese Karten tauschen ihre Fähigkeiten.',
        ),
        (
          const core.KroneFeat(
            2,
            core.KroneAbility.stringPuller,
            target: 1,
            other: core.KroneAbility.huntress,
          ),
          'Franz bestimmt bei Resi: Jägerin',
          null,
        ),
        (
          const core.KroneFeat(0, core.KroneAbility.worldKey),
          'Du eröffnest eine Nebenrunde',
          null,
        ),
        (
          const core.KroneFeat(
            3,
            core.KroneAbility.runeShield,
            target: 0,
            other: core.KroneAbility.jailer,
          ),
          'Lisl verhindert mit dem Runenschild: Kerkermeister',
          null,
        ),
        (
          const core.KroneAnnounced(1, core.KroneAbility.jailer, 0),
          'Resi nutzt Kerkermeister gegen dich',
          'von Resi gegen dich',
        ),
        (
          core.KroneItemUsed(1, _figure(core.KroneAbility.magicMirror), 1),
          'Resi nutzt Zauberspiegel, noch 1×',
          null,
        ),
        (
          core.KroneItemUsed(1, _figure(core.KroneAbility.worldKey), 0),
          'Resi kündigt eine Nebenrunde an',
          null,
        ),
        (
          core.KroneTaken(2, core.KroneAbility.fence, [judge]),
          'Franz bekommt vom Hehler Richter',
          null,
        ),
        (
          core.KroneTaken(0, core.KroneAbility.graveRobber, [spy]),
          'Du holst dir Spionin aus früheren Stichen',
          null,
        ),
        (
          core.KroneClaimed(
            1,
            0,
            _plain('♠9'),
            hit: false,
            ability: core.KroneAbility.twinBlade,
          ),
          'Resi nennt Pik 9: nicht da',
          null,
        ),
        (
          const core.KroneJailed(
            0,
            1,
            0,
            ability: core.KroneAbility.trapper,
            rounds: 2,
          ),
          'Resi tappt in deine Falle: für 2 Runden gesperrt',
          null,
        ),
        (
          core.KroneLaid(0, _figure(core.KroneAbility.cursedRing)),
          'Du hast den Unglücksring',
          null,
        ),
        // Pack 6.
        for (final (value, text, result) in const [
          (1, 'Deine Karten sind in dieser Runde höher', 'Höher'),
          (2, 'Deine Karten zählen in dieser Runde mehrfach', 'Mehr Karten'),
          (
            3,
            'Deine Karten sind in dieser Runde höher und zählen mehrfach',
            'Höher und mehr Karten',
          ),
        ])
          (
            core.KroneCast(
              0,
              core.KroneAbility.tavern,
              value == 3 ? 4 : value,
              rounds: 1,
              value: value,
            ),
            text,
            result,
          ),
        (
          const core.KroneCast(
            0,
            core.KroneAbility.dungeon,
            2,
            rounds: 1,
            target: 2,
          ),
          'Das Verlies sperrt Franz für eine Runde',
          'Verlies',
        ),
        (
          const core.KroneCast(
            1,
            core.KroneAbility.dungeon,
            3,
            rounds: 2,
            target: 0,
          ),
          'Das Verlies sperrt dich für 2 Runden',
          'Verlies',
        ),
        (
          core.KroneCast(
            1,
            core.KroneAbility.schemer,
            1,
            target: 0,
            card: judge,
          ),
          'Richter von dir ist um 5 niedriger',
          'Um 5 niedriger',
        ),
        (
          core.KroneDiscarded(1, core.KroneAbility.courier, [
            _figure(core.KroneAbility.courier),
          ]),
          'Resi verkürzt mit der Eilbotin alle Zeiten',
          'Eilbotin',
        ),
        (
          core.KroneMoved(1, _figure(core.KroneAbility.tavern)),
          'Resi wechselt den Ort: Wirtshaus',
          null,
        ),
        (
          core.KroneGone(0, _figure(core.KroneAbility.tavern)),
          'Wirtshaus vor dir ist weg',
          null,
        ),
        (
          core.KroneTaken(0, core.KroneAbility.postStation, [_plain('♠9')]),
          'Du nimmst Pik 9 aus dem Stich',
          null,
        ),
        (
          core.KroneTaken(1, core.KroneAbility.scholar, [
            _figure(core.KroneAbility.scholar),
          ]),
          'Der Gelehrte kommt zu Resi zurück',
          null,
        ),
        (
          core.KroneFeat(1, core.KroneAbility.monastery, cards: [judge]),
          'Resi nimmt Richter für eine Runde die Fähigkeit',
          'Diese Karte hat in dieser Runde keine Fähigkeit.',
        ),
        (
          const core.KroneFeat(1, core.KroneAbility.treasury),
          'Resi geht an die Schatzkammer',
          null,
        ),
        (
          const core.KroneFeat(
            0,
            core.KroneAbility.scholar,
            other: core.KroneAbility.huntress,
          ),
          'Dein Gelehrter lernt: Jägerin',
          null,
        ),
        (
          const core.KroneFeat(
            0,
            core.KroneAbility.masterBuilder,
            other: core.KroneAbility.dungeon,
          ),
          'Du baust aus: Verlies',
          null,
        ),
        (
          const core.KroneFeat(
            1,
            core.KroneAbility.masterBuilder,
            target: 0,
            other: core.KroneAbility.dungeon,
          ),
          'Resi reißt ab: Verlies von dir',
          null,
        ),
        (
          const core.KroneFeat(2, core.KroneAbility.basilisk),
          'Der Basilisk von Franz versteinert alle anderen',
          null,
        ),
        // Pack 7.
        (
          core.KroneTaken(1, core.KroneAbility.gunner, [treasure]),
          'Resi nimmt sich den Piratenschatz',
          null,
        ),
        (
          const core.KroneHanded(
            1,
            2,
            1,
            null,
            core.KroneAbility.pirateTreasure,
          ),
          'Resi gibt Franz den Piratenschatz',
          null,
        ),
        (
          const core.KroneHanded(1, 2, 1, null, core.KroneAbility.captain),
          'Resi gibt Franz den Piratenschatz',
          null,
        ),
        (
          core.KroneFeat(
            2,
            core.KroneAbility.captain,
            target: 1,
            cards: [_figure(core.KroneAbility.gunner)],
            other: core.KroneAbility.gunner,
          ),
          'Kanonier von Resi wechselt zu Franz',
          null,
        ),
        (
          const core.KroneFeat(0, core.KroneAbility.seaDog),
          'Der Seebär schützt dich diese Runde lang',
          null,
        ),
        (
          const core.KroneCast(
            0,
            core.KroneAbility.pirateTreasure,
            2,
            rounds: 2,
          ),
          'Du bist verflucht: 2 Runden lang um zwei niedriger',
          'Piratenschatz',
        ),
        (
          core.KroneTaken(0, core.KroneAbility.shipRat, [
            _figure(core.KroneAbility.shipRat),
          ]),
          'Die Schiffsratte kommt zu dir zurück',
          null,
        ),
        for (final (rounds, text) in const [
          (
            2,
            'Resi steuert mit der Navigatorin: Richter wirkt 2 Runden länger',
          ),
          (
            -4,
            'Resi steuert mit der Navigatorin: Richter wirkt 4 Runden kürzer',
          ),
        ])
          (
            core.KroneCast(
              1,
              core.KroneAbility.navigator,
              0,
              rounds: rounds,
              card: judge,
            ),
            text,
            null,
          ),
        (
          core.KroneFeat(1, core.KroneAbility.mutineer, cards: [judge]),
          'Der Meuterer von Resi wartet auf: Richter',
          'Auf diese Karte wartet der Meuterer.',
        ),
        (
          const core.KroneFeat(
            1,
            core.KroneAbility.mutineer,
            target: 0,
            other: core.KroneAbility.judge,
          ),
          'Resi bestimmt bei dir: Richter',
          null,
        ),
        (
          const core.KroneFeat(
            0,
            core.KroneAbility.ricochet,
            target: 1,
            other: core.KroneAbility.judge,
          ),
          'Querschläger: Richter trifft Resi selbst',
          null,
        ),
        (
          core.KroneLaid(0, _figure(core.KroneAbility.blackSpot)),
          'Schwarzer Fleck bleibt vor dir liegen',
          null,
        ),
        // Pack 8.
        (
          const core.KroneCast(
            1,
            core.KroneAbility.echo,
            1,
            rounds: 5,
            target: 0,
          ),
          'Was du anderen antust, trifft 5 Runden lang dich selbst',
          'Resi gegen dich',
        ),
        (
          const core.KroneCast(1, core.KroneAbility.ironDwarf, 3, rounds: 3),
          'Resi verteilt 3 Runden Sperre',
          'Eisenzwerg',
        ),
        (
          const core.KroneCast(0, core.KroneAbility.pitLord, 1, rounds: 5),
          'Du borgst dir 5 Runden lang, was den anderen nützt',
          '5 Runden',
        ),
        (
          const core.KroneCast(1, core.KroneAbility.rockfall, 1, rounds: 1),
          'Jeder Stich von Resi sperrt eine Runde lang alle, die davor gelegt '
              'haben',
          'Steinschlag',
        ),
        (
          core.KroneCast(
            0,
            core.KroneAbility.silverDwarf,
            0,
            target: 1,
            value: core.Rank.queen.index,
          ),
          'Du nennst Resi: Dame',
          null,
        ),
        (
          const core.KroneFeat(1, core.KroneAbility.hotSpring),
          'Die Heilquelle verkürzt, was Resi schadet',
          null,
        ),
        (
          const core.KroneFeat(1, core.KroneAbility.aftershock),
          'Resi sticht mit dem Nachbeben noch einmal',
          null,
        ),
        (
          const core.KroneFeat(
            0,
            core.KroneAbility.goldDwarf,
            other: core.KroneAbility.jailer,
          ),
          'Du nutzt noch einmal: Kerkermeister',
          null,
        ),
        (
          const core.KroneFeat(1, core.KroneAbility.leadDwarf, target: 0),
          'Deine Karten sind ab jetzt niedriger',
          null,
        ),
        (
          core.KroneFeat(
            1,
            core.KroneAbility.leadDwarf,
            cards: [_figure(core.KroneAbility.goldDwarf)],
          ),
          'Resi beendet mit dem Bleizwerg: Goldzwerg',
          null,
        ),
        (
          const core.KroneFeat(
            0,
            core.KroneAbility.silverDwarf,
            target: 1,
            other: core.KroneAbility.ironDwarf,
          ),
          'Du verhinderst mit dem Silberzwerg: Eisenzwerg',
          null,
        ),
        (
          core.KroneTaken(0, core.KroneAbility.mineRescue, [judge]),
          'Du holst dir mit der Grubenrettung Richter',
          null,
        ),
        (
          core.KroneDiscarded(1, core.KroneAbility.mineLift, [
            _figure(core.KroneAbility.mineLift),
          ]),
          'Resi legt ab: Förderkorb',
          'Förderkorb',
        ),
        (
          const core.KroneCast(
            1,
            core.KroneAbility.blackCat,
            1,
            rounds: 5,
            target: 0,
          ),
          'Deine Karten zählen 5 Runden lang als zwei weniger',
          'Resi gegen dich',
        ),
        (
          const core.KroneCast(
            1,
            core.KroneAbility.blackCat,
            3,
            rounds: 6,
            target: 2,
          ),
          'Die Karten von Franz zählen 6 Runden lang als zwei weniger',
          'Verdoppelt: 6 Runden',
        ),
        (
          const core.KroneCast(1, core.KroneAbility.midnight, 0, rounds: 2),
          'Mitternacht: 2 Runden lang vergeht keine Zeit',
          null,
        ),
        (
          core.KroneCast(
            0,
            core.KroneAbility.secretSociety,
            1,
            target: 0,
            card: judge,
          ),
          'Hinter Richter von dir steht jetzt der Geheimbund: bis zu 5 Karten mehr',
          'Bis zu 5 mehr',
        ),
        (
          const core.KroneCast(
            2,
            core.KroneAbility.secretPassage,
            1,
            rounds: 5,
          ),
          'Die Orte der anderen gehören 5 Runden lang Franz',
          '5 Runden',
        ),
        (
          const core.KroneCast(0, core.KroneAbility.privyCouncil, 1, rounds: 1),
          'Du bestimmst eine Runde lang die Reihenfolge',
          'eine Runde',
        ),
        (
          const core.KroneCast(1, core.KroneAbility.phantom, 6, rounds: 6),
          'Resi behält das Phantom höchstens 6 Runden lang',
          '6 Runden',
        ),
        (
          const core.KroneCast(1, core.KroneAbility.archmage, 3, rounds: 3),
          'Der Erzmagier zaubert 3 Runden lang für Resi',
          'Erzmagier',
        ),
        (
          const core.KroneCast(
            0,
            core.KroneAbility.sphinx,
            1,
            rounds: 1,
            value: 1,
          ),
          'Die Sphinx macht deine Karten für diese Runde niedriger',
          'Niedrigere Karten',
        ),
        (
          const core.KroneCast(
            1,
            core.KroneAbility.sphinx,
            2,
            rounds: 1,
            value: 2,
          ),
          'Wegen der Sphinx zählen die Karten von Resi diese Runde als zwei weniger',
          'Zwei Karten weniger',
        ),
        (
          const core.KroneCast(
            1,
            core.KroneAbility.sphinx,
            4,
            rounds: 1,
            value: 3,
          ),
          'Die Sphinx nimmt Resi für diese Runde alle Fähigkeiten',
          'Keine Fähigkeiten',
        ),
        (
          const core.KroneCast(
            1,
            core.KroneAbility.tallier,
            0,
            rounds: 3,
            value: 2,
          ),
          'Die Karten von Resi sind 3 Runden lang um eins höher und zählen als eine mehr',
          null,
        ),
        (
          core.KroneCast(
            0,
            core.KroneAbility.moonTemple,
            0,
            rounds: -1,
            card: judge,
          ),
          'Du nutzt den Mondtempel: Richter wirkt eine Runde kürzer',
          null,
        ),
        (
          const core.KroneCast(
            1,
            core.KroneAbility.sunTemple,
            0,
            target: 0,
            value: -1,
          ),
          'Resi fordert von dir: eine Karte ab Bube',
          null,
        ),
        (
          core.KroneCast(
            0,
            core.KroneAbility.sunTemple,
            0,
            target: 1,
            value: core.Rank.ten.index,
          ),
          'Du forderst von Resi: 10',
          null,
        ),
        (
          const core.KroneContest({0: 3, 2: 17, 3: 4}),
          'Franz gewinnt',
          'Namenloser',
        ),
        (
          const core.KroneContest({0: 17, 2: 17}),
          'Gleichstand, die Besten würfeln noch einmal',
          'Namenloser',
        ),
        (
          core.KroneTaken(2, core.KroneAbility.nameless, [
            _figure(core.KroneAbility.nameless),
          ]),
          'Der Namenlose geht an Franz',
          null,
        ),
        (
          core.KroneTaken(0, core.KroneAbility.phantom, [
            _figure(core.KroneAbility.phantom),
          ]),
          'Das Phantom geht an dich',
          null,
        ),
        (
          core.KroneTaken(0, core.KroneAbility.seer, [judge]),
          'Die Seherin hatte recht: Du bekommst Richter',
          null,
        ),
        (
          core.KroneGone(1, _figure(core.KroneAbility.phantom)),
          'Niemand will das Phantom, es ist fort',
          null,
        ),
        (
          core.KroneHanded(1, 0, 1, [
            _figure(core.KroneAbility.phantom),
          ], core.KroneAbility.phantom),
          'Resi gibt dir das Phantom',
          'Phantom',
        ),
        (
          const core.KroneReseated(1, [
            0,
            3,
            2,
            1,
          ], ability: core.KroneAbility.privyCouncil),
          'Resi bestimmt: Es folgen Lisl, dann Franz, dann Resi',
          null,
        ),
        (
          core.KroneFeat(
            0,
            core.KroneAbility.privyCouncil,
            target: 1,
            cards: [judge, giant],
          ),
          'Du lässt Resi zurücknehmen: Richter und Riese',
          'Resi muss diese Karten zurücknehmen.',
        ),
        (
          core.KroneFeat(1, core.KroneAbility.seer, cards: [judge]),
          'Die Seherin sagt Resi voraus: Richter',
          'Seherin',
        ),
        (
          const core.KroneFeat(0, core.KroneAbility.rebel),
          'Die Rebellin befreit dich von allem, was schadet',
          null,
        ),
        (
          core.KroneFeat(
            1,
            core.KroneAbility.conqueror,
            target: 0,
            cards: [judge],
            other: core.KroneAbility.judge,
          ),
          'Resi erobert von dir: Richter',
          null,
        ),
        (
          const core.KroneFeat(
            1,
            core.KroneAbility.archmage,
            other: core.KroneAbility.coiner,
          ),
          'Der Erzmagier von Resi nutzt: Falschmünzer',
          null,
        ),
        (
          const core.KroneFeat(0, core.KroneAbility.duelist),
          'Du bist mit dem Duellanten noch einmal dran',
          null,
        ),
        (
          const core.KroneJailed(
            1,
            0,
            0,
            ability: core.KroneAbility.minotaur,
            rounds: 1,
          ),
          'Resi sperrt dich für eine Runde',
          null,
        ),
        (
          core.KroneDiscarded(1, core.KroneAbility.abyss, [judge, giant]),
          'Resi legt ab: Richter und Riese',
          'Abgrund',
        ),
      ]) {
        final table = _tableWith(core.KroneAbility.jailer, pace: 1);
        await tester.pumpWidget(const SizedBox());
        await table.show(tester);
        table.receiveWith(event);
        await tester.pump();
        final time = core.kroneShowTime(event);
        await tester.pump(time * 0.9);
        await tester.pump(const Duration(milliseconds: 20));
        expect(find.text(text), findsOneWidget, reason: '${event.toJson()}');
        if (panel != null) expect(find.text(panel), findsOneWidget);
        expect(tester.takeException(), isNull);
        await table.settle(tester);
        await table.close(tester);
      }
    });

    testWidgets('Namenloser: Zuerst zieht jeder, was er kann', (tester) async {
      _setSize(tester, const Size(320, 568));
      final match = core.KroneMatch(
        players: 4,
        rules: core.KroneRules(packs: const [9]),
        random: Random(2),
      )..startNextRound();
      final table = _FixedTable(match);
      await table.show(tester);
      final game = table.game;
      // Franz hat das Phantom und wird noch früher gefragt.
      expect(match.toMove, 2);
      expect(match.round.events, isEmpty);
      expect(find.text('Franz entscheidet noch etwas'), findsOneWidget);
      match.answer(2, const [0]);
      table.update();
      await table.settle(tester);
      expect(find.text('Namenloser'), findsOneWidget);
      expect(find.text('Behältst du das?'), findsOneWidget);
      final first = game.question!.options.single.single;
      expect(
        find.textContaining(core.KroneAbility.values[first].label),
        findsOneWidget,
      );
      await tester.tap(find.text('Neu ziehen'));
      match.answer(0, table.sent.single.cards);
      while (match.round.question != null) {
        final question = match.round.question!;
        match.answer(match.toMove!, [if (!question.optional) 0]);
      }
      table.update();
      await table.settle(tester);
      expect(game.question, isNull);
      expect(match.round.events.whereType<core.KroneRolled>(), isNotEmpty);
      await table.close(tester);

      // Wer ihn hat, sieht ihn als die gezogene Figur.
      final card = _figure(core.KroneAbility.nameless);
      final seat = [
        for (var p = 0; p < 4; p++)
          if (match.round.hand(p).contains(card)) p,
      ].single;
      final snapshot = core.KroneSnapshot.of(match, _seats, seat);
      final owner = KroneController(
        first: core.KroneSnapshot.fromJson(snapshot.toJson()),
        send: (_) {},
        pace: () => 0,
      );
      final figure = owner.figureOf(card)!;
      expect(figure.name, isNot('Namenloser'));
      expect(figure.icon, kroneIcon(core.KroneAbility.nameless));
      expect(core.kroneMasks.map((a) => a.label), contains(figure.name));
      await tester.pumpWidget(const SizedBox());
      owner.dispose();
    });

    testWidgets('Phantom: Behalten behält, Weitergeben gibt weiter', (
      tester,
    ) async {
      _setSize(tester, const Size(320, 568));
      for (final (text, holder) in const [
        ('Behalten', 0),
        ('Weitergeben', 3),
      ]) {
        final table = _tableWith(core.KroneAbility.phantom);
        await table.show(tester);
        expect(find.text('Behältst du es?'), findsOneWidget);
        await _tapText(tester, text);
        await _tapText(tester, 'Fertig');
        table.match.answer(0, table.sent.single.cards);
        expect(
          table.match.round.hand(holder),
          contains(_figure(core.KroneAbility.phantom)),
          reason: text,
        );
        await table.close(tester);
      }
    });

    testWidgets('Phantom und Sammlerin zählen am Tisch mit', (tester) async {
      _setSize(tester, const Size(320, 568));
      for (final (ability, text) in const [
        (core.KroneAbility.phantom, 'Phantom: noch 3'),
        (core.KroneAbility.tallier, 'Sammlerin: 3 Stiche'),
      ]) {
        final table = _tableWith(ability);
        await table.show(tester);
        table.game.receive({
          ...core.KroneSnapshot.of(table.match, _seats, 0).toJson(),
          'uses': [
            [_figure(ability).id, 3],
          ],
        });
        await table.settle(tester);
        expect(find.text(text), findsOneWidget);
        await table.close(tester);
      }
    });

    testWidgets('Hütchenspieler: Danach zählt überall die neue Fähigkeit', (
      tester,
    ) async {
      _setSize(tester, const Size(390, 844));
      final shoes = _figure(core.KroneAbility.wingedShoes);
      final mirror = _figure(core.KroneAbility.magicMirror);
      final giant = _figure(core.KroneAbility.giant);
      final judge = _figure(core.KroneAbility.judge);
      final table = _tableAfter('♠5', [
        _figure(core.KroneAbility.shellGamer),
        shoes,
        mirror,
        giant,
        judge,
        _plain('♠3'),
        _plain('♥3'),
      ]);
      final match = table.match;
      await table.show(tester);
      final game = table.game;

      // Alles geht den Weg über die Oberfläche.
      Future<void> send() async {
        final message = table.sent.removeLast();
        final [rank, size, _, _, ...ids] = message.action == 'play'
            ? message.cards
            : [0, 0, 0, 0];
        if (message.action == 'play') {
          match.play(
            0,
            core.KronePlay(
              [for (final id in ids) core.kroneDeck[id]],
              rank: core.Rank.values[rank],
              size: size,
            ),
          );
        } else {
          match.answer(0, message.cards);
        }
        table.update();
        await table.settle(tester);
      }

      Future<void> lay(core.Card card) async {
        game.toggle(card);
        for (final other in game.selected.toList()) {
          if (other != card) game.toggle(other);
        }
        if (!game.selected.contains(card)) game.toggle(card);
        await tester.pump();
        await tester.tap(find.text('Legen'));
        await tester.pump();
        await send();
      }

      Future<void> back() async {
        while (match.toMove != 0) {
          match.pass(match.toMove!);
        }
        table.update();
        await table.settle(tester);
      }

      Future<void> swap(core.Card one, core.Card two) async {
        final cards = game.question!.cards;
        game
          ..choose(cards.indexOf(one))
          ..choose(cards.indexOf(two));
        await tester.pump();
        await tester.tap(find.text('Tauschen'));
        await tester.pump();
        await send();
      }

      await lay(_figure(core.KroneAbility.shellGamer));
      await swap(shoes, mirror);
      expect(game.figureOf(shoes)!.name, 'Zauberspiegel');
      await back();
      // Vor dem Menschen liegt jetzt ein Zauberspiegel, kein Paar Schuhe.
      await lay(shoes);
      await back();
      expect(game.laidBy(0), [shoes]);
      expect(find.text('Zauberspiegel: 2×'), findsOneWidget);
      expect(find.textContaining('Flügelschuhe'), findsNothing);
      // Und er hilft beim Legen.
      game.toggle(_plain('♠3'));
      expect(game.selected, {_plain('♠3'), _plain('♥3')});
      await tester.pump();
      await tester.tap(find.text('Legen'));
      await tester.pump();
      expect(find.text('3 × 3, mit Zauberspiegel'), findsOneWidget);
      await table.close(tester);
    });

    group('Jägerin außer der Reihe', () {
      /// Resi hat eine 5 ausgespielt, jetzt ist Franz am Zug.
      _FixedTable whileOthersPlay() {
        final huntress = _figure(core.KroneAbility.huntress);
        final hands = [
          [huntress, ...'♥D ♠3 ♥3 ♠2'.split(' ').map(_plain)],
          [
            core.kroneDeck.firstWhere(core.isStartCard),
            ...'♠5 ♥6 ♦7 ♣8'.split(' ').map(_plain),
          ],
          '♥7 ♦6 ♣7 ♠A ♥9'.split(' ').map(_plain).toList(),
          '♦5 ♣6 ♠7 ♥8 ♦9'.split(' ').map(_plain).toList(),
        ];
        final match =
            core.KroneMatch(
              players: 4,
              rules: core.KroneRules(packs: const [1]),
              firstDealer: 3,
              random: Random(3),
            )..deal([
              for (var i = 0; i < 5; i++)
                for (final hand in hands) hand[i],
            ]);
        match.play(1, core.KronePlay.plain([_plain('♠5')]));
        return _FixedTable(match, quickSelect: false);
      }

      const hint = 'Jägerin jetzt möglich';

      testWidgets('legen und dabei andere überspringen', (tester) async {
        _setSize(tester, const Size(320, 568));
        final table = whileOthersPlay();
        await table.show(tester);
        final game = table.game;
        expect((game.active, game.stage), (2, TableStage.watching));
        final prompt = tester.renderObject<RenderParagraph>(
          find.descendant(of: find.text(hint), matching: find.byType(RichText)),
        );
        expect(prompt.didExceedMaxLines, isFalse);
        expect(game.canPass, isFalse);
        // Andere Karten gehen nur zusammen mit ihr.
        game.toggle(_plain('♠2'));
        expect(game.selected, isEmpty);
        game.toggle(_figure(core.KroneAbility.huntress));
        await tester.pump();
        await tester.tap(find.text('Legen'));
        await tester.pump();
        // Bis zur Antwort geht nichts mehr.
        expect(game.canPlay, isFalse);
        expect(find.text(hint), findsNothing);
        await carryOut(tester, table);
        expect(
          game.log,
          contains('Du überspringst Franz und Lisl'),
          reason: '${game.log}',
        );
        expect(table.sent, hasLength(1));
        await table.close(tester);
      });

      testWidgets('Kommt jemand zuvor, passt die Auswahl nicht mehr', (
        tester,
      ) async {
        _setSize(tester, const Size(390, 844));
        final table = whileOthersPlay();
        await table.show(tester);
        final game = table.game;
        game.toggle(_figure(core.KroneAbility.huntress));
        expect(game.canPlay, isTrue);
        table.match.play(2, core.KronePlay.plain([_plain('♠A')]));
        table.update();
        await table.settle(tester);
        expect(game.selected, isEmpty);
        expect(find.text(hint), findsNothing);
        await table.close(tester);
      });
    });

    testWidgets('Goldzepter: eigene und fremde Karten stehen getrennt', (
      tester,
    ) async {
      _setSize(tester, const Size(320, 568));
      final scepter = _figure(core.KroneAbility.goldenScepter);
      final judge = _figure(core.KroneAbility.judge);
      final table = _tableAfter('♠5', [scepter, _plain('♠3'), _plain('♥3')]);
      final mine = table.match.round.hand(0);
      await table.show(tester);
      table.receiveWith(
        const core.KronePassed(1),
        question: core.KroneQuestion(
          0,
          core.KroneAsk.cards,
          core.KroneAbility.goldenScepter,
          cards: [...mine, _plain('♦3'), judge],
          single: {...mine, _plain('♦3'), judge},
        ),
      );
      await table.settle(tester);
      // Zuerst geht es um die Dreier, danach um die Könige.
      expect(find.text('Deine'), findsOneWidget);
      expect(find.text('Von den anderen'), findsOneWidget);
      table.game.choose(mine.length);
      expect(table.game.canAnswer, isTrue);
      await table.close(tester);
    });

    testWidgets('Orte: offen, verdeckt, ausgebaut und gewechselt', (
      tester,
    ) async {
      _setSize(tester, const Size(320, 568));
      final places = [
        for (final a in const [
          core.KroneAbility.tiltyard,
          core.KroneAbility.fairyGrove,
        ])
          _figure(a),
      ];
      final builder = _figure(core.KroneAbility.masterBuilder);
      final table = _tableAfter('♠5', [...places, builder, _plain('♠3')]);
      final match = table.match;
      await table.show(tester);
      final game = table.game;

      /// Der Mensch legt [card], alle anderen passen.
      Future<void> lay(core.Card card) async {
        while (match.toMove != 0) {
          match.pass(match.toMove!);
        }
        match.play(0, match.round.situation(0).readings([card]).first);
        while (match.round.toBeat != null && match.round.question == null) {
          match.pass(match.toMove!);
        }
        table.update();
        await table.settle(tester);
      }

      await lay(places.first);
      expect(find.text('Turnierplatz'), findsOneWidget);
      await lay(places.last);
      expect(find.text('Feenhain: zu'), findsOneWidget);
      expect(game.openPlaces.firstOrNull, places.first);
      expect(find.text('Ort wechseln?'), findsOneWidget);
      expect(
        find.text(
          'Dein aktiver Ort ist dann: Feenhain. Turnierplatz bleibt verdeckt '
          'liegen, weil beide gleich hoch sind.',
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('Wechseln'));
      match.answer(0, table.sent.single.cards);
      table.update();
      await table.settle(tester);
      expect(game.openPlaces.firstOrNull, places.last);
      expect(find.text('Turnierplatz: zu'), findsOneWidget);
      await lay(builder);
      expect(game.question!.ability, core.KroneAbility.masterBuilder);
      while (match.round.question != null) {
        match.answer(match.toMove!, [0]);
      }
      while (match.round.toBeat != null) {
        match.pass(match.toMove!);
      }
      table.update();
      await table.settle(tester);
      expect(find.text('Baumeister: ×2'), findsOneWidget);
      await table.close(tester);
    });

    testWidgets('Pack 6: Die App sagt, was gerade sticht', (tester) async {
      _setSize(tester, const Size(320, 568));
      for (final (now, text) in const [
        (<String, Object?>{'tilt': 1}, '2 gleiche ab 5'),
        ({'tilt': 2}, '2 gleiche ab 4'),
        ({'aid': 1}, '1 bis 2 gleiche über 5'),
        ({'extra': 2}, '2 bis 4 gleiche über 5'),
        ({'wall': 2}, '2 gleiche mindestens 2 über 5'),
      ]) {
        final table = _tableAfter('♠5 ♥5', [
          _plain('♠9'),
          _plain('♥9'),
        ], now: now);
        await table.show(tester);
        expect(find.textContaining(text), findsOneWidget, reason: text);
        await table.close(tester);
      }
    });

    testWidgets('Schatzkammer: eine Karte hineinlegen', (tester) async {
      _setSize(tester, const Size(320, 568));
      final table = _tableAfter('♠5', [
        _figure(core.KroneAbility.treasury),
        _plain('♠3'),
        _plain('♥A'),
      ]);
      final match = table.match;
      while (match.toMove != 0) {
        match.pass(match.toMove!);
      }
      match.play(
        0,
        match.round.situation(0).readings([
          _figure(core.KroneAbility.treasury),
        ]).first,
      );
      while (match.round.toBeat != null && match.round.question == null) {
        match.pass(match.toMove!);
      }
      await table.show(tester);
      final game = table.game;
      expect(find.text('Schatzkammer: leer'), findsOneWidget);
      expect(find.text('Hinein oder heraus?'), findsOneWidget);
      game.choose(game.question!.cards.indexOf(_plain('♥A')));
      await tester.pump();
      await tester.tap(find.text('Fertig'));
      match.answer(0, table.sent.single.cards);
      table.update();
      await table.settle(tester);
      expect(find.text('Schatzkammer'), findsOneWidget);
      expect(find.text('Sicher: Herz Ass'), findsOneWidget);
      expect(game.hand, contains(_plain('♥A')));
      await table.close(tester);
    });

    testWidgets('ein Gelehrter zeigt, was er kann', (tester) async {
      _setSize(tester, const Size(320, 568));
      final scholar = _figure(core.KroneAbility.scholar);
      final table = _tableAfter(
        '♠5',
        [scholar, _plain('♠3')],
        now: {
          'learned': [
            [
              scholar.id,
              core.KroneAbility.huntress.index,
              core.KroneAbility.vampire.index,
            ],
          ],
        },
      );
      await table.show(tester);
      expect(table.game.figureOf(scholar)!.name, 'Gelehrter');
      await tester.longPress(find.bySemanticsLabel(RegExp('Gelehrter')).first);
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Er kann jetzt zwei Fähigkeiten zugleich.'),
        findsOneWidget,
      );
      expect(find.textContaining('Vampirin: '), findsOneWidget);
      await table.close(tester);
    });

    testWidgets('Verräter: Der Tisch sagt, warum nichts wirkt', (tester) async {
      final traitor = _figure(core.KroneAbility.traitor);
      final judge = _figure(core.KroneAbility.judge);
      final gambler = _figure(core.KroneAbility.gambler);
      final table = _tableAfter('♠5', [traitor, judge, gambler]);
      await table.show(tester);
      expect(find.text('Verräter: machtlos'), findsOneWidget);
      expect(table.game.figureOf(judge)!.spent, isTrue);
      expect(table.game.figureOf(gambler)!.spent, isFalse);
      await table.close(tester);
    });

    testWidgets('die Vampirin behält als Joker ihr Bild', (tester) async {
      final vampire = _figure(core.KroneAbility.vampire);
      final table = _tableAfter(
        '♠5',
        [vampire, _plain('♠3')],
        now: {
          'risen': [vampire.id],
          'spent': [vampire.id],
        },
      );
      await table.show(tester);
      final figure = table.game.figureOf(vampire)!;
      expect(figure.picture, kronePicture(core.KroneAbility.vampire));
      expect(figure.icon, Icons.star);
      expect(figure.spent, isFalse);
      await table.close(tester);
    });

    testWidgets('im Protokoll zeigt auch der Tribut die Figuren', (
      tester,
    ) async {
      final match = _resumed(const [0, 1, 2, 3])..startNextRound();
      final table = _FixedTable(match);
      await table.show(tester);
      while (match.round.question != null) {
        final count = match.round.question!.count;
        match.answer(match.toMove!, [for (var i = 0; i < count; i++) i]);
      }
      table.update();
      await table.settle(tester);
      final given = [
        for (final (_, cards) in table.game.roundLogs.last.opening)
          for (final card in cards.cast<core.Card>())
            if (core.kroneAbilityOf(card) != null) card,
      ];
      expect(given, isNotEmpty);
      final context = tester.element(find.byType(KroneTable));
      showRoundLogs(
        context,
        table.game,
        'Kingsrush',
        () => table.game.roundLogs,
      );
      await table.settle(tester);
      for (final card in given) {
        final shown = tester.widget<PlayingCard>(
          find.descendant(
            of: find.byType(BottomSheet),
            matching: find.byWidgetPredicate(
              (w) => w is PlayingCard && w.card == card,
            ),
          ),
        );
        expect(shown.figure?.picture, isNotNull);
      }
      await table.close(tester);
    });

    group('Runenschild', () {
      final shield = _figure(core.KroneAbility.runeShield);

      /// Lisl sperrt den Menschen, der den Runenschild hat.
      Future<_FixedTable> attacked(WidgetTester tester) async {
        _setSize(tester, const Size(320, 568));
        final table = _tableAfter('♠5', [shield, _plain('♠3')], pace: 1);
        await table.show(tester);
        table.receiveWith(
          const core.KroneAnnounced(3, core.KroneAbility.jailer, 0),
          question: const core.KroneQuestion(
            0,
            core.KroneAsk.option,
            core.KroneAbility.runeShield,
            options: [
              [1],
            ],
            players: [0],
            to: 3,
            cause: core.KroneAbility.jailer,
          ),
        );
        await tester.pump();
        expect(find.text('Kerkermeister'), findsOneWidget);
        expect(
          tester
              .widget<FigurePicture>(find.byType(FigurePicture))
              .figure
              .picture,
          kronePicture(core.KroneAbility.jailer),
        );
        expect(table.game.canPrevent, isTrue);
        expect(table.game.freshCards, {shield});
        return table;
      }

      testWidgets('mit der Taste verhindern', (tester) async {
        final table = await attacked(tester);
        await tester.pump(const Duration(milliseconds: 1500));
        await tester.tap(find.text('Verhindern'));
        await tester.pump();
        expect(table.sent.single.cards, [0]);
        expect(find.text('Verhindern'), findsNothing);
        await table.settle(tester);
        expect(table.sent, hasLength(1));
        expect(table.game.stage, TableStage.watching);
        await table.close(tester);
      });

      testWidgets('die Karte antippen genügt', (tester) async {
        final table = await attacked(tester);
        table.game.toggle(_plain('♠3'));
        expect(table.sent, isEmpty);
        table.game.toggle(shield);
        expect(table.sent.single.cards, [0]);
        await table.settle(tester);
        await table.close(tester);
      });

      testWidgets('wer nichts tut, lässt es zu', (tester) async {
        final table = await attacked(tester);
        await tester.pump(const Duration(milliseconds: 2900));
        expect(table.sent, isEmpty);
        await tester.pump(const Duration(milliseconds: 200));
        expect(table.sent.single.cards, isEmpty);
        await table.settle(tester);
        expect(table.sent, hasLength(1));
        await table.close(tester);
      });
    });

    testWidgets('die Gauklerin lässt sich dazuwählen', (tester) async {
      _setSize(tester, const Size(320, 568));
      final table = _tableWith(core.KroneAbility.juggler);
      await table.show(tester);
      final game = table.game;
      game.toggle(_plain('♠3'));
      expect(game.selected, {_plain('♠3'), _plain('♥3')});
      game.toggle(_figureOnHand(table));
      expect(game.selected, hasLength(3));
      expect(game.canPlay, isTrue);
      game.toggle(_plain('♦4'));
      expect(game.selected, {_plain('♦4'), _figureOnHand(table)});
      await tester.pump();
      await tester.tap(find.text('Legen'));
      await carryOut(tester, table);
      expect(
        table.match.round.events.whereType<core.KronePlayed>().single.size,
        2,
      );
      await table.close(tester);
    });

    testWidgets('Kerkermeister: Spieler wählen, würfeln, Verlauf', (
      tester,
    ) async {
      _setSize(tester, const Size(320, 568));
      final table = _tableWith(core.KroneAbility.jailer);
      await table.show(tester);
      await lay(tester, table);
      await carryOut(tester, table);
      expect(find.text('Wen sperrst du?'), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(find.widgetWithText(FilledButton, 'Nutzen'))
            .onPressed,
        isNull,
      );
      await tester.tap(find.text('Franz (4)'));
      await tester.pump();
      await tester.tap(find.text('Nutzen'));
      expect(table.sent.last.cards, [1]);
      await carryOut(tester, table);
      final roll = table.match.round.events
          .whereType<core.KroneJailed>()
          .single
          .roll;
      final left = table.match.round.lockedFor(2);
      expect(left, roll - 1);
      expect(left, greaterThan(0));
      expect(find.text('gesperrt: $left'), findsOneWidget);
      expect(table.game.log, [
        'Du sperrst Franz für ${KroneController.rounds(roll)}',
      ]);
      await tester.tap(find.byTooltip('Punktestand'));
      await tester.pumpAndSettle();
      expect(find.text(table.game.log.single), findsOneWidget);
      expect(tester.takeException(), isNull);
      await table.close(tester);
    });

    testWidgets('Richter: Höhe und Karte wählen, dann steht sie am Tisch', (
      tester,
    ) async {
      for (final size in const [Size(320, 568), Size(844, 390)]) {
        _setSize(tester, size);
        final table = _tableWith(core.KroneAbility.judge);
        await table.show(tester);
        await lay(tester, table);
        await carryOut(tester, table);
        expect(find.text('Welche Karte verbietest du?'), findsOneWidget);
        await tester.ensureVisible(find.widgetWithText(OutlinedButton, '5'));
        await tester.tap(find.widgetWithText(OutlinedButton, '5'));
        await tester.pump();
        final five = find.bySemanticsLabel('Herz 5');
        await tester.ensureVisible(five);
        await tester.tap(five);
        await tester.pump();
        await tester.tap(find.text('Nutzen'));
        await carryOut(tester, table);
        final roll = table.match.round.events
            .whereType<core.KroneBanned>()
            .single
            .roll;
        expect(find.text('Verbot Herz 5: $roll'), findsOneWidget);
        await table.close(tester);
      }
    });

    testWidgets('Diebin: eine Karte aus dem Stich nehmen', (tester) async {
      _setSize(tester, const Size(320, 568));
      final table = _tableWith(
        core.KroneAbility.thief,
        others: ['♠A ♥6 ♦7 ♣8', '♥5 ♦6 ♣7 ♠8', '♦5 ♣6 ♠7 ♥8'],
      );
      await table.show(tester);
      await lay(tester, table);
      await carryOut(tester, table);
      table.match.play(1, core.KronePlay.plain([_plain('♠A')]));
      table.update();
      await table.settle(tester);
      expect(table.game.pile, hasLength(2));
      // Die gestochene Diebin selbst oder das Ass, aber nicht beides.
      table.game
        ..choose(0)
        ..choose(1);
      expect(table.game.choices, {1});
      await tester.pump();
      await tester.tap(find.text('Nutzen'));
      table.match.answer(0, table.sent.last.cards);
      table.update();
      await tester.pump(const Duration(milliseconds: 10));
      await table.settle(tester);
      expect(table.game.hand, contains(_plain('♠A')));
      expect(table.game.log, ['Du nimmst Pik Ass zurück']);
      expect(table.game.pile, isEmpty);
      expectInStep(table);
      await table.close(tester);
    });

    testWidgets('Zöllner: tauscht mit dem Mitspieler', (tester) async {
      _setSize(tester, const Size(320, 568));
      final table = _tableWith(core.KroneAbility.collector, mine: '♠A ♥3 ♦4');
      await table.show(tester);
      table.match.play(0, core.KronePlay.plain([_plain('♠A')]));
      table.update();
      await table.settle(tester);
      expect(find.text('Wem gibst du den Zöllner?'), findsOneWidget);
      await tester.tap(find.text('Resi (4)'));
      await tester.pump();
      await tester.tap(find.text('Nutzen'));
      await carryOut(tester, table);
      expect(table.game.log, [
        'Du schickst Resi den Zöllner und bekommst Kreuz 8',
      ]);
      expectInStep(table);
      // Ein fremder Tausch verrät die Karte nicht.
      final seen = core.KroneSnapshot.of(table.match, _seats, 2);
      expect(seen.events.whereType<core.KroneDemanded>().single.cards, isNull);
      await table.close(tester);
    });

    testWidgets('Zöllner: bringt mit der Schwarzmagierin zwei Karten', (
      tester,
    ) async {
      _setSize(tester, const Size(320, 568));
      final darkMage = _figure(core.KroneAbility.darkMage);
      final table = _tableAfter('♠3', [
        darkMage,
        _figure(core.KroneAbility.collector),
        ...['♠4', '♥4'].map(_plain),
      ]);
      table.match.play(0, core.KronePlay.plain([darkMage]));
      while (table.match.round.question == null) {
        table.match.pass(table.match.toMove!);
      }
      await table.show(tester);
      expect(find.text('Schwarzmagierin: ×2'), findsOneWidget);
      expect(find.textContaining('seine zwei höchsten Karten'), findsOneWidget);
      expect(find.textContaining('Verdoppelt durch'), findsOneWidget);
      table.match.answer(0, [0]);
      while (table.match.round.question != null) {
        final question = table.match.round.question!;
        final count = question.count;
        table.match.answer(question.player, [
          for (var i = 0; i < count; i++) i,
        ]);
      }
      table.update();
      await table.settle(tester);
      final demanded = table.match.round.events
          .whereType<core.KroneDemanded>()
          .single;
      expect(table.game.hand, containsAll(demanded.cards!));
      expect(table.game.log, contains(contains(' und bekommst ')));
      expect(table.game.log, contains('Du verdoppelst Zöllner'));
      expect(table.game.laidBy(0), isEmpty);
      expect(table.game.hand, hasLength(4));
      expectInStep(table);
      await table.close(tester);
    });

    testWidgets('Zöllner: Der Mensch sucht aus, was er abgibt', (tester) async {
      _setSize(tester, const Size(320, 568));
      final table = _tableWith(
        core.KroneAbility.jailer,
        mine: 'Joker ♥3 ♦4',
        others: ['♠A ♥6 ♦7 ♣8', '♥5 ♦6 ♣7 ♠8', '♦5 ♣6 ♠7 ♥8'],
        collector: true,
      );
      table.match.play(0, core.KronePlay.plain([_plain('♥3')]));
      table.match.play(1, core.KronePlay.plain([_plain('♠A')]));
      while (table.match.round.question == null) {
        table.match.pass(table.match.toMove!);
      }
      await table.show(tester);
      table.match.answer(1, [table.match.round.question!.players.indexOf(0)]);
      table.update();
      await table.settle(tester);
      expect(
        find.textContaining('Resi schickt ihn dir und bekommt'),
        findsOneWidget,
      );
      await tester.tap(find.bySemanticsLabel('Joker, Kerkermeister').first);
      await tester.pump();
      await tester.tap(find.text('Geben'));
      await carryOut(tester, table);
      expect(table.game.log.last, contains('Kerkermeister'));
      expect(table.game.hand, contains(_plain('Joker')));
      expectInStep(table);
      await table.close(tester);
    });

    testWidgets('langer Druck zeigt die Regel der Karte', (tester) async {
      _setSize(tester, const Size(320, 568));
      final table = _tableWith(core.KroneAbility.jailer);
      await table.show(tester);
      await tester.longPress(find.bySemanticsLabel('Joker, Kerkermeister'));
      await tester.pumpAndSettle();
      expect(find.text(core.KroneAbility.jailer.text), findsOneWidget);
      expect(find.text('Joker · Angriff'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await table.close(tester);
    });
  });

  testWidgets('Einstellungen, Regeln und Fortsetzen', (tester) async {
    _setSize(tester, const Size(320, 568));
    await tester.pumpWidget(KomApp(settings: await testSettings()));
    await _tapText(tester, 'Kingsrush');
    await _tapText(tester, 'Schwer');
    await _tapText(tester, '10');
    expect(find.text('Etwa 42 Karten für jeden'), findsOneWidget);
    await tester.ensureVisible(find.text('9'));
    await _tapText(tester, '9');
    expect(find.textContaining('wird das eng'), findsOneWidget);
    for (final pack in ['9', '10', '1']) {
      await _tapText(tester, pack);
    }
    AppSettings settings = await AppSettings.load();
    expect(settings.kroneSetup.level, BotLevel.hard);
    expect(settings.kroneSetup.rules.packs, [3]);
    // Ein Pack bleibt immer im Spiel. Es gibt auch die „3“ bei den Runden.
    await tester.tap(find.text('3').last);
    await tester.pump();
    settings = await AppSettings.load();
    expect(settings.kroneSetup.rules.packs, [3]);
    expect(settings.tableSetup.kind, GameKind.krone);

    await _tapText(tester, 'Spielregeln');
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Drache (Joker, Pack 1)'), 400);
    await goBack(tester);
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox());

    settings.keepSaved(
      GameKind.krone,
      SavedKrone(
        setup: KroneSetup(),
        completedRounds: 2,
        lastDealer: 1,
        scores: const [2, 5, 4, 3],
        lastFinishOrder: const [3, 1, 0, 2],
      ),
    );
    await tester.pumpWidget(KomApp(settings: await AppSettings.load()));
    await _tapText(tester, 'Fortsetzen: Runde 3 von 4');
    await tester.pump(const Duration(milliseconds: 100));
    final game = _game(tester);
    expect(game.roundNumber, 3);
    expect(game.scores, [2, 5, 4, 3]);
    expect(game.titles![0], core.KroneTitle.jester);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('Warteraum und gemeinsame Partie', (tester) async {
    _setSize(tester, const Size(320, 568));
    final session = LanSession.host(
      TablePlayer(name: 'Johny', token: 'gastgeber'),
      tableGame: KroneSetup().tableGame(),
      size: 4,
      port: 0,
    );
    await tester.pumpWidget(
      SettingsScope(
        settings: await testSettings(),
        child: MaterialApp(
          theme: komTheme(Cloth.petrol),
          home: LanTableScreen(session: session),
        ),
      ),
    );
    final (hostEnd, guestEnd) = core.localLinks();
    session.host!.connect(hostEnd);
    core.KroneSnapshot? seen;
    guestEnd.messages.listen((json) {
      if (core.HostMessage.parse(json) case core.SnapshotMessage(:final body)) {
        seen = core.KroneSnapshot.fromJson(body);
      }
    });
    guestEnd.send(const core.HelloMessage(name: 'Ben', token: 'b').toJson());
    await tester.pump();
    await tester.pump();
    await tester.scrollUntilVisible(
      find.text('Kingsrush: 4 Runden mit den Packs 1 und 3'),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Partie starten'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(core.tableShuffleTime);
    await tester.pump(core.tableDealTime);
    expect(_game(tester).nameOf(1), 'Ben');
    // Beide sehen denselben Wurf, jeder von seinem Platz aus.
    final mine = _game(tester).roll!.rolls;
    final theirs = seen!.events.whereType<core.KroneRolled>().first.rolls;
    expect(theirs, {for (final e in mine.entries) (e.key - 1) % 4: e.value});
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('die Würfel liegen still, wenn feststeht, wer beginnt', (
    tester,
  ) async {
    _setSize(tester, const Size(390, 844));
    final settings = await testSettings({'game': 'krone'});
    await tester.pumpWidget(KomApp(settings: settings));
    await _tapText(tester, 'Neue Partie');
    for (var i = 0; i < 60 && !_game(tester).rollSettled; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(_game(tester).rollSettled, isTrue);
    expect(find.text('Passen'), findsNothing);
    final dice = tester.stateList(find.byType(DieView)).toList();
    await tester.pump(const Duration(milliseconds: 50));
    // Dieselben Würfel wie vorher, keiner rollt von vorne los.
    expect(tester.stateList(find.byType(DieView)), dice);
    for (final paint in tester.widgetList<CustomPaint>(
      find.descendant(
        of: find.byType(DieView),
        matching: find.byType(CustomPaint),
      ),
    )) {
      expect(dieIsAtRest(paint.painter!), isTrue);
    }
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('jeder Würfel lässt sich mit jeder Zahl zeichnen', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Wrap(
          children: [
            for (final die in core.Die.values)
              for (var n = 1; n <= die.sides; n++)
                DieView(die: die, value: n, size: 40),
          ],
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Würfel mit 20 Seiten: 17'), findsOneWidget);
    for (final die in core.Die.values) {
      for (var n = 1; n <= die.sides; n++) {
        expect(dieFront(die, n), n, reason: '$die');
      }
    }
    expect(tester.takeException(), isNull);
  });
}
