import 'dart:math';
import 'dart:typed_data';

import 'package:card_core/card_core.dart';

import 'cards.dart';
import 'result.dart';
import 'rules.dart';
import 'view.dart';

/// Gruppen einer Hand: die Tarock und die vier Farben.
const int _groups = 5;

/// Bitmaske einer ganzen Farbe und aller Tarock.
const int _fullSuit = (1 << 8) - 1;
const int _allTarocks = (1 << tarockCount) - 1;

int _groupOf(TarockCard c) => c.isTarock ? 0 : c.suit.index + 1;

final List<int> _group = [for (final c in tarockDeck) _groupOf(c)];
final List<int> _bit = [for (final c in tarockDeck) c.strength - 1];
final List<int> _points = [for (final c in tarockDeck) c.points];
final List<int> _ids = () {
  final ids = List.filled(_groups * tarockCount, -1);
  for (final c in tarockDeck) {
    ids[_groupOf(c) * tarockCount + c.strength - 1] = c.id;
  }
  return ids;
}();

final int _pagat = tarockCard(Suit.none, 1).id;
final int _mond = tarockCard(Suit.none, 21).id;
final int _skues = tarockCard(Suit.none, 22).id;

// Gewichte, mit denen die KI ihre Karten abwägt. Ermittelt im Spiel gegen sich
// selbst: Gegenüber geschätzten Werten bringen sie der Seite, die mit ihnen
// spielt, knapp drei Punkte je Runde.

/// Wie ein Spieler nach Faustregeln spielt, in Kartenpunkten.
class TarockHabits {
  const TarockHabits({
    required this.partner,
    required this.unsure,
    required this.tarock,
    required this.highTarock,
    this.highSuit = 0,
    this.pagat = 0,
    this.draw = 0,
    this.drawMany = 0,
    this.trick = 0,
    this.trull = 0,
    this.bird = 0,
    this.ruffs = 0,
  });

  /// So spielen „Leicht“ und „Mittel“.
  static const usual = TarockHabits(
    partner: 0.25,
    unsure: 0.7,
    tarock: 2.9,
    highTarock: 2.9,
    highSuit: 0.6,
    pagat: 1.8,
    draw: 0.5,
  );

  /// So spielt „Schwer“ im Kopf weiter. Die Werte sind in vielen tausend
  /// Runden gefunden, in denen [usual] mit denselben Karten dagegenhielt.
  static const sharp = TarockHabits(
    partner: 0,
    unsure: 0.5,
    tarock: 8,
    highTarock: 11.5,
    drawMany: 1.7,
    trick: 0.5,
    trull: 2.7,
    bird: 13,
    ruffs: 4,
  );

  /// Wie oft einen ein Mitspieler übersticht, der es könnte, und einer, von dem
  /// man die Seite nicht kennt.
  final double partner, unsure;

  /// Wie ungern überhaupt irgendein und wie ungern ein hohes Tarock hergegeben
  /// wird, und dasselbe für hohe Farbkarten.
  final double tarock, highTarock, highSuit;

  /// Wie ungern der Pagat hergegeben wird.
  final double pagat;

  /// Wie gern der Spieler und sein Partner Tarock anspielen, und wie viel mehr
  /// für jedes Tarock, das sie mehr haben als die anderen.
  final double draw, drawMany;

  /// Was ein Stich mehr zählt als seine Karten, und was Pagat, Mond und Sküs
  /// darin weniger zählen als ihre fünf Punkte.
  final double trick, trull;

  /// Wie ungern man einen Vogel in dem Stich legt, in dem er zählen würde.
  final double bird;

  /// Wie gern man anspielt, was ein Gegner stechen muss.
  final double ruffs;
}

/// Beim Trischaken: wie gern man hohe Karten loswird und wie sehr man einen
/// Stich überhaupt scheut.
const double _danger = 1.5;
const double _fear = 0.5;

/// Wenn es um die Zahl der Stiche geht: was ein Stich des Spielers wert ist.
const double _goal = 10;

/// Zählt die Bits einer Gruppe, schneller als für beliebig große Zahlen.
int _count(int mask) {
  var n = mask - (mask >> 1 & 0x55555555);
  n = (n & 0x33333333) + (n >> 2 & 0x33333333);
  n = n + (n >> 4) & 0x0f0f0f0f;
  n += n >> 8;
  return n + (n >> 16) & 0x1f;
}

