import 'board.dart';
import 'cards.dart';
import 'match.dart';
import 'rules.dart';

/// Was ein Spieler am Tisch sehen darf. Die KI bekommt nie fremde Karten.
class TarockView {
  TarockView({
    required this.seat,
    required this.dealer,
    required this.hand,
    required this.events,
  });

  TarockView.of(TarockMatch match, this.seat)
      : dealer = match.dealer,
        hand = match.hand(seat),
        events = match.eventsFor(seat);

  final int seat;
  final int dealer;
  final List<TarockCard> hand;
  final List<TarockEvent> events;

  late final TarockBoard board = TarockBoard.after(dealer, events);

  /// Was man selbst verlegt hat oder bei anderen offen liegen sah.
  List<TarockCard> get discards =>
      events.whereType<TarockDiscarded>().firstOrNull?.cards ?? const [];

  late final List<TarockCard> legal = tarockLegal(
    hand,
    [for (final p in board.trick) p.card],
    negative: board.negative,
  );
}
