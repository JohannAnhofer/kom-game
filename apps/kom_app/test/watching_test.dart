import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kom_app/app_settings.dart';
import 'package:kom_app/card_table_controller.dart';
import 'package:kom_app/lan/lan_session.dart';
import 'package:kom_app/main.dart';
import 'package:kom_app/screens/lan_table_screen.dart';
import 'package:kom_app/screens/settings_screen.dart';
import 'package:kom_app/screens/television_screen.dart';
import 'package:kom_app/television.dart';
import 'package:kom_app/theme.dart';
import 'package:kom_app/widgets/hand_view.dart';
import 'package:kom_app/widgets/qr_view.dart';
import 'package:kom_app/widgets/remote_focus.dart';
import 'package:kom_app/widgets/screen_scale.dart';
import 'package:kom_app/widgets/seat_view.dart';
import 'package:kom_games/kom_games.dart';
import 'package:krone_core/krone_core.dart' show KroneRules;
import 'package:material_ui/material_ui.dart';
import 'package:praesident_core/praesident_core.dart' as core;
import 'package:whist_core/whist_core.dart' show SoloRules, WhistRules;

import 'helpers.dart';

/// `--dart-define=KOM_SHOTS=<Ordner>` legt dort Bilder ab.
const _shots = String.fromEnvironment('KOM_SHOTS');

const _tv = Size(1920, 1080);

final _setups = <String, TableSetup>{
  'praesident': TableSetup.praesident(
    const GameSetup(players: 6, settings: core.RuleSettings(rounds: 2)),
  ),
  'whist': TableSetup.whist(const WhistSetup(rules: WhistRules(target: 5))),
  'duel': TableSetup.whist(
    const WhistSetup(variant: WhistVariant.duel, rules: WhistRules(target: 5)),
  ),
  'knockout': TableSetup.whist(
    const WhistSetup(variant: WhistVariant.knockout, knockoutPlayers: 7),
  ),
  'solo': TableSetup.whist(
    const WhistSetup(
      variant: WhistVariant.solo,
      soloRules: SoloRules(rounds: 4),
    ),
  ),
  'schnapsen2': TableSetup.schnapsen(const SchnapsenSetup()),
  'schnapsen3': TableSetup.schnapsen(const SchnapsenSetup(players: 3)),
  'schnapsen4': TableSetup.schnapsen(const SchnapsenSetup(players: 4)),
  'krone': TableSetup.krone(
    KroneSetup(
      players: 5,
      rules: KroneRules(rounds: KroneRules.lengths.first, packs: {1, 4, 7}),
    ),
  ),
};

