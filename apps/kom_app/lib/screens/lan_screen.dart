import 'package:card_core/card_core.dart' show tr;
import 'package:material_ui/material_ui.dart';

import '../app_settings.dart';
import '../lan/lan_discovery.dart';
import '../lan/lan_network.dart';
import '../lan/lan_session.dart';
import '../lan/table_code.dart';
import '../lan/table_player.dart';
import '../television.dart';
import '../widgets/join_form.dart';
import 'lan_table_screen.dart';

/// Eröffnet einen Tisch, den dieses Gerät nur für alle zeigt.
void openSharedTable(BuildContext context) {
  final settings = SettingsScope.of(context);
  final setup = settings.tableSetup;
  showSharedTable(
    context,
    LanSession.host(
      TablePlayer(
        // So heißt der Tisch in der Liste der anderen.
        name: isTelevision ? 'Apple TV' : tr('allen', 'everyone'),
        token: settings.deviceToken,
        pace: () => settings.pace.factor,
      ),
      tableGame: setup.game,
      size: setup.size,
      watching: true,
    ),
  );
}

/// Gemeinsam im WLAN spielen: Tisch eröffnen oder einem beitreten.
class LanScreen extends StatefulWidget {
  const LanScreen({super.key});

  @override
  State<LanScreen> createState() => _LanScreenState();
}

class _LanScreenState extends State<LanScreen> with TakesSeat {
  final _code = TextEditingController();
  LanDiscovery? _discovery;
  String? _codeError;

  @override
  void initState() {
    super.initState();
    if (canHost) _discovery = LanDiscovery();
  }

  @override
  void dispose() {
    _discovery?.dispose();
    _code.dispose();
    super.dispose();
  }

  void _host() {
    final setup = SettingsScope.of(context).tableSetup;
    takeSeat(
      (player) =>
          LanSession.host(player, tableGame: setup.game, size: setup.size),
    );
  }

  void _join(String address, [int port = lanPort]) => takeSeat(
    (player) => LanSession.join(player, address: address, port: port),
  );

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
                NameField(controller: nameField, error: nameError),
                if (canHost) ...[
                  OpenTableSection(onOpen: _host),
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
                CodeField(
                  controller: _code,
                  onJoin: _joinByCode,
                  helper: tr(
                    'Falls der Tisch oben nicht auftaucht',
                    'In case the table does not show up above',
                  ),
                  error: _codeError,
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
      return SearchingRow(
        tr('Suche Tische in deinem WLAN', 'Looking for tables on your Wi-Fi'),
      );
    }
    return Column(
      children: [
        for (final t in tables)
          FoundTableTile(name: t.name, onJoin: () => onJoin(t)),
      ],
    );
  }
}
