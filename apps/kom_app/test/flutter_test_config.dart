import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kom_app/card_sounds.dart';
import 'package:kom_app/taunt_voice.dart';

/// Lädt die echten Schriften, damit Layouttests mit wahren Textbreiten
/// rechnen statt mit der quadratischen Testschrift. Sprüche und Karten bleiben
/// stumm, denn im Test gibt es keine Tonausgabe.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  // Ein deutsches Gerät, damit die Tests die deutschen Texte sehen.
  TestWidgetsFlutterBinding.ensureInitialized()
      .platformDispatcher
      .localesTestValue = const [
    Locale('de', 'AT'),
  ];
  tauntVoice = TauntVoice((_) async {});
  cardSounds = CardSounds((_) async {});
  for (final (family, weights) in [
    ('Rokkitt', [600, 800]),
    ('Cabin', [400, 700]),
  ]) {
    final loader = FontLoader(family);
    for (final w in weights) {
      loader.addFont(rootBundle.load('fonts/$family-$w.ttf'));
    }
    await loader.load();
  }
  await testMain();
}
