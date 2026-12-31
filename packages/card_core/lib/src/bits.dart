// Hilfen für Bitmasken: Für schnelle Simulationen sind Hände Zahlen.

int lowestBit(int mask) => (mask & -mask).bitLength - 1;
int highestBit(int mask) => mask.bitLength - 1;

int countBits(int mask) {
  var n = 0;
  for (var m = mask; m != 0; m &= m - 1) {
    n++;
  }
  return n;
}
