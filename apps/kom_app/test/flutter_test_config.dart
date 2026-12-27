import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kom_app/taunt_voice.dart';

/// Lädt die echten Schriften, damit Layouttests mit wahren Textbreiten
/// rechnen statt mit der quadratischen Testschrift. Sprüche bleiben stumm, denn
/// im Test gibt es keine Tonausgabe.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  tauntVoice = TauntVoice((_) async {});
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
