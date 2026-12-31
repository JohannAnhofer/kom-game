import 'package:card_core/card_core.dart' show parseOnlineCode, tr;
import 'package:material_ui/material_ui.dart';

import '../app_settings.dart';
import '../lan/lan_session.dart';
import '../widgets/join_form.dart';
import 'lan_table_screen.dart';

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
        onPressed: () => showSharedTable(
          context,
          LanSession.joinOnline(
            SettingsScope.of(context).tablePlayer,
            server: server,
            code: code,
          ),
        ),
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

class _OnlineScreenState extends State<OnlineScreen> with TakesSeat {
  final _code = TextEditingController();
  String? _codeError;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  void _host() {
    final setup = SettingsScope.of(context).tableSetup;
    takeSeat(
      (player) =>
          LanSession.openOnline(player, server: widget.server, setup: setup),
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
    if (code == null) {
      saveName();
      return;
    }
    takeSeat(
      (player) =>
          LanSession.joinOnline(player, server: widget.server, code: code),
    );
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
              NameField(controller: nameField, error: nameError),
              OpenTableSection(
                onOpen: _host,
                hint: tr(
                  'Du bekommst einen Code, mit dem andere von überall '
                      'beitreten.',
                  'You get a code that others can use to join from anywhere.',
                ),
              ),
              SectionTitle(tr('Mitspielen', 'Join')),
              const SizedBox(height: 8),
              CodeField(controller: _code, onJoin: _join, error: _codeError),
            ],
          ),
        ),
      ),
    ),
  );
}
