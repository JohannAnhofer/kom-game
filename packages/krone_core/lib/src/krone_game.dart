import 'dart:math';

import 'package:card_core/card_core.dart';

import 'abilities.dart';
import 'bots.dart';
import 'events.dart';
import 'match.dart';
import 'moves.dart';
import 'rules.dart';
import 'snapshot.dart';

/// Ein Zug als Nachricht. Beim Legen stehen vor den Karten die Höhe, die
/// Anzahl, die Gestalt und die geborgte Fähigkeit (oder -1), bei Almosen nur die Höhe, bei einer
/// Antwort die Nummern.
class KroneMoveMessage extends MoveMessage {
  KroneMoveMessage(MoveTime at, KroneMove move)
      : super(
          at,
          switch (move) {
            KronePlay() => playName,
            KronePass() => passName,
            KroneGiveAlms() => almsName,
            KroneAnswer() => answerName,
          },
          switch (move) {
            KronePlay() => [
                move.rank.index,
                move.size,
                move.copied?.id ?? -1,
                move.mimicked?.id ?? -1,
                for (final c in move.cards) c.id,
              ],
            KronePass() => const [],
            KroneGiveAlms(:final rank) => [rank.index],
            KroneAnswer(:final choices) => choices,
          },
        );

  static const playName = 'play';
  static const passName = 'pass';
  static const almsName = 'alms';
  static const answerName = 'answer';
}

/// Kingsrush am gemeinsamen Tisch.
class KroneGame extends CardGame<KroneMatch, KroneBot, KroneView, KroneMove> {
  const KroneGame({
    required this.settings,
    required super.createBot,
    super.think,
    super.resume,
  });

  /// Die Zahl steigt, wenn sich die Nachrichten ändern: Ältere Apps erkennen
  /// das Spiel dann nicht, statt am Tisch zu scheitern.
  static const gameId = 'krone10';

  final KroneRules settings;

  @override
  String get id => gameId;

  @override
  int get minSize => kroneMinPlayers;

  @override
  int get maxSize => kroneMaxPlayers;

  @override
  Map<String, Object?> get rules => settings.toJson();

  @override
  KroneMatch newMatch(int size, Random random) =>
      KroneMatch(players: size, rules: settings, random: random);

  @override
  KroneView viewFor(KroneMatch match, int seat, KroneBot bot) =>
      KroneView.of(match, seat, sketched: bot.looksAhead);

  @override
  void play(KroneMatch match, int seat, KroneMove move) =>
      move.applyTo(match, seat);

  @override
  void receive(KroneMatch match, int seat, MoveMessage message) {
    switch (message.action) {
      case KroneMoveMessage.passName:
        match.pass(seat);
      case KroneMoveMessage.answerName:
        match.answer(seat, message.cards);
      case KroneMoveMessage.almsName:
        match.giveAlms(seat, _rank(message.cards.singleOrNull ?? -1));
      case KroneMoveMessage.playName:
        final [rank, size, copied, mimicked, ...ids] =
            _playNumbers(message.cards);
        final hand = {for (final c in match.round.hand(seat)) c.id: c};
        match.play(
          seat,
          KronePlay(
            [
              for (final id in ids)
                hand[id] ??
                    (throw IllegalMoveException(
                        'Karte $id nicht auf der Hand')),
            ],
            rank: _rank(rank),
            size: size,
            copied: _card(copied),
            mimicked: _card(mimicked),
          ),
        );
      default:
        throw IllegalMoveException('unbekannter Zug: ${message.action}');
    }
  }

  static List<int> _playNumbers(List<int> numbers) => numbers.length > 4
      ? numbers
      : throw IllegalMoveException('unvollständiger Zug: $numbers');

  static Card? _card(int id) =>
      id < 0 || id >= kroneDeck.length ? null : kroneDeck[id];

  static Rank _rank(int index) => index >= 0 && index < Rank.values.length
      ? Rank.values[index]
      : throw IllegalMoveException('unbekannte Höhe: $index');

