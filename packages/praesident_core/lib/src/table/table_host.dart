import 'dart:async';
import 'dart:math';

import '../ai/bot.dart';
import '../cards.dart';
import '../match.dart';
import '../round.dart';
import '../settings.dart';
import 'link.dart';
import 'protocol.dart';

/// Ein Mensch am Tisch.
class _Person {
  _Person(this.name, this.token);
  final String name;
  final String token;
  TableLink? link;

  /// Hat den Tisch absichtlich verlassen.
  bool left = false;

  /// War zu lange weg: die KI spielt, bis die Verbindung wieder steht.
  bool replaced = false;
}

/// Leitet eine Partie für mehrere Geräte: Nur hier liegen alle Karten, und
/// nur hier werden Züge geprüft. Läuft auf dem Handy des Gastgebers und
/// kennt den Transportweg nicht.
///
/// Der Gastgeber setzt sich mit der ersten [connect]-Verbindung selbst an
/// den Tisch. Freie Plätze übernimmt die KI.
class TableHost {
  TableHost({
    required int size,
    required RuleSettings rules,
    required this.createBot,
    this.think = _thinkNow,
    this.grace = const Duration(seconds: 20),
    this.pace = 1,
    Random? random,
  })  : _size = size,
        _rules = rules,
        _random = random ?? Random();

  static const minSize = 3;
  static const maxSize = 8;

  static Future<BotMove> _thinkNow(Bot bot, PlayerView view) async =>
      bot.chooseMove(view);

  static const _botNames = [
    'Resi',
    'Franz',
    'Lisl',
    'Toni',
    'Vroni',
    'Sepp',
    'Gretl',
    'Poldi',
    'Mitzi',
    'Xaver',
    'Zenzi',
    'Hansl',
    'Burgi',
    'Loisl',
  ];

  final Bot Function() createBot;
  final Future<BotMove> Function(Bot bot, PlayerView view) think;

  /// So lange wartet der Tisch auf jemanden ohne Verbindung.
  final Duration grace;

  /// Faktor für die Pausen zwischen KI-Zügen, 0 = ohne Pause.
  final double pace;
  final Random _random;

  int _size;
  RuleSettings _rules;

  /// Sitzordnung im Uhrzeigersinn, der Gastgeber zuerst.
  final List<_Person> _people = [];
  Match? _match;
  List<Bot> _bots = const [];
  List<String> _names = const [];
  int _pacedEvents = 0;

  /// Bis dahin sind die Geräte noch mit dem Abspielen der Züge beschäftigt.
  final Stopwatch _clock = Stopwatch()..start();
  Duration _busyUntil = Duration.zero;

  Timer? _graceTimer;
  Timer? _botTimer;

  /// Zählt Stände, damit ein überholter KI-Zug verworfen wird.
  int _version = 0;
  bool _closed = false;

  int get size => _size;
  int get peopleCount => _people.length;
  bool get isPlaying => _match != null;

  /// Verbindet ein Gerät mit dem Tisch.
  void connect(TableLink link) {
    if (_closed) {
      link.close();
      return;
    }
    _Person? person;
    link.messages.listen(
      (json) {
        final PlayerMessage message;
        try {
          message = PlayerMessage.parse(json);
        } on FormatException {
          return;
        }
        if (message is HelloMessage) {
          person ??= _welcome(link, message);
          return;
        }
        final p = person;
        // Nach einer Neuverbindung zählt die alte Leitung nicht mehr.
        if (p == null || !identical(p.link, link)) return;
        _handle(p, message);
      },
      onError: (Object _) {},
      onDone: () {
        final p = person;
        if (p != null && identical(p.link, link)) _lost(p);
      },
    );
  }

  _Person? _welcome(TableLink link, HelloMessage hello) {
    _Person? refuse(Rejection reason) {
      link
        ..send(RejectedMessage(reason).toJson())
        ..close();
      return null;
    }

    if (hello.version != tableProtocolVersion) return refuse(Rejection.version);
    final known = _people.where((p) => p.token == hello.token).firstOrNull;
    if (known != null) {
      final old = known.link;
      known
        ..link = link
        ..left = false
        ..replaced = false;
      old
        ?..send(const RejectedMessage(Rejection.elsewhere).toJson())
        ..close();
      _changed();
      return known;
    }
    if (isPlaying) return refuse(Rejection.running);
    if (_people.length >= _size) return refuse(Rejection.full);
    final person = _Person(_uniqueName(hello.name), hello.token)..link = link;
    _people.add(person);
    _changed();
    return person;
  }

