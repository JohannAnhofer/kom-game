import 'package:card_core/card_core.dart' show Language, tr;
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
    yield LicenseEntryWithLineBreaks([
      tr('Kartengeräusche', 'Card sounds'),
    ], sounds);
  });
  runApp(KomApp(settings: await AppSettings.load()));
  // Erst wenn die Startseite steht, dann merkt man davon nichts.
  WidgetsBinding.instance.addPostFrameCallback((_) {
    cardSounds.prepare();
    _drawCards();
  });
}

void _drawCards() {
  final view = WidgetsBinding.instance.platformDispatcher.implicitView;
  if (view == null) return;
  final ratio = view.devicePixelRatio;
  prepareCards(
    ratio * scaleForScreen(view.physicalSize / ratio, television: isTelevision),
  );
}

class KomApp extends StatefulWidget {
  const KomApp({super.key, required this.settings});

  final AppSettings settings;

  @override
  State<KomApp> createState() => _KomAppState();
}

class _KomAppState extends State<KomApp> {
  late Language _shown = widget.settings.language;

  @override
  void initState() {
    super.initState();
    widget.settings.addListener(_followLanguage);
  }

  @override
  void didUpdateWidget(KomApp old) {
    super.didUpdateWidget(old);
    if (old.settings == widget.settings) return;
    old.settings.removeListener(_followLanguage);
    widget.settings.addListener(_followLanguage);
  }

  @override
  void dispose() {
    widget.settings.removeListener(_followLanguage);
    super.dispose();
  }

  /// Baut nach einem Wechsel der Sprache alles neu, auch die Bildschirme
  /// darunter. Von selbst täten das nur Widgets, die von den Einstellungen
  /// abhängen.
  void _followLanguage() {
    if (_shown == widget.settings.language) return;
    _shown = widget.settings.language;
    _drawCards();
    void rebuild(Element element) {
      element.markNeedsBuild();
      element.visitChildren(rebuild);
    }

    rebuild(context as Element);
  }

  @override
  Widget build(BuildContext context) {
    return SettingsScope(
      settings: widget.settings,
      child: Builder(
        builder: (context) => MaterialApp(
          title: appName,
          debugShowCheckedModeBanner: false,
          locale: Locale(SettingsScope.of(context).language.code),
          supportedLocales: [for (final l in Language.values) Locale(l.code)],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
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
