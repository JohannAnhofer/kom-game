import 'package:material_ui/material_ui.dart';

/// So stark wird die Oberfläche auf einem Bildschirm der Größe [screen]
/// vergrößert. Handys behalten 1, auch quer. Auf dem Fernseher ist alles so
/// groß, dass man es vom Sofa aus lesen kann.
double scaleForScreen(Size screen, {bool television = false}) => television
    ? screen.shortestSide / 540
    : (screen.shortestSide / 740).clamp(1.0, 1.6);

/// Vergrößert auf Tablets die ganze App: Karten, Plätze, Schrift und Tasten.
///
/// Alle Maße sind für ein Handy gedacht. Ein Tablet liegt weiter weg und hat
/// viel mehr Platz, dort sähe sonst alles verloren aus. Der Inhalt rechnet
/// mit einem entsprechend kleineren Bildschirm.
class ScreenScale extends StatelessWidget {
  const ScreenScale({super.key, required this.child, this.television = false});
  final Widget child;
  final bool television;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final scale = scaleForScreen(media.size, television: television);
    final size = media.size / scale;
    // Auch bei 1 derselbe Aufbau, damit beim Drehen oder Teilen des
    // Bildschirms nichts neu entsteht.
    return FittedBox(
      child: SizedBox.fromSize(
        size: size,
        child: MediaQuery(
          data: media.copyWith(
            size: size,
            devicePixelRatio: media.devicePixelRatio * scale,
            padding: media.padding / scale,
            viewPadding: media.viewPadding / scale,
            viewInsets: media.viewInsets / scale,
            systemGestureInsets: media.systemGestureInsets / scale,
          ),
          child: child,
        ),
      ),
    );
  }
}
