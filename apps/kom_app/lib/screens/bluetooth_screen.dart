import 'package:card_core/card_core.dart' show tr;
import 'package:material_ui/material_ui.dart';

import '../app_settings.dart';
import '../app_version.dart';
import '../bluetooth/bluetooth.dart';
import '../lan/lan_session.dart';
import '../lan/table_player.dart';
import '../widgets/join_form.dart';

/// Gemeinsam über Bluetooth spielen, ohne WLAN und Internet: Tisch eröffnen
/// oder einem in der Nähe beitreten.
class BluetoothScreen extends StatefulWidget {
  const BluetoothScreen({super.key, this.bluetooth});

  /// Ersetzt in Tests das Bluetooth des Geräts.
  final Bluetooth? bluetooth;

  @override
  State<BluetoothScreen> createState() => _BluetoothScreenState();
}

class _BluetoothScreenState extends State<BluetoothScreen> with TakesSeat {
  late final Bluetooth _bluetooth = widget.bluetooth ?? Bluetooth.device;

  @override
  void initState() {
    super.initState();
    _bluetooth.search();
  }

  @override
  void dispose() {
    _bluetooth.stopSearch();
    super.dispose();
  }

  Future<void> _takeSeat(LanSession Function(TablePlayer player) open) async {
    if (!saveName()) return;
    // Am Tisch soll die Suche nicht die Verbindung bremsen.
    _bluetooth.stopSearch();
    await takeSeat(open);
    if (mounted) _bluetooth.search();
  }

  void _host() {
    final setup = SettingsScope.of(context).tableSetup;
    _takeSeat(
      (player) => LanSession.host(
        player,
        tableGame: setup.game,
        size: setup.size,
        bluetooth: _bluetooth,
      ),
    );
  }

  void _join(NearbyTable table) => _takeSeat(
    (player) => LanSession.joinBluetooth(
      player,
      tableId: table.id,
      bluetooth: _bluetooth,
    ),
  );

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
                NameField(controller: nameField, error: nameError),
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
                  OpenTableSection(
                    onOpen: _bluetooth.access == BluetoothAccess.ready
                        ? _host
                        : null,
                  ),
                  SectionTitle(tr('Mitspielen', 'Join')),
                  if (_bluetooth.tables.isEmpty)
                    SearchingRow(
                      tr(
                        'Suche Tische in deiner Nähe',
                        'Looking for tables near you',
                      ),
                    )
                  else
                    for (final table in _bluetooth.tables)
                      FoundTableTile(
                        name: table.name,
                        onJoin: () => _join(table),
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
