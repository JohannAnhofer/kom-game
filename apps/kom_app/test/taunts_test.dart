import 'dart:math';

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kom_app/app_settings.dart';
import 'package:kom_app/card_table_controller.dart';
import 'package:kom_app/game_controller.dart';
import 'package:kom_app/lan/lan_controller.dart';
import 'package:kom_app/screens/game_screen.dart';
import 'package:kom_app/theme.dart';
import 'package:kom_app/whist_controller.dart';
import 'package:kom_app/widgets/taunts.dart';
import 'package:kom_games/kom_games.dart';
import 'package:material_ui/material_ui.dart';
import 'package:praesident_core/praesident_core.dart' as core;
import 'package:whist_core/whist_core.dart' show WhistSnapshot;

import 'helpers.dart';

const _button = 'Spruch bringen';

Future<GameController> _open(
  WidgetTester tester, {
  Size size = const Size(390, 844),
  int players = 4,
  AppSettings? settings,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final setup = PraesidentSetup(
    players: players,
    settings: core.RuleSettings(
      packs: core.RuleSettings.suggestedPacks(players),
    ),
  );
  final game = GameController(setup, random: Random(3));
  await tester.pumpWidget(
    SettingsScope(
      settings: settings ?? await testSettings(),
      child: MaterialApp(
        theme: komTheme(Cloth.petrol),
        home: GameScreen(setup: setup, controller: game),
      ),
    ),
  );
  return game;
}

/// Ein Gerät am gemeinsamen Tisch, das von selbst mitspielt und sich merkt,
/// was die KI sagt.
class _Device {
  _Device(core.TableHost host, String name) {
    final (hostEnd, playerEnd) = core.localLinks();
    host.connect(hostEnd);
    void send(core.PlayerMessage m) => playerEnd.send(m.toJson());
    playerEnd.messages.listen((json) {
      final message = core.HostMessage.parse(json);
      if (message is! core.SnapshotMessage) return;
      final running = game;
      if (running != null) {
        running.receive(message.body);
        return;
      }
      final HostedTable created = message.game == 'whist'
          ? WhistController(
              first: WhistSnapshot.fromJson(message.body),
              send: send,
              pace: () => 0,
            )
          : LanController(
              first: core.TableSnapshot.fromJson(message.body),
              send: send,
              pace: () => 0,
            );
      game = created;
      created.taunts.addListener(() => _note(created));
      created.addListener(() => _play(created));
    });
    send(core.HelloMessage(name: name, token: name));
  }

  HostedTable? game;
  final List<(String, core.Taunt)> heard = [];
  final Map<int, Object?> _last = {};

  void _note(HostedTable game) {
    for (var p = 0; p < game.playerCount; p++) {
      final shown = game.taunts.of(p);
      if (shown != null && !identical(shown, _last[p])) {
        heard.add((game.nameOf(p), shown.taunt));
      }
      _last[p] = shown;
    }
  }

  void _play(HostedTable game) {
    if (game is WhistController && game.stage == TableStage.yourTurn) {
      game.selected.add(game.playableCards.first);
      game.playSelected();
    }
    if (game is LanController && game.stage == TableStage.yourTurn) {
      game.selected.addAll(game.legalPlays.first.cards);
      game.playSelected();
    }
  }

  bool get done =>
      game?.stage == TableStage.roundOver ||
      game?.stage == TableStage.matchOver;
}

void main() {
  for (final (kind, tableGame) in [
    ('Präsident', const PraesidentSetup().tableGame()),
    ('Whist', const WhistSetup().tableGame()),
  ]) {
    test('$kind: alle Geräte zeigen dieselben Sprüche der KI', () async {
      var total = 0;
      for (var seed = 0; seed < 6; seed++) {
        final host = core.TableHost(
          size: 4,
          game: tableGame,
          pace: () => 0,
          random: Random(seed),
        );
        final devices = [_Device(host, 'Anna'), _Device(host, 'Ben')];
        final time = Stopwatch()..start();
        while (host.peopleCount < 2) {
          await Future<void>.delayed(Duration.zero);
        }
        host.start();
        while (!devices.every((d) => d.done)) {
          if (time.elapsed.inSeconds > 20) fail('Die Runde endet nicht');
          await Future<void>.delayed(const Duration(milliseconds: 1));
        }
        final [anna, ben] = devices;
        expect(ben.heard, anna.heard);
        expect(
          anna.heard.map((h) => h.$1),
          everyElement(isNot(anyOf('Du', 'Anna', 'Ben'))),
        );
        total += anna.heard.length;
        host.close();
        for (final d in devices) {
          d.game!.dispose();
        }
      }
      // Weder stumm noch geschwätzig.
      expect(total / 6, inInclusiveRange(1, 10));
    });
  }

  testWidgets('Spruch auswählen, lesen, danach wieder frei', (tester) async {
    final game = await _open(tester);
    await tester.tap(find.byTooltip(_button));
    await tester.pumpAndSettle();
    await tester.tap(find.text(core.Taunt.profi.text));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text(core.Taunt.profi.text), findsOneWidget);
    IconButton button() => tester.widget(
      find.ancestor(
        of: find.byIcon(Icons.chat_bubble_outline),
        matching: find.byType(IconButton),
      ),
    );
    expect(button().onPressed, isNull);
    await tester.pump(const Duration(seconds: 4));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text(core.Taunt.profi.text), findsNothing);
    expect(button().onPressed, isNotNull);
    expect(game.taunts.of(0), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('wer lange überlegt, hört meistens etwas', (tester) async {
    var teased = 0;
    for (var seed = 0; seed < 8; seed++) {
      final game = GameController(const PraesidentSetup(), random: Random(seed));
      for (var i = 0; game.stage != TableStage.yourTurn; i++) {
        if (i > 200) fail('Der Mensch kommt nicht dran');
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 5)),
        );
        await tester.pump(const Duration(milliseconds: 200));
      }
      // Alles andere ausklingen lassen.
      const settled = Duration(seconds: 5);
      await tester.pump(settled);
      expect([for (var p = 1; p < 4; p++) ?game.taunts.of(p)], isEmpty);
      await tester.pump(
        CardTableController.patience - settled + const Duration(seconds: 1),
      );
      if ([for (var p = 1; p < 4; p++) ?game.taunts.of(p)].isNotEmpty) teased++;
      game.dispose();
    }
    expect(teased, inInclusiveRange(2, 7));
  });

  testWidgets('ausgeschaltet: keine Taste, keine Sprechblasen', (tester) async {
    final game = await _open(
      tester,
      settings: await testSettings({'taunts': false}),
    );
    game.taunts.say(1, core.Taunt.oma);
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byTooltip(_button), findsNothing);
    expect(find.text(core.Taunt.oma.text), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('kleines Handy: kein Spruch wird abgeschnitten', (tester) async {
    final game = await _open(tester, size: const Size(320, 568));
    for (final t in core.Taunt.values) {
      for (var p = 0; p < 4; p++) {
        game.taunts.say(p, t);
      }
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      final texts = find.descendant(
        of: find.byType(TauntLayer),
        matching: find.byType(RichText),
      );
      expect(texts, findsNWidgets(4));
      for (final p in tester.renderObjectList<RenderParagraph>(texts)) {
        expect(p.didExceedMaxLines, isFalse, reason: t.text);
      }
    }
    await tester.pumpWidget(const SizedBox());
  });

  for (final size in const [
    Size(320, 568),
    Size(390, 844),
    Size(844, 390),
    Size(820, 1180),
  ]) {
    for (final players in [3, 4, 8]) {
      testWidgets('$size, $players Spieler: Sprüche ganz im Bild', (
        tester,
      ) async {
        final game = await _open(tester, size: size, players: players);
        final longest = core.Taunt.values.reduce(
          (a, b) => a.text.length >= b.text.length ? a : b,
        );
        for (var p = 0; p < players; p++) {
          game.taunts.say(p, longest);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 600));
          final finder = find.descendant(
            of: find.byType(TauntLayer),
            matching: find.text(longest.text),
          );
          final text = tester.getRect(finder.last);
          expect(text.left, greaterThanOrEqualTo(0), reason: 'Platz $p');
          expect(text.right, lessThanOrEqualTo(size.width));
          expect(text.top, greaterThanOrEqualTo(0));
          await tester.pump(const Duration(seconds: 5));
          await tester.pump(const Duration(milliseconds: 300));
        }
        await tester.tap(find.byTooltip(_button));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      });
    }
  }
}
