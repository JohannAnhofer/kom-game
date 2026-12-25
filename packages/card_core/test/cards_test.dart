import 'dart:math';

import 'package:card_core/card_core.dart';
import 'package:test/test.dart';

void main() {
  test('ein Päckchen hat 52 Karten und 3 Joker, Ids sind eindeutig', () {
    final packs = buildPacks(2);
    expect(packs.map((c) => c.id).toSet(), hasLength(110));
    expect(packs.where((c) => c.isJoker), hasLength(6));
    expect(shuffled(packs, Random(1)).toSet(), packs.toSet());
  });

  test('Nachrichten überstehen den Weg durchs Netz', () {
    final move = PlayerMessage.parse(
      const MoveMessage((2, 7), 'play', [4, 5]).toJson(),
    ) as MoveMessage;
    expect((move.at, move.action), ((2, 7), 'play'));
    expect(move.cards, [4, 5]);
    final table = HostMessage.parse(
      const SnapshotMessage('whist', {'hand': <int>[]}, youLead: true).toJson(),
    ) as SnapshotMessage;
    expect(table.game, 'whist');
    expect(() => HostMessage.parse({'type': 'table'}), throwsFormatException);
  });
}
