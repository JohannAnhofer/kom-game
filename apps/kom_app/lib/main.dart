import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'app_settings.dart';
import 'app_version.dart';
import 'card_sounds.dart';
import 'lan/browser_guest.dart';
import 'screens/browser_guest_screen.dart';
import 'screens/home_screen.dart';
import 'screens/television_screen.dart';
import 'television.dart';
import 'theme.dart';
import 'widgets/playing_card.dart';
import 'widgets/remote_focus.dart';
import 'widgets/screen_scale.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    for (final font in ['Rokkitt', 'Cabin']) {
      final text = await rootBundle.loadString('fonts/$font-OFL.txt');
      yield LicenseEntryWithLineBreaks([font], text);
    }
    final sounds = await rootBundle.loadString('assets/sounds/LICENSE.txt');
    yield LicenseEntryWithLineBreaks(['Kartengeräusche'], sounds);
  });
  runApp(KomApp(settings: await AppSettings.load()));
  // Erst wenn die Startseite steht, dann merkt man davon nichts.
  WidgetsBinding.instance.addPostFrameCallback((_) {
    cardSounds.prepare();
    final view = WidgetsBinding.instance.platformDispatcher.implicitView;
    if (view == null) return;
    final ratio = view.devicePixelRatio;
    prepareCards(
      ratio *
          scaleForScreen(view.physicalSize / ratio, television: isTelevision),
    );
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
          theme: komTheme(
            SettingsScope.of(context).cloth,
            television: isTelevision,
          ),
          builder: (_, child) => ScreenScale(
            television: isTelevision,
            child: isTelevision ? RemoteFocus(child: child!) : child!,
          ),
          home: isBrowserGuest
              ? const BrowserGuestScreen()
              : isTelevision
              ? const TelevisionScreen()
              : const HomeScreen(),
        ),
      ),
    );
  }
}
