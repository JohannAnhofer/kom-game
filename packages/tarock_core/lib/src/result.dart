import 'dart:math';

import 'cards.dart';
import 'rules.dart';

/// Eine gemachte oder verpatzte Prämie.
class TarockBonusResult {
  const TarockBonusResult(
    this.bonus, {
    required this.forDeclarer,
    this.announced = false,
    this.level = 0,
  });

  final TarockBonus bonus;

  /// Welcher Seite sie gutgeschrieben wird: `true` ist der Spieler mit seinem
  /// Partner.
  final bool forDeclarer;
  final bool announced;

  /// Siehe [TarockClaim.level].
  final int level;

  /// Was sie jedem auf der anderen Seite kostet.
  int value(TarockContract contract) =>
      (bonus == TarockBonus.valat
              ? 4 * contract.value
              : bonus.value * (contract.solo ? 2 : 1)) *
          (announced ? 2 : 1) <<
      level;
}

/// Wie eine Runde ausgegangen ist. Deckt auf, was bis dahin verborgen war.
class TarockResult {
  const TarockResult({
    required this.contract,
    required this.declarer,
    required this.partner,
    this.calledKing,
    required this.thirds,
    required this.points,
    this.bonuses = const [],
    this.talon = const [],
    this.discards = const [],
    this.tricks = 0,
    this.level = 0,
    this.gaveUp = false,
  });

  final TarockContract contract;
  final int declarer;

  /// Wer den gerufenen König hatte; `null`, wenn der Spieler allein war.
  final int? partner;
  final TarockCard? calledKing;

  /// Drittelpunkte je Spieler aus den eigenen Stichen, beim Trischaken mit dem
  /// Talon. Sonst zählen der Talon und die verlegten Karten erst in
  /// [sideThirds].
  final List<int> thirds;

  /// Was jeder in dieser Runde bekommt. Zusammen immer null.
  final List<int> points;

  final List<TarockBonusResult> bonuses;

  /// Was vom Talon übrig blieb.
  final List<TarockCard> talon;
  final List<TarockCard> discards;

  /// Wie viele Stiche der Spieler allein gemacht hat.
  final int tricks;

  /// Wie oft das Spiel verdoppelt wurde, siehe [TarockClaim.level].
  final int level;

  /// Der Spieler hat nach dem Aufdecken des Talons aufgegeben.
  final bool gaveUp;

  /// Ob [player] zum Spieler gehört.
  bool attacks(int player) => player == declarer || player == partner;

  /// Drittelpunkte des Spielers mit seinem Partner.
  int get sideThirds {
    var sum = tarockThirds(discards);
    for (var p = 0; p < tarockPlayers; p++) {
      if (attacks(p)) sum += thirds[p];
    }
    return sum + (talonForDeclarer ? tarockThirds(talon) : 0);
  }

  /// Beim Solorufer mit dem gerufenen König im Talon gehört der Talon dem
  /// Spieler, sonst den Gegnern.
  bool get talonForDeclarer =>
      contract == TarockContract.solorufer && talon.contains(calledKing);

  /// Ob der Spieler gewonnen hat. Beim Trischaken ohne Bedeutung.
  bool get won =>
      !gaveUp &&
      switch (contract.goal) {
        final goal? => tricks == goal,
        null => sideThirds >= tarockNeeded,
      };

  TarockResult turned(int Function(int) turn) {
    List<int> list(List<int> old) {
      final result = List.filled(old.length, 0);
      for (final (p, n) in old.indexed) {
        result[turn(p)] = n;
      }
      return result;
    }

    return TarockResult(
      contract: contract,
      declarer: turn(declarer),
      partner: partner == null ? null : turn(partner!),
      calledKing: calledKing,
      thirds: list(thirds),
      points: list(points),
      bonuses: bonuses,
      talon: talon,
      discards: discards,
      tricks: tricks,
      level: level,
      gaveUp: gaveUp,
    );
  }

