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
          name: isTelevision ? 'Apple TV' : 'allen',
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
    setState(() => _nameError = missing ? 'Gib zuerst deinen Namen ein' : null);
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
          ? 'Der Code hat 4 oder 7 Zeichen und steht beim Gastgeber'
          : null,
    );
    if (address != null) _join(address);
  }

  @override
  Widget build(BuildContext context) {
    final discovery = _discovery;
    return Scaffold(
      appBar: AppBar(title: const Text('Gemeinsam im WLAN')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              children: [
                NameField(controller: _name, error: _nameError),
                if (canHost) ...[
                  const SectionTitle('Tisch eröffnen'),
                  Text(
                    'Ihr spielt ${SettingsScope.of(context).game.label} mit '
                    'den Regeln vom Startbildschirm. Freie Plätze übernimmt '
                    'die KI.',
                    style: const TextStyle(fontSize: 16),
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: _host,
                    child: const Text('Tisch eröffnen'),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton(
                    onPressed: () => openSharedTable(context),
                    child: const Text('Nur den Tisch zeigen'),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Dann spielt dieses Gerät nicht mit, sondern liegt für '
                    'alle in der Mitte. Handkarten zeigt es keine.',
                    style: TextStyle(fontSize: 14),
                  ),
                ],
                const SectionTitle('Mitspielen'),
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
                    labelText: 'Tischcode',
                    helperText: 'Falls der Tisch oben nicht auftaucht',
                    errorText: _codeError,
                    errorMaxLines: 2,
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: _joinByCode,
                  child: const Text('Mit Code beitreten'),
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
      return const Text(
        'Die automatische Suche geht auf diesem Gerät nicht. Tritt mit dem '
        'Tischcode bei.',
        style: TextStyle(fontSize: 16),
      );
    }
    final tables = discovery.tables;
    if (tables.isEmpty) {
      return const Row(
        children: [
          SizedBox.square(
            dimension: 18,
            child: CircularProgressIndicator(strokeWidth: 2.5),
          ),
          SizedBox(width: 12),
          Expanded(
            child: Text(
              'Suche Tische in deinem WLAN',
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
              title: Text('Tisch von ${t.name}'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => onJoin(t),
            ),
          ),
      ],
    );
  }
}
