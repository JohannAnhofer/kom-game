/// Verkleinert Nachrichten für die langsame Leitung über Bluetooth. Im
/// Browser gibt es kein Bluetooth, dort fehlt auch das Packen.
library;

export 'packing_web.dart' if (dart.library.io) 'packing_io.dart';
