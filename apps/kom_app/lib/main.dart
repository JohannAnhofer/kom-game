import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'app_settings.dart';
import 'app_version.dart';
import 'lan/browser_guest.dart';
import 'screens/browser_guest_screen.dart';
import 'screens/home_screen.dart';
import 'theme.dart';
import 'widgets/playing_card.dart';
import 'widgets/screen_scale.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    for (final font in ['Rokkitt', 'Cabin']) {
      final text = await rootBundle.loadString('fonts/$font-OFL.txt');
      yield LicenseEntryWithLineBreaks([font], text);
    }
  });
  runApp(KomApp(settings: await AppSettings.load()));
  // Erst wenn die Startseite steht, dann merkt man davon nichts.
  WidgetsBinding.instance.addPostFrameCallback((_) {
    final view = WidgetsBinding.instance.platformDispatcher.implicitView;
    if (view == null) return;
    final ratio = view.devicePixelRatio;
    prepareCards(ratio * scaleForScreen(view.physicalSize / ratio));
  });
}

class KomApp extends StatelessWidget {
  const KomApp({super.key, required this.settings});

  final AppSettings settings;

  @override
  Widget build(BuildContext context) {
    return SettingsScope(
      settings: settings,
      child: Builder(
        builder: (context) => MaterialApp(
          title: appName,
          debugShowCheckedModeBanner: false,
          theme: komTheme(SettingsScope.of(context).cloth),
          builder: (_, child) => ScreenScale(child: child!),
          home: isBrowserGuest
              ? const BrowserGuestScreen()
              : const HomeScreen(),
        ),
      ),
    );
  }
}
