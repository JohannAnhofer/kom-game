import 'dart:math';
import 'dart:ui' as ui;

import 'package:card_core/card_core.dart' show playerFaces, tr;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../app_settings.dart';
import '../player_photo.dart';
import '../theme.dart';
import '../widgets/player_picture.dart';

/// Das eigene Bild zum Antippen, führt zur Auswahl.
class OwnPictureButton extends StatelessWidget {
  const OwnPictureButton({super.key, this.size = 56});
  final double size;

  @override
  Widget build(BuildContext context) {
    final settings = SettingsScope.of(context);
    final image = settings.ownImage;
    return Semantics(
      button: true,
      label: image == null
          ? tr('Eigenes Bild wählen', 'Choose your picture')
          : tr('Eigenes Bild ändern', 'Change your picture'),
      excludeSemantics: true,
      onTap: () => openPictureScreen(context),
      child: InkResponse(
        onTap: () => openPictureScreen(context),
        radius: size * 0.6,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            if (image == null)
              Container(
                width: size,
                height: size,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: KomColors.rail,
                  border: Border.all(color: KomColors.brass, width: 2),
                ),
                child: Icon(Icons.person, size: size * 0.6),
              )
            else
              PlayerPicture(
                image: image,
                name: settings.playerName,
                size: size,
                ring: KomColors.brass,
              ),
            Positioned(
              right: -4,
              bottom: -4,
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: KomColors.brass,
                ),
                child: const Icon(Icons.edit, size: 14, color: KomColors.ink),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

void openPictureScreen(BuildContext context) =>
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const PictureScreen()));

/// Auswahl des eigenen Bilds: ein Foto oder eine der Figuren.
class PictureScreen extends StatefulWidget {
  const PictureScreen({super.key});

  @override
  State<PictureScreen> createState() => _PictureScreenState();
}

class _PictureScreenState extends State<PictureScreen> {
  bool _busy = false;

  /// Am Computer öffnet sich auch im Browser nur die Auswahl von Dateien.
  static bool get _hasCamera =>
      defaultTargetPlatform == TargetPlatform.iOS ||
      defaultTargetPlatform == TargetPlatform.android;

