import 'dart:math';

import 'package:card_core/card_core.dart';

import 'bots.dart';
import 'match.dart';
import 'rules.dart';
import 'snapshot.dart';

/// Eine Karte ausspielen.
class WhistPlayMessage extends MoveMessage {
  WhistPlayMessage(MoveTime at, Card card) : super(at, name, [card.id]);
  static const name = 'play';
}

/// Die Karte aus [hand], die mit [message] gespielt wird. Wirft
/// [IllegalMoveException], wenn es keine ist.
Card playedCard(MoveMessage message, List<Card> hand) {
  if (message.action != WhistPlayMessage.name || message.cards.length != 1) {
    throw IllegalMoveException('Genau eine Karte ausspielen');
  }
  final id = message.cards.single;
  return hand.where((c) => c.id == id).firstOrNull ??
      (throw IllegalMoveException('Karte nicht auf der Hand'));
}

/// Klassisches Whist am gemeinsamen Tisch.
class WhistGame extends CardGame<WhistMatch, WhistBot, WhistView, Card> {
  const WhistGame({
    required this.settings,
    required super.createBot,
    super.think,
    super.resume,
  });

  static const gameId = 'whist';

  final WhistRules settings;

  @override
  String get id => gameId;

  @override
  int get minSize => whistPlayers;

  @override
  int get maxSize => whistPlayers;

  @override
  bool get hasPartners => true;

  @override
  Map<String, Object?> get rules => settings.toJson();

  @override
  WhistMatch newMatch(int size, Random random) => WhistMatch(
      rules: settings, firstDealer: random.nextInt(size), random: random);

  @override
  WhistView viewFor(WhistMatch match, int seat, WhistBot bot) =>
      WhistView.of(match, seat);

  @override
  void play(WhistMatch match, int seat, Card move) => match.play(seat, move);

  @override
  void receive(WhistMatch match, int seat, MoveMessage message) =>
      match.play(seat, playedCard(message, match.hand(seat)));

  @override
  Duration showTime(WhistEvent event) => switch (event) {
        WhistPlayed() => whistPlayTime,
        WhistTrickWon() => whistTrickTime,
      };

  @override
  WhistSnapshot snapshot(WhistMatch match, List<SeatInfo> seats, int seat) =>
      WhistSnapshot.of(match, seats, seat);
}

/// So lange zeigen die Geräte eine gelegte Karte, bevor es weitergeht.
const whistPlayTime = Duration(milliseconds: 520);

/// So lange dauert es, bis ein fertiger Stich abgeräumt ist.
const whistTrickTime = Duration(milliseconds: 1500);
