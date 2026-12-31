import 'package:card_core/card_core.dart' show tr;
import 'package:material_ui/material_ui.dart';

import '../app_settings.dart';
import '../lan/lan_session.dart';
import '../theme.dart';
import '../widgets/join_form.dart';
import 'home_screen.dart';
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

class _BrowserGuestScreenState extends State<BrowserGuestScreen>
    with TakesSeat {
  void _join() {
    final host = widget.host ?? Uri.base;
    takeSeat(
      (player) => LanSession.join(player, address: host.host, port: host.port),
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
                            controller: nameField,
                            textCapitalization: TextCapitalization.words,
                            autocorrect: false,
                            textInputAction: TextInputAction.go,
                            onSubmitted: (_) => _join(),
                            decoration: InputDecoration(
                              labelText: tr('Dein Name', 'Your name'),
                              errorText: nameError,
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
