import 'dart:async';

import 'package:kom_games/kom_games.dart';
import 'package:krone_core/krone_core.dart' show KroneRules;
import 'package:material_ui/material_ui.dart';
import 'package:praesident_core/praesident_core.dart' as core;
import 'package:wakelock_plus/wakelock_plus.dart';
import 'package:whist_core/whist_core.dart'
    show DuelGame, KnockoutGame, SoloGame, SoloRules, WhistRules;

import '../app_settings.dart';
import '../app_version.dart';
import '../card_table_controller.dart';
import '../contract_controller.dart';
import '../lan/lan_controller.dart';
import '../lan/lan_session.dart';
import '../duel_controller.dart';
import '../knockout_controller.dart';
import '../krone_controller.dart';
import '../schnapsen_controller.dart';
import '../solo_controller.dart';
import '../television.dart';
import '../theme.dart';
import '../whist_controller.dart';
import '../widgets/contract_table.dart';
import '../widgets/game_table.dart';
import '../widgets/option_row.dart';
import '../widgets/player_picture.dart';
import '../widgets/qr_view.dart';
import '../widgets/duel_table.dart';
import '../widgets/knockout_table.dart';
import '../widgets/krone_table.dart';
import '../widgets/schnapsen_table.dart';
import '../widgets/solo_table.dart';
import '../widgets/table_code.dart';
import '../widgets/whist_table.dart';

/// Am gemeinsamen Tisch: Warteraum, Partie und Verbindungsprobleme.
/// Übernimmt die [session] und beendet sie beim Verlassen.
class LanTableScreen extends StatefulWidget {
  const LanTableScreen({super.key, required this.session});

  final LanSession session;

  @override
  State<LanTableScreen> createState() => _LanTableScreenState();
}

