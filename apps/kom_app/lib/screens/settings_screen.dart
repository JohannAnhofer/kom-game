import 'package:card_core/card_core.dart' show Language, tr;
import 'package:material_ui/material_ui.dart';

import '../app_settings.dart';
import '../app_version.dart';
import '../television.dart';
import '../theme.dart';
import '../widgets/option_row.dart';
import 'picture_screen.dart';

/// Einstellungen zu Aussehen und Bedienung. Änderungen gelten sofort, auch
/// in einer laufenden Partie.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = SettingsScope.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(tr('Einstellungen', 'Settings'))),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              children: [
                ChoiceRow<Language>(
                  label: tr('Sprache', 'Language'),
                  values: Language.values,
                  text: (l) => l.label,
                  selected: settings.language,
                  onChanged: (l) => settings.language = l,
                ),
                if (!isTelevision) ...[
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      tr('Dein Bild', 'Your picture'),
                      style: TextStyle(fontSize: 16),
                    ),
                    subtitle: Text(
                      tr(
                        'Foto oder Figur, für dich und deine Mitspieler',
                        'Photo or character, for you and the other players',
                      ),
                      style: TextStyle(fontSize: 14),
                    ),
                    trailing: const OwnPictureButton(size: 48),
                    onTap: () => openPictureScreen(context),
                  ),
                  const SizedBox(height: 12),
                ],
                Text(
                  tr('Tischtuch', 'Tablecloth'),
                  style: TextStyle(fontSize: 16),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    for (final c in Cloth.values)
                      Expanded(
                        child: _ClothSwatch(
                          cloth: c,
                          selected: settings.cloth == c,
                          onTap: () => settings.cloth = c,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                ChoiceRow<Pace>(
                  label: tr('Spieltempo', 'Game speed'),
                  values: Pace.values,
                  text: (p) => p.label,
                  selected: settings.pace,
                  onChanged: (p) => settings.pace = p,
                ),
                if (!isTelevision)
                  SwitchRow(
                    label: tr(
                      'Karten gemeinsam auswählen',
                      'Select cards together',
                    ),
                    hint: tr(
                      'Präsident: ein Tipp wählt alle passenden Karten',
                      'President: one tap selects all matching cards',
                    ),
                    value: settings.quickSelect,
                    onChanged: (v) => settings.quickSelect = v,
                  ),
                if (!isTelevision)
                  SwitchRow(
                    label: 'Vibration',
                    hint: tr(
                      'Kurz spürbar beim Auswählen und Legen (nur in der App)',
                      'Short buzz when selecting and playing (app only)',
                    ),
                    value: settings.haptics,
                    onChanged: (v) => settings.haptics = v,
                  ),
                SwitchRow(
                  label: tr('Kartengeräusche', 'Card sounds'),
                  hint: tr(
                    'Mischen, austeilen, ausspielen und einsammeln',
                    'Shuffling, dealing, playing and collecting',
                  ),
                  value: settings.cardSounds,
                  onChanged: (v) => settings.cardSounds = v,
                ),
                SwitchRow(
                  label: tr('Sprüche am Tisch', 'Table talk'),
                  hint: isTelevision
                      ? tr(
                          'Was die Spieler sagen, steht über dem Tisch',
                          'What the players say is shown above the table',
                        )
                      : tr(
                          'Mitspieler sticheln und prahlen, du auch',
                          'Players tease and boast, and so can you',
                        ),
                  value: settings.taunts,
                  onChanged: (v) => settings.taunts = v,
                ),
                if (settings.taunts)
                  SwitchRow(
                    label: tr('Sprüche hören', 'Hear the table talk'),
                    hint: tr(
                      'Die Sprüche aus der Auswahl werden gesprochen',
                      'The lines from the menu are spoken (in German)',
                    ),
                    value: settings.tauntVoice,
                    onChanged: (v) => settings.tauntVoice = v,
                  ),
                SwitchRow(
                  label: tr('Höfliche Titel', 'Polite titles'),
                  hint: tr(
                    'Präsident: „Bettler“ statt „Arschloch“',
                    'President: “Beggar” instead of “Asshole”',
                  ),
                  value: settings.politeTitles,
                  onChanged: (v) => settings.politeTitles = v,
                ),
                const SizedBox(height: 16),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    onPressed: () => showLicensePage(
                      context: context,
                      applicationName: appName,
                    ),
                    child: Text(tr('Lizenzen', 'Licences')),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ClothSwatch extends StatelessWidget {
  const _ClothSwatch({
    required this.cloth,
    required this.selected,
    required this.onTap,
  });

  final Cloth cloth;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    label: cloth.label,
    excludeSemantics: true,
    onTap: onTap,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Column(
          children: [
            Container(
              height: 52,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                gradient: RadialGradient(
                  radius: 1.4,
                  colors: [cloth.light, cloth.dark],
                ),
                border: Border.all(
                  width: 3,
                  color: selected ? KomColors.brass : KomColors.rail,
                ),
              ),
              alignment: Alignment.center,
              child: selected
                  ? const Icon(Icons.check, color: KomColors.brass)
                  : null,
            ),
            const SizedBox(height: 4),
            Text(cloth.label, maxLines: 1),
          ],
        ),
      ),
    ),
  );
}
