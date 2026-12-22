/// Netzzugriff je nach Plattform: Apps können Tische eröffnen, im Browser
/// kann man nur beitreten.
library;

export 'lan_network_web.dart' if (dart.library.io) 'lan_network_io.dart';

/// Fester Port des Spiels, damit der Tischcode nur die Adresse braucht.
const int lanPort = 47155;