void _setSize(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void _onTelevision(WidgetTester tester) {
  debugIsTelevision = true;
  addTearDown(() => debugIsTelevision = null);
  _setSize(tester, _tv);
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

core.TableLink _seat(LanSession session, String name) {
  final (hostEnd, guestEnd) = core.localLinks();
  session.host!.connect(hostEnd);
  guestEnd.messages.listen((_) {});
  guestEnd.send(core.HelloMessage(name: name, token: name).toJson());
  return guestEnd;
}

Future<LanSession> _openTable(WidgetTester tester, TableSetup setup) async {
  final session = LanSession.host(
    name: 'Apple TV',
    token: 'fernseher',
    size: setup.size,
    tableGame: setup.game,
    pace: () => 1,
    quickSelect: () => true,
    watching: true,
  );
  await tester.pumpWidget(
    SettingsScope(
      settings: await testSettings(),
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: komTheme(Cloth.petrol, television: isTelevision),
        builder: (_, child) => ScreenScale(
          television: isTelevision,
          child: RemoteFocus(child: child!),
        ),
        home: LanTableScreen(session: session),
      ),
    ),
  );
  await tester.pump();
  return session;
}

/// Baut den Bildschirm ab, damit keine Zeitgeber übrig bleiben.
Future<void> _close(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

/// Der Fernseher spricht über alle, nie jemanden an.
void _expectNeutral(WidgetTester tester, String when) {
  final personal = RegExp(
    r'\b([Dd]u|[Dd]ir|[Dd]ich|[Dd]ein\w*|[Ii]hr|[Ee]uch|[Gg]egner|Partner)\b',
  );
  for (final text in tester.widgetList<Text>(find.byType(Text))) {
    final words = text.data ?? text.textSpan?.toPlainText() ?? '';
    // Sprüche gelten den Mitspielern, die dürfen so reden.
    if (core.Taunt.values.any((t) => t.text == words)) continue;
    expect(personal.hasMatch(words), isFalse, reason: '$when: „$words“');
  }
}

void main() {
  for (final MapEntry(key: name, value: setup) in _setups.entries) {
    for (final size in const [_tv, Size(820, 1180)]) {
      testWidgets('$name, $size: Eine Partie zum Zuschauen', (tester) async {
        if (size == _tv) {
          _onTelevision(tester);
        } else {
          _setSize(tester, size);
        }
        final tv = size == _tv ? 'tv' : 'ipad';
        final session = await _openTable(tester, setup);
        expect(find.text('Warte auf Mitspieler'), findsOneWidget);
        session
          ..code = '07H3'
          ..browserUrl = 'http://192.168.100.123:47155'
          ..noNetwork = false;
        final guests = [
          for (var i = 0; i < setup.size; i++)
            _seat(
              session,
              [
                'Johny',
                'Maximiliane W',
                'Karin',
                'Wwwwwwwwwwww',
                'Ben',
                'Lea',
                'Tom',
                'Ida',
              ][i],
            ),
        ];
        await tester.pump();
        await tester.pump();
        expect(find.byType(QrView), findsOneWidget);
        expect(tester.takeException(), isNull);
        await _shot(tester, '$tv-$name-0-warteraum');

        if (isTelevision) expect(_chosen(), 'Partie starten');
        await tester.ensureVisible(find.text('Partie starten'));
        await tester.tap(find.text('Partie starten'));
        await tester.pump();
        await tester.pump();
        // Die KI spielt für alle zu Ende.
        for (final guest in guests) {
          guest.send(const core.LeaveMessage().toJson());
        }
        var rounds = 0;
        for (var i = 0; i < 12000; i++) {
          // „Schwer“ und die Ansagen beim Schnapsen rechnen auf der echten Uhr.
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 3)),
          );
          await tester.pump(const Duration(milliseconds: 200));
          expect(tester.takeException(), isNull);
          final game = session.game;
          if (game == null) continue;
          expect(find.byType(HandView), findsNothing);
          expect(find.byType(SeatView), findsNWidgets(game.playerCount));
          _expectNeutral(tester, 'Zug $i');
          if (rounds == 0 && i == 60 || i == 90) {
            await _shot(tester, '$tv-$name-1-tisch-$i');
          }
          if (game.stage == TableStage.matchOver) break;
          if (game.stage == TableStage.roundOver) {
            if (rounds++ == 0) {
              await tester.pump(const Duration(seconds: 1));
              // Die Taste ist schon gewählt, OK auf der Fernbedienung genügt.
              await tester.pump(const Duration(seconds: 1));
              if (isTelevision) expect(_chosen(), contains('Nächste'));
              await _shot(tester, '$tv-$name-2-runde');
            }
            if (rounds > 1) break;
            await tester.tap(
              find.textContaining(RegExp('Nächste (Runde|Partie)')),
            );
          }
        }
        // Eine kurze Partie kann schon mit der ersten Runde vorbei sein.
        final over = session.game!.stage == TableStage.matchOver;
        expect(rounds > 0 || over, isTrue);
        if (over) {
          await tester.pump(const Duration(seconds: 1));
          await _shot(tester, '$tv-$name-3-ende');
          expect(find.text('Noch eine Partie'), findsOneWidget);
        }
        await _close(tester);
      });
    }
  }

  testWidgets('Fernseher: alles geht mit der Fernbedienung', (tester) async {
    _onTelevision(tester);
    await tester.pumpWidget(
      KomApp(settings: await testSettings({'game': 'whist'})),
    );
    await tester.pumpAndSettle();
    expect(find.byType(TelevisionScreen), findsOneWidget);
    await _shot(tester, 'tv-start');

    Future<void> press(LogicalKeyboardKey key) async {
      await tester.sendKeyEvent(key);
      await tester.pumpAndSettle();
    }

    expect(_chosen(), 'Tisch eröffnen');
    // Von dort kommt man zu jeder Einstellung der Partie.
    await press(LogicalKeyboardKey.arrowRight);
    for (var i = 0; i < 8 && _chosen() != 'Präsident'; i++) {
      await press(LogicalKeyboardKey.arrowUp);
    }
    await press(LogicalKeyboardKey.arrowDown);
    expect(_chosen(), 'Schnapsen');
    await press(LogicalKeyboardKey.enter);
    expect(_chosen(), 'Schnapsen');
    expect(find.text('Variante'), findsNothing);
    await _shot(tester, 'tv-start-gewaehlt');
    await press(LogicalKeyboardKey.arrowUp);
    await press(LogicalKeyboardKey.enter);
    for (var i = 0; i < 4; i++) {
      await press(LogicalKeyboardKey.arrowDown);
    }
    await press(LogicalKeyboardKey.enter);
    await press(LogicalKeyboardKey.arrowDown);
    await _shot(tester, 'tv-start-regeln');

    for (var i = 0; i < 9 && _chosen() != 'Einstellungen'; i++) {
      await press(LogicalKeyboardKey.arrowLeft);
      if (_chosen() != 'Einstellungen') {
        await press(LogicalKeyboardKey.arrowDown);
      }
    }
    await press(LogicalKeyboardKey.enter);
    expect(find.byType(SettingsScreen), findsOneWidget);
    await press(LogicalKeyboardKey.arrowDown);
    await _shot(tester, 'tv-einstellungen');
    expect(find.text('Vibration'), findsNothing);
  });
}

/// Beschriftung der Taste, die die Fernbedienung gerade trifft.
String? _chosen() {
  final context = FocusManager.instance.primaryFocus?.context;
  final button =
      context?.findAncestorWidgetOfExactType<FilledButton>() ??
      context?.findAncestorWidgetOfExactType<OutlinedButton>() ??
      context?.findAncestorWidgetOfExactType<TextButton>();
  if (button == null) return null;
  final texts = find.descendant(
    of: find.byWidget(button),
    matching: find.byType(Text),
  );
  return (texts.evaluate().firstOrNull?.widget as Text?)?.data;
}