class _LanTableScreenState extends State<LanTableScreen>
    with WidgetsBindingObserver {
  LanSession get _session => widget.session;
  late AppSettings _settings;
  bool _wasPaused = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _session.addListener(_rememberTable);
    // Schläft das Handy ein, reißt die Verbindung ab.
    unawaited(_keepAwake(true));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _settings = SettingsScope.of(context);
  }

  /// Merkt sich den Online-Tisch, damit man auch dann ohne Code zurückfindet,
  /// wenn die App dazwischen ganz beendet wurde.
  void _rememberTable() {
    final server = _session.server;
    final code = _session.code;
    if (server == null || code == null) return;
    switch (_session.problem) {
      case null when _session.lobby != null || _session.game != null:
        _settings.rememberTable(server, code);
      case LanProblem.closed || LanProblem.unknownTable:
        _settings.forgetTable(code);
      default:
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_keepAwake(false));
    _session.dispose();
    super.dispose();
  }

  static Future<void> _keepAwake(bool on) async {
    try {
      await WakelockPlus.toggle(enable: on);
    } catch (e) {
      debugPrint('Bildschirm lässt sich nicht wach halten: $e');
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) _wasPaused = true;
    if (state == AppLifecycleState.resumed && _wasPaused) {
      _wasPaused = false;
      unawaited(_session.resumed());
    }
  }

  Future<void> _confirmLeave() async {
    final String title;
    final String text;
    final over = _session.game?.stage == TableStage.matchOver;
    if (_session.isHost) {
      title = 'Tisch schließen?';
      text = 'Dann ist die Partie für alle zu Ende.';
    } else {
      title = 'Tisch verlassen?';
      text = _session.isOnline && !over
          ? 'Die KI spielt dann für dich weiter. Auf dem Startbildschirm '
                'kommst du wieder zurück an den Tisch.'
          : 'Die KI spielt dann für dich weiter.';
    }
    final leave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(text),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(_session.watching ? 'Offen lassen' : 'Weiterspielen'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(_session.isHost ? 'Schließen' : 'Verlassen'),
          ),
        ],
      ),
    );
    if (leave != true || !mounted) return;
    if (_session.code case final code? when over) _settings.forgetTable(code);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _session,
    builder: (context, _) {
      final game = _session.game;
      final problem = _session.problem;
      final lobby = _session.lobby;
      final guests = (lobby?.people.length ?? 1) > (_session.watching ? 0 : 1);
      // Ohne Nachfrage nur weg, wenn dadurch niemand etwas verliert.
      final free =
          problem != null || game == null && !(_session.isHost && guests);
      return PopScope(
        canPop: free,
        onPopInvokedWithResult: (popped, _) {
          if (!popped) _confirmLeave();
        },
        child: PhotoScope(
          photos: _session.photos,
          child: switch ((problem, game, lobby)) {
            (final LanProblem p, _, _) => _ProblemView(
              problem: p,
              online: _session.isOnline,
            ),
            (_, final HostedTable g, _) => TableCodeScope(
              code: _session.code,
              child: _table(g),
            ),
            (_, _, final core.LobbyView l) when _session.watching => _OpenTable(
              session: _session,
              lobby: l,
            ),
            (_, _, final core.LobbyView l) => _LobbyBody(
              session: _session,
              lobby: l,
            ),
            _ => _Connecting(online: _session.isOnline),
          },
        ),
      );
    },
  );

  Widget _table(HostedTable game) {
    final leads = _session.leads;
    final banner = _session.reconnecting ? const _ReconnectBanner() : null;
    final nextRoundHint = leads ? null : 'Gleich geht es weiter';
    final matchOverActions = [
      if (leads)
        FilledButton(
          onPressed: () => _session.command(core.HostAction.lobby),
          child: const Text('Noch eine Partie'),
        )
      else
        const Text(
          'Der Gastgeber kann noch eine Partie starten.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 16),
        ),
    ];
    return switch (game) {
      final WhistController whist => WhistTable(
        game: whist,
        banner: banner,
        nextRoundHint: nextRoundHint,
        matchOverActions: matchOverActions,
      ),
      final DuelController duel => DuelTable(
        game: duel,
        banner: banner,
        nextRoundHint: nextRoundHint,
        matchOverActions: matchOverActions,
      ),
      final KnockoutController knockout => KnockoutTable(
        game: knockout,
        banner: banner,
        nextRoundHint: nextRoundHint,
        matchOverActions: matchOverActions,
      ),
      final SoloController solo => SoloTable(
        game: solo,
        banner: banner,
        nextRoundHint: nextRoundHint,
        matchOverActions: matchOverActions,
      ),
      final SchnapsenController schnapsen => SchnapsenTable(
        game: schnapsen,
        banner: banner,
        nextRoundHint: nextRoundHint,
        matchOverActions: matchOverActions,
      ),
      final ContractController schnapsen => ContractTable(
        game: schnapsen,
        banner: banner,
        nextRoundHint: nextRoundHint,
        matchOverActions: matchOverActions,
      ),
      final KroneController krone => KroneTable(
        game: krone,
        banner: banner,
        nextRoundHint: nextRoundHint,
        matchOverActions: matchOverActions,
      ),
      final LanController praesident => GameTable(
        game: praesident,
        banner: banner,
        nextRoundHint: nextRoundHint,
        matchOverActions: matchOverActions,
      ),
      _ => throw StateError('unbekannter Tisch: $game'),
    };
  }
}

class _ReconnectBanner extends StatelessWidget {
  const _ReconnectBanner();

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    color: KomColors.red,
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
    child: Semantics(
      liveRegion: true,
      child: const Text(
        'Verbindung zum Tisch ist weg, neuer Versuch läuft',
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 15),
      ),
    ),
  );
}

class _Connecting extends StatelessWidget {
  const _Connecting({required this.online});
  final bool online;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(_title(online))),
    body: const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircularProgressIndicator(),
          SizedBox(height: 20),
          Text('Verbinde mit dem Tisch', style: TextStyle(fontSize: 17)),
        ],
      ),
    ),
  );
}

String _title(bool online) => online ? 'Online spielen' : 'Gemeinsam im WLAN';

class _ProblemView extends StatelessWidget {
  const _ProblemView({required this.problem, required this.online});
  final LanProblem problem;
  final bool online;