/// Wie wahrscheinlich unter so vielen Karten eines Spielers keine von so vielen
/// gesuchten ist, nach der Zahl der unbekannten, der gesuchten und der Karten
/// des Spielers.
final Float64List _none = () {
  final size = tarockDeck.length + 1;
  final table = Float64List(size * (tarockCount + 1) * (tarockTricks + 1));
  var i = 0;
  for (var unknown = 0; unknown < size; unknown++) {
    for (var count = 0; count <= tarockCount; count++) {
      final share = unknown == 0 ? 0.0 : max(0.0, 1 - count / unknown);
      var p = 1.0;
      for (var cards = 0; cards <= tarockTricks; cards++) {
        table[i++] = p;
        p *= share;
      }
    }
  }
  return table;
}();

/// Kompakter Spielstand fürs Ausspielen mit Faustregeln: je Spieler und Gruppe
/// eine Bitmaske. Die Regeln verwenden nur, was der Spieler am Zug wissen
/// kann. Im Browser rechnen Bits nur bis 32, deshalb ist jede Gruppe eine
/// eigene Zahl.
class TarockSim {
  TarockSim({
    required this.contract,
    required this.declarer,
    required this.toMove,
    required this.called,
    this.reserved = const {},
    this.habits = TarockHabits.usual,
  });

  /// Der Stand aus Sicht eines Spielers. Fremde Hände fehlen; das genügt für
  /// [choose].
  factory TarockSim.fromView(
    TarockView view, {
    TarockHabits habits = TarockHabits.usual,
  }) {
    final board = view.board;
    final sim = TarockSim(
      contract: board.contract!,
      declarer: board.declarer!,
      toMove: board.toMove!,
      called: board.calledKing?.id ?? -1,
      reserved: reservedIds(board.reserved),
      habits: habits,
    );
    for (final c in view.hand) {
      sim.give(view.seat, c.id);
    }
    // Der Talon und offen verlegte Karten sind nicht mehr im Spiel.
    for (final c in [...board.leftTalon, ...view.discards]) {
      sim.remove(c.id);
    }
    if (board.kingInTalon) sim.aloneKnown = true;
    // Wer etwas angesagt hat, hat damit seine Seite gezeigt.
    sim.shownPartner = board.partner ?? -1;
    for (final p in board.defenders) {
      sim.defenders |= 1 << p;
    }
    for (final trick in board.tricks) {
      for (final (player, card) in trick.cards) {
        sim
          ..note(player, card.id)
          .._addToTrick(player, card.id);
      }
      sim._clearTrick();
    }
    for (final p in board.trick) {
      sim
        ..note(p.player, p.card.id)
        .._addToTrick(p.player, p.card.id);
    }
    return sim;
  }

  static const groups = _groups;

  static Map<int, int> reservedIds(Map<TarockCard, int> reserved) => {
        for (final MapEntry(key: card, value: trick) in reserved.entries)
          card.id: trick,
      };

  /// Gruppe einer Karte: 0 sind die Tarock, danach kommen die vier Farben.
  static int groupOf(int id) => _group[id];

  /// Das Bit einer Karte in der Maske ihrer Gruppe.
  static int bitOf(int id) => _bit[id];

  final TarockContract contract;
  final int declarer;

  /// Id des gerufenen Königs, sonst −1.
  final int called;

  /// Angesagte Karten und die Stiche, für die sie bestimmt sind.
  final Map<int, int> reserved;
  final TarockHabits habits;
  int toMove;

  final List<int> hands = List.filled(tarockPlayers * _groups, 0);

  /// Karten, die nicht mehr im Spiel sind.
  final List<int> gone = List.filled(_groups, 0);

  /// Gruppen, in denen ein Spieler sicher nichts mehr hat, als Bitmaske.
  final List<int> voids = List.filled(tarockPlayers, 0);

  /// Wer den gerufenen König hat oder hatte, sobald es alle wissen.
  int shownPartner = -1;

  /// Wer sich durch eine Ansage als Gegner gezeigt hat, als Bitmaske.
  int defenders = 0;
  bool aloneKnown = false;

  /// Alle fertigen Stiche.
  final List<TarockTrick> tricks = [];
  int get tricksDone => tricks.length;

  /// Stiche des Spielers.
  int declarerTricks = 0;

  /// Ob alles gespielt oder das Spiel schon verloren ist.
  bool get isOver =>
      tricks.length == tarockTricks || contract.isLostWith(declarerTricks);

  final List<int> trick = [];
  int _led = -1;
  int _best = -1;
  int _winner = -1;
  int _lastPlayer = -1;
  int _trickPoints = 0;
  int _trull = 0;

