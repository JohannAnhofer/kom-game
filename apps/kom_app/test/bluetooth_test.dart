import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kom_app/app_settings.dart';
import 'package:kom_app/bluetooth/bluetooth.dart';
import 'package:kom_app/bluetooth/bluetooth_link.dart';
import 'package:kom_app/praesident_controller.dart';
import 'package:kom_app/lan/lan_session.dart';
import 'package:kom_app/lan/table_player.dart';
import 'package:kom_app/main.dart';
import 'package:kom_app/screens/bluetooth_screen.dart';
import 'package:kom_app/card_table_controller.dart';
import 'package:kom_app/theme.dart';
import 'package:kom_games/kom_games.dart';
import 'package:material_ui/material_ui.dart' hide Card;
import 'package:praesident_core/praesident_core.dart' as core;

import 'helpers.dart';

/// Spielt die Rolle von `BluetoothTable.swift` für mehrere Geräte in einem
/// Raum.
class _Air {
  final devices = <_Device>[];
  int _names = 0;

  _Device device() {
    final device = _Device(this, 'kom/bluetooth/test${_names++}');
    devices.add(device);
    addTearDown(device.remove);
    return device;
  }
}

class _Device {
  _Device(this._air, String channel) : _channel = MethodChannel(channel) {
    _messenger.setMockMethodCallHandler(_channel, _onCall);
    bluetooth = Bluetooth(channel: channel);
  }

  static TestDefaultBinaryMessenger get _messenger =>
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  final _Air _air;
  final MethodChannel _channel;
  late final Bluetooth bluetooth;

  /// Verschiedene Stückelung der Bytes, wie auf einer echten Strecke.
  final _random = Random(7);

  String access = 'ready';
  Map<String, Object?>? table;
  bool searching = false;
  final Map<int, (_Device, int)> _ends = {};
  int _last = 0;
  int sent = 0;

  void remove() => _messenger.setMockMethodCallHandler(_channel, null);

  Future<void> _report(String method, Map<String, Object?> arguments) =>
      _messenger.handlePlatformMessage(
        _channel.name,
        _channel.codec.encodeMethodCall(MethodCall(method, arguments)),
        (_) {},
      );

  Future<void> reportAccess(String value) {
    access = value;
    return _report('access', {'access': value});
  }

  Future<void> reportTables() => _report('tables', {
    'tables': [for (final d in _air.devices) ?d.table],
  });

  Future<Object?> _onCall(MethodCall call) async {
    final arguments = (call.arguments as Map?)?.cast<String, Object?>() ?? {};
    switch (call.method) {
      case 'open':
        if (access != 'ready') throw PlatformException(code: 'unavailable');
        table = arguments;
        for (final d in _air.devices.where((d) => d.searching)) {
          unawaited(d.reportTables());
        }
      case 'close':
        table = null;
      case 'search':
        searching = true;
        unawaited(reportAccess(access).then((_) => reportTables()));
      case 'stopSearch':
        searching = false;
      case 'join':
        final host = _air.devices
            .where((d) => d.table?['id'] == arguments['id'])
            .firstOrNull;
        if (host == null) throw PlatformException(code: 'unreachable');
        final here = ++_last;
        final there = ++host._last;
        _ends[here] = (host, there);
        host._ends[there] = (this, here);
        await host._report('link', {'link': there, 'incoming': true});
        await _report('link', {'link': here, 'incoming': false});
        return here;
      case 'send':
        final (other, end) = _ends[arguments['link']] ?? (null, 0);
        final data = arguments['data']! as Uint8List;
        sent += data.length;
        for (var at = 0; at < data.length && other != null;) {
          final to = min(data.length, at + 1 + _random.nextInt(900));
          final part = data.sublist(at, to);
          unawaited(other._report('data', {'link': end, 'data': part}));
          at = to;
        }
      case 'hangUp':
        _drop(arguments['link']! as int);
    }
    return null;
  }

  void _drop(int link) {
    final end = _ends.remove(link);
    if (end == null) return;
    final (other, there) = end;
    unawaited(_report('gone', {'link': link}));
    other._drop(there);
  }

  /// Außer Reichweite: Alle Leitungen reißen ab.
  void cut() => _ends.keys.toList().forEach(_drop);
}

LanSession _open(_Device device) {
  final session = LanSession.host(
    TablePlayer(
      name: 'Johny',
      token: 'gastgeber',
      pace: () => 0,
      quickSelect: () => false,
    ),
    size: 4,
    tableGame: const PraesidentSetup(settings: core.RuleSettings(rounds: 1))
        .tableGame(),
    hostPace: 0,
    bluetooth: device.bluetooth,
  );
  addTearDown(session.dispose);
  return session;
}

