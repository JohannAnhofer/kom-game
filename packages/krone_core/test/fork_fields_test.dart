import 'dart:io';

import 'package:test/test.dart';

/// Die Felder der Klasse [name] in [source], ohne Getter und Statisches.
Iterable<String> _fields(String source, String name) {
  final body = source.split('class $name {').last.split('\n}').first;
  return RegExp(
    r'^  (?! |static)(?:late )?(?:final )?[\w<>, ()?]+ (\w+)(?: = [^;]+)?;$',
    multiLine: true,
  ).allMatches(body).map((m) => m[1]!);
}

void main() {
  final round = File('lib/src/round.dart').readAsStringSync();
  final trick = File('lib/src/round_trick.dart').readAsStringSync();
  final fork = File('lib/src/round_fork.dart').readAsStringSync();

  // Die KI „Schwer“ rechnet mit Kopien. Fehlt dort ein Feld, spielt sie
  // unbemerkt mit falschen Regeln.
  test('eine Kopie der Runde übernimmt jedes Feld', () {
    const elsewhere = {
      // Übernimmt der Konstruktor.
      '_hands', '_random', '_seating', '_treasure', '_ghost', '_nameless',
      '_packs',
      // Bei einer Kopie ist kein Schritt offen.
      '_steps', '_open', '_outset', '_since',
    };
    final fields = _fields(round, 'KroneRound').toSet();
    expect(fields.length, greaterThan(60));
    expect(fields, containsAll(elsewhere));
    final adopt = fork.split('void _adopt(').last.split('\n  }\n').first;
    expect(
      fields.difference(elsewhere).where((f) => !adopt.contains('o.$f')),
      isEmpty,
    );
  });

  for (final (name, count) in [('_TrickState', 13), ('_LapState', 6)]) {
    test('eine Kopie von $name übernimmt jedes Feld', () {
      final fields = _fields(trick, name);
      expect(fields, hasLength(count));
      final copy = trick.split('$name copy()')[1].split(';\n').first;
      expect(
        fields.where((f) => !RegExp('\\.\\.$f\\b').hasMatch(copy)),
        isEmpty,
      );
    });
  }
}
