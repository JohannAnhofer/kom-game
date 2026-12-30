import 'package:card_core/card_core.dart' show parseOnlineCode, tr;
import 'package:material_ui/material_ui.dart';

import '../app_settings.dart';
import '../lan/lan_session.dart';
import '../widgets/join_form.dart';
import 'lan_table_screen.dart';

void _openTable(BuildContext context, LanSession session) =>
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => LanTableScreen(session: session)),
    );

void _joinTable(BuildContext context, Uri server, String code) {
  final settings = SettingsScope.of(context);
  _openTable(
    context,
    LanSession.joinOnline(
      name: settings.playerName,
      token: settings.deviceToken,
      picture: settings.playerPicture,
      server: server,
      code: code,
      pace: () => settings.pace.factor,
      quickSelect: () => settings.quickSelect,
    ),
  );
}

/// Führt nach einem Abbruch zurück an den letzten Online-Tisch. Nimmt keinen
/// Platz ein, wenn es keinen gibt.
class RejoinButton extends StatelessWidget {
  const RejoinButton({super.key, required this.server});
  final Uri server;

  @override
  Widget build(BuildContext context) {
    final code = SettingsScope.of(context).tableToRejoin(server);
    if (code == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: FilledButton.icon(
        onPressed: () => _joinTable(context, server, code),
        icon: const Icon(Icons.login),
        label: Text(
          tr('Zurück an den Tisch $code', 'Back to table $code'),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}

/// Übers Internet spielen: Tisch eröffnen oder einem mit Code beitreten.
class OnlineScreen extends StatefulWidget {
  const OnlineScreen({super.key, required this.server});

  final Uri server;

  @override
  State<OnlineScreen> createState() => _OnlineScreenState();
}

class _OnlineScreenState extends State<OnlineScreen> {
  final _name = TextEditingController();
  final _code = TextEditingController();
  bool _loaded = false;
  String? _nameError;
  String? _codeError;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final settings = SettingsScope.of(context);
    if (_loaded) return;
    _loaded = true;
    _name.text = settings.playerName;
  }

  @override
  void dispose() {
    _name.dispose();
    _code.dispose();
    super.dispose();
  }

  /// Merkt sich den Namen; `false`, wenn noch keiner eingegeben ist.
  bool _saveName(AppSettings settings) {
    settings.playerName = _name.text;
    final missing = settings.playerName.isEmpty;
    setState(
      () => _nameError = missing
          ? tr('Gib zuerst deinen Namen ein', 'Enter your name first')
          : null,
    );
    return !missing;
  }

  void _host() {
    final settings = SettingsScope.of(context);
    if (!_saveName(settings)) return;
    FocusScope.of(context).unfocus();
    _openTable(
      context,
      LanSession.openOnline(
        name: settings.playerName,
        token: settings.deviceToken,
        picture: settings.playerPicture,
        server: widget.server,
        setup: settings.tableSetup,
        pace: () => settings.pace.factor,
        quickSelect: () => settings.quickSelect,
      ),
    );
  }

  void _join() {
    final code = parseOnlineCode(_code.text);
    setState(
      () => _codeError = code == null
          ? tr(
              'Der Code hat 5 Zeichen und steht bei allen am Tisch',
              'The code has 5 characters, everyone at the table can see it',
            )
          : null,
    );
    final settings = SettingsScope.of(context);
    if (!_saveName(settings) || code == null) return;
    FocusScope.of(context).unfocus();
    _joinTable(context, widget.server, code);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(tr('Online spielen', 'Play online'))),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            children: [
              RejoinButton(server: widget.server),
              NameField(controller: _name, error: _nameError),
              SectionTitle(tr('Tisch eröffnen', 'Open a table')),
              Text(
                tr(
                  'Ihr spielt ${SettingsScope.of(context).game.label} mit den '
                      'Regeln vom Startbildschirm. Du bekommst einen Code, mit dem '
                      'andere von überall beitreten. Freie Plätze übernimmt die KI.',
                  'You play ${SettingsScope.of(context).game.label} with the rules '
                      'from the start screen. You get a code that others can use to join '
                      'from anywhere. The AI takes empty seats.',
                ),
                style: const TextStyle(fontSize: 16),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _host,
                child: Text(tr('Tisch eröffnen', 'Open table')),
              ),
              SectionTitle(tr('Mitspielen', 'Join')),
              const SizedBox(height: 8),
              TextField(
                controller: _code,
                textCapitalization: TextCapitalization.characters,
                autocorrect: false,
                enableSuggestions: false,
                textInputAction: TextInputAction.go,
                onSubmitted: (_) => _join(),
                decoration: InputDecoration(
                  labelText: tr('Tischcode', 'Table code'),
                  errorText: _codeError,
                  errorMaxLines: 2,
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: _join,
                child: Text(tr('Mit Code beitreten', 'Join with code')),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
