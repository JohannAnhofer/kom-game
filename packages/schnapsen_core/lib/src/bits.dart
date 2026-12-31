// Für schnelle Simulationen sind Karten Zahlen (Card.id: Farbe mal 5 plus
// Stärke) und Hände Bitmasken.

const eyesByRank = [2, 3, 4, 10, 11];
const allCardBits = (1 << 20) - 1;

int suitBits(int suit) => 31 << suit * 5;

/// König und Dame der Farbe.
int pairBits(int suit) => 6 << suit * 5;
