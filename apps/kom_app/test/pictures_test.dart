import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:kom_app/app_settings.dart';
import 'package:kom_app/lan/lan_session.dart';
import 'package:kom_app/lan/table_player.dart';
import 'package:kom_app/player_photo.dart';
import 'package:kom_app/screens/local_table_screen.dart';
import 'package:kom_app/screens/lan_table_screen.dart';
import 'package:kom_app/screens/picture_screen.dart';
import 'package:kom_app/screens/settings_screen.dart';
import 'package:kom_app/theme.dart';
import 'package:kom_app/widgets/player_picture.dart';
import 'package:kom_app/widgets/seat_view.dart';
import 'package:kom_games/kom_games.dart';
import 'package:material_ui/material_ui.dart';
import 'package:praesident_core/praesident_core.dart' as core;

import 'helpers.dart';

/// Kamera und Fotos aus dem Speicher.
class _FakePicker extends ImagePickerPlatform {
  Uint8List? file;
  Exception? error;
  final List<ImageSource> asked = [];

  @override
  Future<XFile?> getImageFromSource({
    required ImageSource source,
    ImagePickerOptions options = const ImagePickerOptions(),
  }) async {
    asked.add(source);
    if (error case final error?) throw error;
    return file == null ? null : XFile.fromData(file!);
  }
}

/// Links rot, rechts blau, in der Mitte ein breites grünes Feld.
Uint8List _widePhoto() {
  final image = img.Image(width: 600, height: 200)
    ..clear(img.ColorRgb8(0, 200, 0));
  img.fillRect(
    image,
    x1: 0,
    y1: 0,
    x2: 199,
    y2: 199,
    color: img.ColorRgb8(220, 0, 0),
  );
  img.fillRect(
    image,
    x1: 400,
    y1: 0,
    x2: 599,
    y2: 199,
    color: img.ColorRgb8(0, 0, 220),
  );
  return img.encodePng(image);
}

String _smallPhoto() =>
    base64Encode(img.encodeJpg(img.Image(width: 8, height: 8)));

Future<void> _show(
  WidgetTester tester,
  AppSettings settings,
  Widget home,
) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    SettingsScope(
      settings: settings,
      child: MaterialApp(theme: komTheme(Cloth.petrol), home: home),
    ),
  );
  await tester.pump();
}

/// Lässt Bilder laden, das geht nur mit der echten Uhr.
Future<void> _load(WidgetTester tester, bool Function() ready) async {
  for (var i = 0; i < 300 && !ready(); i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump(const Duration(milliseconds: 50));
  }
  expect(ready(), isTrue);
  await tester.pumpAndSettle();
}

