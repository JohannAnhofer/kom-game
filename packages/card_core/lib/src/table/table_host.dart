import 'dart:async';
import 'dart:math';

import 'package:clock/clock.dart';

import '../language.dart';
import 'link.dart';
import 'pictures.dart';
import 'protocol.dart';
import 'table_game.dart';
import 'taunts.dart';

/// So lange wird am Beginn jeder Runde gemischt.
const tableShuffleTime = Duration(milliseconds: 800);

/// Danach ist so lange Zeit zum Austeilen und Umschauen.
const tableDealTime = Duration(milliseconds: 700);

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

  /// Eine Figur oder die Kennung von [photo].
  String? picture;
  String? photo;

  /// Hat auf der jetzigen Verbindung schon ein Bild geschickt.
  bool introduced = false;

  /// Wann der letzte Spruch kam, nach der Uhr des Tisches.
  Duration? lastTaunt;
}

/// Leitet eine Partie für mehrere Geräte: Nur hier liegen alle Karten, und
/// nur hier werden Züge geprüft. Läuft auf dem Handy des Gastgebers oder auf
/// dem Online-Server und kennt den Transportweg nicht.
///
/// Der Gastgeber setzt sich mit der ersten [connect]-Verbindung selbst an
/// den Tisch, oder sein Gerät zeigt mit [watch] nur den Tisch. Freie Plätze
/// übernimmt die KI.
class TableHost {
  TableHost({
    required int size,
    required TableGame game,
    this.grace = const Duration(seconds: 20),
    this.pace = normalPace,
    this.hostGrace,
    this.code,
    this.reservedFace,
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

  /// So lange bleibt jemand ohne Verbindung während der Partie Gastgeber,
  /// bevor der Nächste übernimmt. Im Warteraum gilt das Fünffache: Wer den
  /// Tischcode gerade in einer anderen App verschickt, soll den Tisch nicht
  /// verlieren. `null`, wenn der Gastgeber nie wechselt, weil der Tisch auf
  /// seinem Handy läuft.
  final Duration? hostGrace;

  /// Code des Tisches auf dem Online-Server.
  final String? code;

  /// Diese Figur bekommt die KI nicht, weil jemand auf diesem Gerät sie hat.
  final String? reservedFace;

  /// Faktor für die Pausen zwischen KI-Zügen, 0 = ohne Pause.
  final double Function() pace;
  final Random _random;

  int _size;
  TableGame _game;

  /// Alle Menschen, der Gastgeber zuerst. Vor der Partie zugleich die
  /// Sitzordnung im Uhrzeigersinn.
  final List<_Person> _people = [];

  /// Geräte ohne eigenen Platz, z. B. der Fernseher, auf dem der Tisch läuft.
  final List<TableLink> _watchers = [];
  TableMatch? _match;
  List<String> _names = const [];

  /// Wer während der Partie wo sitzt; `null` ist die KI.
  List<_Person?> _seats = const [];

  /// Die Figuren der KI, nach Plätzen.
  List<String> _faces = const [];
  int _photoCount = 0;

  /// Welche Fotos schon über eine Leitung gegangen sind.
  final Expando<Set<String>> _sentPhotos = Expando();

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
  Timer? _hostTimer;

  /// Der Gastgeber ist schon zu lange weg.
  bool _hostOverdue = false;

  /// Zählt Stände, damit ein überholter KI-Zug verworfen wird.
  int _version = 0;
  bool _closed = false;

  int get size => _size;
  TableGame get game => _game;
  int get peopleCount => _people.length;
  bool get isPlaying => _match != null;

  /// Gerade ist niemand verbunden.
  bool get isDeserted => _people.every((p) => p.link == null);

  /// Niemand will an den Tisch zurück.
  bool get isAbandoned => _people.every((p) => p.left);

  /// Zeigt den Tisch auf dem Gerät, auf dem er läuft, ohne dass es mitspielt.
  /// Es sieht nur, was alle sehen, und hat die Tasten des Gastgebers.
  void watch(TableLink link) {
    if (_closed) {
      link.close();
      return;
    }
    _watchers.add(link);
    link.messages.listen(
      (json) {
        if (PlayerMessage.parse(json) case final HostCommand command) {
          _command(command);
        }
      },
      onError: (Object _) {},
      onDone: () => _watchers.remove(link),
    );
    _changed();
  }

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
        ..introduced = false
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
    if (base.isEmpty) base = tr('Gast', 'Guest');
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
    // immer am Tisch, außer der Tisch läuft auf einem Gerät ohne Platz.
    if (!isPlaying && (person != _people.first || _watchers.isNotEmpty)) {
      _people.remove(person);
    }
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
    if (message is HostCommand) {
      if (identical(person, _people.first)) _command(message);
      return;
    }
    if (message is PictureMessage) {
      _introduce(person, message.picture);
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

  // --- Bilder --------------------------------------------------------------

  void _introduce(_Person person, String picture) {
    if (person.introduced || !isPicture(picture)) return;
    person.introduced = true;
    // Nach einer Neuverbindung kommt meist dasselbe noch einmal.
    if (picture == (person.photo ?? person.picture)) return;
    final photo = isPhoto(picture) ? picture : null;
    person
      ..photo = photo
      ..picture = photo == null ? picture : 'photo${++_photoCount}';
    _changed();
  }

  /// Schickt [link] die Fotos, auf die der nächste Stand verweist.
  void _sendPhotos(TableLink link) {
    final sent = _sentPhotos[link] ??= {};
    for (final person in _people) {
      if (person.photo case final photo? when sent.add(person.picture!)) {
        link.send(PhotoMessage(person.picture!, photo).toJson());
      }
    }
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
    if (_seats.isEmpty) return;
    for (final link in _watchers) {
      link.send(SaidMessage(speaker, taunt).toJson());
    }
  }

  // --- Tasten des Gastgebers -----------------------------------------------

  void _command(HostCommand command) {
    switch (command.action) {
      case HostAction.resize:
        if (command.value case final size?) resize(size);
      case HostAction.partner:
        choosePartner(command.value);
      case HostAction.start:
        start();
      case HostAction.nextRound:
        nextRound();
      case HostAction.lobby:
        backToLobby();
    }
  }

  /// Gibt die Rolle des Gastgebers weiter, wenn er gegangen oder zu lange weg
  /// ist. Sonst könnte niemand die nächste Runde starten.
  void _checkHost() {
    final wait = hostGrace;
    if (wait == null || _people.isEmpty) return;
    final host = _people.first;
    if (host.link != null) {
      _hostTimer?.cancel();
      _hostTimer = null;
      _hostOverdue = false;
      return;
    }
    if (!host.left && !_hostOverdue) {
      _hostTimer ??= Timer(isPlaying ? wait : wait * 5, () {
        _hostTimer = null;
        _hostOverdue = true;
        _changed();
      });
      return;
    }
    final next = _people.where((p) => p.link != null).firstOrNull;
    if (next == null) return;
    _hostTimer?.cancel();
    _hostTimer = null;
    _hostOverdue = false;
    _people
      ..remove(next)
      ..insert(0, next);
    if (!isPlaying) _people.remove(host);
  }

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
    // Nicht der Gastgeber selbst, falls er die Rolle erst übernommen hat.
    return _people.skip(1).contains(_partner) ? _partner : _people[1];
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
    // Nicht aus [_random]: Die Karten hängen nicht von den Bildern ab.
    _faces = drawFaces(
      _size,
      Random(),
      taken: {
        if (reservedFace case final face?) face,
        for (final p in _people)
          if (p.picture case final picture?) picture,
      },
    );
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
    final host = _watchers.isEmpty ? _people.first : null;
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
    _hostTimer?.cancel();
    for (final p in _people.toList()) {
      p.link
        ?..send(const ClosedMessage().toJson())
        ..close();
    }
    for (final link in _watchers.toList()) {
      link
        ..send(const ClosedMessage().toJson())
        ..close();
    }
  }

  // --- Ablauf --------------------------------------------------------------

  void _beginRound() {
    _match!.nextRound();
    _pacedEvents = 0;
    _busyUntil = _clock.elapsed + (tableShuffleTime + tableDealTime) * pace();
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
            picture: switch (_seats[s]) {
              null => _faces[s],
              final person => person.picture,
            },
          ),
      ];

  /// Nach jeder Änderung: Runde auswerten, alle benachrichtigen und die KI
  /// oder die Wartezeit für Abwesende anstoßen.
  void _changed() {
    if (_closed) return;
    _version++;
    _checkHost();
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
      final link = person?.link;
      if (link == null) continue;
      _sendPhotos(link);
      link.send(
        SnapshotMessage(
          _game.id,
          match.view(seat, infos),
          youLead: identical(person, _people.first),
        ).toJson(),
      );
    }
    for (final link in _watchers) {
      _sendPhotos(link);
      link.send(
        SnapshotMessage(_game.id, match.view(_size, infos), youLead: true)
            .toJson(),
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
          picture: p.picture,
        ),
    ];
    void send(TableLink? link, int you) {
      if (link == null) return;
      _sendPhotos(link);
      link.send(
        LobbyMessage(
          LobbyView(
            people: people,
            you: you,
            size: _size,
            game: _game.id,
            rules: _game.rules,
            partner: partner == null ? null : _people.indexOf(partner),
            minSize: _game.minSize,
            maxSize: _game.maxSize,
            hasPartners: _game.hasPartners,
            takesPictures: true,
            code: code,
          ),
        ).toJson(),
      );
    }

    for (final (i, person) in _people.indexed) {
      send(person.link, i);
    }
    for (final link in _watchers) {
      send(link, LobbyView.watcher);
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
    final pause = (_botPause + match.hesitation(_isBot)) * pace();
    final wait = _busyUntil - _clock.elapsed + pause;
    _botTimer = Timer(wait.isNegative ? Duration.zero : wait, () async {
      final play = await match.think(seat);
      if (_closed || version != _version) return;
      play();
      _changed();
    });
  }

  static const _botPause = Duration(milliseconds: 350);
}
