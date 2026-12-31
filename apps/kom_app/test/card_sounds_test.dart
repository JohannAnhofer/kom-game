import 'dart:io';
import 'dart:math';

import 'package:card_core/card_core.dart' show tableDealTime, tableShuffleTime;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kom_app/app_settings.dart';
import 'package:kom_app/card_sounds.dart';
import 'package:kom_app/card_table_controller.dart';
import 'package:kom_app/game_controller.dart';
import 'package:kom_app/screens/game_screen.dart';
import 'package:kom_app/screens/schnapsen_screen.dart';
import 'package:kom_app/screens/settings_screen.dart';
import 'package:kom_app/screens/whist_screen.dart';
import 'package:kom_app/theme.dart';
import 'package:kom_app/widgets/hand_view.dart';
import 'package:kom_app/widgets/playing_card.dart';
import 'package:kom_games/kom_games.dart';
import 'package:material_ui/material_ui.dart';
import 'package:schnapsen_core/schnapsen_core.dart' show SchnapsenMatch;

import 'helpers.dart';

/// Merkt sich die Dateien, die zu hören wären.
List<String> _listen() {
  final heard = <String>[];
  final before = cardSounds;
  cardSounds = CardSounds((file) async => heard.add(file));
  addTearDown(() => cardSounds = before);
  return heard;
}

Future<void> _show(
  WidgetTester tester,
  Widget screen,
  AppSettings settings,
) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    SettingsScope(
      settings: settings,
      child: MaterialApp(theme: komTheme(Cloth.petrol), home: screen),
    ),
  );
  await tester.pump();
}

Future<GameController> _praesident(
  WidgetTester tester,
  AppSettings settings,
) async {
  const setup = PraesidentSetup();
  final game = GameController(
    setup,
    random: Random(3),
    pace: () => settings.pace.factor,
  );
  await _show(tester, GameScreen(setup: setup, controller: game), settings);
  return game;
}

/// Immer dieselben Karten: Der Mensch spielt an, und seine erste Karte gehört
/// zu keinem Paar. Sonst sagt er manchmal an, statt nur zu legen, oder die KI
/// dreht vor dem ersten Ziehen zu.
class _FixedDeal extends SavedSchnapsen {
  const _FixedDeal()
    : super(
        setup: const SchnapsenSetup(),
        completedRounds: 1,
        lastDealer: 0,
        scores: const [0, 0],
      );

  @override
  SchnapsenMatch toMatch(Random random) => super.toMatch(Random(1));
}

/// Spielt am gezeigten Tisch, bis [done] stimmt.
Future<void> _playUntil(WidgetTester tester, bool Function() done) async {
  for (var i = 0; i < 400 && !done(); i++) {
    final game = tester.widget<HandView>(find.byType(HandView)).game;
    if (game.stage == TableStage.yourTurn) {
      if (game.selected.isEmpty) game.toggle(game.playableCards.first);
      await tester.pump();
      final play = find.text('Legen');
      if (play.evaluate().isNotEmpty) await tester.tap(play);
    }
    await tester.pump(const Duration(milliseconds: 100));
  }
  expect(done(), isTrue);
}

bool _isPlay(String file) => CardSound.play.files.contains(file);
bool _isCollect(String file) => CardSound.collect.files.contains(file);

/// Wie deutlich die Karten auf der Hand zu sehen sind.
Iterable<double> _handOpacity(WidgetTester tester) => tester
    .widgetList<Opacity>(
      find.descendant(
        of: find.byType(HandView),
        matching: find.ancestor(
          of: find.byType(PlayingCard),
          matching: find.byType(Opacity),
        ),
      ),
    )
    .map((o) => o.opacity);

