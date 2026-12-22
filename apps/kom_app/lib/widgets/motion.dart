import 'package:material_ui/material_ui.dart';

import '../app_settings.dart';

/// Dauer einer Animation im gewählten Tempo. Null, wenn auf dem Gerät
/// „Bewegung reduzieren“ eingeschaltet ist.
Duration motion(BuildContext context, int milliseconds) {
  if (MediaQuery.disableAnimationsOf(context)) return Duration.zero;
  final pace = SettingsScope.of(context).pace;
  return Duration(milliseconds: (milliseconds * pace.factor).round());
}