  Future<void> _take(ImageSource source) async {
    if (_busy) return;
    setState(() => _busy = true);
    final settings = SettingsScope.of(context);
    try {
      final file = await ImagePicker().pickImage(
        source: source,
        // Mehr braucht es nicht, und iOS macht daraus gleich ein JPEG.
        maxWidth: 1280,
        maxHeight: 1280,
        preferredCameraDevice: CameraDevice.front,
        requestFullMetadata: false,
      );
      if (file == null) return;
      final image = await decodeImageFromList(await file.readAsBytes());
      if (!mounted) {
        image.dispose();
        return;
      }
      final photo = await Navigator.of(context).push(
        MaterialPageRoute<String>(builder: (_) => _CutScreen(photo: image)),
      );
      if (photo != null) settings.playerPicture = photo;
    } on Object catch (e) {
      debugPrint('Kein Foto: $e');
      _complain(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _complain(Object error) {
    if (!mounted) return;
    final text = switch (error) {
      PlatformException(code: 'camera_access_denied') => tr(
        'Kein Zugriff auf die Kamera. Du kannst ihn in den Einstellungen '
            'deines Geräts erlauben.',
        "No access to the camera. You can allow it in your device's "
            'settings.',
      ),
      PlatformException(code: 'photo_access_denied') => tr(
        'Kein Zugriff auf die Fotos. Du kannst ihn in den Einstellungen '
            'deines Geräts erlauben.',
        "No access to the photos. You can allow it in your device's "
            'settings.',
      ),
      PlatformException(code: 'no_available_camera') => tr(
        'Dieses Gerät hat keine Kamera.',
        'This device has no camera.',
      ),
      _ => tr(
        'Das Foto lässt sich nicht öffnen. Versuche es mit einem anderen.',
        'The photo cannot be opened. Try another one.',
      ),
    };
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    final settings = SettingsScope.of(context);
    final image = settings.ownImage;
    return Scaffold(
      appBar: AppBar(title: Text(tr('Dein Bild', 'Your picture'))),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              children: [
                Center(
                  child: image == null
                      ? const SizedBox.square(
                          dimension: 112,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: KomColors.rail,
                            ),
                            child: Icon(Icons.person, size: 70),
                          ),
                        )
                      : PlayerPicture(
                          image: image,
                          name: settings.playerName,
                          size: 112,
                          ring: KomColors.brass,
                        ),
                ),
                const SizedBox(height: 12),
                Text(
                  tr(
                    'Am gemeinsamen Tisch sehen es alle Mitspieler.',
                    'At a shared table, all players can see it.',
                  ),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 16),
                ),
                const SizedBox(height: 16),
                Row(
                  spacing: 10,
                  children: [
                    if (_hasCamera)
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _busy
                              ? null
                              : () => _take(ImageSource.camera),
                          icon: const Icon(Icons.photo_camera_outlined),
                          label: Text(tr('Kamera', 'Camera')),
                        ),
                      ),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: _busy
                            ? null
                            : () => _take(ImageSource.gallery),
                        icon: const Icon(Icons.photo_library_outlined),
                        label: Text(tr('Fotos', 'Photos')),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Text(
                  tr('Oder eine Figur', 'Or a character'),
                  style: TextStyle(fontSize: 16),
                ),
                const SizedBox(height: 10),
                GridView.extent(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  maxCrossAxisExtent: 84,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  children: [
                    for (final face in playerFaces)
                      _FaceChoice(
                        face: face,
                        selected: settings.playerPicture == face,
                        onTap: () => settings.playerPicture = face,
                      ),
                  ],
                ),
                if (image != null) ...[
                  const SizedBox(height: 16),
                  Center(
                    child: TextButton(
                      onPressed: () => settings.playerPicture = null,
                      child: Text(
                        tr('Ohne Bild spielen', 'Play without a picture'),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Wie die Figuren heißen, für Vorleseprogramme.
Map<String, String> get _faceNames => {
  'fox': tr('Fuchs mit Monokel', 'Fox with a monocle'),
  'owl': tr('Müde Eule', 'Tired owl'),
  'dachshund': tr('Dackel mit Hut', 'Dachshund with a hat'),
  'cat': tr('Katze mit Sonnenbrille', 'Cat with sunglasses'),
  'frog': tr('Froschkönig', 'Frog prince'),
  'pig': tr('Schwein mit Kochmütze', "Pig with a chef's hat"),
  'chicken': tr('Verrücktes Huhn', 'Crazy chicken'),
  'cow': tr('Kuh mit Blume', 'Cow with a flower'),
  'bear': tr('Schlafender Bär', 'Sleeping bear'),
  'rabbit': tr('Hase', 'Rabbit'),
  'penguin': tr('Pinguin mit Fliege', 'Penguin with a bow tie'),
  'octopus': tr('Krake mit Zylinder', 'Octopus with a top hat'),
  'robot': tr('Roboter', 'Robot'),
  'alien': tr('Außerirdischer', 'Alien'),
  'cactus': tr('Kaktus mit Schnurrbart', 'Cactus with a moustache'),
  'egg': tr('Spiegelei', 'Fried egg'),
  'pretzel': tr('Brezel', 'Pretzel'),
  'unicorn': tr('Einhorn', 'Unicorn'),
  'dino': 'Dino',
  'hedgehog': tr('Igel mit Apfel', 'Hedgehog with an apple'),
  'monkey': tr('Affe mit Kopfhörern', 'Monkey with headphones'),
  'raccoon': tr('Waschbär mit Spielkarte', 'Raccoon with a playing card'),
  'moose': tr('Elch mit Lichterkette', 'Moose with fairy lights'),
  'monster': tr('Zotteliges Monster', 'Shaggy monster'),
  'avocado': 'Avocado',
};

/// Name von [face]; für Tests.
@visibleForTesting
String? faceName(String face) => _faceNames[face];

class _FaceChoice extends StatelessWidget {
  const _FaceChoice({
    required this.face,
    required this.selected,
    required this.onTap,
  });

  final String face;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    label: _faceNames[face],
    excludeSemantics: true,
    onTap: onTap,
    child: InkWell(
      onTap: onTap,
      customBorder: const CircleBorder(),
      child: LayoutBuilder(
        builder: (context, box) => PlayerPicture(
          image: imageOfPicture(face),
          name: '',
          size: box.maxWidth,
          ring: selected ? KomColors.brass : null,
        ),
      ),
    ),
  );
}

/// Schiebt und vergrößert das Foto, bis das Gesicht im Kreis sitzt.
class _CutScreen extends StatefulWidget {
  const _CutScreen({required this.photo});

  /// Gehört ab jetzt diesem Bildschirm.
  final ui.Image photo;

  @override
  State<_CutScreen> createState() => _CutScreenState();
}

class _CutScreenState extends State<_CutScreen> {
  final _view = TransformationController();

  /// Kante des quadratischen Felds; ändert sich beim Drehen des Geräts.
  double? _side;
  bool _busy = false;

  /// So viel muss das Foto verkleinert werden, damit es das Feld gerade füllt.
  double _fit(double side) =>
      side / min(widget.photo.width, widget.photo.height);

  /// Zeigt die Mitte des Fotos.
  void _centre(double side) {
    if (_side == side) return;
    _side = side;
    final size =
        Size(widget.photo.width.toDouble(), widget.photo.height.toDouble()) *
        _fit(side);
    _view.value = Matrix4.translationValues(
      (side - size.width) / 2,
      (side - size.height) / 2,
      0,
    );
  }

  Future<void> _done() async {
    final side = _side!;
    setState(() => _busy = true);
    final place = _view.value.getTranslation();
    final photo = await cutPhoto(
      widget.photo,
      shift: Offset(place.x, place.y),
      scale: _fit(side) * _view.value.getMaxScaleOnAxis(),
      side: side,
    );
    if (mounted) Navigator.of(context).pop(photo);
  }

  @override
  void dispose() {
    _view.dispose();
    widget.photo.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(tr('Ausschnitt wählen', 'Choose the section'))),
    body: SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
        child: Column(
          children: [
            Expanded(
              child: LayoutBuilder(
                builder: (context, box) {
                  final side = min(box.maxWidth, box.maxHeight);
                  _centre(side);
                  return Center(child: _field(side));
                },
              ),
            ),
            const SizedBox(height: 10),
            Text(
              tr(
                'Verschiebe das Foto und zieh es mit zwei Fingern größer',
                'Move the photo and pinch to zoom',
              ),
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _busy ? null : _done,
              child: Text(tr('Übernehmen', 'Apply')),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _field(double side) => SizedBox.square(
    dimension: side,
    child: Stack(
      children: [
        InteractiveViewer(
          transformationController: _view,
          constrained: false,
          minScale: 1,
          maxScale: 6,
          child: SizedBox(
            width: widget.photo.width * _fit(side),
            height: widget.photo.height * _fit(side),
            child: RawImage(image: widget.photo, fit: BoxFit.fill),
          ),
        ),
        const Positioned.fill(
          child: IgnorePointer(child: CustomPaint(painter: _HolePainter())),
        ),
      ],
    ),
  );
}

/// Dunkelt alles ab, was außerhalb des Kreises liegt.
class _HolePainter extends CustomPainter {
  const _HolePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final field = Offset.zero & size;
    canvas
      ..drawPath(
        Path()
          ..fillType = PathFillType.evenOdd
          ..addRect(field)
          ..addOval(field),
        Paint()..color = KomColors.room.withValues(alpha: 0.78),
      )
      ..drawOval(
        field.deflate(1.5),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = KomColors.brass,
      );
  }

  @override
  bool shouldRepaint(_HolePainter old) => false;
}
