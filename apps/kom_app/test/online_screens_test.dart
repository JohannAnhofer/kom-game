import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:kom_app/krone_controller.dart';
import 'package:kom_app/lan/lan_session.dart';
import 'package:kom_app/screens/lan_table_screen.dart';
import 'package:kom_app/screens/online_screen.dart';
import 'package:kom_app/app_settings.dart';
import 'package:kom_app/theme.dart';
import 'package:kom_games/kom_games.dart';
import 'package:krone_core/krone_core.dart'
    show KroneMatch, KroneRules, KroneSnapshot;
import 'package:material_ui/material_ui.dart';
import 'package:praesident_core/praesident_core.dart'
    show LobbyView, SeatInfo, SeatStatus;

import 'helpers.dart';

final _nowhere = Uri.parse('ws://127.0.0.1:9');

Future<void> _show(
  WidgetTester tester,
  Widget screen, {
  AppSettings? settings,
}) async {
  tester.view.physicalSize = const Size(320, 568);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    SettingsScope(
      settings: settings ?? await testSettings(),
      child: MaterialApp(theme: komTheme(Cloth.petrol), home: screen),
    ),
  );
  await tester.pump();
}

/// Baut den Bildschirm ab und lässt den Verbindungsversuch auslaufen.
Future<void> _close(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 15));
}

LanSession _joined(String code) => LanSession.joinOnline(
  name: 'Johny',
  token: 'johny',
  server: _nowhere,
  code: code,
  pace: () => 1,
  quickSelect: () => true,
);

/// Eine Partie, wie sie der Server an Platz 0 schickt.
KroneController _game() {
  final match = KroneMatch(
    players: 4,
    rules: KroneRules(packs: const [2]),
    random: Random(1),
  )..startNextRound();
  return KroneController(
    first: KroneSnapshot.of(match, const [
      SeatInfo('Johny', SeatStatus.present),
      SeatInfo('Anna', SeatStatus.away),
      SeatInfo('Franz', SeatStatus.bot),
      SeatInfo('Lisl', SeatStatus.bot),
    ], 0),
    send: (_) {},
  );
}

/// Meldet der Anzeige den neuen Stand, wie es sonst die Verbindung tut.
Future<void> _report(WidgetTester tester, LanSession session) async {
  // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
  session.notifyListeners();
  await tester.pump();
}

void main() {
  testWidgets('während der Partie steht der Code oben am Tisch', (
    tester,
  ) async {
    final session = _joined('K7H30');
    await _show(tester, LanTableScreen(session: session));
    session.game = _game();
    await _report(tester, session);
    expect(find.text('Tisch K7H30'), findsOneWidget);
    expect(find.text('offline'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 5));
    await tester.tap(find.byTooltip('Partie verlassen'));
    await tester.pumpAndSettle();
    expect(find.textContaining('wieder zurück an den Tisch'), findsOneWidget);
    await _close(tester);
  });

  testWidgets('nach einem Abbruch ohne Code zurück an den Tisch', (
    tester,
  ) async {
    final settings = await testSettings({'playerName': 'Johny'});
    await _show(
      tester,
      LanTableScreen(session: _joined('K7H30')),
      settings: settings,
    );
    // Solange der Tisch nicht geantwortet hat, ist nichts zu merken.
    expect(settings.tableToRejoin(_nowhere), isNull);
    await _close(tester);

    final session = _joined('K7H30');
    await _show(tester, LanTableScreen(session: session), settings: settings);
    session.game = _game();
    await _report(tester, session);
    await _close(tester);

    // Die App startet neu und kennt den Tisch noch, aber nur auf dem Server.
    final restarted = await AppSettings.load();
    expect(restarted.tableToRejoin(_nowhere), 'K7H30');
    expect(restarted.tableToRejoin(Uri.parse('ws://anderswo')), isNull);
    await _show(tester, OnlineScreen(server: _nowhere), settings: restarted);
    await tester.tap(find.text('Zurück an den Tisch K7H30'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    final again = tester
        .widget<LanTableScreen>(find.byType(LanTableScreen))
        .session;
    expect(again.code, 'K7H30');
    expect(again.token, restarted.deviceToken);

    // Gibt es den Tisch nicht mehr, verschwindet auch das Angebot.
    again.problem = LanProblem.unknownTable;
    await _report(tester, again);
    await tester.tap(find.text('Zurück'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Zurück an den Tisch'), findsNothing);
    expect((await AppSettings.load()).tableToRejoin(_nowhere), isNull);
    expect(tester.takeException(), isNull);
    await _close(tester);
  });

  testWidgets('Name und Code werden geprüft', (tester) async {
    await _show(tester, OnlineScreen(server: _nowhere));
    await tester.tap(find.text('Tisch eröffnen').last);
    await tester.pump();
    expect(find.text('Gib zuerst deinen Namen ein'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'Ben');
    await tester.enterText(find.byType(TextField).last, '07H3');
    await tester.ensureVisible(find.text('Mit Code beitreten'));
    await tester.pump();
    await tester.tap(find.text('Mit Code beitreten'));
    await tester.pump();
    expect(find.textContaining('Der Code hat 5 Zeichen'), findsOneWidget);

    await tester.enterText(find.byType(TextField).last, 'k7h3o');
    await tester.tap(find.text('Mit Code beitreten'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Verbinde mit dem Tisch'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _close(tester);
  });

  testWidgets('im Warteraum sehen alle den Code, nur einer startet', (
    tester,
  ) async {
    final session = LanSession.openOnline(
      name: 'Johny',
      token: 'johny',
      server: _nowhere,
      setup: TableSetup.whist(const WhistSetup()),
      pace: () => 1,
      quickSelect: () => true,
    );
    await _show(tester, LanTableScreen(session: session));
    session
      ..code = 'K7H30'
      ..lobby = const LobbyView(
        people: [
          SeatInfo('Anna', SeatStatus.present),
          SeatInfo('Johny', SeatStatus.present),
        ],
        you: 1,
        size: 4,
        game: 'whist',
        rules: {'target': 5},
        partner: 1,
        minSize: 4,
        maxSize: 4,
        hasPartners: true,
        code: 'K7H30',
      );
    // Der Anzeige den neuen Stand melden, wie es sonst die Verbindung tut.
    // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
    session.notifyListeners();
    await tester.pump();
    expect(find.text('K7H30'), findsOneWidget);
    expect(find.textContaining('Warte, bis Anna'), findsOneWidget);
    expect(find.text('Dein Partner'), findsNothing);

    session.leads = true;
    // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
    session.notifyListeners();
    await tester.pump();
    expect(find.text('Partie starten'), findsOneWidget);
    expect(find.text('Dein Partner'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _close(tester);
  });
}
