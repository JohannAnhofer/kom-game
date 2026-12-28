import 'dart:convert';
import 'dart:math';

import 'package:schnapsen_core/schnapsen_core.dart';
import 'package:test/test.dart';

/// Der Stand von Platz [seat], wie er beim Gerät ankommt.
ContractSnapshot _sent(ContractMatch m, int seat) => ContractSnapshot.fromJson(
      (jsonDecode(
        jsonEncode(
          ContractSnapshot.of(
            m,
            [
              for (var p = 0; p < m.seats.players; p++)
                SeatInfo('$p', SeatStatus.bot),
            ],
            seat,
          ),
        ),
      ) as Map)
          .cast(),
    );

void main() {
  /// Platz 0 ist Rufer und spielt einen Gang.
  ContractMatch gang({required bool fromHand}) {
    final m = ContractMatch(
      ContractSeats.three,
      firstDealer: 2,
      random: Random(5),
    )
      ..startNextRound()
      ..nameTrump(0)
      ..bid(0, fromHand ? Contract.gang.fromHand : Contract.gang.plain)
      ..bid(1)
      ..bid(2);
    if (!fromHand) m.discard(0, m.hand(0).take(2).toList());
    return m
      ..kontra(1, said: false)
      ..kontra(2, said: false);
  }

  test('Talon und Abgelegtes sind erst nach der Runde offen', () {
    final m = gang(fromHand: false);
    List<Card>? taken(int seat) =>
        _sent(m, seat).events.whereType<ContractTalonTaken>().single.cards;
    List<Card>? discarded(int seat) =>
        _sent(m, seat).events.whereType<ContractDiscarded>().single.cards;

    expect(_sent(m, 0).talon, isNull);
    expect(taken(0), hasLength(2));
    expect(discarded(0), hasLength(2));
    for (final seat in [1, 2]) {
      expect(taken(seat), isNull);
      expect(discarded(seat), isNull);
      expect(_sent(m, seat).talon, isNull);
    }

    m.layDown(0);
    final own = discarded(0);
    for (final seat in [1, 2]) {
      expect(taken(seat), taken(0));
      expect(discarded(seat), own);
      expect(_sent(m, seat).talon, taken(0));
    }
  });

  test('ein liegen gebliebener Talon ist nach der Runde offen', () {
    final m = gang(fromHand: true);
    expect(_sent(m, 0).talon, isNull);
    m.layDown(0);
    final hands = m.events.whereType<ContractLaidDown>().single.hands;
    expect(
      {...hands.expand((h) => h), ..._sent(m, 1).talon!},
      hasLength(20),
    );
  });
}