  /// Eine Kopie zum Ausspielen.
  TarockSim copy() {
    final sim = TarockSim(
      contract: contract,
      declarer: declarer,
      toMove: toMove,
      called: called,
      reserved: reserved,
      habits: habits,
    )
      ..shownPartner = shownPartner
      ..defenders = defenders
      ..aloneKnown = aloneKnown
      ..declarerTricks = declarerTricks
      .._led = _led
      .._best = _best
      .._winner = _winner
      .._lastPlayer = _lastPlayer
      .._trickPoints = _trickPoints
      .._trull = _trull;
    sim.hands.setAll(0, hands);
    sim.gone.setAll(0, gone);
    sim.voids.setAll(0, voids);
    sim.tricks.addAll(tricks);
    sim.trick.addAll(trick);
    return sim;
  }

  void give(int player, int id) =>
      hands[player * _groups + _group[id]] |= 1 << _bit[id];

  void remove(int id) => gone[_group[id]] |= 1 << _bit[id];

  bool holds(int player, int id) =>
      id >= 0 && hands[player * _groups + _group[id]] >> _bit[id] & 1 == 1;

  /// Ob [player] sicher keine Karte der Gruppe von [id] mehr hat.
  bool isVoid(int player, int id) => voids[player] >> _group[id] & 1 == 1;

  /// Merkt sich, was alle an einer gespielten Karte sehen.
  void note(int player, int id) {
    remove(id);
    if (trick.isNotEmpty && _group[id] != _led) {
      voids[player] |= 1 << _led;
      if (_group[id] != 0) voids[player] |= 1;
    }
    if (id == called) {
      if (player == declarer) {
        aloneKnown = true;
      } else {
        shownPartner = player;
      }
    }
  }

  void _addToTrick(int player, int id) {
    if (trick.isEmpty) _led = _group[id];
    if (trick.isEmpty || _beats(id, _best)) {
      _best = id;
      _winner = player;
    }
    if (id == _pagat || id == _mond || id == _skues) {
      _trull++;
      if (_trull == 3 && (!contract.suitsOnly || _led == 0)) {
        final i = trick.indexOf(_pagat);
        _best = _pagat;
        _winner = i < 0 ? player : (player - trick.length + i) % tarockPlayers;
      }
    }
    trick.add(id);
    _lastPlayer = player;
    _trickPoints += _points[id];
  }

  void _clearTrick() {
    final first = (_lastPlayer + 1) % tarockPlayers;
    tricks.add((
      cards: [
        for (final (i, id) in trick.indexed)
          ((first + i) % tarockPlayers, tarockDeck[id]),
      ],
      winner: _winner,
    ));
    if (_winner == declarer) declarerTricks++;
    trick.clear();
    _led = _best = _winner = -1;
    _trickPoints = _trull = 0;
  }

  bool _beats(int id, int best) => _group[id] == _group[best]
      ? _bit[id] > _bit[best]
      : _group[id] == 0 && !contract.suitsOnly;

  /// Der Spieler am Zug legt die Karte [id].
  void play(int id) {
    final p = toMove;
    hands[p * _groups + _group[id]] &= ~(1 << _bit[id]);
    note(p, id);
    _addToTrick(p, id);
    if (trick.length < tarockPlayers) {
      toMove = (p + 1) % tarockPlayers;
      return;
    }
    toMove = _winner;
    _clearTrick();
  }

  /// Die erlaubten Karten des Spielers am Zug.
  List<int> legal() {
    final cards = _byRules();
    if (reserved.isEmpty || cards.length == 1) return cards;
    final free = <int>[];
    for (final id in cards) {
      final trick = reserved[id];
      if (trick == tricksDone) return [id];
      if (trick == null || trick < tricksDone) free.add(id);
    }
    if (free.isNotEmpty) return free;
    return [cards.reduce((a, b) => _bit[b] > _bit[a] ? b : a)];
  }

