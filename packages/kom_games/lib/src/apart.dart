/// Rechnen neben dem Hauptprogramm, je nach Plattform.
library;

export 'apart_web.dart' if (dart.library.io) 'apart_io.dart';
