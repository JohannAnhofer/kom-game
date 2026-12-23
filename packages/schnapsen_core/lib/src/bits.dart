// Für schnelle Simulationen sind Karten Zahlen (Card.id: Farbe mal 5 plus
// Stärke) und Hände Bitmasken.

const eyesByRank = [2, 3, 4, 10, 11];
const allCardBits = (1 << 20) - 1;

int suitBits(int suit) => 31 << suit * 5;

/// König und Dame der Farbe.
int pairBits(int suit) => 6 << suit * 5;

int lowestBit(int mask) => (mask & -mask).bitLength - 1;
int highestBit(int mask) => mask.bitLength - 1;

int countBits(int mask) {
  var n = 0;
  for (var m = mask; m != 0; m &= m - 1) {
    n++;
  }
  return n;
}
