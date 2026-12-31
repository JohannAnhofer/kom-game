import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kom_app/hosted_table_controller.dart';
import 'package:kom_app/app_settings.dart';
import 'package:kom_app/card_table_controller.dart';
import 'package:kom_app/contract_controller.dart';
import 'package:kom_app/schnapsen_controller.dart';
import 'package:kom_app/theme.dart';
import 'package:kom_app/widgets/contract_table.dart';
import 'package:kom_app/widgets/playing_card.dart';
import 'package:kom_app/widgets/schnapsen_table.dart';
import 'package:kom_app/widgets/seat_view.dart';
import 'package:kom_app/widgets/table_corner.dart';
import 'package:material_ui/material_ui.dart';
import 'package:schnapsen_core/schnapsen_core.dart' as core;

import 'helpers.dart';

/// `--dart-define=KOM_SHOTS=<Ordner>` legt dort Bilder ab.
const _shots = String.fromEnvironment('KOM_SHOTS');

const _names = ['Johny', 'Resi', 'Sepp', 'Vroni'];

/// Eine Partie, in der gleich jemand ein Paar ansagt.
abstract class _Match {
  factory _Match(int players, Random random) =>
      players == 2 ? _Duel(random) : _Contract(players, random);

  int? get toMove;
  List<core.Card> get legal;

  /// Augen der Ansage, wenn [card] jetzt angespielt wird.
  int meldOf(core.Card card);
  void play(core.Card card);
  Map<String, Object?> view(List<core.SeatInfo> seats, int seat);
}

class _Duel implements _Match {
  _Duel(Random random) : match = core.SchnapsenMatch(random: random) {
    match.startNextRound();
  }

  final core.SchnapsenMatch match;
  bool _leads = true;

  @override
  int? get toMove => match.toMove;

  @override
  List<core.Card> get legal => match.legalCards();

  @override
  int meldOf(core.Card card) => _leads
      ? core.schnapsenMeld(card, match.hand(toMove!), match.board.trump)
      : 0;

  @override
  void play(core.Card card) {
    match.play(toMove!, card);
    _leads = !_leads;
  }

  @override
  Map<String, Object?> view(List<core.SeatInfo> seats, int seat) =>
      core.SchnapsenSnapshot.of(match, seats, seat).toJson();
}

class _Contract implements _Match {
  _Contract(int players, Random random)
    : match = core.ContractMatch(
        core.ContractSeats.of(players),
        random: random,
      ) {
    match
      ..startNextRound()
      ..nameTrump(match.toMove!);
    while (match.board.step != core.ContractStep.play) {
      final seat = match.toMove!;
      switch (match.board.step) {
        case core.ContractStep.bid:
          match.bid(seat);
        case core.ContractStep.discard:
          match.discard(seat, match.hand(seat).take(2).toList());
        default:
          match.kontra(seat, said: false);
      }
    }
  }

  final core.ContractMatch match;

  @override
  int? get toMove => match.toMove;

  @override
  List<core.Card> get legal => match.legalCards();

  @override
  int meldOf(core.Card card) => match.board.trick.isEmpty
      ? core.contractMeld(match.board, card, match.hand(toMove!))
      : 0;

  @override
  void play(core.Card card) => match.play(toMove!, card);

  @override
  Map<String, Object?> view(List<core.SeatInfo> seats, int seat) =>
      core.ContractSnapshot.of(match, seats, seat).toJson();
}

/// Sucht eine Partie, in der Platz [leader] ein Paar anspielen kann.
(_Match, core.Card) _aboutToMeld(int players, int leader) {
  for (var seed = 0; seed < 5000; seed++) {
    final match = _Match(players, Random(seed));
    while (match.toMove != null) {
      final meld = match.legal.where((c) => match.meldOf(c) > 0).firstOrNull;
      if (meld != null && match.toMove == leader) return (match, meld);
      match.play(match.legal.first);
    }
  }
  throw StateError('keine Ansage gefunden');
}

Future<void> _shot(WidgetTester tester, String name) async {
  if (_shots.isEmpty) return;
  final layer = tester.binding.renderViews.first.debugLayer! as OffsetLayer;
  await tester.runAsync(() async {
    final image = await layer.toImage(Offset.zero & tester.view.physicalSize);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$_shots/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
  });
}

/// Rang und Farbe oben links auf einer Karte, ohne deren leeren Rand.
Rect _index(Rect card) => Rect.fromLTRB(
  card.left + card.width * 0.04,
  card.top + card.width * 0.04,
  card.left + card.width * 0.38,
  card.top + card.width * 0.66,
);

