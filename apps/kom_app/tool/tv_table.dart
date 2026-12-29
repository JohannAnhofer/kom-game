import 'package:flutter/widgets.dart';
import 'package:kom_app/main.dart' as app;
import 'package:kom_app/screens/lan_screen.dart';
import 'package:kom_app/screens/television_screen.dart';

/// Startet die App auf dem Apple TV und eröffnet gleich den Tisch. So prüft
/// der Simulator auf GitHub auch ohne Fernbedienung, ob man dazukommt.
Future<void> main() async {
  await app.main();
  await Future<void>.delayed(const Duration(seconds: 5));
  void visit(Element element) {
    if (element.widget is TelevisionScreen) {
      openSharedTable(element);
      return;
    }
    element.visitChildren(visit);
  }

  WidgetsBinding.instance.rootElement?.visitChildren(visit);
}
