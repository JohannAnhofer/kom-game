import 'package:flutter_test/flutter_test.dart';
import 'package:kom_app/lan/lan_session.dart';
import 'package:kom_app/screens/lan_table_screen.dart';
import 'package:kom_app/screens/online_screen.dart';
import 'package:kom_app/app_settings.dart';
import 'package:kom_app/theme.dart';
import 'package:kom_games/kom_games.dart';
import 'package:material_ui/material_ui.dart';
import 'package:praesident_core/praesident_core.dart'
    show LobbyView, SeatInfo, SeatStatus;

import 'helpers.dart';

final _nowhere = Uri.parse('ws://127.0.0.1:9');

Future<void> _show(WidgetTester tester, Widget screen) async {
  tester.view.physicalSize = const Size(320, 568);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    SettingsScope(
      settings: await testSettings(),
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

void main() {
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
