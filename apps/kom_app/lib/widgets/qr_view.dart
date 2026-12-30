import 'package:card_core/card_core.dart' show tr;
import 'package:material_ui/material_ui.dart';
import 'package:qr/qr.dart';

import '../theme.dart';

/// Ein QR-Code mit dem nötigen hellen Rand.
class QrView extends StatelessWidget {
  const QrView(this.data, {super.key, required this.size});

  final String data;
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    image: true,
    label: tr('QR-Code für $data', 'QR code for $data'),
    child: CustomPaint(size: Size.square(size), painter: _QrPainter(data)),
  );
}

class _QrPainter extends CustomPainter {
  _QrPainter(this.data)
    : _image = QrImage(
        QrCode.fromData(data: data, errorCorrectLevel: QrErrorCorrectLevel.M),
      );

  final String data;
  final QrImage _image;

  /// Heller Rand in Modulen, laut Norm mindestens 4.
  static const _quiet = 4;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = KomColors.paper);
    final count = _image.moduleCount;
    final module = size.width / (count + 2 * _quiet);
    // Ohne Kantenglättung entstehen keine hellen Fugen zwischen den Modulen.
    final ink = Paint()
      ..color = KomColors.ink
      ..isAntiAlias = false;
    for (var row = 0; row < count; row++) {
      for (var col = 0; col < count; col++) {
        if (!_image.isDark(row, col)) continue;
        canvas.drawRect(
          Rect.fromLTWH(
            (col + _quiet) * module,
            (row + _quiet) * module,
            module,
            module,
          ),
          ink,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_QrPainter old) => old.data != data;
}