void main() {
  test('zu jeder Figur gibt es ein Bild und einen Namen', () {
    final files = {
      for (final file in Directory('assets/players').listSync())
        file.uri.pathSegments.last,
    };
    expect(files, {for (final face in core.playerFaces) '$face.webp'});
    final names = {for (final face in core.playerFaces) faceName(face)};
    expect(names, hasLength(core.playerFaces.length));
    expect(names, isNot(contains(null)));
  });

  testWidgets('das eigene Bild bleibt gespeichert, Unsinn nicht', (_) async {
    final settings = await testSettings();
    expect(settings.ownImage, isNull);
    settings.playerPicture = 'fox';
    expect((await AppSettings.load()).playerPicture, 'fox');
    expect((await AppSettings.load()).ownImage, isA<AssetImage>());
    settings.playerPicture = null;
    expect((await AppSettings.load()).playerPicture, isNull);

    final broken = await testSettings({'playerPicture': '../../geheim'});
    expect(broken.playerPicture, isNull);
  });

  testWidgets('gegen die KI hat jeder ein anderes Bild', (tester) async {
    final settings = await testSettings({'playerPicture': 'fox'});
    await _show(
      tester,
      settings,
      const LocalTableScreen(setup: PraesidentSetup(players: 8)),
    );
    final seats = tester.widgetList<SeatView>(find.byType(SeatView));
    final images = {for (final s in seats) (s.image! as AssetImage).assetName};
    expect(images, hasLength(7));
    expect(images, isNot(contains('assets/players/fox.webp')));
    // Das eigene liegt unten auf dem Rand.
    expect(
      tester
          .widgetList<PlayerPicture>(find.byType(PlayerPicture))
          .where((p) => p.image == settings.ownImage),
      hasLength(1),
    );
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('Figur in den Einstellungen wählen und wieder ablegen', (
    tester,
  ) async {
    final settings = await testSettings();
    await _show(tester, settings, const SettingsScreen());
    await tester.tap(find.text('Dein Bild'));
    await tester.pumpAndSettle();
    expect(find.text('Ohne Bild spielen'), findsNothing);

    final semantics = tester.ensureSemantics();
    await tester.tap(find.bySemanticsLabel('Schlafender Bär'));
    await tester.pump();
    expect(settings.playerPicture, 'bear');
    semantics.dispose();

    await tester.scrollUntilVisible(
      find.text('Ohne Bild spielen'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump();
    await tester.tap(find.text('Ohne Bild spielen'));
    await tester.pump();
    expect(settings.playerPicture, isNull);
    expect(tester.takeException(), isNull);
  });

  group('Foto', () {
    late _FakePicker picker;
    setUp(() => ImagePickerPlatform.instance = picker = _FakePicker());

    testWidgets('aufnehmen, verschieben und übernehmen', (tester) async {
      picker.file = _widePhoto();
      final settings = await testSettings();
      await _show(tester, settings, const PictureScreen());
      await tester.tap(find.text('Kamera'));
      final done = find.text('Übernehmen');
      await _load(tester, () => done.evaluate().isNotEmpty);
      expect(picker.asked, [ImageSource.camera]);

      // Zuerst ist die Mitte zu sehen, nach dem Ziehen der linke Rand.
      await tester.drag(find.byType(InteractiveViewer), const Offset(900, 0));
      await tester.pumpAndSettle();
      await tester.tap(done);
      await _load(tester, () => settings.playerPicture != null);

      final photo = settings.playerPicture!;
      expect(core.isPhoto(photo), isTrue);
      final small = img.decodeJpg(base64Decode(photo))!;
      expect((small.width, small.height), (photoPixels, photoPixels));
      final middle = small.getPixel(photoPixels ~/ 2, photoPixels ~/ 2);
      expect(middle.r, greaterThan(190));
      expect(middle.g, lessThan(40));
      expect(find.text('Dein Bild'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('ohne Verschieben zählt die Mitte', (tester) async {
      picker.file = _widePhoto();
      final settings = await testSettings();
      await _show(tester, settings, const PictureScreen());
      await tester.tap(find.text('Fotos'));
      final done = find.text('Übernehmen');
      await _load(tester, () => done.evaluate().isNotEmpty);
      expect(picker.asked, [ImageSource.gallery]);
      await tester.tap(done);
      await _load(tester, () => settings.playerPicture != null);
      final small = img.decodeJpg(base64Decode(settings.playerPicture!))!;
      for (final x in [4, photoPixels - 5]) {
        expect(small.getPixel(x, 96).g, greaterThan(170));
        expect(small.getPixel(x, 96).r, lessThan(40));
      }
    });

    testWidgets('Abbruch und Fehler ändern nichts', (tester) async {
      final settings = await testSettings({'playerPicture': 'owl'});
      await _show(tester, settings, const PictureScreen());
      await tester.tap(find.text('Fotos'));
      await tester.pumpAndSettle();
      expect(find.byType(SnackBar), findsNothing);

      picker.error = PlatformException(code: 'camera_access_denied');
      await tester.tap(find.text('Kamera'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.textContaining('Kein Zugriff auf die Kamera'), findsOne);
      expect(settings.playerPicture, 'owl');
    });
  });

  testWidgets('Fotos der Gäste im Warteraum und am Tisch', (tester) async {
    final session = LanSession.host(
      TablePlayer(name: 'Johny', token: 'gastgeber', picture: 'cat'),
      size: 3,
      tableGame: const PraesidentSetup().tableGame().resized(3),
      port: 0,
    );
    await _show(
      tester,
      await testSettings({'playerPicture': 'cat'}),
      LanTableScreen(session: session),
    );
    final (hostEnd, guestEnd) = core.localLinks();
    session.host!.connect(hostEnd);
    final seen = <String?>{};
    guestEnd.messages.listen((json) {
      if (core.HostMessage.parse(json) case core.LobbyMessage(:final lobby)) {
        seen.addAll(lobby.people.map((p) => p.picture));
      }
    });
    guestEnd
      ..send(const core.HelloMessage(name: 'Anna', token: 'anna').toJson())
      ..send(core.PictureMessage(_smallPhoto()).toJson());
    await tester.pump();
    await tester.pump();
    expect(seen, contains('cat'));

    ImageProvider? imageOf(String name) => tester
        .widgetList<PlayerPicture>(find.byType(PlayerPicture))
        .firstWhere((p) => p.name == name)
        .image;
    final photo = imageOf('Anna');
    expect(photo, session.photos.values.single);

    await tester.tap(find.text('Partie starten'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(imageOf('Anna'), photo);
    final images = [
      for (final s in tester.widgetList<SeatView>(find.byType(SeatView)))
        s.image,
    ];
    expect(images, [photo, isA<AssetImage>()]);

    // Auch im Punktestand, der über dem Tisch aufgeht.
    await tester.tap(find.byTooltip('Punktestand'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    final rows = find.byType(ScoreRow);
    expect(rows, findsNWidgets(3));
    final shown = find.descendant(of: rows, matching: find.byType(Image));
    expect(shown, findsNWidgets(3));
    expect(
      tester.widgetList<Image>(shown).map((i) => i.image),
      contains(photo),
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}