  @override
  Widget build(BuildContext context) {
    final (title, text) = switch (problem) {
      LanProblem.unreachable when online => (
        'Server nicht erreichbar',
        'Prüfe deine Internetverbindung und versuche es noch einmal.',
      ),
      LanProblem.unreachable => (
        'Tisch nicht erreichbar',
        'Prüfe, ob beide Geräte im selben WLAN sind und „$appName“ in den '
            'Einstellungen auf das lokale Netzwerk zugreifen darf. In '
            'Gäste-WLANs sind Geräte oft voneinander getrennt.',
      ),
      LanProblem.portBusy => (
        'Tisch lässt sich nicht eröffnen',
        'Auf diesem Gerät ist vermutlich schon ein Tisch offen. Schließe '
            '„$appName“ ganz und versuche es noch einmal.',
      ),
      LanProblem.closed when online => (
        'Der Tisch ist geschlossen',
        'Hier war lange nichts los, oder der Server wurde neu gestartet. '
            'Eröffnet einfach einen neuen Tisch.',
      ),
      LanProblem.unknownTable => (
        'Diesen Tisch gibt es nicht',
        'Vielleicht ist der Code vertippt, oder der Tisch ist schon '
            'geschlossen.',
      ),
      LanProblem.crowded => (
        'Gerade ist alles besetzt',
        'Der Server hat keinen Platz für einen weiteren Tisch. Versuche es '
            'später noch einmal.',
      ),
      LanProblem.closed => (
        'Der Tisch ist geschlossen',
        'Der Gastgeber hat die Partie beendet.',
      ),
      LanProblem.version when online => (
        'Verschiedene Versionen',
        'Der Server läuft mit einer anderen Version von „$appName“. Bring die App '
            'auf den neuesten Stand.',
      ),
      LanProblem.version => (
        'Verschiedene Versionen',
        'Dieser Tisch läuft mit einer anderen Version von „$appName“. Bringt die '
            'App auf allen Geräten auf denselben Stand.',
      ),
      LanProblem.full => (
        'Der Tisch ist voll',
        'Der Gastgeber kann im Warteraum mehr Plätze einstellen.',
      ),
      LanProblem.running => (
        'Die Partie läuft schon',
        'Du kannst mitspielen, sobald der Gastgeber eine neue beginnt.',
      ),
      LanProblem.elsewhere => (
        'Anderswo geöffnet',
        'Du sitzt an diesem Tisch jetzt in einem anderen Fenster.',
      ),
    };
    return Scaffold(
      appBar: AppBar(title: Text(_title(online))),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(28),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: displayFont,
                    fontWeight: FontWeight.w800,
                    fontSize: 28,
                    height: 1.1,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  text,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 17),
                ),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Zurück'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Warteraum: Wer ist da, und wann geht es los?
class _LobbyBody extends StatelessWidget {
  const _LobbyBody({required this.session, required this.lobby});

  final LanSession session;
  final core.LobbyView lobby;

