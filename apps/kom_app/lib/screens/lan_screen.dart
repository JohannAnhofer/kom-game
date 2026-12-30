import 'package:card_core/card_core.dart' show tr;
import 'package:material_ui/material_ui.dart';

import '../app_settings.dart';
import '../lan/lan_discovery.dart';
import '../lan/lan_network.dart';
import '../lan/lan_session.dart';
import '../lan/table_code.dart';
import '../television.dart';
import '../widgets/join_form.dart';
import 'lan_table_screen.dart';

/// Eröffnet einen Tisch, den dieses Gerät nur für alle zeigt.
void openSharedTable(BuildContext context) {
  final settings = SettingsScope.of(context);
  final setup = settings.tableSetup;
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => LanTableScreen(
        session: LanSession.host(
          // So heißt der Tisch in der Liste der anderen.
          name: isTelevision ? 'Apple TV' : tr('allen', 'everyone'),
          token: settings.deviceToken,
          tableGame: setup.game,
          size: setup.size,
          pace: () => settings.pace.factor,
          quickSelect: () => settings.quickSelect,
          watching: true,
        ),
      ),
    ),
  );
}

/// Gemeinsam im WLAN spielen: Tisch eröffnen oder einem beitreten.
class LanScreen extends StatefulWidget {
  const LanScreen({super.key});

  @override
  State<LanScreen> createState() => _LanScreenState();
}

class _LanScreenState extends State<LanScreen> {
  final _name = TextEditingController();
  final _code = TextEditingController();
  LanDiscovery? _discovery;
  bool _loaded = false;
  String? _nameError;
  String? _codeError;

  @override
  void initState() {
    super.initState();
    if (canHost) _discovery = LanDiscovery();
  }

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
    _discovery?.dispose();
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

  void _openTable(LanSession session) {
    FocusScope.of(context).unfocus();
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => LanTableScreen(session: session)),
    );
  }

  void _host() {
    final settings = SettingsScope.of(context);
    if (!_saveName(settings)) return;
    final setup = settings.tableSetup;
    _openTable(
      LanSession.host(
        name: settings.playerName,
        token: settings.deviceToken,
        picture: settings.playerPicture,
        tableGame: setup.game,
        size: setup.size,
        pace: () => settings.pace.factor,
        quickSelect: () => settings.quickSelect,
      ),
    );
  }

  void _join(String address, [int port = lanPort]) {
    final settings = SettingsScope.of(context);
    if (!_saveName(settings)) return;
    _openTable(
      LanSession.join(
        name: settings.playerName,
        token: settings.deviceToken,
        picture: settings.playerPicture,
        address: address,
        port: port,
        pace: () => settings.pace.factor,
        quickSelect: () => settings.quickSelect,
      ),
    );
  }

  void _joinByCode() {
    final address = decodeTableCode(_code.text);
    setState(
      () => _codeError = address == null
          ? tr(
              'Der Code hat 4 oder 7 Zeichen und steht beim Gastgeber',
              'The code has 4 or 7 characters, the host can see it',
            )
          : null,
    );
    if (address != null) _join(address);
  }

  @override
  Widget build(BuildContext context) {
    final discovery = _discovery;
    return Scaffold(
      appBar: AppBar(
        title: Text(tr('Gemeinsam im WLAN', 'Play together on Wi-Fi')),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              children: [
                NameField(controller: _name, error: _nameError),
                if (canHost) ...[
                  SectionTitle(tr('Tisch eröffnen', 'Open a table')),
                  Text(
                    tr(
                      'Ihr spielt ${SettingsScope.of(context).game.label} mit '
                          'den Regeln vom Startbildschirm. Freie Plätze übernimmt '
                          'die KI.',
                      'You play ${SettingsScope.of(context).game.label} with the rules '
                          'from the start screen. The AI takes empty seats.',
                    ),
                    style: const TextStyle(fontSize: 16),
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: _host,
                    child: Text(tr('Tisch eröffnen', 'Open table')),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton(
                    onPressed: () => openSharedTable(context),
                    child: Text(
                      tr('Nur den Tisch zeigen', 'Show the table only'),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    tr(
                      'Dann spielt dieses Gerät nicht mit, sondern liegt für '
                          'alle in der Mitte. Handkarten zeigt es keine.',
                      'This device then does not play but lies in the middle for '
                          'everyone. It shows no hands.',
                    ),
                    style: TextStyle(fontSize: 14),
                  ),
                ],
                SectionTitle(tr('Mitspielen', 'Join')),
                if (discovery != null)
                  ListenableBuilder(
                    listenable: discovery,
                    builder: (context, _) => _FoundTables(
                      discovery: discovery,
                      onJoin: (t) => _join(t.address, t.port),
                    ),
                  ),
                const SizedBox(height: 16),
                TextField(
                  controller: _code,
                  textCapitalization: TextCapitalization.characters,
                  autocorrect: false,
                  enableSuggestions: false,
                  textInputAction: TextInputAction.go,
                  onSubmitted: (_) => _joinByCode(),
                  decoration: InputDecoration(
                    labelText: tr('Tischcode', 'Table code'),
                    helperText: tr(
                      'Falls der Tisch oben nicht auftaucht',
                      'In case the table does not show up above',
                    ),
                    errorText: _codeError,
                    errorMaxLines: 2,
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: _joinByCode,
                  child: Text(tr('Mit Code beitreten', 'Join with code')),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FoundTables extends StatelessWidget {
  const _FoundTables({required this.discovery, required this.onJoin});

  final LanDiscovery discovery;
  final ValueChanged<FoundTable> onJoin;

  @override
  Widget build(BuildContext context) {
    if (discovery.failed) {
      return Text(
        tr(
          'Die automatische Suche geht auf diesem Gerät nicht. Tritt mit dem '
              'Tischcode bei.',
          'Automatic search does not work on this device. Join with the '
              'table code.',
        ),
        style: TextStyle(fontSize: 16),
      );
    }
    final tables = discovery.tables;
    if (tables.isEmpty) {
      return Row(
        children: [
          SizedBox.square(
            dimension: 18,
            child: CircularProgressIndicator(strokeWidth: 2.5),
          ),
          SizedBox(width: 12),
          Expanded(
            child: Text(
              tr(
                'Suche Tische in deinem WLAN',
                'Looking for tables on your Wi-Fi',
              ),
              style: TextStyle(fontSize: 16),
            ),
          ),
        ],
      );
    }
    return Column(
      children: [
        for (final t in tables)
          Card(
            color: SettingsScope.of(context).cloth.dark,
            child: ListTile(
              title: Text(tr('Tisch von ${t.name}', "${t.name}'s table")),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => onJoin(t),
            ),
          ),
      ],
    );
  }
}
