import 'dart:math';

import 'package:card_core/card_core.dart';
import 'package:test/test.dart';

/// Eine erfundene Runde: Züge mit wechselnden Anlässen.
List<BotRemark?> _round(int seed, List<String> bots) {
  final random = Random(seed);
  final talk = BotTalk(1);
  return [
    for (var i = 0; i < 60; i++)
      () {
        talk.played(random.nextInt(200));
        final occasion =
            TauntOccasion.values[random.nextInt(TauntOccasion.values.length)];
        return talk.consider(occasion, bots);
      }(),
  ];
}

void main() {
  test('Sprüche sind kurz, eindeutig und überstehen den Weg durchs Netz', () {
    expect(Taunt.values.map((t) => t.text).toSet(),
        hasLength(Taunt.values.length));
    for (final t in Taunt.values) {
      expect(t.text.length, lessThanOrEqualTo(31), reason: t.text);
      final sent = PlayerMessage.parse(TauntMessage(t).toJson());
      expect((sent as TauntMessage).taunt, t);
      final said = HostMessage.parse(SaidMessage(3, t).toJson()) as SaidMessage;
      expect((said.seat, said.taunt), (3, t));
    }
    expect(
      () => PlayerMessage.parse({'type': 'taunt', 'taunt': 'Du Depp'}),
      throwsFormatException,
    );
  });

  test('alle Geräte kommen auf dieselben Sprüche, egal wie sie sitzen', () {
    for (var seed = 0; seed < 50; seed++) {
      final here = _round(seed, ['Resi', 'Franz', 'Lisl']);
      final there = _round(seed, ['Lisl', 'Resi', 'Franz']);
      expect(there, here);
    }
    expect(_round(1, ['Resi']), isNot(_round(2, ['Resi'])));
  });

  test('die Zufallsfolge ist auf jeder Plattform dieselbe', () {
    final talk = BotTalk(3)..played(77);
    final remarks = [
      for (var i = 0; i < 12; i++)
        talk.consider(TauntOccasion.finishedFirst, const ['Resi', 'Toni']),
    ];
    // Gemessen auf der VM; `dart test -p node` prüft dasselbe in JavaScript.
    expect(
      remarks.map((r) => r == null ? '-' : '${r.speaker[0]}${r.taunt.name[0]}'),
      ['Tw', 'Re', 'Rv', 'Re', 'Rv', 'Rw', 'Rv', 'Rw', 'Tv', 'Te', 'Re', 'Te'],
    );
  });

  test('ohne Anlass zum Dauerreden bleibt nach einem Spruch Ruhe', () {
    var talkative = 0;
    for (var seed = 0; seed < 200; seed++) {
      final talk = BotTalk(seed);
      var last = -BotTalk.pause;
      for (var i = 0; i < 40; i++) {
        talk.played(i * seed);
        if (talk.consider(TauntOccasion.trumped, const ['Resi']) == null) {
          continue;
        }
        expect(i - last, greaterThanOrEqualTo(BotTalk.pause));
        last = i;
        talkative++;
      }
    }
    expect(talkative / 200, inInclusiveRange(3, 6));
  });

  test('Warten ändert nichts an den folgenden Sprüchen', () {
    final a = BotTalk(1)..played(5);
    final b = BotTalk(1)..played(5);
    for (var i = 0; i < 3; i++) {
      expect(a.waiting(const ['Resi']), a.waiting(const ['Resi']));
    }
    expect(
      a.consider(TauntOccasion.finishedLast, const ['Resi']),
      b.consider(TauntOccasion.finishedLast, const ['Resi']),
    );
  });
}