void main() {
  test('zu jedem Geräusch gibt es genau die Aufnahmen', () {
    final files = Directory('assets/sounds')
        .listSync()
        .map((f) => f.uri.pathSegments.last)
        .where((name) => name.endsWith('.mp3'));
    expect(files.toSet(), {for (final f in CardSound.allFiles) '$f.mp3'});
  });

  test('gleiche Geräusche wechseln sich ab, Fehler stören nicht', () async {
    final heard = <String>[];
    final sounds = CardSounds((file) async {
      heard.add(file);
      throw StateError('kaputt');
    });
    for (var i = 0; i < 4; i++) {
      await sounds.play(CardSound.play);
    }
    await sounds.play(CardSound.deal, quick: true);
    await sounds.play(CardSound.draw, quick: true);
    expect(heard, ['play1', 'play2', 'play3', 'play1', 'deal_quick', 'draw']);
  });

  testWidgets('erst mischen, dann austeilen, dann ausspielen und einsammeln', (
    tester,
  ) async {
    final heard = _listen();
    await _praesident(tester, await testSettings());
    expect(heard, ['shuffle']);
    await tester.pump(tableShuffleTime - const Duration(milliseconds: 10));
    expect(heard, ['shuffle']);
    expect(_handOpacity(tester), everyElement(0));
    await tester.pump(const Duration(milliseconds: 10));
    expect(heard, ['shuffle', 'deal']);
    await tester.pump(tableDealTime);
    expect(_handOpacity(tester), isEmpty);

    await _playUntil(tester, () => heard.any(_isCollect));
    expect(heard.take(3), ['shuffle', 'deal', 'play1']);
    expect(heard.skip(2).where((f) => !_isPlay(f)), ['collect1']);
  });

  testWidgets('jede neue Runde wird gemischt', (tester) async {
    final heard = _listen();
    final settings = await testSettings({'pace': 'fast'});
    final game = await _praesident(tester, settings);
    for (var i = 0; i < 3000 && game.stage != TableStage.roundOver; i++) {
      if (game.stage == TableStage.yourTurn) {
        game.canPass ? game.pass() : game.toggle(game.playableCards.first);
        if (game.selectedPlay != null) game.playSelected();
      }
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(game.stage, TableStage.roundOver);
    expect(heard.where((f) => f == 'shuffle_quick'), hasLength(1));
    heard.clear();
    game.nextRound();
    await tester.pump();
    expect(heard, ['shuffle_quick']);
    await tester.pump(tableShuffleTime * 0.5);
    expect(heard, ['shuffle_quick', 'deal_quick']);
  });

  testWidgets('beim Schnapsen ist auch das Ziehen zu hören', (tester) async {
    final heard = _listen();
    await _show(
      tester,
      const SchnapsenScreen(setup: SchnapsenSetup(), resumeFrom: _FixedDeal()),
      await testSettings(),
    );
    await _playUntil(
      tester,
      () => heard.any(_isCollect) && heard.last == 'draw',
    );
    expect(heard.take(2), ['shuffle', 'deal']);
    expect(heard.where(_isPlay), hasLength(2));
    expect(heard.where(_isCollect), hasLength(1));
  });

  testWidgets('Whist klingt genauso', (tester) async {
    final heard = _listen();
    await _show(
      tester,
      const WhistScreen(setup: WhistSetup()),
      await testSettings(),
    );
    await _playUntil(tester, () => heard.any(_isCollect));
    expect(heard.take(2), ['shuffle', 'deal']);
    expect(heard.where(_isPlay), hasLength(4));
  });

  testWidgets('die Einstellung macht die Karten stumm', (tester) async {
    final heard = _listen();
    final settings = await testSettings();
    await _show(tester, const SettingsScreen(), settings);
    await tester.tap(find.text('Kartengeräusche'));
    await tester.pumpAndSettle();
    expect(settings.cardSounds, isFalse);
    await _praesident(tester, settings);
    await tester.pump(const Duration(seconds: 3));
    expect(heard, isEmpty);
    settings.cardSounds = true;
    await tester.pump();
    await _playUntil(tester, () => heard.any(_isPlay));
  });

  testWidgets('im Hintergrund bleibt es still', (tester) async {
    final heard = _listen();
    addTearDown(
      () => tester.binding.handleAppLifecycleStateChanged(
        AppLifecycleState.resumed,
      ),
    );
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await _praesident(tester, await testSettings());
    await tester.pump(const Duration(seconds: 1));
    expect(heard, isEmpty);
  });

  testWidgets('auf dem Gerät bleibt je Aufnahme ein Player bereit', (
    tester,
  ) async {
    final messenger = tester.binding.defaultBinaryMessenger;
    final temp = Directory.systemTemp.createTempSync('sounds');
    final calls = <(String, String)>[];
    final sinks = <String, MockStreamHandlerEventSink>{};
    final files = <String, String>{};
    const paths = MethodChannel('plugins.flutter.io/path_provider');
    const global = MethodChannel('xyz.luan/audioplayers.global');
    const globalEvents = EventChannel('xyz.luan/audioplayers.global/events');
    const players = MethodChannel('xyz.luan/audioplayers');
    messenger
      ..setMockStreamHandler(
        globalEvents,
        MockStreamHandler.inline(onListen: (_, _) {}),
      )
      ..setMockMethodCallHandler(paths, (_) async => temp.path)
      ..setMockMethodCallHandler(global, (_) async => 1)
      ..setMockMethodCallHandler(players, (call) async {
        final args = call.arguments as Map;
        final id = args['playerId'] as String;
        switch (call.method) {
          case 'create':
            messenger.setMockStreamHandler(
              EventChannel('xyz.luan/audioplayers/events/$id'),
              MockStreamHandler.inline(
                onListen: (_, events) {
                  sinks[id] = events;
                },
              ),
            );
          case 'setSourceUrl':
            files[id] = Uri.parse(args['url'] as String).pathSegments.last;
            sinks[id]!.success({'event': 'audio.onPrepared', 'value': true});
          case 'stop' || 'resume':
            calls.add((call.method, files[id]!));
        }
        return 1;
      });
    addTearDown(() {
      for (final channel in [paths, global, players]) {
        messenger.setMockMethodCallHandler(channel, null);
      }
      messenger.setMockStreamHandler(globalEvents, null);
      temp.deleteSync(recursive: true);
    });
    await tester.runAsync(() async {
      final sounds = CardSounds.recorded();
      await sounds.prepare();
      expect(files, hasLength(CardSound.allFiles.length));
      expect(calls, isEmpty);
      await sounds.play(CardSound.shuffle);
      await sounds.play(CardSound.shuffle);
    });
    expect(calls, [
      for (var i = 0; i < 2; i++) ...[
        ('stop', 'shuffle.mp3'),
        ('resume', 'shuffle.mp3'),
      ],
    ]);
    expect(files, hasLength(CardSound.allFiles.length));
  });
}