  String _uniqueName(String wish) {
    var base = cleanName(wish);
    if (base.isEmpty) base = 'Gast';
    final taken = {for (final p in _people) p.name.toLowerCase()};
    var name = base;
    for (var i = 2; taken.contains(name.toLowerCase()); i++) {
      final room = maxNameLength - ' $i'.length;
      name = '${String.fromCharCodes(base.runes.take(room)).trim()} $i';
    }
    return name;
  }

  void _lost(_Person person) {
    if (_closed) return;
    person.link = null;
    // Vor der Partie wird der Platz gleich wieder frei. Der Gastgeber sitzt
    // immer am Tisch.
    if (!isPlaying && person != _people.first) _people.remove(person);
    _changed();
  }

  void _handle(_Person person, PlayerMessage message) {
    if (message is LeaveMessage) {
      final link = person.link;
      person
        ..left = true
        ..link = null;
      link?.close();
      if (!isPlaying) _people.remove(person);
      _changed();
      return;
    }
    final match = _match;
    if (match == null) return;
    final seat = _people.indexOf(person);
    MoveTime now() => (match.roundNumber, match.round?.events.length ?? 0);
    try {
      switch (message) {
        case PlayMessage(:final at, :final cards) when at == now():
          match.round?.play(seat, _cards(match, seat, cards));
        case PassMessage(:final at) when at == now():
          match.round?.pass(seat);
        case ReturnMessage(:final at, :final cards) when at == now():
          match.returnCards(seat, _cards(match, seat, cards));
        default:
          // Überholter Zug: Der aktuelle Stand unten klärt die Lage.
          break;
      }
    } on IllegalMoveException {
      // Ebenso.
    } on ArgumentError {
      // Karten nicht auf der Hand oder falsche Anzahl.
    } on StateError {
      // Gerade ist kein Kartentausch.
    }
    _changed();
  }

  List<Card> _cards(Match match, int seat, List<int> ids) {
    final hand = {for (final c in match.hand(seat)) c.id: c};
    return [
      for (final id in ids)
        hand[id] ?? (throw ArgumentError('Karte $id nicht auf der Hand')),
    ];
  }

  // --- Tasten des Gastgebers -----------------------------------------------

  /// Ändert die Zahl der Plätze, aber nie unter die Zahl der Menschen.
  void resize(int size) {
    if (isPlaying) return;
    _size = size.clamp(max(minSize, _people.length), maxSize);
    _rules = _rules.copyWith(packs: RuleSettings.suggestedPacks(_size));
    _changed();
  }

  void start() {
    if (isPlaying || _people.isEmpty) return;
    final taken = {for (final p in _people) p.name.toLowerCase()};
    _names = [
      for (final p in _people) p.name,
      ..._botNames
          .where((n) => !taken.contains(n.toLowerCase()))
          .take(_size - _people.length),
    ];
    _bots = [for (var i = 0; i < _size; i++) createBot()];
    _match = Match(
      playerCount: _size,
      settings: _rules,
      firstDealer: _random.nextInt(_size),
      random: _random,
    );
    _beginRound();
  }

  void nextRound() {
    if (_match?.phase == MatchPhase.roundOver) _beginRound();
  }

  /// Nach der Partie zurück in den Warteraum, damit alle weiterspielen und
  /// neue Gäste dazukommen können.
  void backToLobby() {
    if (_match?.phase != MatchPhase.matchOver) return;
    _match = null;
    final host = _people.first;
    _people.removeWhere((p) => p != host && p.link == null);
    _changed();
  }

  /// Schließt den Tisch für alle.
  void close() {
    if (_closed) return;
    _closed = true;
    _graceTimer?.cancel();
    _botTimer?.cancel();
    for (final p in _people.toList()) {
      p.link
        ?..send(const ClosedMessage().toJson())
        ..close();
    }
  }

  // --- Ablauf --------------------------------------------------------------

  void _beginRound() {
    _match!.startNextRound();
    _pacedEvents = 0;
    // Zeit zum Austeilen.
    _busyUntil = _clock.elapsed + const Duration(milliseconds: 700) * pace;
    _changed();
  }