  /// Was erlaubt wäre, wenn nichts angesagt ist.
  List<int> _byRules() {
    final own = toMove * _groups;
    final result = <int>[];
    void add(int group, int mask) {
      for (var m = mask; m != 0; m &= m - 1) {
        result.add(_ids[group * tarockCount + lowestBit(m)]);
      }
    }

    final negative = contract.negative;
    var tarocks = hands[own];
    // Der Pagat bleibt bei einem negativen Spiel das letzte Tarock.
    if (negative && tarocks & (tarocks - 1) != 0) tarocks &= ~1;
    if (trick.isEmpty) {
      for (var g = 1; g < _groups; g++) {
        add(g, hands[own + g]);
      }
      // Beim Farbensolo spielt man Tarock nur an, wenn sonst nichts da ist.
      if (!contract.suitsOnly || result.isEmpty) add(0, tarocks);
      return result;
    }
    final same = _led == 0 ? tarocks : hands[own + _led];
    final group = same != 0 ? _led : 0;
    final cards = same != 0 ? same : tarocks;
    if (cards == 0) {
      for (var g = 1; g < _groups; g++) {
        add(g, hands[own + g]);
      }
      return result;
    }
    if (negative) {
      final beating = group == _group[_best]
          ? cards & ~((1 << _bit[_best] + 1) - 1)
          : group == 0
              ? cards
              : 0;
      add(group, beating != 0 ? beating : cards);
    } else {
      add(group, cards);
    }
    return result;
  }

  // --- Faustregeln ---------------------------------------------------------

  /// 1 für Mitspieler, −1 für Gegner, 0, wenn [me] es noch nicht wissen kann.
  int relation(int me, int other) {
    if (!contract.hasDeclarer) return -1;
    if (called < 0 || aloneKnown) {
      return me == declarer || other == declarer ? -1 : 1;
    }
    if (shownPartner >= 0) {
      return _attacks(me) == _attacks(other) ? 1 : -1;
    }
    if (holds(me, called)) return me != declarer && other == declarer ? 1 : -1;
    if (me != declarer && other == declarer) return -1;
    if (defenders >> other & 1 == 1) return me == declarer ? -1 : 1;
    // Wer die Farbe nicht mehr hat, hat auch den König nicht.
    final suit = 1 << _group[called];
    if (voids[other] & suit != 0) return me == declarer ? -1 : 1;
    final suspects = [
      for (var p = 0; p < tarockPlayers; p++)
        if (p != me &&
            p != declarer &&
            voids[p] & suit == 0 &&
            defenders >> p & 1 == 0)
          p,
    ];
    if (suspects.length == 1 && contract.exchange > 0) {
      return me == declarer ? 1 : -1;
    }
    return 0;
  }

  bool _attacks(int p) => p == declarer || p == shownPartner;

  /// Die Karte, die der Spieler am Zug nach Faustregeln legt.
  int choose() {
    final cards = legal();
    if (cards.length == 1) return cards.single;
    _look();
    var best = cards.first;
    var bestValue = double.negativeInfinity;
    for (final id in cards) {
      final value = _valueOf(id, toMove, _relations, _out, _unknown);
      if (value > bestValue) {
        bestValue = value;
        best = id;
      }
    }
    return best;
  }

  /// Was die Faustregeln von den Karten [ids] halten.
  List<double> rate(List<int> ids) {
    _look();
    return [
      for (final id in ids) _valueOf(id, toMove, _relations, _out, _unknown),
    ];
  }

  // Was der Spieler am Zug von den anderen weiß.
  final List<int> _relations = List.filled(tarockPlayers, 0);
  final List<int> _out = List.filled(_groups, 0);
  int _unknown = 0;

  void _look() {
    final me = toMove;
    for (var p = 0; p < tarockPlayers; p++) {
      _relations[p] = p == me ? 1 : relation(me, p);
    }
    // Unbekannte Karten, wie dieser Spieler sie sieht.
    _unknown = 0;
    for (var g = 0; g < _groups; g++) {
      _out[g] = (g == 0 ? _allTarocks : _fullSuit) &
          ~gone[g] &
          ~hands[me * _groups + g];
      _unknown += _count(_out[g]);
    }
  }