  @override
  Widget build(BuildContext context) {
    final leads = session.leads;
    final free = lobby.size - lobby.people.length;
    return Scaffold(
      appBar: AppBar(title: Text('Tisch von ${lobby.people.first.name}')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (session.reconnecting) const _ReconnectBanner(),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 12,
                    ),
                    children: [
                      if (session.isOnline)
                        _OnlineInvitation(code: session.code!)
                      else if (session.isHost)
                        _Invitation(session: session),
                      for (final (i, p) in lobby.people.indexed)
                        _SeatRow(
                          person: p,
                          name: p.name,
                          note: i == lobby.you
                              ? 'du'
                              : i == 0
                              ? 'Gastgeber'
                              : i == lobby.partner && lobby.you == 0
                              ? 'dein Partner'
                              : null,
                        ),
                      for (var i = 0; i < free; i++)
                        const _SeatRow(name: 'Frei', note: 'sonst KI'),
                      const SizedBox(height: 12),
                      if (leads && lobby.maxSize > lobby.minSize)
                        ChoiceRow<int>(
                          label: 'Plätze am Tisch',
                          values: [
                            for (var n = lobby.minSize; n <= lobby.maxSize; n++)
                              n,
                          ],
                          text: (n) => '$n',
                          selected: lobby.size,
                          onChanged: (n) =>
                              session.command(core.HostAction.resize, n),
                        ),
                      if (leads && lobby.hasPartners && lobby.people.length > 1)
                        ChoiceRow<int?>(
                          label: 'Dein Partner',
                          values: [
                            for (var i = 1; i < lobby.people.length; i++) i,
                            if (free > 0) null,
                          ],
                          text: (i) => i == null ? 'KI' : lobby.people[i].name,
                          selected: lobby.partner,
                          onChanged: (i) =>
                              session.command(core.HostAction.partner, i),
                        ),
                      const SizedBox(height: 4),
                      Text(
                        _describe(lobby),
                        style: const TextStyle(fontSize: 16),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                  child: !leads
                      ? Text(
                          'Warte, bis ${lobby.people.first.name} die Partie '
                          'startet',
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 17),
                        )
                      : FilledButton(
                          onPressed: lobby.people.length > 1
                              ? () => session.command(core.HostAction.start)
                              : null,
                          child: Text(
                            lobby.people.length > 1
                                ? 'Partie starten'
                                : 'Warte auf Mitspieler',
                          ),
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Spiel, Regeln und Paare in Worten.
String _describe(core.LobbyView lobby) {
  switch (GameKind.byId(lobby.game)) {
    case GameKind.praesident:
      final rules = core.rulesFromJson(lobby.rules);
      return [
        rules.rounds == 1
            ? 'Präsident: 1 Runde mit ${rules.packs} Päckchen'
            : 'Präsident: ${rules.rounds} Runden mit ${rules.packs} Päckchen',
        if (rules.jokersAreWild) 'Joker als Platzhalter',
        if (rules.oneTurnPerTrick) 'jeder nur einmal',
        if (!rules.oneTurnPerTrick && !rules.passIsFinal) 'Wiedereinsteigen',
      ].join(', ');
    case GameKind.whist when lobby.game == KnockoutGame.gameId:
      return 'Knock-out-Whist: Wer keinen Stich macht, fliegt raus';
    case GameKind.whist when lobby.game == SoloGame.gameId:
      final rounds = SoloRules.fromJson(lobby.rules).rounds;
      return 'Solo-Whist mit Ansagen, $rounds Runden';
    case GameKind.whist:
      final rules = WhistRules.fromJson(lobby.rules);
      final target = rules.target;
      return lobby.game == DuelGame.gameId
          ? 'Whist zu zweit bis $target Punkte'
          : 'Whist${rules.rubber ? ' als Robber' : ''} bis $target Punkte${rules.honours ? ' mit Honneurs' : ''}. '
                '${_pair(lobby)}';
    case GameKind.schnapsen:
      return switch (lobby.size) {
        2 => 'Schnapsen zu zweit bis 7 Punkte',
        3 => 'Schnapsen zu dritt mit Ansagen bis 24 Punkte',
        _ => 'Bauernschnapsen bis 24 Punkte. ${_pair(lobby)}',
      };
    case GameKind.krone:
      final rules = KroneRules.fromJson(lobby.rules);
      return '${GameKind.krone.label}: ${rules.rounds} Runden mit '
          '${packsInWords(rules.packs)}';
    case null:
      return '';
  }
}

String _pair(core.LobbyView lobby) {
  final partner = switch (lobby.partner) {
    null => 'die KI',
    final i => lobby.people[i].name,
  };
  final first = lobby.people.firstOrNull;
  if (first == null) return 'Wer sich gegenübersitzt, spielt zusammen.';
  return 'Ein Paar sind ${first.name} und $partner.';
}

/// Warteraum auf einem Gerät, das nur den Tisch zeigt: groß genug, um den
/// QR-Code vom Sofa aus zu scannen, und mit der Fernbedienung zu bedienen.
class _OpenTable extends StatelessWidget {
  const _OpenTable({required this.session, required this.lobby});

  final LanSession session;
  final core.LobbyView lobby;

  @override
  Widget build(BuildContext context) => Scaffold(
    // Auf dem Fernseher geht es mit der Fernbedienung zurück.
    appBar: isTelevision ? null : AppBar(title: const Text('Tisch für alle')),
    body: SafeArea(
      child: LayoutBuilder(
        builder: (context, box) {
          final beside = box.maxWidth > box.maxHeight;
          final invitation = _BigInvitation(
            session: session,
            qrSize: beside
                ? (box.maxHeight - 210).clamp(120, 420)
                : (box.maxWidth * 0.5).clamp(120, 420),
          );
          final table = _seats(scrolls: beside);
          return Padding(
            padding: const EdgeInsets.all(16),
            child: beside
                ? Row(
                    children: [
                      Expanded(child: Center(child: invitation)),
                      const SizedBox(width: 24),
                      Expanded(child: table),
                    ],
                  )
                : SingleChildScrollView(
                    child: Column(
                      children: [invitation, const SizedBox(height: 16), table],
                    ),
                  ),
          );
        },
      ),
    ),
  );

  Widget _seats({required bool scrolls}) {
    final people = lobby.people;
    final free = lobby.size - people.length;
    final list = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, p) in people.indexed)
          _SeatRow(
            person: p,
            name: p.name,
            note: i == lobby.partner && lobby.hasPartners
                ? 'mit ${people.first.name}'
                : null,
          ),
        for (var i = 0; i < free; i++)
          const _SeatRow(name: 'Frei', note: 'sonst KI'),
        if (lobby.maxSize > lobby.minSize)
          ChoiceRow<int>(
            label: 'Plätze am Tisch',
            values: [for (var n = lobby.minSize; n <= lobby.maxSize; n++) n],
            text: (n) => '$n',
            selected: lobby.size,
            onChanged: (n) => session.command(core.HostAction.resize, n),
          ),
        if (lobby.hasPartners && people.length > 1)
          ChoiceRow<int?>(
            label: 'Partner von ${people.first.name}',
            values: [
              for (var i = 1; i < people.length; i++) i,
              if (free > 0) null,
            ],
            text: (i) => i == null ? 'KI' : people[i].name,
            selected: lobby.partner,
            onChanged: (i) => session.command(core.HostAction.partner, i),
          ),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: scrolls ? MainAxisSize.max : MainAxisSize.min,
      children: [
        Text(
          _describe(lobby),
          style: const TextStyle(
            fontFamily: displayFont,
            fontWeight: FontWeight.w600,
            fontSize: 20,
            height: 1.15,
          ),
        ),
        const SizedBox(height: 8),
        if (scrolls)
          Expanded(child: SingleChildScrollView(child: list))
        else
          list,
        const SizedBox(height: 10),
        _StartButton(
          onPressed: people.isEmpty
              ? null
              : () => session.command(core.HostAction.start),
        ),
      ],
    );
  }
}

/// Startet die Partie. Sobald jemand da ist, trifft die Fernbedienung diese
/// Taste, damit niemand aus Versehen die Plätze verstellt.
class _StartButton extends StatefulWidget {
  const _StartButton({required this.onPressed});
  final VoidCallback? onPressed;

  @override
  State<_StartButton> createState() => _StartButtonState();
}

class _StartButtonState extends State<_StartButton> {
  final _focus = FocusNode();

  @override
  void didUpdateWidget(_StartButton old) {
    super.didUpdateWidget(old);
    if (isTelevision && old.onPressed == null && widget.onPressed != null) {
      // Erst nach dem Aufbau lässt sich die Taste wählen.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _focus.requestFocus();
      });
    }
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FilledButton(
    focusNode: _focus,
    onPressed: widget.onPressed,
    child: Text(
      widget.onPressed == null ? 'Warte auf Mitspieler' : 'Partie starten',
    ),
  );
}

/// Wie alle im Raum an den Tisch kommen: QR-Code, Adresse und Tischcode.
class _BigInvitation extends StatelessWidget {
  const _BigInvitation({required this.session, required this.qrSize});

