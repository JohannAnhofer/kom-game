import 'package:material_ui/material_ui.dart';

import '../app_settings.dart';
import '../card_table_controller.dart';
import '../player_photo.dart';
import '../theme.dart';

/// Gibt die Fotos der Mitspieler an alle Anzeigen am gemeinsamen Tisch weiter.
class PhotoScope extends InheritedWidget {
  const PhotoScope({super.key, required this.photos, required super.child});

  /// Nach ihrer Kennung. Für jedes neue Foto eine neue Liste.
  final Map<String, ImageProvider> photos;

  /// Das Bild, auf das ein Platz mit [picture] verweist.
  static ImageProvider? find(BuildContext context, String? picture) {
    final scope = context.dependOnInheritedWidgetOfExactType<PhotoScope>();
    return scope?.photos[picture] ?? imageOfPicture(picture);
  }

  /// Nimmt die Fotos mit in ein Fenster, das über dem Tisch liegt und sie von
  /// dort nicht mehr sieht.
  static Widget carry(BuildContext context, Widget child) => PhotoScope(
    photos:
        context.getInheritedWidgetOfExactType<PhotoScope>()?.photos ?? const {},
    child: child,
  );

  @override
  bool updateShouldNotify(PhotoScope old) => !identical(photos, old.photos);
}

/// Das Bild von [player]. Das eigene kommt immer von diesem Gerät.
ImageProvider? pictureOfPlayer(
  BuildContext context,
  CardTableController game,
  int player,
) => player == game.human
    ? SettingsScope.of(context).ownImage
    : PhotoScope.find(context, game.pictureOf(player));

/// Rundes Bild eines Spielers; ohne eines der Anfangsbuchstabe von [name].
class PlayerPicture extends StatelessWidget {
  const PlayerPicture({
    super.key,
    required this.image,
    required this.name,
    required this.size,
    this.ring,
    this.letterShift = Offset.zero,
  });

  final ImageProvider? image;
  final String name;
  final double size;

  /// Farbe des Rands.
  final Color? ring;

  /// So weit rückt der Buchstabe aus der Mitte.
  final Offset letterShift;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox.square(
      dimension: size,
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: ring == null
              ? null
              : Border.all(color: ring!, width: size < 40 ? 2 : 3),
        ),
        child: ClipOval(
          child: ColoredBox(
            color: KomColors.seat,
            child: image == null
                ? _initial
                : Image(
                    image: image!,
                    fit: BoxFit.cover,
                    filterQuality: FilterQuality.medium,
                    gaplessPlayback: true,
                    errorBuilder: (_, _, _) => _initial,
                  ),
          ),
        ),
      ),
    ),
  );

  Widget get _initial => Center(
    child: Transform.translate(
      offset: letterShift,
      child: Text(
        name.characters.firstOrNull ?? '?',
        textScaler: TextScaler.noScaling,
        style: TextStyle(
          fontFamily: displayFont,
          fontWeight: FontWeight.w800,
          fontSize: size * 0.54,
          height: 1,
          color: KomColors.ink,
        ),
      ),
    ),
  );
}

/// Eine Zeile im Punktestand: vorne die Bilder von [players], die eigene ist
/// hinterlegt.
class ScoreRow extends StatelessWidget {
  const ScoreRow({
    super.key,
    required this.game,
    required this.players,
    this.padding = 5,
    required this.children,
  });

  final CardTableController game;

  /// Wer sich diese Punkte teilt.
  final List<int> players;
  final double padding;
  final List<Widget> children;

  /// Darunter braucht die Zeile den Platz für den Text. Neben dem Tisch auf
  /// dem Fernseher ist das so, dort sind ohnehin alle Bilder zu sehen.
  static const _roomy = 280.0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => Container(
      decoration: BoxDecoration(
        color: players.contains(game.human)
            ? KomColors.brass.withValues(alpha: 0.18)
            : null,
        borderRadius: BorderRadius.circular(6),
      ),
      padding: EdgeInsets.symmetric(horizontal: 10, vertical: padding),
      child: Row(
        children: [
          if (box.maxWidth >= _roomy)
            for (final (i, p) in players.indexed)
              Padding(
                padding: EdgeInsets.only(
                  right: i == players.length - 1 ? 8 : 2,
                ),
                child: PlayerPicture(
                  image: pictureOfPlayer(context, game, p),
                  name: game.nameOf(p),
                  size: 26,
                ),
              ),
          ...children,
        ],
      ),
    ),
  );
}
