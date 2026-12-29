import 'dart:io';

/// Zum Ausprobieren ohne Apple TV: `--dart-define=KOM_TV=true`.
final bool isTelevision =
    Platform.operatingSystem == 'tvos' || const bool.fromEnvironment('KOM_TV');
