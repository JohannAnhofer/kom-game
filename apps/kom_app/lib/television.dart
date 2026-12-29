import 'package:flutter/foundation.dart';

import 'television_web.dart'
    if (dart.library.io) 'television_io.dart'
    as platform;

/// Ob die App auf einem Apple TV läuft. Dort gibt es keine Handkarten und
/// keinen Finger, sondern nur den Tisch für alle und eine Fernbedienung.
bool get isTelevision => debugIsTelevision ?? platform.isTelevision;

/// Ersetzt in Tests die Erkennung des Geräts.
@visibleForTesting
bool? debugIsTelevision;
