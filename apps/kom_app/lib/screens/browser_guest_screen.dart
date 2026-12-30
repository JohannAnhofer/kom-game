import 'package:card_core/card_core.dart' show tr;
import 'package:material_ui/material_ui.dart';

import '../app_settings.dart';
import '../lan/lan_session.dart';
import '../theme.dart';
import 'home_screen.dart';
import 'lan_table_screen.dart';
import 'picture_screen.dart';

/// Startseite für Mitspieler ohne App: Der Browser hat diese Seite vom Handy
/// des Gastgebers geladen und tritt genau dessen Tisch bei.
class BrowserGuestScreen extends StatefulWidget {
  const BrowserGuestScreen({super.key, this.host});

  /// Woher die Seite kommt; für Tests vorgebbar.
  final Uri? host;

  @override
  State<BrowserGuestScreen> createState() => _BrowserGuestScreenState();
}

class _BrowserGuestScreenState extends State<BrowserGuestScreen> {
  final _name = TextEditingController();
  bool _loaded = false;
  String? _error;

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
    super.dispose();
  }

  void _join() {
    final settings = SettingsScope.of(context)..playerName = _name.text;
    final missing = settings.playerName.isEmpty;
    setState(
      () => _error = missing
          ? tr('Gib zuerst deinen Namen ein', 'Enter your name first')
          : null,
    );
    if (missing) return;
    FocusScope.of(context).unfocus();
    final host = widget.host ?? Uri.base;
    final session = LanSession.join(
      name: settings.playerName,
      token: settings.deviceToken,
      picture: settings.playerPicture,
      address: host.host,
      port: host.port,
      pace: () => settings.pace.factor,
      quickSelect: () => settings.quickSelect,
    );
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => LanTableScreen(session: session)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cloth = SettingsScope.of(context).cloth;
    return Scaffold(
      body: Container(
        constraints: const BoxConstraints.expand(),
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(0, -0.6),
            radius: 1.3,
            colors: [cloth.light, cloth.dark],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    KomIntro(
                      compact: true,
                      subtitle: tr(
                        'Mitspielen am Tisch im WLAN',
                        'Join the Wi-Fi table',
                      ),
                    ),
                    const SizedBox(height: 28),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _name,
                            textCapitalization: TextCapitalization.words,
                            autocorrect: false,
                            textInputAction: TextInputAction.go,
                            onSubmitted: (_) => _join(),
                            decoration: InputDecoration(
                              labelText: tr('Dein Name', 'Your name'),
                              errorText: _error,
                              filled: true,
                              fillColor: KomColors.room.withValues(alpha: 0.72),
                              border: const OutlineInputBorder(),
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        const OwnPictureButton(),
                      ],
                    ),
                    const SizedBox(height: 14),
                    FilledButton(
                      onPressed: _join,
                      child: Text(
                        tr('An den Tisch setzen', 'Sit down at the table'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
