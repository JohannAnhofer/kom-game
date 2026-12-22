import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Lädt die echten Schriften, damit Layouttests mit wahren Textbreiten
/// rechnen statt mit der quadratischen Testschrift.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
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