  final LanSession session;
  final double qrSize;

  @override
  Widget build(BuildContext context) {
    if (session.noNetwork) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'Dieses Gerät ist in keinem Netzwerk. Verbinde es mit eurem WLAN.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 18),
          ),
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: session.refreshAddress,
            child: const Text('Noch einmal prüfen'),
          ),
        ],
      );
    }
    final url = session.browserUrl;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text(
          'Spielt mit!',
          style: TextStyle(
            fontFamily: displayFont,
            fontWeight: FontWeight.w800,
            fontSize: 34,
            height: 1.1,
          ),
        ),
        const SizedBox(height: 10),
        if (url != null) ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: QrView(url, size: qrSize),
          ),
          const SizedBox(height: 8),
          Text(
            url,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
        ],
        const Text(
          'In der App unter „Gemeinsam im WLAN“ mit dem Code',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 16),
        ),
        _TableCode(session.code),
      ],
    );
  }
}

/// Der Tischcode, groß zum Vorlesen.
class _TableCode extends StatelessWidget {
  const _TableCode(this.code);
  final String? code;

  @override
  Widget build(BuildContext context) => Text(
    code ?? '…',
    semanticsLabel: code?.split('').join(' '),
    style: const TextStyle(
      fontFamily: displayFont,
      fontWeight: FontWeight.w800,
      fontSize: 44,
      letterSpacing: 6,
      height: 1.1,
      color: KomColors.brass,
    ),
  );
}

