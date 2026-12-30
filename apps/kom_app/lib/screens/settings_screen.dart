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
      appBar: AppBar(title: const Text('Einstellungen')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              children: [
                if (!isTelevision) ...[
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'Dein Bild',
                      style: TextStyle(fontSize: 16),
                    ),
                    subtitle: const Text(
                      'Foto oder Figur, für dich und deine Mitspieler',
                      style: TextStyle(fontSize: 14),
                    ),
                    trailing: const OwnPictureButton(size: 48),
                    onTap: () => openPictureScreen(context),
                  ),
                  const SizedBox(height: 12),
                ],
                const Text('Tischtuch', style: TextStyle(fontSize: 16)),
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
                  label: 'Spieltempo',
                  values: Pace.values,
                  text: (p) => p.label,
                  selected: settings.pace,
                  onChanged: (p) => settings.pace = p,
                ),
                if (!isTelevision)
                  SwitchRow(
                    label: 'Karten gemeinsam auswählen',
                    hint: 'Präsident: ein Tipp wählt alle passenden Karten',
                    value: settings.quickSelect,
                    onChanged: (v) => settings.quickSelect = v,
                  ),
                if (!isTelevision)
                  SwitchRow(
                    label: 'Vibration',
                    hint: 'Kurz spürbar beim Auswählen und Legen (nur in der App)',
                    value: settings.haptics,
                    onChanged: (v) => settings.haptics = v,
                  ),
                SwitchRow(
                  label: 'Kartengeräusche',
                  hint: 'Mischen, austeilen, ausspielen und einsammeln',
                  value: settings.cardSounds,
                  onChanged: (v) => settings.cardSounds = v,
                ),
                SwitchRow(
                  label: 'Sprüche am Tisch',
                  hint: isTelevision
                      ? 'Was die Spieler sagen, steht über dem Tisch'
                      : 'Mitspieler sticheln und prahlen, du auch',
                  value: settings.taunts,
                  onChanged: (v) => settings.taunts = v,
                ),
                if (settings.taunts)
                  SwitchRow(
                    label: 'Sprüche hören',
                    hint: 'Die Sprüche aus der Auswahl werden gesprochen',
                    value: settings.tauntVoice,
                    onChanged: (v) => settings.tauntVoice = v,
                  ),
                SwitchRow(
                  label: 'Höfliche Titel',
                  hint: 'Präsident: „Bettler“ statt „Arschloch“',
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
                    child: const Text('Lizenzen'),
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
