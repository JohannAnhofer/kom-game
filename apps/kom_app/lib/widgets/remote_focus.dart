import 'package:material_ui/material_ui.dart';

/// Sorgt auf dem Fernseher dafür, dass immer eine Taste gewählt ist.
///
/// Mit der Fernbedienung lässt sich nur drücken, was gerade gewählt ist. Auf
/// neuen Bildschirmen, in Dialogen und wenn die gewählte Taste verschwindet,
/// springt die Wahl darum von selbst auf die erste Taste.
class RemoteFocus extends StatefulWidget {
  const RemoteFocus({super.key, required this.child});
  final Widget child;

  @override
  State<RemoteFocus> createState() => _RemoteFocusState();
}

class _RemoteFocusState extends State<RemoteFocus> {
  @override
  void initState() {
    super.initState();
    // Ohne Berührung soll die Wahl von Anfang an zu sehen sein.
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
    _afterFrame();
  }

  @override
  void dispose() {
    FocusManager.instance.highlightStrategy = FocusHighlightStrategy.automatic;
    super.dispose();
  }

  void _afterFrame() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!mounted) return;
    final now = FocusManager.instance.primaryFocus;
    if (now is FocusScopeNode && now.context != null) {
      final buttons = now.traversalDescendants;
      if (buttons.isNotEmpty) now.nextFocus();
    }
    _afterFrame();
  });

  @override
  Widget build(BuildContext context) => widget.child;
}
