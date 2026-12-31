import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:card_core/card_core.dart' show Taunt, tauntMenu;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kom_app/app_settings.dart';
import 'package:kom_app/game_controller.dart';
import 'package:kom_app/screens/game_screen.dart';
import 'package:kom_app/screens/settings_screen.dart';
import 'package:kom_app/taunt_voice.dart';
import 'package:kom_app/theme.dart';
import 'package:kom_games/kom_games.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

/// Merkt sich, was gesprochen wird.
List<Taunt> _listen() {
  final heard = <Taunt>[];
  final before = tauntVoice;
  tauntVoice = TauntVoice((t) async => heard.add(t));
  addTearDown(() => tauntVoice = before);
  return heard;
}

/// Ersetzt den Player des Geräts: Jede Aufnahme ist sofort zu Ende. Liefert die
/// Namen der abgespielten Dateien.
List<String> _fakeDevice() {
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final temp = Directory.systemTemp.createTempSync('taunts');
  final played = <String>[];
  final sinks = <String, MockStreamHandlerEventSink>{};
  final sources = <String, String>{};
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
          sources[id] = Uri.parse(args['url'] as String).pathSegments.last;
          sinks[id]!.success({'event': 'audio.onPrepared', 'value': true});
        case 'resume':
          played.add(sources[id]!);
          sinks[id]!.success({'event': 'audio.onComplete'});
        case 'getCurrentPosition' || 'getDuration':
          return 0;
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
  return played;
}

Future<GameController> _open(WidgetTester tester, AppSettings settings) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  const setup = PraesidentSetup();
  final game = GameController(setup, random: Random(3));
  await tester.pumpWidget(
    SettingsScope(
      settings: settings,
      child: MaterialApp(
        theme: komTheme(Cloth.petrol),
        home: GameScreen(setup: setup, controller: game),
      ),
    ),
  );
  return game;
}

void main() {
  test('zu jedem Spruch im Menü gibt es genau eine Aufnahme', () {
    expect(recordedTaunts, {for (final l in tauntMenu.values) ...l});
    final files = Directory('assets/taunts')
        .listSync()
        .map((f) => f.uri.pathSegments.last)
        .where((name) => name.endsWith('.mp3'));
    expect(files.toSet(), {for (final t in recordedTaunts) '${t.name}.mp3'});
  });

  test('Sprüche fallen einander nicht ins Wort', () async {
    final heard = <Taunt>[];
    final ends = <Completer<void>>[];
    final voice = TauntVoice((t) {
      heard.add(t);
      ends.add(Completer());
      return ends.last.future;
    });
    unawaited(voice.say(Taunt.oma));
    unawaited(voice.say(Taunt.klappe));
    unawaited(voice.say(Taunt.kaffee)); // Ohne Aufnahme.
    unawaited(voice.say(Taunt.rache));
    expect(heard, [Taunt.oma]);
    // Auch nach einem Fehler geht es weiter.
    ends.last.completeError('kaputt');
    await pumpEventQueue();
    expect(heard, [Taunt.oma, Taunt.rache]);
    ends.last.complete();
    await pumpEventQueue();
    unawaited(voice.say(Taunt.profi));
    expect(heard.last, Taunt.profi);
  });

  testWidgets('die Aufnahmen werden auf dem Gerät abgespielt', (tester) async {
    final played = _fakeDevice();
    await tester.runAsync(() async {
      final voice = TauntVoice.recorded();
      final done = voice.say(Taunt.angst);
      unawaited(voice.say(Taunt.respekt));
      await done;
    });
    expect(played, ['angst.mp3', 'respekt.mp3']);
  });

  testWidgets('eine hängende Aufnahme macht die Stimme nicht stumm', (
    tester,
  ) async {
    final heard = <Taunt>[];
    final voice = TauntVoice((t) {
      heard.add(t);
      return t == Taunt.oma ? Completer<void>().future : Future.value();
    });
    unawaited(voice.say(Taunt.oma));
    unawaited(voice.say(Taunt.rache));
    await tester.pump(TauntVoice.patience);
    expect(heard, [Taunt.oma, Taunt.rache]);
    unawaited(voice.say(Taunt.profi));
    expect(heard.last, Taunt.profi);
  });

  testWidgets('jeder neue Spruch am Tisch wird einmal gesprochen', (
    tester,
  ) async {
    final heard = _listen();
    final game = await _open(tester, await testSettings());
    heard.clear();
    for (final (seat, taunt) in const [
      (1, Taunt.oma),
      (0, Taunt.klappe),
      (1, Taunt.oma),
    ]) {
      game.taunts.say(seat, taunt);
      await tester.pump();
    }
    expect(heard, [Taunt.oma, Taunt.klappe, Taunt.oma]);
    await tester.pumpWidget(const SizedBox());
  });

  for (final off in ['taunts', 'tauntVoice']) {
    testWidgets('$off ausgeschaltet: nichts zu hören', (tester) async {
      final heard = _listen();
      final game = await _open(tester, await testSettings({off: false}));
      game.taunts.say(1, Taunt.oma);
      await tester.pump(const Duration(milliseconds: 500));
      expect(heard, isEmpty);
      expect(
        find.text(Taunt.oma.text),
        off == 'taunts' ? findsNothing : findsOneWidget,
      );
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('Ton lässt sich in den Einstellungen abschalten', (tester) async {
    tester.view.physicalSize = const Size(390, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final settings = await testSettings();
    await tester.pumpWidget(
      SettingsScope(
        settings: settings,
        child: MaterialApp(
          theme: komTheme(Cloth.petrol),
          home: const SettingsScreen(),
        ),
      ),
    );
    await tester.tap(find.text('Sprüche hören'));
    await tester.pumpAndSettle();
    expect((await AppSettings.load()).tauntVoice, isFalse);
    // Ohne Sprüche gibt es auch nichts zu hören.
    await tester.tap(find.text('Sprüche am Tisch'));
    await tester.pumpAndSettle();
    expect(find.text('Sprüche hören'), findsNothing);
  });
}
