import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:kom_app/app_settings.dart';
import 'package:kom_app/main.dart';
import 'package:kom_app/widgets/card_atlas.dart';
import 'package:kom_app/widgets/card_pictures.dart';
import 'package:kom_app/widgets/playing_card.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tarock_core/tarock_core.dart' as core;

import 'helpers.dart';

/// Alle verschiedenen Karten nebeneinander, als Pixel.
Future<Uint8List> _pixels(
  WidgetTester tester,
  List<core.TableCard> cards,
) async {
  final key = UniqueKey();
  await tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: Align(
        alignment: Alignment.topLeft,
        child: RepaintBoundary(
          key: key,
          child: SizedBox(
            width: 780,
            height: 600,
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final c in cards)
                  PlayingCard(card: c, width: 58, dimmed: c.id.isEven),
              ],
            ),
          ),
        ),
      ),
    ),
  );
  final image = await tester.runAsync(
    () => captureImage(tester.element(find.byKey(key))),
  );
  final data = await tester.runAsync(
    () => image!.toByteData(format: ui.ImageByteFormat.rawRgba),
  );
  return data!.buffer.asUint8List();
}

void main() {
  tearDown(() => CardAtlas.clear());

  for (final (name, deck) in [
    ('Rommé', core.buildPacks(1).take(53).toList()),
    ('Tarock', core.tarockDeck),
  ]) {
    testWidgets('$name: vorgezeichnet wie direkt gezeichnet', (tester) async {
      tester.view.physicalSize = const Size(800, 620);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      // Sonst kämen die Bilder erst zwischen den beiden Aufnahmen dazu.
      await tester.runAsync(
        () => CardPictures.instance.prepare([
          for (final c in deck) ?tarockPicture(c),
        ]),
      );
      final direct = await _pixels(tester, deck);
      CardAtlas.prepare(
        deck: deck,
        pixelRatio: 1,
        aspect: cardAspect,
        draw: drawPlainCard,
        enabled: true,
      );
      expect(CardAtlas.of(deck.first), isNotNull);
      await tester.pumpWidget(const SizedBox());
      final copied = await _pixels(tester, deck);
      expect(copied.length, direct.length);
      var difference = 0;
      for (var i = 0; i < direct.length; i++) {
        difference += (direct[i] - copied[i]).abs();
      }
      // Verkleinern macht Kanten etwas weicher, eine falsche oder verschobene
      // Karte läge weit darüber.
      expect(difference / direct.length, lessThan(5));
    });
  }

  testWidgets('Karten werden schon beim Berühren gewählt', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final settings = await testSettings({'pace': Pace.fast.name});
    await tester.pumpWidget(KomApp(settings: settings));
    await tester.ensureVisible(find.text('Neue Partie'));
    await tester.tap(find.text('Neue Partie'));
    await tester.pumpAndSettle();
    // Bis der Mensch frei anspielen oder bedienen darf.
    bool playable(Widget w) => w is PlayingCard && !w.dimmed && w.width > 50;
    for (var i = 0; i < 200; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      if (find.textContaining('über').evaluate().isNotEmpty ||
          find.text('Du spielst an').evaluate().isNotEmpty) {
        break;
      }
    }
    final last = find.byWidgetPredicate(playable).last;
    final touch = await tester.startGesture(tester.getCenter(last));
    await tester.pump();
    expect(
      find.byWidgetPredicate((w) => w is PlayingCard && w.selected),
      findsWidgets,
    );
    await touch.up();
    await tester.pump();
    expect(
      find.byWidgetPredicate((w) => w is PlayingCard && w.selected),
      findsWidgets,
    );
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });
}