  factory TarockResult.fromJson(Map<String, Object?> json) => TarockResult(
        contract: TarockContract.values.byName(json['contract']! as String),
        declarer: json['declarer']! as int,
        partner: json['partner'] as int?,
        calledKing: switch (json['calledKing']) {
          final int id => tarockDeck[id],
          _ => null,
        },
        thirds: (json['thirds']! as List).cast<int>().toList(),
        points: (json['points']! as List).cast<int>().toList(),
        bonuses: [
          for (final b in json['bonuses']! as List)
            TarockBonusResult(
              TarockBonus.values.byName((b as List)[0] as String),
              forDeclarer: b[1] as bool,
              announced: b[2] as bool,
              level: b[3] as int,
            ),
        ],
        talon: [for (final id in json['talon']! as List) tarockDeck[id as int]],
        discards: [
          for (final id in json['discards']! as List) tarockDeck[id as int],
        ],
        tricks: json['tricks']! as int,
        level: json['level']! as int,
        gaveUp: json['gaveUp']! as bool,
      );

  Map<String, Object?> toJson() => {
        'contract': contract.name,
        'declarer': declarer,
        'partner': partner,
        'calledKing': calledKing?.id,
        'thirds': thirds,
        'points': points,
        'bonuses': [
          for (final b in bonuses)
            [b.bonus.name, b.forDeclarer, b.announced, b.level],
        ],
        'talon': [for (final c in talon) c.id],
        'discards': [for (final c in discards) c.id],
        'tricks': tricks,
        'level': level,
        'gaveUp': gaveUp,
      };
}

/// Ein fertiger Stich: wer was gelegt hat und wem er gehört.
typedef TarockTrick = ({List<(int, TarockCard)> cards, int winner});

/// Zählt eine Runde mit Spieler und Gegnern. Geht es um die Zahl der Stiche,
/// kann sie schon vor dem letzten vorbei sein. In [claims] steht, was angesagt
/// und kontriert wurde.
TarockResult countTarock({
  required TarockContract contract,
  required int declarer,
  required int? partner,
  required TarockCard? calledKing,
  required List<TarockTrick> tricks,
  required List<TarockCard> talon,
  required List<TarockCard> discards,
  List<TarockClaim> claims = const [],
}) {
  final level = claims.where((c) => c.bonus == null).firstOrNull?.level ?? 0;
  TarockResult result(
    List<int> thirds, {
    List<int> points = const [],
    List<TarockBonusResult> bonuses = const [],
  }) =>
      TarockResult(
        contract: contract,
        declarer: declarer,
        partner: partner,
        calledKing: calledKing,
        thirds: thirds,
        points: points,
        bonuses: bonuses,
        talon: talon,
        discards: discards,
        tricks: tricks.where((t) => t.winner == declarer).length,
        level: level,
      );

  final thirds = List.filled(tarockPlayers, 0);
  for (final trick in tricks) {
    thirds[trick.winner] += tarockThirds(trick.cards.map((c) => c.$2));
  }
  final sum = result(thirds);
  final bonuses = contract.goal == null
      ? _withClaims(_bonuses(sum, tricks), claims)
      : const <TarockBonusResult>[];
  var units = (sum.won ? contract.value : -contract.lostValue) * (1 << level);
  for (final b in bonuses) {
    units += (b.forDeclarer ? 1 : -1) * b.value(contract);
  }
  return result(
    thirds,
    bonuses: bonuses,
    points: _shares(units, declarer, partner),
  );
}

/// Eine angesagte Prämie ist verloren, wenn sie nicht gelingt. Die anderen
/// zählen still.
List<TarockBonusResult> _withClaims(
  List<(TarockBonus, bool)> silent,
  List<TarockClaim> claims,
) {
  final announced = {
    for (final c in claims)
      if (c.bonus case final bonus?) bonus: c,
  };
  return [
    for (final MapEntry(key: bonus, value: claim) in announced.entries)
      TarockBonusResult(
        bonus,
        forDeclarer: silent.contains((bonus, claim.attacks))
            ? claim.attacks
            : !claim.attacks,
        announced: true,
        level: claim.level,
      ),
    for (final (bonus, forDeclarer) in silent)
      if (!announced.containsKey(bonus))
        TarockBonusResult(bonus, forDeclarer: forDeclarer),
  ];
}

