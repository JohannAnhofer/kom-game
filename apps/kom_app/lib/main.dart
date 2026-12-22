import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'app_settings.dart';
import 'screens/home_screen.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    for (final font in ['Rokkitt', 'Cabin']) {
      final text = await rootBundle.loadString('fonts/$font-OFL.txt');
      yield LicenseEntryWithLineBreaks([font], text);
    }
  });
  runApp(KomApp(settings: await AppSettings.load()));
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
          title: 'KoM',
          debugShowCheckedModeBanner: false,
          theme: komTheme(SettingsScope.of(context).cloth),
          home: const HomeScreen(),
        ),
      ),
    );
  }
}