  bool _isBot(int seat) =>
      seat >= _people.length || _people[seat].left || _people[seat].replaced;

  bool _isAway(int seat) => !_isBot(seat) && _people[seat].link == null;

  List<SeatInfo> _seatInfos() => [
        for (var s = 0; s < _size; s++)
          SeatInfo(
            _names[s],
            s >= _people.length
                ? SeatStatus.bot
                : _isBot(s)
                    ? SeatStatus.replaced
                    : _isAway(s)
                        ? SeatStatus.away
                        : SeatStatus.present,
          ),
      ];

  /// Nach jeder Änderung: Runde auswerten, alle benachrichtigen und die KI
  /// oder die Wartezeit für Abwesende anstoßen.
  void _changed() {
    if (_closed) return;
    _version++;
    final match = _match;
    if (match == null) {
      _graceTimer?.cancel();
      _graceTimer = null;
      _sendLobby();
      return;
    }
    if (match.phase == MatchPhase.exchange) {
      for (final ex in match.pendingReturns) {
        if (!_isBot(ex.to)) continue;
        match.returnCards(
          ex.to,
          _bots[ex.to].chooseReturnCards(match.hand(ex.to), ex.count),
        );
      }
    }
    match.checkRoundEnd();
    _noteEvents(match);
    final infos = _seatInfos();
    for (final (seat, person) in _people.indexed) {
      person.link?.send(
        SnapshotMessage(TableSnapshot.of(match, infos, seat)).toJson(),
      );
    }
    _waitForAway(match);
    _maybeBotTurn(match);
  }

  void _sendLobby() {
    final people = [
      for (final p in _people)
        SeatInfo(
          p.name,
          p.link == null ? SeatStatus.away : SeatStatus.present,
        ),
    ];
    for (final (i, person) in _people.indexed) {
      person.link?.send(
        LobbyMessage(
          LobbyView(people: people, you: i, size: _size, rules: _rules),
        ).toJson(),
      );
    }
  }

  /// Schätzt, wie lange die Geräte neue Ereignisse abspielen. Die KI wartet
  /// so lange, sonst liefe sie der Anzeige davon.
  void _noteEvents(Match match) {
    final events = match.round?.events ?? const <RoundEvent>[];
    var time = _busyUntil > _clock.elapsed ? _busyUntil : _clock.elapsed;
    for (final e in events.skip(_pacedEvents)) {
      final ms = switch (e) {
        PlayedEvent() => 650,
        PassedEvent(:final automatic) => automatic ? 380 : 480,
        TrickWonEvent() => 1150,
        FinishedEvent() => 500,
      };
      time += Duration(milliseconds: ms) * pace;
    }
    _pacedEvents = events.length;
    _busyUntil = time;
  }

  /// Plätze, auf die der Tisch gerade wartet.
  Iterable<int> _awaited(Match match) => switch (match.phase) {
        MatchPhase.exchange => match.pendingReturns.map((e) => e.to),
        MatchPhase.playing => [match.round!.toMove],
        _ => const [],
      };

  void _waitForAway(Match match) {
    if (!_awaited(match).any(_isAway)) {
      _graceTimer?.cancel();
      _graceTimer = null;
      return;
    }
    // Läuft schon: Andere Änderungen verlängern die Wartezeit nicht.
    _graceTimer ??= Timer(grace, () {
      _graceTimer = null;
      for (final seat in _awaited(match).where(_isAway).toList()) {
        _people[seat].replaced = true;
      }
      _changed();
    });
  }

  void _maybeBotTurn(Match match) {
    _botTimer?.cancel();
    if (match.phase != MatchPhase.playing) return;
    final round = match.round!;
    final seat = round.toMove;
    if (!_isBot(seat)) return;
    final version = _version;
    final wait = _busyUntil - _clock.elapsed + _botPause * pace;
    _botTimer = Timer(wait.isNegative ? Duration.zero : wait, () async {
      final view = PlayerView.fromRound(round, seat);
      final move = await think(_bots[seat], view);
      if (_closed || version != _version) return;
      if (move.isPass) {
        round.pass(seat);
      } else {
        round.play(seat, move.cards!);
      }
      _changed();
    });
  }

  static const _botPause = Duration(milliseconds: 350);
}