/// Der Spieler gibt auf und zahlt jedem den Wert des Spiels.
TarockResult giveUpTarock(
  TarockContract contract,
  int declarer,
  List<TarockCard> talon,
) =>
    TarockResult(
      contract: contract,
      declarer: declarer,
      partner: null,
      thirds: List.filled(tarockPlayers, 0),
      points: _shares(-contract.giveUpValue, declarer, null),
      talon: talon,
      gaveUp: true,
    );

List<int> _shares(int units, int declarer, int? partner) => [
      for (var p = 0; p < tarockPlayers; p++)
        if (p == declarer)
          partner == null ? 3 * units : units
        else
          p == partner ? units : -units,
    ];

List<(TarockBonus, bool)> _bonuses(
  TarockResult sum,
  List<TarockTrick> tricks,
) {
  final taken = tricks.where((t) => sum.attacks(t.winner)).length;
  final valat = [
    if (taken == tricks.length) (TarockBonus.valat, true),
    if (taken == 0) (TarockBonus.valat, false),
  ];
  // Beim Farbensolo gibt es sonst keine Prämien.
  if (sum.contract.suitsOnly) return valat;
  final own = <TarockCard>[
    ...sum.discards,
    if (sum.talonForDeclarer) ...sum.talon,
    for (final t in tricks)
      if (sum.attacks(t.winner))
        for (final (_, card) in t.cards) card,
  ];
  final result = <(TarockBonus, bool)>[];
  void whole(TarockBonus bonus, int size, bool Function(TarockCard) test) {
    final count = own.where(test).length;
    if (count == size) result.add((bonus, true));
    if (count == 0) result.add((bonus, false));
  }

  whole(TarockBonus.trull, 3, (c) => c.isTrull);
  whole(TarockBonus.kings, 4, (c) => c.isKing);
  final last = tricks.last;
  if (last.cards.any((c) => c.$2 == sum.calledKing)) {
    result.add((TarockBonus.kingUltimo, sum.attacks(last.winner)));
  }
  for (final (i, bonus) in TarockBonus.birds.indexed) {
    final trick = tricks[tricks.length - 1 - i];
    for (final (player, card) in trick.cards) {
      if (!card.isTarock || card.strength != i + 1) continue;
      final made = trick.winner == player;
      // Wer den Vogel verliert, zahlt dafür.
      result.add((bonus, sum.attacks(player) == made));
    }
  }
  return result..addAll(valat);
}

/// Zählt ein Trischaken. Wer die meisten Punkte hat, zahlt. Der Talon gehört zum
/// letzten Stich.
TarockResult countTrischaken({
  required int forehand,
  required List<TarockTrick> tricks,
  required List<TarockCard> talon,
}) {
  final thirds = List.filled(tarockPlayers, 0);
  final taken = List.filled(tarockPlayers, 0);
  for (final trick in tricks) {
    thirds[trick.winner] += tarockThirds(trick.cards.map((c) => c.$2));
    taken[trick.winner]++;
  }
  thirds[tricks.last.winner] += tarockThirds(talon);
  return TarockResult(
    contract: TarockContract.trischaken,
    declarer: forehand,
    partner: null,
    thirds: thirds,
    points: trischakenPoints(thirds, taken, forehand),
    talon: talon,
  );
}

/// Der Verlierer zahlt jedem einen Punkt. Hat jemand keinen Stich gemacht
/// (Jungfrau), bekommt nur der etwas, und zwar drei. Doppelt zahlt die Vorhand
/// und auch, wer mehr als die Hälfte der Punkte hat (Bürgermeister).
List<int> trischakenPoints(List<int> thirds, List<int> tricks, int forehand) {
  final most = thirds.reduce(max);
  final points = List.filled(tarockPlayers, 0);
  final others = [
    for (var p = 0; p < tarockPlayers; p++)
      if (thirds[p] < most) p,
  ];
  final virgins = [
    for (final p in others)
      if (tricks[p] == 0) p,
  ];
  for (var loser = 0; loser < tarockPlayers; loser++) {
    if (thirds[loser] < most) continue;
    final times = (loser == forehand ? 2 : 1) * (most >= tarockNeeded ? 2 : 1);
    for (final p in virgins.isEmpty ? others : virgins) {
      final pays = times * (virgins.isEmpty ? 1 : 3);
      points[p] += pays;
      points[loser] -= pays;
    }
  }
  return points;
}
