import 'dart:math';

import 'package:card_core/card_core.dart'
    show
        HelloMessage,
        HostMessage,
        SnapshotMessage,
        TableHost,
        localLinks,
        thinkNow;
import 'package:flutter_test/flutter_test.dart';
import 'package:kom_app/app_settings.dart';
import 'package:kom_app/praesident_controller.dart';
import 'package:kom_app/screens/local_table_screen.dart';
import 'package:kom_app/theme.dart';
import 'package:kom_app/widgets/praesident_table.dart';
import 'package:kom_games/kom_games.dart';
import 'package:material_ui/material_ui.dart';
import 'package:praesident_core/praesident_core.dart'
    show EasyBot, HardBot, MediumBot, PraesidentGame, PraesidentSnapshot;
import 'package:share_plus_platform_interface/share_plus_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Einstellungen im Speicher statt auf dem Gerät.
Future<AppSettings> testSettings([Map<String, Object> values = const {}]) {
  SharedPreferences.setMockInitialValues(values);
  return AppSettings.load();
}

/// Merkt sich, was geteilt wird, statt das Menü des Geräts zu öffnen.
class FakeShare extends SharePlatform {
  final List<ShareParams> shared = [];
  bool fails = false;

  @override
  Future<ShareResult> share(ShareParams params) async {
    if (fails) throw Exception('geht nicht');
    shared.add(params);
    return const ShareResult('', ShareResultStatus.success);
  }
}

/// Tippt auf [button] und wartet, bis das PDF fertig ist.
Future<void> tapShare(WidgetTester tester, String button) async {
  final finder = find.widgetWithText(OutlinedButton, button);
  await tester.tap(finder);
  await tester.pump();
  bool busy() => tester.widget<OutlinedButton>(finder).onPressed == null;
  expect(busy(), isTrue);
  for (var i = 0; i < 500 && busy(); i++) {
    // Bilder und Schriften lädt nur die echte Uhr.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump();
  }
  expect(busy(), isFalse);
}

/// Tippt auf den Pfeil oben links. `tester.pageBack` sucht ihn nach seinem
/// englischen Namen.
Future<void> goBack(WidgetTester tester) => tester.tap(find.byType(BackButton));

/// Eine Partie Präsident gegen die KI ohne Bildschirm, mit festen Karten. Die
/// Tischleitung geht beim Freigeben mit.
class LocalPraesident extends PraesidentController {
  LocalPraesident._(
    this._host, {
    required super.first,
    required super.send,
    required super.onNextRound,
    required super.onRoundEnd,
    required super.pace,
    required super.quickSelect,
  });

  final TableHost _host;

  /// Der letzte Stand von der Tischleitung.
  PraesidentSnapshot get table => received;

  static Future<LocalPraesident> open({
    PraesidentSetup setup = const PraesidentSetup(),
    SavedPraesident? resumeFrom,
    int seed = 5,
    double Function() pace = _noPause,
    bool quickSelect = true,
    void Function(SavedPraesident? saved)? onRoundSaved,
  }) async {
    final host = TableHost(
      size: setup.players,
      game: PraesidentGame(
        settings: setup.settings,
        createBot: setup.level.pick(EasyBot.new, MediumBot.new, HardBot.new),
        // Im Hintergrund käme die KI hier nie zu einem Ergebnis.
        think: thinkNow,
        resume: resumeFrom?.toMatch,
      ),
      pace: pace,
      random: Random(seed),
    );
    final (hostEnd, playerEnd) = localLinks();
    LocalPraesident? game;
    playerEnd.messages.listen((json) {
      final message = HostMessage.parse(json);
      if (message is! SnapshotMessage) return;
      if (game case final running?) {
        running.receive(message.body);
        return;
      }
      game = LocalPraesident._(
        host,
        first: PraesidentSnapshot.fromJson(message.body),
        send: (m) => playerEnd.send(m.toJson()),
        onNextRound: host.nextRound,
        onRoundEnd: (table) =>
            onRoundSaved?.call(setup.savedAfter(table as PraesidentSnapshot)),
        pace: pace,
        quickSelect: () => quickSelect,
      );
    });
    host.connect(hostEnd);
    playerEnd.send(const HelloMessage(name: 'Du', token: 'du').toJson());
    // Zeitgeber laufen hier erst mit dem nächsten Bild, Nachrichten sofort.
    while (host.peopleCount == 0) {
      await null;
    }
    host.start();
    while (game == null) {
      await null;
    }
    return game!;
  }

  static double _noPause() => 0;

  @override
  void dispose() {
    _host.close();
    super.dispose();
  }
}

/// Zeigt eine Partie Präsident gegen die KI, mit festen Karten.
Future<PraesidentController> showPraesident(
  WidgetTester tester, {
  required AppSettings settings,
  PraesidentSetup setup = const PraesidentSetup(),
  Size size = const Size(390, 844),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    SettingsScope(
      settings: settings,
      child: MaterialApp(
        theme: komTheme(Cloth.petrol),
        home: LocalTableScreen(setup: setup, random: Random(3)),
      ),
    ),
  );
  final table = find.byType(PraesidentTable);
  for (var i = 0; i < 20 && table.evaluate().isEmpty; i++) {
    await tester.pump();
  }
  return tester.widget<PraesidentTable>(table).game;
}