class _InvitationFrame extends StatelessWidget {
  const _InvitationFrame({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: KomColors.brass, width: 1.5),
    ),
    child: Column(children: children),
  );
}

/// Zeigt allen am Online-Tisch, wie noch jemand dazukommt.
class _OnlineInvitation extends StatelessWidget {
  const _OnlineInvitation({required this.code});
  final String code;

  @override
  Widget build(BuildContext context) => _InvitationFrame(
    children: [
      const Text(
        'Mit diesem Code kommen andere unter „Online spielen“ an den Tisch',
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 16),
      ),
      const SizedBox(height: 6),
      _TableCode(code),
    ],
  );
}

/// Zeigt dem Gastgeber, wie andere an seinen Tisch kommen.
class _Invitation extends StatelessWidget {
  const _Invitation({required this.session});
  final LanSession session;

  @override
  Widget build(BuildContext context) {
    return _InvitationFrame(
      children: [
        if (session.noNetwork) ...[
          const Text(
            'Dieses Gerät ist in keinem WLAN. Verbinde dich mit eurem WLAN '
            'oder schalte den persönlichen Hotspot ein.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 16),
          ),
          const SizedBox(height: 10),
          OutlinedButton(
            onPressed: session.refreshAddress,
            child: const Text('Noch einmal prüfen'),
          ),
        ] else ...[
          const Text(
            'Mit App: Im selben WLAN „Gemeinsam im WLAN“ öffnen und '
            'deinen Tisch antippen oder den Code eingeben',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 16),
          ),
          const SizedBox(height: 6),
          _TableCode(session.code),
          if (session.browserUrl case final url?) ...[
            const SizedBox(height: 14),
            const Text(
              'Ohne App: Im selben WLAN den QR-Code scannen oder die '
              'Adresse im Browser öffnen',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16),
            ),
            const SizedBox(height: 10),
            QrView(url, size: 148),
            const SizedBox(height: 8),
            SelectableText(
              url,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
          ],
        ],
      ],
    );
  }
}

class _SeatRow extends StatelessWidget {
  const _SeatRow({this.person, required this.name, this.note});

  /// `null` bei einem freien Platz.
  final core.SeatInfo? person;
  final String name;
  final String? note;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      children: [
        SizedBox.square(
          dimension: 34,
          child: person == null
              ? const Icon(Icons.smart_toy_outlined, size: 24)
              : PlayerPicture(
                  image: PhotoScope.find(context, person!.picture),
                  name: name,
                  size: 34,
                ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            name,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
        ),
        if (note != null) Text(note!, style: const TextStyle(fontSize: 16)),
      ],
    ),
  );
}
