import 'package:tarock_core/tarock_core.dart';
import 'package:test/test.dart';

TarockCard _t(int n) => tarockCard(Suit.none, n);
TarockCard _s(int n) => tarockCard(Suit.spades, n);
TarockCard _h(int n) => tarockCard(Suit.hearts, n);
TarockCard _c(int n) => tarockCard(Suit.clubs, n);

void main() {
  test('das Blatt zählt 70 Punkte, gewonnen ist mit mehr als der Hälfte', () {
    expect(tarockPoints(tarockThirds(tarockDeck)), 70);
    expect(tarockThirds(tarockDeck), 210);
    expect(tarockNeeded * 2, greaterThan(210));
    expect((tarockNeeded - 1) * 2, lessThanOrEqualTo(212));
    // Drei leere Karten sind ein Punkt.
    expect(tarockPoints(tarockThirds([_s(1), _s(2), _s(3)])), 1);
  });

  group('Stich', () {
    test('Tarock sticht, sonst die höchste der angespielten Farbe', () {
      expect(tarockWinner([_s(5), _s(8), _h(8), _s(7)]), 1);
      expect(tarockWinner([_s(8), _h(1), _t(2), _t(5)]), 3);
      expect(tarockWinner([_h(1), _s(8), _c(8), _s(7)]), 0);
    });

    test('beim Kaiserstich gewinnt der Pagat', () {
      expect(tarockWinner([_t(22), _t(1), _t(5), _t(21)]), 1);
      expect(tarockWinner([_t(22), _t(2), _t(5), _t(21)]), 0);
    });

    test('beim Farbensolo sticht Tarock die Farben nicht', () {
      int winner(List<TarockCard> trick) =>
          tarockWinner(trick, suitsOnly: true);
      expect(winner([_s(2), _t(22), _s(5), _h(8)]), 2);
      expect(winner([_s(2), _t(22), _t(1), _t(21)]), 0);
      expect(winner([_t(2), _t(7), _h(8), _t(5)]), 1);
    });
  });

  group('Bedienen', () {
    final hand = [_s(1), _s(8), _h(2), _t(1), _t(4), _t(20)];

    test('Farbe, sonst Tarock, sonst beliebig', () {
      List<TarockCard> legal(List<TarockCard> trick) =>
          tarockLegal(hand, trick, TarockContract.dreier);
      expect(tarockLegal(hand, [], TarockContract.dreier), hand);
      expect(legal([_s(5)]), [_s(1), _s(8)]);
      expect(legal([_c(5)]), [_t(1), _t(4), _t(20)]);
      expect(tarockLegal([_s(1), _h(1)], [_t(5)], TarockContract.dreier),
          [_s(1), _h(1)]);
    });

    test('beim Farbensolo spielt man Tarock nur zur Not an', () {
      const contract = TarockContract.farbensolo;
      expect(tarockLegal(hand, [], contract), [_s(1), _s(8), _h(2)]);
      expect(tarockLegal([_t(1), _t(4)], [], contract), [_t(1), _t(4)]);
      // Wer die Farbe nicht hat, muss trotzdem Tarock zugeben.
      expect(tarockLegal(hand, [_c(5)], contract), [_t(1), _t(4), _t(20)]);
    });

    test('beim Trischaken muss man stechen und behält den Pagat', () {
      List<TarockCard> legal(List<TarockCard> trick) =>
          tarockLegal(hand, trick, TarockContract.trischaken);
      expect(legal([]), isNot(contains(_t(1))));
      expect(legal([_s(5)]), [_s(8)]);
      // Ist schon gestochen, darf es auch die kleine sein.
      expect(legal([_s(5), _t(3)]), [_s(1), _s(8)]);
      expect(legal([_c(5), _t(10)]), [_t(20)]);
      expect(legal([_c(5), _t(21)]), [_t(4), _t(20)]);
      expect(
          tarockLegal([_s(1), _t(1)], [_t(5)], TarockContract.trischaken), //
          [_t(1)]);
    });
  });

  group('Verlegen', () {
    test('Könige und Trull bleiben', () {
      final hand = [_s(1), _s(8), _h(2), _h(7), _c(3), _t(1), _t(4)];
      expect(tarockDiscardError(hand, [_s(1), _h(2), _h(7)], 3), isNull);
      expect(tarockDiscardError(hand, [_s(1), _h(2)], 3), isNotNull);
      expect(tarockDiscardError(hand, [_s(1), _h(2), _h(2)], 3), isNotNull);
      for (final c in [_s(8), _t(1), _t(4)]) {
        expect(tarockDiscardError(hand, [_s(1), _h(2), c], 3), isNotNull);
      }
    });

    test('Tarock nur, wenn die Farben nicht reichen', () {
      final hand = [_s(1), _s(8), _h(2), _t(1), _t(4), _t(7)];
      expect(tarockDiscardError(hand, [_s(1), _h(2), _t(4)], 3), isNull);
      expect(tarockDiscardError(hand, [_s(1), _t(7), _t(4)], 3), isNotNull);
      expect(tarockDiscardError(hand, [_s(1), _h(2), _t(1)], 3), isNotNull);
    });
  });

  group('Trischaken', () {
    test('wer die meisten Punkte hat, zahlt', () {
      expect(
          trischakenPoints([40, 90, 50, 30], [2, 5, 3, 2], 0), //
          [1, -3, 1, 1]);
    });
    test('die Vorhand und wer mehr als die Hälfte hat, zahlt doppelt', () {
      expect(
          trischakenPoints([90, 40, 50, 30], [5, 2, 3, 2], 0), //
          [-6, 2, 2, 2]);
      expect(
          trischakenPoints([120, 30, 30, 30], [6, 2, 2, 2], 0), //
          [-12, 4, 4, 4]);
    });
    test('ohne Stich bekommt man alles', () {
      expect(
          trischakenPoints([0, 90, 70, 50], [0, 5, 4, 3], 3), //
          [3, -3, 0, 0]);
    });
    test('zwei mit gleich vielen Punkten zahlen beide', () {
      expect(
          trischakenPoints([80, 80, 30, 20], [4, 4, 2, 2], 3), //
          [-2, -2, 2, 2]);
    });
  });
}