  @override
  Duration hesitation(KroneMatch match, bool Function(int seat) isBot) {
    final round = match.round;
    final jumps = [
      for (var p = 0; p < match.players; p++)
        if (!isBot(p) &&
            round.mayJumpIn(p) &&
            round.outlook(p).canPlay(round.hand(p)))
          p,
    ];
    return jumps.isEmpty ? Duration.zero : kroneJumpTime;
  }

  @override
  Duration showTime(KroneEvent event) => kroneShowTime(event);

  @override
  KroneSnapshot snapshot(KroneMatch match, List<SeatInfo> seats, int seat) =>
      KroneSnapshot.of(match, seats, seat);
}

/// So viel länger wartet die KI, wenn ein Mensch die Jägerin außer der Reihe
/// legen könnte.
const kroneJumpTime = Duration(milliseconds: 2500);

/// So lange zeigen die Geräte ein Ereignis, bevor es weitergeht.
Duration kroneShowTime(KroneEvent event) => Duration(
      milliseconds: switch (event) {
        // Tribut kommt immer doppelt und ist zu sehen, bis die Almosen da sind.
        KroneTribute() => 300,
        KroneAlms() => 2600,
        KroneRolled() || KroneContest() => 2800,
        KroneStartCard() => 1700,
        KronePlayed(copied: null, mimicked: null) => 650,
        KronePlayed() => 1100,
        KroneHeight() => 1500,
        KronePassed(:final automatic) => automatic ? 380 : 480,
        KroneSatOut() => 700,
        KroneIdle() => 1500,
        KroneDeclined() => 100,
        KroneSkipped() => 1700,
        KroneJailed(roll: 0) => 1700,
        KroneJailed() || KroneBanned() || KroneWard() => 3200,
        KroneThrown() => 2600,
        KroneShifted() => 2000,
        KroneShielded() => 3200,
        KroneBlocked() || KroneLaid() || KroneMoved() => 1700,
        KroneGone(doubled: _?) => 2300,
        KroneGone() => 500,
        KroneStripped() || KroneDiscarded() => 2600,
        KroneShattered() || KroneTaken() => 1700,
        // Klabautermann und Phantom wandern oft.
        KroneHanded(ability: KroneAbility.klabauter || KroneAbility.phantom) =>
          1300,
        KroneHanded() || KroneDemanded() || KroneClaimed() => 2600,
        KroneReseated() || KronePuppet() => 2000,
        KroneRetreat() || KroneRisen() => 2000,
        KroneCast(ability: KroneAbility.cursedRing) => 2600,
        // Der Sonnentempel fragt in jeder Zwischenrunde, manchmal alle.
        KroneCast(ability: KroneAbility.sunTemple) => 1300,
        KroneCast(ability: KroneAbility.sphinx || KroneAbility.phantom) => 2200,
        KroneCast() => 3200,
        KroneGiftsRolled() => 2800,
        KroneFeat(
          ability: KroneAbility.runeShield ||
              KroneAbility.shellGamer ||
              KroneAbility.monastery ||
              KroneAbility.masterBuilder ||
              KroneAbility.mutineer ||
              KroneAbility.ricochet ||
              KroneAbility.echo ||
              KroneAbility.goldDwarf ||
              KroneAbility.leadDwarf ||
              KroneAbility.silverDwarf ||
              KroneAbility.ironDwarf ||
              KroneAbility.privyCouncil ||
              KroneAbility.seer ||
              KroneAbility.conqueror ||
              KroneAbility.archmage
        ) =>
          2600,
        KroneFeat(ability: KroneAbility.treasury) => 900,
        KroneFeat() => 1700,
        // So lange kann jemand den Runenschild ziehen.
        KroneAnnounced() => 3000,
        KroneItemUsed() => 900,
        KroneTrickWon() => 1150,
        KroneFinished() => 500,
      },
    );