LanSession _join(_Device device, _Device host, String name, {int wait = 1500}) {
  final session = LanSession.joinBluetooth(
    TablePlayer(
      name: name,
      token: 'token-$name',
      pace: () => 0,
      quickSelect: () => false,
    ),
    tableId: host.bluetooth.ownId,
    bluetooth: device.bluetooth,
    joinTimeout: Duration(milliseconds: wait),
  );
  addTearDown(session.dispose);
  return session;
}

Future<void> _until(bool Function() condition, String what) async {
  final time = Stopwatch()..start();
  while (!condition()) {
    if (time.elapsed > const Duration(seconds: 15)) fail('Warte auf: $what');
    await Future<void>.delayed(const Duration(milliseconds: 2));
  }
}

/// Zwei Leitungen, deren Bytes ein Test selbst weiterreicht.
class _Wire {
  _Wire({Duration heartbeat = const Duration(seconds: 5)}) {
    a = BluetoothLink(
      write: toB.add,
      hangUp: () => hungUp = true,
      heartbeat: heartbeat,
    );
    b = BluetoothLink(write: (_) {}, hangUp: () => hungUpB = true);
    addTearDown(a.close);
    addTearDown(b.close);
  }

  late final BluetoothLink a;
  late final BluetoothLink b;
  final toB = <Uint8List>[];
  bool hungUp = false;
  bool hungUpB = false;
}

/// Bedient einen Platz am Tisch wie ein Mensch, der auf die Tasten tippt.
void _autoPlay(LanSession session) {
  final game = session.game;
  if (game is! PraesidentController) return;
  void select(Iterable<core.Card> cards) {
    game.selected.toList().forEach(game.toggle);
    cards.forEach(game.toggle);
  }

  switch (game.stage) {
    case TableStage.yourTurn:
      final plays = game.legalPlays;
      if (plays.isEmpty) {
        game.pass();
      } else {
        select(plays.first.cards);
        game.playSelected();
      }
    case TableStage.returnCards:
      select(core.MediumBot().chooseReturnCards(game.hand, game.returnCount));
      game.returnSelected();
    case TableStage.exchangeResult:
      game.confirmExchange();
    default:
      break;
  }
}

