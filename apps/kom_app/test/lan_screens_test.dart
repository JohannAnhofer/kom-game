import 'package:flutter_test/flutter_test.dart';
import 'package:kom_app/app_settings.dart';
import 'package:kom_app/game_setup.dart';
import 'package:kom_app/lan/lan_session.dart';
import 'package:kom_app/main.dart';
import 'package:kom_app/screens/browser_guest_screen.dart';
import 'package:kom_app/screens/lan_table_screen.dart';
import 'package:kom_app/theme.dart';
import 'package:kom_app/widgets/playing_card.dart';
import 'package:kom_app/widgets/qr_view.dart';
import 'package:material_ui/material_ui.dart';
import 'package:praesident_core/praesident_core.dart' as core;

import 'helpers.dart';

void _setSize(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

/// Setzt einen Gast an den Tisch, der nichts tut.
void _seat(LanSession session, String name) {
  final (hostEnd, guestEnd) = core.localLinks();
  session.host!.connect(hostEnd);
  guestEnd.messages.listen((_) {});
  guestEnd.send(core.HelloMessage(name: name, token: name).toJson());
}

Future<LanSession> _openTable(WidgetTester tester, {int players = 4}) async {
  final session = LanSession.host(
    name: 'Johny',
    token: 'gastgeber',
    setup: GameSetup(
      players: players,
      settings: core.RuleSettings(
        packs: core.RuleSettings.suggestedPacks(players),
      ),
    ),
    pace: () => 1,
    quickSelect: () => true,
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
  await tester.pump();
  return session;
}

/// Baut den Bildschirm ab, damit keine Zeitgeber übrig bleiben.
Future<void> _close(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  for (final size in const [Size(320, 568), Size(390, 844), Size(844, 390)]) {
    for (final players in [3, 8]) {
      testWidgets('$size, $players Plätze: Warteraum und Tisch', (
        tester,
      ) async {
        _setSize(tester, size);
        final session = await _openTable(tester, players: players);
        expect(find.text('Warte auf Mitspieler'), findsOneWidget);
        expect(find.byType(QrView), findsNothing);
        session
          ..code = '07H3'
          ..browserUrl = 'http://192.168.100.123:47155'
          ..noNetwork = false;
        _seat(session, 'Maximiliane W');
        _seat(session, 'Wwwwwwwwwwww');
        await tester.pump();
        await tester.pump();
        expect(find.byType(QrView), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.tap(find.text('Partie starten'));
        for (var i = 0; i < 12; i++) {
          await tester.pump(const Duration(milliseconds: 500));
        }
        expect(find.byType(PlayingCard), findsWidgets);
        expect(find.text('Legen'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.tap(find.byTooltip('Punktestand'));
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        expect(find.text('Wwwwwwwwwwww'), findsWidgets);
        expect(tester.takeException(), isNull);
        await _close(tester);
      });
    }
  }

  testWidgets('Name wird verlangt und gemerkt, Code wird geprüft', (
    tester,
  ) async {
    _setSize(tester, const Size(390, 844));
    await tester.pumpWidget(KomApp(settings: await testSettings()));
    final button = find.text('Gemeinsam im WLAN');
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    await tester.tap(button);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    await tester.tap(find.text('Tisch eröffnen').last);
    await tester.pump();
    expect(find.text('Gib zuerst deinen Namen ein'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, '  Johny ');
    await tester.enterText(find.byType(TextField).last, 'xx');
    await tester.ensureVisible(find.text('Mit Code beitreten'));
    await tester.pump();
    await tester.tap(find.text('Mit Code beitreten'));
    await tester.pump();
    expect(find.textContaining('Der Code hat 4 oder 7'), findsOneWidget);

    await tester.ensureVisible(find.text('Tisch eröffnen').last);
    await tester.pump();
    await tester.tap(find.text('Tisch eröffnen').last);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Tisch von Johny'), findsOneWidget);
    final reloaded = await AppSettings.load();
    expect(reloaded.playerName, 'Johny');
    expect(reloaded.deviceToken, hasLength(32));
    await _close(tester);
  });

  testWidgets('Startseite für Mitspieler ohne App', (tester) async {
    _setSize(tester, const Size(320, 568));
    await tester.pumpWidget(
      SettingsScope(
        settings: await testSettings(),
        child: MaterialApp(
          theme: komTheme(Cloth.petrol),
          home: BrowserGuestScreen(host: Uri.parse('http://127.0.0.1:9')),
        ),
      ),
    );
    await tester.tap(find.text('An den Tisch setzen'));
    await tester.pump();
    expect(find.text('Gib zuerst deinen Namen ein'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Ben');
    await tester.tap(find.text('An den Tisch setzen'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Verbinde mit dem Tisch'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _close(tester);
    // Der Verbindungsversuch gibt erst nach seiner Wartezeit auf.
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('der Gastgeber wird vor dem Schließen gefragt', (tester) async {
    _setSize(tester, const Size(390, 844));
    final session = await _openTable(tester);
    _seat(session, 'Anna');
    await tester.pump();
    await tester.pump();
    await tester.tap(find.text('Partie starten'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.byTooltip('Partie verlassen'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Tisch schließen?'), findsOneWidget);
    await _close(tester);
  });
}
