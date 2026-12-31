import 'package:card_core/card_core.dart' show tr;
import 'package:material_ui/material_ui.dart';

import '../app_settings.dart';
import '../lan/lan_session.dart';
import '../lan/table_player.dart';
import '../screens/lan_table_screen.dart';
import '../screens/picture_screen.dart';
import '../theme.dart';

/// Überschrift eines Abschnitts auf den Seiten zum Beitreten.
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 28, bottom: 8),
    child: Text(
      text,
      style: const TextStyle(
        fontFamily: displayFont,
        fontWeight: FontWeight.w800,
        fontSize: 24,
      ),
    ),
  );
}

/// Name und Bild, wie die anderen am Tisch sie sehen.
class NameField extends StatelessWidget {
  const NameField({super.key, required this.controller, this.error});

  final TextEditingController controller;
  final String? error;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(child: _field),
      const SizedBox(width: 14),
      const OwnPictureButton(),
    ],
  );

  Widget get _field => TextField(
    controller: controller,
    textCapitalization: TextCapitalization.words,
    autocorrect: false,
    textInputAction: TextInputAction.done,
    decoration: InputDecoration(
      labelText: tr('Dein Name', 'Your name'),
      errorText: error,
      border: const OutlineInputBorder(),
    ),
  );
}

/// Einen eigenen Tisch mit den Regeln vom Startbildschirm eröffnen.
class OpenTableSection extends StatelessWidget {
  const OpenTableSection({super.key, required this.onOpen, this.hint});

  /// `null`, solange es gerade nicht geht.
  final VoidCallback? onOpen;

  /// Was danach geschieht.
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final game = SettingsScope.of(context).game.label;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(tr('Tisch eröffnen', 'Open a table')),
        Text(
          [
            tr(
              'Ihr spielt $game mit den Regeln vom Startbildschirm.',
              'You play $game with the rules from the start screen.',
            ),
            ?hint,
            tr('Freie Plätze übernimmt die KI.', 'The AI takes empty seats.'),
          ].join(' '),
          style: const TextStyle(fontSize: 16),
        ),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: onOpen,
          child: Text(tr('Tisch eröffnen', 'Open table')),
        ),
      ],
    );
  }
}

/// Feld und Taste zum Beitreten mit dem Tischcode.
class CodeField extends StatelessWidget {
  const CodeField({
    super.key,
    required this.controller,
    required this.onJoin,
    this.helper,
    this.error,
  });

  final TextEditingController controller;
  final VoidCallback onJoin;
  final String? helper;
  final String? error;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      TextField(
        controller: controller,
        textCapitalization: TextCapitalization.characters,
        autocorrect: false,
        enableSuggestions: false,
        textInputAction: TextInputAction.go,
        onSubmitted: (_) => onJoin(),
        decoration: InputDecoration(
          labelText: tr('Tischcode', 'Table code'),
          helperText: helper,
          errorText: error,
          errorMaxLines: 2,
          border: const OutlineInputBorder(),
        ),
      ),
      const SizedBox(height: 12),
      OutlinedButton(
        onPressed: onJoin,
        child: Text(tr('Mit Code beitreten', 'Join with code')),
      ),
    ],
  );
}

/// Der Tisch von [name], an den man sich mit einem Tipp setzt.
class FoundTableTile extends StatelessWidget {
  const FoundTableTile({super.key, required this.name, required this.onJoin});

  final String name;
  final VoidCallback onJoin;

  @override
  Widget build(BuildContext context) => Card(
    color: SettingsScope.of(context).cloth.dark,
    child: ListTile(
      title: Text(tr('Tisch von $name', "$name's table")),
      trailing: const Icon(Icons.chevron_right),
      onTap: onJoin,
    ),
  );
}

/// Steht da, solange noch kein Tisch gefunden ist.
class SearchingRow extends StatelessWidget {
  const SearchingRow(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      const SizedBox.square(
        dimension: 18,
        child: CircularProgressIndicator(strokeWidth: 2.5),
      ),
      const SizedBox(width: 12),
      Expanded(child: Text(text, style: const TextStyle(fontSize: 16))),
    ],
  );
}

/// Seite, auf der man sich mit seinem Namen an einen Tisch setzt.
mixin TakesSeat<W extends StatefulWidget> on State<W> {
  /// Der Name im Eingabefeld, am Anfang der vom letzten Mal.
  final nameField = TextEditingController();
  String? nameError;
  bool _loaded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final settings = SettingsScope.of(context);
    if (_loaded) return;
    _loaded = true;
    nameField.text = settings.playerName;
  }

  @override
  void dispose() {
    nameField.dispose();
    super.dispose();
  }

  /// Merkt sich den Namen; `false`, wenn noch keiner eingegeben ist.
  bool saveName() {
    final settings = SettingsScope.of(context)..playerName = nameField.text;
    final missing = settings.playerName.isEmpty;
    setState(
      () => nameError = missing
          ? tr('Gib zuerst deinen Namen ein', 'Enter your name first')
          : null,
    );
    return !missing;
  }

  /// Setzt den Menschen mit seinem Namen an den Tisch, den [open] öffnet.
  /// Kehrt zurück, wenn er wieder aufgestanden ist, und gleich, wenn der Name
  /// noch fehlt.
  Future<void> takeSeat(LanSession Function(TablePlayer player) open) async {
    if (!saveName()) return;
    FocusScope.of(context).unfocus();
    await showSharedTable(context, open(SettingsScope.of(context).tablePlayer));
  }
}
