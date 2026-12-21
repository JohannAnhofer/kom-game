import 'package:flutter_test/flutter_test.dart';
import 'package:kom_app/main.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  for (final size in const [Size(390, 844), Size(844, 390)]) {
    testWidgets('Start und Spieltisch ohne Layoutfehler bei $size', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(const KomApp());
      await tester.scrollUntilVisible(find.text('Spiel starten'), 200);
      await tester.tap(find.text('Spiel starten'));
      await tester.pumpAndSettle();
      expect(find.text('Legen'), findsOneWidget);
      // Ein paar KI-Züge abwarten.
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(seconds: 1));
      }
      expect(tester.takeException(), isNull);
      // Zurück zum Start beendet den Timer der KI.
      await tester.pageBack();
      await tester.pumpAndSettle();
    });
  }
}