Future<void> _check(
  WidgetTester tester,
  Size size,
  int players,
  int leader, {
  bool watching = false,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final (match, card) = _aboutToMeld(players, leader);
  final eyes = match.meldOf(card);
  final mate = core.schnapsenMate(card)!;
  final seats = [
    for (final name in _names.take(players))
      core.SeatInfo(name, core.SeatStatus.present),
  ];
  Map<String, Object?> view() => match.view(seats, watching ? players : 0);

  final HostedTableController game;
  final Widget table;
  if (players == 2) {
    final duel = SchnapsenController(
      first: core.SchnapsenSnapshot.fromJson(view()),
      send: (_) {},
      pace: () => 1,
      watching: watching,
    );
    game = duel;
    table = SchnapsenTable(game: duel, matchOverActions: const []);
  } else {
    final contract = ContractController(
      first: core.ContractSnapshot.fromJson(view()),
      send: (_) {},
      pace: () => 1,
      watching: watching,
    );
    game = contract;
    table = ContractTable(game: contract, matchOverActions: const []);
  }
  await tester.pumpWidget(
    SettingsScope(
      settings: await testSettings(),
      child: MaterialApp(theme: komTheme(Cloth.petrol), home: table),
    ),
  );
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }

  Finder cardsOf(TablePlay play) => find.descendant(
    of: find.byKey(ValueKey(play.id)),
    matching: find.byType(PlayingCard),
  );

  void expectVisible() {
    final lead = game.pile.first;
    expect(tester.widgetList<PlayingCard>(cardsOf(lead)).map((c) => c.card), [
      mate,
      card,
    ]);
    final badge = find.descendant(
      of: find.byKey(ValueKey(lead.id)),
      matching: find.text('$eyes'),
    );
    expect(badge, findsOneWidget);

    final [mateRect, cardRect] = [
      for (final e in cardsOf(lead).evaluate())
        tester.getRect(find.byWidget(e.widget)),
    ];
    final others = [
      for (final play in game.pile.skip(1)) tester.getRect(cardsOf(play)),
    ];
    final around = [
      for (final e in find.byType(SeatView).evaluate())
        tester.getRect(find.byWidget(e.widget)).deflate(8),
      for (final e in find.byType(TableCorner).evaluate())
        tester.getRect(find.byWidget(e.widget)),
    ];
    void clear(Rect a, Rect b, String what) {
      final shared = a.intersect(b);
      expect(
        shared.width <= 5 || shared.height <= 5,
        isTrue,
        reason: '$what: $b verdeckt $a',
      );
    }

    expect((Offset.zero & size).contains(mateRect.topLeft), isTrue);
    clear(_index(mateRect), cardRect, 'hergezeigte Karte');
    expect(cardRect.contains(tester.getRect(badge).center), isTrue);
    clear(_index(cardRect), tester.getRect(badge), 'gelegte Karte');
    for (final thing in around) {
      clear(_index(mateRect), thing, 'hergezeigte Karte am Rand');
      clear(cardRect, thing, 'gelegte Karte am Rand');
    }
    for (final other in others) {
      clear(_index(other), mateRect, 'andere Karte');
      clear(_index(other), cardRect, 'andere Karte');
    }
  }

  match.play(card);
  game.receive(view());
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
  expect(game.message, contains('$eyes an'));
  expectVisible();
  final name =
      '${size.width.toInt()}x${size.height.toInt()}-$players-$leader'
      '${watching ? '-tv' : ''}';
  await _shot(tester, '$name-1');
  await tester.pump(const Duration(milliseconds: 1500));
  expectVisible();

  while (match.toMove != null && game.pile.length < players) {
    match.play(match.legal.first);
    game.receive(view());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    expectVisible();
    await tester.pump(const Duration(milliseconds: 100));
  }
  expect(game.pile, hasLength(players));
  await tester.pump(const Duration(milliseconds: 300));
  expectVisible();
  await _shot(tester, '$name-2');

  // Mit dem Stich verschwindet auch das hergezeigte Paar.
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  expect(game.pile, isEmpty);
  expect(tester.takeException(), isNull);
  await tester.pumpWidget(const SizedBox());
  game.dispose();
  await tester.pump(const Duration(seconds: 13));
}

void main() {
  for (final players in [2, 3, 4]) {
    for (final size in const [
      Size(320, 568),
      Size(390, 844),
      Size(844, 390),
      Size(820, 1180),
      Size(1376, 1032),
    ]) {
      testWidgets('$size, zu $players: alle sehen das angesagte Paar', (
        tester,
      ) async {
        for (var leader = 0; leader < players; leader++) {
          await _check(tester, size, players, leader);
        }
      });
    }
    testWidgets('Fernseher, zu $players: alle sehen das angesagte Paar', (
      tester,
    ) async {
      for (var leader = 0; leader < players; leader++) {
        await _check(
          tester,
          const Size(1920, 1080),
          players,
          leader,
          watching: true,
        );
      }
    });
  }
}