  double _valueOf(
    int id,
    int me,
    List<int> relations,
    List<int> out,
    int unknown,
  ) {
    final leads = trick.isEmpty;
    final takes = leads || _beats(id, _best);
    final best = takes ? id : _best;
    final led = leads ? _group[id] : _led;
    final after = tarockPlayers - 1 - trick.length;
    final cardsEach = tarockTricks - tricksDone;

    // Wie wahrscheinlich die beste Karte liegen bleibt und wem der Stich sonst
    // gehört.
    var stays = 1.0;
    var mine = 0.0;
    for (var i = 1; i <= after; i++) {
      final q = (me + i) % tarockPlayers;
      final beaten = _chanceToBeat(q, best, led, out, unknown, cardsEach) *
          switch (relations[q] * (takes ? 1 : relations[_winner])) {
            1 => habits.partner,
            0 => habits.unsure,
            _ => 1.0,
          };
      mine += stays * beaten * (contract.negative ? 0 : relations[q]);
      stays *= 1 - beaten;
    }
    final group = _group[id];
    final points = _points[id];
    final height = _heightOf(id, out);
    if (contract.goal case final goal?) {
      // Wie wahrscheinlich der Stich dem Spieler gehört.
      final his = me == declarer
          ? (takes ? stays : 0.0)
          : after > 0 && !trickHas(declarer)
              ? _chanceToBeat(declarer, best, led, out, unknown, cardsEach)
              : !takes && _winner == declarer
                  ? stays
                  : 0.0;
      if (me != declarer) {
        // Kleine Karten braucht man noch, um den Spieler stechen zu lassen.
        return _goal * his + _danger * height;
      }
      return _danger * height +
          (declarerTricks < goal ? _goal * his : -_goal * his);
    }
    if (contract.negative) {
      final risk = takes ? stays : 0.0;
      return -risk * (_trickPoints + points + _fear) +
          _danger * height +
          (1 - risk) * points * 0.5;
    }
    mine += stays * (takes ? 1 : relations[_winner]);
    var value = mine * (_trickPoints + points - 1 + _extraStake(id));
    if (contract.suitsOnly && group == 0) {
      // Sticht nicht, zählt aber: Pagat, Mond und Sküs gehen an die eigene
      // Seite.
      return value;
    }
    if (group == 0) {
      value -= habits.tarock + habits.highTarock * height;
      if (id == _pagat) value -= habits.pagat;
      // Ein Vogel in seinem Stich: Den legt man nur, wenn man muss.
      final left = tarockTricks - 1 - tricksDone;
      if (left < TarockBonus.birds.length && _bit[id] == left) {
        value -= habits.bird;
      }
      if (leads && (me == declarer || holds(me, called))) {
        value += habits.draw +
            habits.drawMany *
                (_count(hands[me * _groups]) - _count(out[0]) / 3);
      }
    } else {
      value -= habits.highSuit * height;
      if (leads && habits.ruffs != 0) {
        for (var q = 0; q < tarockPlayers; q++) {
          // Wer die Farbe nicht mehr hat, muss stechen.
          if (q != me && voids[q] >> group & 1 == 1 && voids[q] & 1 == 0) {
            value -= relations[q] * habits.ruffs;
          }
        }
      }
    }
    return value;
  }

  /// Um wie viel mehr oder weniger als seine Punkte der Stich zählt, wenn auch
  /// [id] dabei liegt.
  double _extraStake(int id) {
    var trull = _isTrull(id) ? 1 : 0;
    for (final c in trick) {
      if (_isTrull(c)) trull++;
    }
    return habits.trick - habits.trull * trull;
  }

  static bool _isTrull(int id) => id == _pagat || id == _mond || id == _skues;

  /// Ob [player] im laufenden Stich schon gelegt hat.
  bool trickHas(int player) =>
      trick.isNotEmpty && (player - _leader) % tarockPlayers < trick.length;

  int get _leader => (toMove - trick.length) % tarockPlayers;

  /// Anteil der fremden Karten dieser Gruppe, die [id] schlägt.
  double _heightOf(int id, List<int> out) {
    final others = out[_group[id]];
    if (others == 0) return 1;
    return _count(others & ((1 << _bit[id]) - 1)) / _count(others);
  }

  double _chanceToBeat(
    int q,
    int best,
    int led,
    List<int> out,
    int unknown,
    int cards,
  ) {
    // Keine von [count] Karten unter den [cards] Karten von q.
    double none(int count) => _none[
        (unknown * (tarockCount + 1) + count) * (tarockTricks + 1) + cards];

    if (unknown == 0) return 0;
    final isVoid = voids[q] >> led & 1 == 1;
    final noTarock = voids[q] & 1 == 1;
    final bestGroup = _group[best];
    final tarocksAbove = noTarock
        ? 0
        : bestGroup == 0
            ? _count(out[0] & ~((1 << _bit[best] + 1) - 1))
            : _count(out[0]);
    if (led == 0) return 1 - none(tarocksAbove);
    if (contract.suitsOnly) {
      if (isVoid || bestGroup != led) return 0;
      return 1 - none(_count(out[led] & ~((1 << _bit[best] + 1) - 1)));
    }
    final noneLed = isVoid ? 1.0 : none(_count(out[led]));
    final ruffs = noneLed * (1 - none(tarocksAbove));
    if (bestGroup != led || isVoid) return ruffs;
    final above = _count(out[led] & ~((1 << _bit[best] + 1) - 1));
    return ruffs + (1 - none(above));
  }
}
