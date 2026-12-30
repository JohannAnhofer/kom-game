import 'package:card_core/card_core.dart' show tr;
import 'package:material_ui/material_ui.dart';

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
