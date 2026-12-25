import 'package:krone_core/krone_core.dart';

/// Die Karte aus Pack [pack], z. B. `c('♠D')` oder `c('Joker')`.
Card c(String name, {int pack = 1}) =>
    kroneDeck.firstWhere((c) => '$c' == name && kronePackOf(c) == pack);

/// Karten aus Pack 1, durch Leerzeichen getrennt.
List<Card> cs(String names) => [for (final n in names.split(' ')) c(n)];

/// Spielt [match] mit [bot] bis zum Ende der Runde.
void playRound(KroneMatch match, KroneBot bot, {void Function()? check}) {
  while (match.toMove != null) {
    check?.call();
    final p = match.toMove!;
    bot.chooseMove(KroneView.of(match, p)).applyTo(match, p);
  }
}
