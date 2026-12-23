import 'dart:async';
import 'dart:math';

import 'package:clock/clock.dart';

import 'link.dart';
import 'protocol.dart';
import 'table_game.dart';
import 'taunts.dart';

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

  /// Wann der letzte Spruch kam, nach der Uhr des Tisches.
  Duration? lastTaunt;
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
    required TableGame game,
    this.grace = const Duration(seconds: 20),
    this.pace = normalPace,
    Random? random,
  })  : _size = size,
        _game = game,
        _random = random ?? Random();

  static double normalPace() => 1;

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

  /// So lange wartet der Tisch auf jemanden ohne Verbindung.
  final Duration grace;

  /// Faktor für die Pausen zwischen KI-Zügen, 0 = ohne Pause.
  final double Function() pace;
  final Random _random;

  int _size;
  TableGame _game;

  /// Sitzordnung im Uhrzeigersinn, der Gastgeber zuerst.
  final List<_Person> _people = [];
  TableMatch? _match;
  List<String> _names = const [];

  /// Wer während der Partie wo sitzt; `null` ist die KI.
  List<_Person?> _seats = const [];

  /// Wunschpartner des Gastgebers; `null` heißt: der erste Gast.
  _Person? _partner;
  bool _botPartner = false;

  int _pacedEvents = 0;

  /// Bis dahin sind die Geräte noch mit dem Abspielen der Züge beschäftigt.
  final Stopwatch _clock = clock.stopwatch()..start();
  Duration _busyUntil = Duration.zero;

  Timer? _graceTimer;
  Timer? _botTimer;
  Timer? _replyTimer;

  /// Zählt Stände, damit ein überholter KI-Zug verworfen wird.
  int _version = 0;
  bool _closed = false;

  int get size => _size;
  TableGame get game => _game;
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
    final seat = _seats.indexOf(person);
    if (message is TauntMessage) {
      _taunt(person, seat, message.taunt);
      return;
    }
    try {
      // Ist der Zug überholt, klärt der aktuelle Stand unten die Lage.
      if (message is MoveMessage && message.at == match.time) {
        match.move(seat, message);
      }
    } on IllegalMoveException {
      // Ebenso.
    } on ArgumentError {
      // Karten nicht auf der Hand oder falsche Anzahl.
    } on StateError {
      // Dieser Zug ist gerade nicht an der Reihe.
    }
    _changed();
  }

  // --- Sprüche -------------------------------------------------------------

  /// So lange muss jeder zwischen zwei Sprüchen warten.
  static const _tauntPause = Duration(seconds: 2);

  void _taunt(_Person person, int seat, Taunt taunt) {
    final now = _clock.elapsed;
    final last = person.lastTaunt;
    if (last != null && now - last < _tauntPause) return;
    person.lastTaunt = now;
    _say(seat, taunt);
    final bots = [
      for (final (s, p) in _seats.indexed)
        if (p == null) s,
    ];
    final reply = replyToTaunt(taunt, bots, _random);
    if (reply == null) return;
    _replyTimer?.cancel();
    _replyTimer = Timer(
      tauntReplyTime * pace(),
      () => _say(reply.seat, reply.taunt),
    );
  }

  void _say(int speaker, Taunt taunt) {
    // Die Partie kann inzwischen vorbei sein; dann sitzt niemand mehr hier.
    for (final (seat, person) in _seats.indexed) {
      person?.link?.send(
        SaidMessage((speaker - seat + _size) % _size, taunt).toJson(),
      );
    }
  }

  // --- Tasten des Gastgebers -----------------------------------------------

  /// Ändert die Zahl der Plätze, aber nie unter die Zahl der Menschen.
  void resize(int size) {
    if (isPlaying) return;
    _size = size.clamp(max(_game.minSize, _people.length), _game.maxSize);
    _game = _game.resized(_size);
    _changed();
  }

  /// Bestimmt, wer mit dem Gastgeber zusammenspielt: ein Index in
  /// [LobbyView.people] oder `null` für die KI, solange ein Platz frei ist.
  void choosePartner(int? person) {
    if (isPlaying || !_game.hasPartners) return;
    if (person != null && (person < 1 || person >= _people.length)) return;
    _botPartner = person == null;
    _partner = person == null ? null : _people[person];
    _changed();
  }

  _Person? get _hostPartner {
    if (!_game.hasPartners || _people.length < 2) return null;
    if (_botPartner && _people.length < _size) return null;
    return _people.contains(_partner) ? _partner : _people[1];
  }

  /// Verteilt die Menschen auf die Plätze. Partner sitzen einander gegenüber.
  List<_Person?> _seating() {
    final seats = List<_Person?>.filled(_size, null);
    final partner = _hostPartner;
    final opposite = _size ~/ 2;
    if (partner != null) seats[opposite] = partner;
    final free = [
      for (var s = 0; s < _size; s++)
        if (!_game.hasPartners || s != opposite) s,
    ];
    for (final (i, p) in _people.where((p) => p != partner).indexed) {
      seats[free[i]] = p;
    }
    return seats;
  }

  void start() {
    if (isPlaying || _people.isEmpty) return;
    final taken = {for (final p in _people) p.name.toLowerCase()};
    final botNames =
        _botNames.where((n) => !taken.contains(n.toLowerCase())).iterator;
    _seats = _seating();
    _names = [
      for (final p in _seats) p?.name ?? (botNames..moveNext()).current,
    ];
    _match = _game.begin(_size, _random);
    _beginRound();
  }

  void nextRound() {
    if (_match?.isRoundOver ?? false) _beginRound();
  }

  /// Nach der Partie zurück in den Warteraum, damit alle weiterspielen und
  /// neue Gäste dazukommen können.
  void backToLobby() {
    if (!(_match?.isOver ?? false)) return;
    _match = null;
    _seats = const [];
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
    _replyTimer?.cancel();
    for (final p in _people.toList()) {
      p.link
        ?..send(const ClosedMessage().toJson())
        ..close();
    }
  }

  // --- Ablauf --------------------------------------------------------------

  void _beginRound() {
    _match!.nextRound();
    _pacedEvents = 0;
    // Zeit zum Austeilen.
    _busyUntil = _clock.elapsed + const Duration(milliseconds: 700) * pace();
    _changed();
  }

  bool _isBot(int seat) {
    final person = _seats[seat];
    return person == null || person.left || person.replaced;
  }

  bool _isAway(int seat) => !_isBot(seat) && _seats[seat]!.link == null;

  List<SeatInfo> _seatInfos() => [
        for (var s = 0; s < _size; s++)
          SeatInfo(
            _names[s],
            _seats[s] == null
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
    match.settle(_isBot);
    _noteEvents(match);
    final infos = _seatInfos();
    for (final (seat, person) in _seats.indexed) {
      person?.link?.send(
        SnapshotMessage(_game.id, match.view(seat, infos)).toJson(),
      );
    }
    _waitForAway(match);
    _maybeBotTurn(match);
  }

  void _sendLobby() {
    final partner = _hostPartner;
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
          LobbyView(
            people: people,
            you: i,
            size: _size,
            game: _game.id,
            rules: _game.rules,
            partner: partner == null ? null : _people.indexOf(partner),
          ),
        ).toJson(),
      );
    }
  }

  /// Schätzt, wie lange die Geräte neue Ereignisse abspielen. Die KI wartet
  /// so lange, sonst liefe sie der Anzeige davon.
  void _noteEvents(TableMatch match) {
    final start = _busyUntil > _clock.elapsed ? _busyUntil : _clock.elapsed;
    _busyUntil = start + match.displayTime(_pacedEvents) * pace();
    _pacedEvents = match.time.$2;
  }

  void _waitForAway(TableMatch match) {
    if (!match.awaited.any(_isAway)) {
      _graceTimer?.cancel();
      _graceTimer = null;
      return;
    }
    // Läuft schon: Andere Änderungen verlängern die Wartezeit nicht.
    _graceTimer ??= Timer(grace, () {
      _graceTimer = null;
      for (final seat in match.awaited.where(_isAway).toList()) {
        _seats[seat]!.replaced = true;
      }
      _changed();
    });
  }

  void _maybeBotTurn(TableMatch match) {
    _botTimer?.cancel();
    final seat = match.toMove;
    if (seat == null || !_isBot(seat)) return;
    final version = _version;
    final wait = _busyUntil - _clock.elapsed + _botPause * pace();
    _botTimer = Timer(wait.isNegative ? Duration.zero : wait, () async {
      final play = await match.think(seat);
      if (_closed || version != _version) return;
      play();
      _changed();
    });
  }

  static const _botPause = Duration(milliseconds: 350);
}
