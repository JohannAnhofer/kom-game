/// Hilfen für Bitmasken aus höchstens 13 Stärken einer Farbe.
const int allRanks = (1 << 13) - 1;

int lowestBit(int mask) => (mask & -mask).bitLength - 1;
int highestBit(int mask) => mask.bitLength - 1;

int countBits(int mask) {
  var n = 0;
  for (var m = mask; m != 0; m &= m - 1) {
    n++;
  }
  return n;
}
