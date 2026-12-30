import 'package:card_core/card_core.dart' show tr;
import 'package:material_ui/material_ui.dart';

import '../app_settings.dart';
import '../app_version.dart';
import '../bluetooth/bluetooth.dart';
import '../lan/lan_session.dart';
import '../widgets/join_form.dart';
import 'lan_table_screen.dart';

/// Gemeinsam über Bluetooth spielen, ohne WLAN und Internet: Tisch eröffnen
/// oder einem in der Nähe beitreten.
class BluetoothScreen extends StatefulWidget {
  const BluetoothScreen({super.key, this.bluetooth});

  /// Ersetzt in Tests das Bluetooth des Geräts.
  final Bluetooth? bluetooth;

  @override
  State<BluetoothScreen> createState() => _BluetoothScreenState();
}

class _BluetoothScreenState extends State<BluetoothScreen> {
  late final Bluetooth _bluetooth = widget.bluetooth ?? Bluetooth.device;
  final _name = TextEditingController();
  bool _loaded = false;
  String? _nameError;

  @override
  void initState() {
    super.initState();
    _bluetooth.search();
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
    _bluetooth.stopSearch();
    _name.dispose();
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

  Future<void> _openTable(LanSession session) async {
    FocusScope.of(context).unfocus();
    // Am Tisch soll die Suche nicht die Verbindung bremsen.
    _bluetooth.stopSearch();
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => LanTableScreen(session: session)),
    );
    if (mounted) _bluetooth.search();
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
        bluetooth: _bluetooth,
      ),
    );
  }

  void _join(NearbyTable table) {
    final settings = SettingsScope.of(context);
    if (!_saveName(settings)) return;
    _openTable(
      LanSession.joinBluetooth(
        name: settings.playerName,
        token: settings.deviceToken,
        picture: settings.playerPicture,
        tableId: table.id,
        pace: () => settings.pace.factor,
        quickSelect: () => settings.quickSelect,
        bluetooth: _bluetooth,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(
        tr('Gemeinsam über Bluetooth', 'Play together over Bluetooth'),
      ),
    ),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: ListenableBuilder(
            listenable: _bluetooth,
            builder: (context, _) => ListView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              children: [
                NameField(controller: _name, error: _nameError),
                const SizedBox(height: 16),
                if (_obstacle(_bluetooth.access) case final text?)
                  Text(text, style: const TextStyle(fontSize: 16))
                else ...[
                  Text(
                    tr(
                      'Dafür braucht ihr weder WLAN noch Internet. Vorerst '
                          'geht das nur zwischen iPhones und iPads mit '
                          'derselben Version von „$appName“.',
                      'You need neither Wi-Fi nor internet for this. For now '
                          'it only works between iPhones and iPads with the '
                          'same version of “$appName”.',
                    ),
                    style: const TextStyle(fontSize: 16),
                  ),
                  SectionTitle(tr('Tisch eröffnen', 'Open a table')),
                  Text(
                    tr(
                      'Ihr spielt ${SettingsScope.of(context).game.label} mit '
                          'den Regeln vom Startbildschirm. Freie Plätze '
                          'übernimmt die KI.',
                      'You play ${SettingsScope.of(context).game.label} with '
                          'the rules from the start screen. The AI takes empty '
                          'seats.',
                    ),
                    style: const TextStyle(fontSize: 16),
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: _bluetooth.access == BluetoothAccess.ready
                        ? _host
                        : null,
                    child: Text(tr('Tisch eröffnen', 'Open table')),
                  ),
                  SectionTitle(tr('Mitspielen', 'Join')),
                  if (_bluetooth.tables.isEmpty)
                    const _Searching()
                  else
                    for (final table in _bluetooth.tables)
                      Card(
                        color: SettingsScope.of(context).cloth.dark,
                        child: ListTile(
                          title: Text(
                            tr(
                              'Tisch von ${table.name}',
                              "${table.name}'s table",
                            ),
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => _join(table),
                        ),
                      ),
                ],
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// Warum es über Bluetooth gerade nicht geht; `null`, wenn nichts im Weg ist.
String? _obstacle(BluetoothAccess access) => switch (access) {
  BluetoothAccess.waiting || BluetoothAccess.ready => null,
  BluetoothAccess.off => tr(
    'Bluetooth ist ausgeschaltet. Schalte es ein, dann geht es hier weiter.',
    'Bluetooth is off. Turn it on to continue here.',
  ),
  BluetoothAccess.denied => tr(
    '„$appName“ darf Bluetooth nicht benutzen. Erlaube es in den Einstellungen '
        'des Geräts unter „Datenschutz & Sicherheit“, „Bluetooth“.',
    '“$appName” may not use Bluetooth. Allow it in the device settings under '
        '“Privacy & Security”, “Bluetooth”.',
  ),
  BluetoothAccess.unsupported => tr(
    'Dieses Gerät kann nicht über Bluetooth spielen.',
    'This device cannot play over Bluetooth.',
  ),
};

class _Searching extends StatelessWidget {
  const _Searching();

  @override
  Widget build(BuildContext context) => Row(
    children: [
      const SizedBox.square(
        dimension: 18,
        child: CircularProgressIndicator(strokeWidth: 2.5),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Text(
          tr('Suche Tische in deiner Nähe', 'Looking for tables near you'),
          style: const TextStyle(fontSize: 16),
        ),
      ),
    ],
  );
}
