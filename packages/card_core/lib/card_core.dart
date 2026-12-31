/// Was alle Kartenspiele der App gemeinsam haben: Karten, Tischleitung für
/// mehrere Geräte und die Nachrichten dazwischen.
///
/// Reines Dart ohne Flutter-Abhängigkeit und ohne Regeln eines bestimmten
/// Spiels. Ein Spiel bindet sich über [CardGame] ein.
library;

export 'src/bits.dart';
export 'src/cards.dart';
export 'src/language.dart';
export 'src/table/bot.dart';
export 'src/table/card_game.dart';
export 'src/table/card_match.dart';
export 'src/table/codes.dart';
export 'src/table/link.dart';
export 'src/table/pictures.dart';
export 'src/table/protocol.dart';
export 'src/table/table_game.dart';
export 'src/table/table_host.dart';
export 'src/table/taunts.dart';
