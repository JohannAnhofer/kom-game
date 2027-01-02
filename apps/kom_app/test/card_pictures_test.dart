import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kom_app/widgets/card_pictures.dart';
import 'package:kom_app/widgets/krone_figures.dart';
import 'package:kom_app/widgets/playing_card.dart';
import 'package:krone_core/krone_core.dart' as core;
import 'package:material_ui/material_ui.dart';
import 'package:tarock_core/tarock_core.dart' show tarockDeck;

void main() {
  final pictures = [for (final a in core.KroneAbility.values) kronePicture(a)];

  test('jede Figur hat ein Bild und umgekehrt', () {
    expect(
      {
        for (final f in Directory('assets/figures').listSync())
          f.uri.pathSegments.last,
      },
      {for (final p in pictures) p.split('/').last},
    );
  });

  final tarock = [for (final c in tarockDeck) ?tarockPicture(c)];

  test('Tarock und Figuren haben je ein Bild, und keines ist übrig', () {
    expect(tarock, hasLength(38));
    expect({
      for (final f in Directory('assets/tarock').listSync())
        'assets/tarock/${f.uri.pathSegments.last}',
    }, tarock.toSet());
  });

  test('jede Figur hat ihr eigenes Zeichen', () {
    final signs = {
      for (final a in core.KroneAbility.values) kroneIcon(a).codePoint,
    };
    expect(signs, hasLength(core.KroneAbility.values.length));
  });

  testWidgets('jedes Bild lädt und hat die Form des Felds', (tester) async {
    await tester.runAsync(() async {
      for (final picture in [...pictures, ...tarock]) {
        await CardPictures.instance.load(picture);
        final image = CardPictures.instance[picture];
        expect(image, isNotNull, reason: picture);
        expect(image!.width / image.height, closeTo(0.55 / 0.9025, 0.002));
      }
    });
  });

  testWidgets('verbraucht zeigt die Karte ihr Bild in Grau', (tester) async {
    const ability = core.KroneAbility.darkMage;
    final card = core.kroneDeck.firstWhere(
      (c) => core.kroneAbilityOf(c) == ability,
    );
    await tester.runAsync(
      () => CardPictures.instance.load(kronePicture(ability)),
    );
    for (final spent in [false, true]) {
      await tester.pumpWidget(
        Center(
          child: PlayingCard(
            card: card,
            width: 60,
            figure: CardFigure(
              name: ability.label,
              icon: kroneIcon(ability),
              picture: kronePicture(ability),
              spent: spent,
            ),
          ),
        ),
      );
      expect(
        find.byType(PlayingCard),
        paints..something((method, arguments) {
          if (method != #drawImageRect) return false;
          final filter = (arguments[3] as Paint).colorFilter;
          return spent ? filter != null : filter == null;
        }),
      );
    }
  });

  testWidgets('ein Bild, das nicht lädt, kommt beim nächsten Versuch', (
    tester,
  ) async {
    final picture = pictures.first;
    await tester.runAsync(() async {
      final flaky = CardPictures(bundle: _Flaky(), pause: Duration.zero);
      await flaky.load(picture);
      final loaded = Completer<void>();
      flaky.addListener(loaded.complete);
      expect(flaky[picture], isNull);
      await loaded.future;
      expect(flaky[picture], isNotNull);

      // Ohne Pause dazwischen versucht es die Karte nicht gleich wieder.
      final bundle = _Flaky();
      final patient = CardPictures(bundle: bundle);
      await patient.load(picture);
      expect(patient[picture], isNull);
      expect(bundle.calls, 1);
    });
  });
}

/// Findet beim ersten Mal nichts, wie der Browser ohne Verbindung.
class _Flaky extends CachingAssetBundle {
  int calls = 0;

  @override
  Future<ByteData> load(String key) => rootBundle.load(key);

  @override
  Future<ui.ImmutableBuffer> loadBuffer(String key) {
    calls++;
    if (calls == 1) throw FlutterError('Unable to load asset: "$key".');
    return rootBundle.loadBuffer(key);
  }
}
