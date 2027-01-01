import 'package:flutter_test/flutter_test.dart';
import 'package:kom_app/app_settings.dart';
import 'package:kom_app/main.dart';
import 'package:kom_app/widgets/card_atlas.dart';
import 'package:kom_app/widgets/playing_card.dart';
import 'package:kom_games/kom_games.dart';
import 'package:krone_core/krone_core.dart' as core;
import 'package:material_ui/material_ui.dart';
import 'package:tarock_core/tarock_core.dart' show tarockCard;

import 'helpers.dart';

void _setSize(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<void> _tapText(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text));
  await tester.pumpAndSettle();
  await tester.tap(find.text(text));
  await tester.pumpAndSettle();
}

void main() {
  tearDown(() => core.language = core.Language.german);

  test(
    'ohne eigene Wahl gilt die Sprache des Geräts, sonst Englisch',
    () async {
      final device = TestWidgetsFlutterBinding.instance.platformDispatcher;
      final before = device.locales;
      addTearDown(() => device.localesTestValue = before);
      for (final (locales, expected) in const [
        ([Locale('de', 'AT')], core.Language.german),
        ([Locale('en', 'US'), Locale('de')], core.Language.english),
        ([Locale('hu'), Locale('de')], core.Language.german),
        ([Locale('hu')], core.Language.english),
      ]) {
        device.localesTestValue = locales;
        expect((await testSettings()).language, expected, reason: '$locales');
        expect(
          (await testSettings({'language': 'german'})).language,
          core.Language.german,
        );
        expect(
          (await testSettings({'language': 'english'})).language,
          core.Language.english,
        );
      }
    },
  );

  testWidgets('umschalten wirkt sofort überall und bleibt gespeichert', (
    tester,
  ) async {
    _setSize(tester, const Size(320, 568));
    await tester.pumpWidget(KomApp(settings: await testSettings()));
    await _tapText(tester, 'Einstellungen');
    await _tapText(tester, 'English');
    expect(find.text('Settings'), findsOneWidget);
    expect(find.text('Einstellungen'), findsNothing);
    expect(find.byTooltip('Back'), findsOneWidget);
    expect((await AppSettings.load()).language, core.Language.english);

    // Auch der Bildschirm darunter.
    await goBack(tester);
    await tester.pumpAndSettle();
    expect(find.text('New game'), findsOneWidget);
    expect(find.text('Neue Partie'), findsNothing);

    await _tapText(tester, 'Settings');
    await _tapText(tester, 'Deutsch');
    expect(find.byTooltip('Zurück'), findsOneWidget);
    await goBack(tester);
    await tester.pumpAndSettle();
    expect(find.text('Neue Partie'), findsOneWidget);
  });

  testWidgets('mitten in der Partie wechseln auch die Karten', (tester) async {
    _setSize(tester, const Size(390, 844));
    final settings = await testSettings();
    await tester.pumpWidget(KomApp(settings: settings));
    await _tapText(tester, 'Neue Partie');
    expect(find.text('Legen'), findsOneWidget);
    settings.language = core.Language.english;
    await tester.pump();
    expect(find.text('Legen'), findsNothing);
    expect(find.text('Play'), findsOneWidget);
    expect(cardName(_queen), 'Queen of Spades');
    expect(_queen.rank.label, 'Q');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });

  test('Tarockkarten haben in beiden Sprachen einen Namen', () {
    String names() => [
      for (final (suit, strength) in [
        (core.Suit.none, 1),
        (core.Suit.none, 14),
        (core.Suit.none, 22),
        (core.Suit.hearts, 6),
        (core.Suit.diamonds, 4),
      ])
        cardName(tarockCard(suit, strength)),
    ].join(', ');
    expect(names(), 'Pagat, Tarock XIV, Sküs, Herz Kavall, Karo 1');
    core.language = core.Language.english;
    expect(
      names(),
      'Pagat, Tarock XIV, Sküs, Cavalier of Hearts, 1 of Diamonds',
    );
  });

  test('vorgezeichnete Karten bekommen die neuen Buchstaben', () {
    addTearDown(() => CardAtlas.clear());
    final letters = <String>{};
    CardAtlas? prepare() {
      final deck = core.buildPacks(1);
      CardAtlas.prepare(
        deck: deck,
        pixelRatio: 1,
        aspect: cardAspect,
        draw: (_, _, card) => letters.add((card as core.Card).rank.label),
        enabled: true,
      );
      return CardAtlas.of(deck.first);
    }

    final german = prepare();
    expect(prepare(), same(german));
    expect(letters, containsAll(['B', 'D', 'K']));
    letters.clear();
    core.language = core.Language.english;
    expect(prepare(), isNot(same(german)));
    expect(letters, containsAll(['J', 'Q', 'K']));
    expect(letters, isNot(contains('B')));
  });

  test('jede Fähigkeit ist in beiden Sprachen erklärt', () {
    for (final ability in core.KroneAbility.values) {
      core.language = core.Language.german;
      final (label, text) = (ability.label, ability.text);
      core.language = core.Language.english;
      expect(ability.label, isNotEmpty);
      expect(ability.text, isNotEmpty, reason: label);
      expect(ability.text, isNot(text), reason: label);
    }
  });

  for (final size in const [Size(320, 568), Size(844, 390)]) {
    for (final game in GameKind.values) {
      testWidgets('$size, ${game.name}: auf Englisch ohne Layoutfehler', (
        tester,
      ) async {
        _setSize(tester, size);
        await tester.pumpWidget(
          KomApp(
            settings: await testSettings({
              'language': 'english',
              'game': game.name,
              'pace': Pace.fast.name,
            }),
          ),
        );
        await _tapText(tester, 'Rules');
        final page = find.byType(Scrollable).last;
        for (var i = 0; i < 40; i++) {
          await tester.drag(page, const Offset(0, -400));
          await tester.pump();
        }
        await tester.pumpAndSettle();
        await goBack(tester);
        await tester.pumpAndSettle();
        await _tapText(tester, 'New game');
        for (var i = 0; i < 20; i++) {
          await tester.pump(const Duration(milliseconds: 500));
        }
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 2));
      });
    }
  }
}

final _queen = core
    .buildPacks(1)
    .firstWhere((c) => c.suit == core.Suit.spades && c.rank == core.Rank.queen);