void main() {
  group('Leitung', () {
    test('Nachrichten kommen heil an, egal wie sie zerteilt sind', () async {
      final sent = [
        for (var i = 0; i < 40; i++)
          {'nr': i, 'text': 'Ass, König, Dame äöü 🂡 ' * (i * 7 % 50)},
      ];
      for (final size in [1, 3, 5, 512, 1 << 20]) {
        final wire = _Wire();
        final got = <Map<String, Object?>>[];
        wire.b.messages.listen(got.add);
        sent.forEach(wire.a.send);
        final all = [for (final part in wire.toB) ...part];
        for (var at = 0; at < all.length; at += size) {
          wire.b.received(
            Uint8List.fromList(all.sublist(at, min(all.length, at + size))),
          );
        }
        await pumpEventQueue();
        expect(jsonEncode(got), jsonEncode(sent), reason: '$size');
      }
    });

    test('ähnliche Nachrichten hintereinander kosten kaum etwas', () {
      final wire = _Wire();
      final random = Random(1);
      final state = [for (var i = 0; i < 400; i++) random.nextInt(1 << 30)];
      wire.a.send({'state': state});
      wire.a.send({'state': state, 'turn': 2});
      expect(wire.toB[1].length, lessThan(wire.toB[0].length ~/ 10));
    });

    test('Unsinn und zu Langes trennen die Verbindung', () async {
      final tooLong = _Wire();
      tooLong.b.received(Uint8List.fromList([255, 255, 255, 255, 1]));
      expect(tooLong.hungUpB, isTrue);

      final garbage = _Wire();
      garbage.b.received(Uint8List.fromList([0, 0, 0, 3, 255, 255, 255]));
      expect(garbage.hungUpB, isTrue);

      // Gepackt klein, ausgepackt riesig.
      final bomb = _Wire();
      bomb.a.send({'x': 'a' * (1 << 20)});
      expect(bomb.toB.single.length, lessThan(4096));
      bomb.toB.forEach(bomb.b.received);
      expect(bomb.hungUpB, isTrue);
    });

    test('ohne Lebenszeichen gilt die andere Seite als weg', () async {
      const beat = Duration(milliseconds: 40);
      final wire = _Wire(heartbeat: beat);
      final done = expectLater(wire.a.messages, emitsDone);
      // Leere Nachrichten halten sie am Leben.
      for (var i = 0; i < 8; i++) {
        await Future<void>.delayed(beat);
        wire.a.received(Uint8List(4));
      }
      expect(wire.hungUp, isFalse);
      expect(wire.toB, isNotEmpty);
      await Future<void>.delayed(beat * 6);
      expect(wire.hungUp, isTrue);
      await done;
    });
  });

  group('Tisch', () {
    test('drei Geräte spielen eine Partie', () async {
      final air = _Air();
      final (johny, anna, ben) = (air.device(), air.device(), air.device());
      final host = _open(johny);
      final guests = [_join(anna, johny, 'Anna'), _join(ben, johny, 'Ben')];
      await _until(() => host.lobby?.people.length == 3, 'alle am Tisch');
      expect(host.route, TableRoute.bluetooth);
      expect(host.code, isNull);
      expect(host.serverPort, isNull);
      host.host!.start();
      await _until(
        () => [host, ...guests].every((s) => s.game != null),
        'Partie auf allen Geräten',
      );
      // Für alle legt der erlaubte Zug, der zuerst kommt.
      final timer = Timer.periodic(const Duration(milliseconds: 1), (_) {
        for (final s in [host, ...guests]) {
          _autoPlay(s);
        }
      });
      addTearDown(timer.cancel);
      await _until(
        () => guests.every((s) => s.game!.stage == TableStage.matchOver),
        'Ende der Partie',
      );
      // Gepackt bleibt eine ganze Runde klein.
      expect(johny.sent, lessThan(40000));
    });

    test('nach einem Abriss geht es am selben Platz weiter', () async {
      final air = _Air();
      final (johny, anna) = (air.device(), air.device());
      final host = _open(johny);
      final guest = _join(anna, johny, 'Anna');
      await _until(() => host.lobby?.people.length == 2, 'Anna');
      host.host!.start();
      await _until(() => guest.game != null, 'Partie');
      final seat = guest.game!.nameOf(0);
      final table = johny.table;
      johny
        ..table = null
        ..cut();
      await _until(() => guest.reconnecting, 'Abriss');
      expect(host.game, isNotNull);
      johny.table = table;
      await _until(() => !guest.reconnecting, 'wieder da');
      expect(guest.problem, isNull);
      expect(guest.game!.nameOf(0), seat);
    });

    test('schließt der Gastgeber, erfahren es alle', () async {
      final air = _Air();
      final (johny, anna) = (air.device(), air.device());
      final host = LanSession.host(
        TablePlayer(
          name: 'Johny',
          token: 'gastgeber',
          pace: () => 0,
          quickSelect: () => false,
        ),
        size: 4,
        tableGame: const PraesidentSetup().tableGame(),
        bluetooth: johny.bluetooth,
      );
      final guest = _join(anna, johny, 'Anna');
      await _until(() => guest.lobby?.people.length == 2, 'Anna');
      host.dispose();
      await _until(() => guest.problem != null, 'Ende');
      expect(guest.problem, LanProblem.closed);
      expect(johny.table, isNull);
    });

    test(
      'ein neuer Tisch bleibt offen, wenn der alte erst danach zugeht',
      () async {
        final device = _Air().device();
        void first(core.TableLink _) {}
        void second(core.TableLink _) {}
        await device.bluetooth.open('Johny', first);
        await device.bluetooth.open('Johny', second);
        device.bluetooth.close(first);
        await pumpEventQueue();
        expect(device.table, isNotNull);
        device.bluetooth.close(second);
        await pumpEventQueue();
        expect(device.table, isNull);
      },
    );

    test('ohne Tisch und ohne Bluetooth gibt es eine klare Absage', () async {
      final air = _Air();
      final (johny, anna) = (air.device(), air.device());
      final guest = _join(anna, johny, 'Anna', wait: 100);
      await _until(() => guest.problem != null, 'Absage');
      expect(guest.problem, LanProblem.unreachable);
      johny.access = 'off';
      final host = _open(johny);
      await _until(() => host.problem != null, 'Absage');
      expect(host.problem, LanProblem.portBusy);
    });

    test('geht Bluetooth beim Gastgeber kurz aus, bleibt der Tisch', () async {
      final johny = _Air().device();
      final host = _open(johny);
      await pumpEventQueue();
      johny.access = 'off';
      await host.resumed();
      expect(host.problem, isNull);
    });
  });

  group('Bildschirm', () {
    Future<void> show(WidgetTester tester, _Device device, Size size) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        SettingsScope(
          settings: await testSettings(),
          child: MaterialApp(
            theme: komTheme(Cloth.petrol),
            home: BluetoothScreen(bluetooth: device.bluetooth),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
    }

    // Auch das Namensfeld lässt sich verschieben, gemeint ist die Seite.
    Future<void> scrollTo(WidgetTester tester, Finder what, double by) =>
        tester.scrollUntilVisible(
          what,
          by,
          scrollable: find.byType(Scrollable).first,
        );

    for (final size in const [Size(320, 568), Size(844, 390)]) {
      testWidgets('$size: suchen, finden, beitreten', (tester) async {
        final air = _Air();
        final (johny, anna) = (air.device(), air.device());
        await show(tester, anna, size);
        expect(anna.searching, isTrue);
        await scrollTo(tester, find.text('Suche Tische in deiner Nähe'), 80);
        expect(tester.takeException(), isNull);

        final links = <core.TableLink>[];
        await johny.bluetooth.open('Maximiliane', links.add);
        await tester.pump();
        await scrollTo(tester, find.text('Tisch von Maximiliane'), 80);
        await tester.ensureVisible(find.text('Tisch von Maximiliane'));
        await tester.pump();
        await tester.tap(find.text('Tisch von Maximiliane'));
        await tester.pump();
        expect(links, isEmpty);

        await scrollTo(tester, find.byType(TextField), -80);
        expect(find.text('Gib zuerst deinen Namen ein'), findsOneWidget);
        await tester.enterText(find.byType(TextField), 'Anna');
        await tester.pumpAndSettle();
        await scrollTo(tester, find.text('Tisch von Maximiliane'), 80);
        await tester.ensureVisible(find.text('Tisch von Maximiliane'));
        await tester.pump();
        await tester.tap(find.text('Tisch von Maximiliane'));
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        expect(links, hasLength(1));
        expect(anna.searching, isFalse);
        expect(find.text('Verbinde mit dem Tisch'), findsOneWidget);
        expect(find.text('Gemeinsam über Bluetooth'), findsOneWidget);

        await tester.pumpWidget(const SizedBox());
        links.single.close();
        await tester.pump(const Duration(seconds: 1));
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('Tisch eröffnen zeigt, wie die anderen dazukommen', (
      tester,
    ) async {
      final johny = _Air().device();
      await show(tester, johny, const Size(390, 844));
      await tester.enterText(find.byType(TextField), 'Johny');
      await tester.tap(find.widgetWithText(FilledButton, 'Tisch eröffnen'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Tisch von Johny'), findsOneWidget);
      expect(find.textContaining('tippen deinen Tisch an'), findsOneWidget);
      expect(find.textContaining('WLAN'), findsNothing);
      expect(johny.table?['name'], 'Johny');
      expect(johny.searching, isFalse);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
      expect(johny.table, isNull);
    });

    testWidgets('sagt, wenn Bluetooth aus oder nicht erlaubt ist', (
      tester,
    ) async {
      final device = _Air().device()..access = 'off';
      await show(tester, device, const Size(320, 568));
      expect(
        find.textContaining('Bluetooth ist ausgeschaltet'),
        findsOneWidget,
      );
      expect(find.text('Tisch eröffnen'), findsNothing);
      await device.reportAccess('denied');
      await tester.pump();
      expect(find.textContaining('darf Bluetooth nicht'), findsOneWidget);
      await device.reportAccess('ready');
      await tester.pump();
      expect(find.text('Tisch eröffnen'), findsWidgets);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('die Taste gibt es nur auf iPhone und iPad', (tester) async {
      await tester.pumpWidget(KomApp(settings: await testSettings()));
      expect(find.text('Gemeinsam über Bluetooth'), findsNothing);
      await tester.pumpWidget(const SizedBox());
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      try {
        for (final size in const [Size(320, 568), Size(402, 874)]) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1;
          await tester.pumpWidget(KomApp(settings: await testSettings()));
          await tester.pump();
          expect(find.text('Gemeinsam über Bluetooth'), findsOneWidget);
          expect(tester.takeException(), isNull);
        }
      } finally {
        debugDefaultTargetPlatformOverride = null;
        tester.view.reset();
      }
    });
  });
}
