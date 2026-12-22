import 'package:material_ui/material_ui.dart';

/// Farben, die unabhängig vom gewählten Tischtuch gleich bleiben.
abstract final class KomColors {
  /// Raum rund um den Tisch.
  static const room = Color(0xFF2B1A17);
  static const rail = Color(0xFF6B402B);
  static const railDark = Color(0xFF452719);
  static const brass = Color(0xFFE9B949);
  static const paper = Color(0xFFFDFCF7);
  static const ink = Color(0xFF1D2433);
  static const red = Color(0xFFC1272D);
  static const plum = Color(0xFF6B2C6F);
  static const blue = Color(0xFF24508F);
}

/// Wählbare Tischtücher.
enum Cloth {
  petrol('Petrol', Color(0xFF1F6067), Color(0xFF123F45)),
  bordeaux('Bordeaux', Color(0xFF7A2A3A), Color(0xFF501824)),
  green('Grün', Color(0xFF2F6B3F), Color(0xFF1B4728)),
  night('Blau', Color(0xFF2E4372), Color(0xFF1B294B));

  const Cloth(this.label, this.light, this.dark);
  final String label;
  final Color light;
  final Color dark;
}

const displayFont = 'Rokkitt';
const textFont = 'Cabin';

ThemeData komTheme(Cloth cloth) {
  final scheme =
      ColorScheme.fromSeed(
        seedColor: cloth.light,
        brightness: Brightness.dark,
      ).copyWith(
        primary: KomColors.brass,
        onPrimary: KomColors.ink,
        surface: KomColors.room,
        onSurface: KomColors.paper,
        secondaryContainer: KomColors.brass,
        onSecondaryContainer: KomColors.ink,
      );
  final base = ThemeData(
    colorScheme: scheme,
    fontFamily: textFont,
    scaffoldBackgroundColor: KomColors.room,
  );
  const buttonText = TextStyle(
    fontFamily: textFont,
    fontWeight: FontWeight.w700,
    fontSize: 17,
  );
  const buttonShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.all(Radius.circular(10)),
  );
  return base.copyWith(
    appBarTheme: const AppBarTheme(
      backgroundColor: KomColors.room,
      foregroundColor: KomColors.paper,
      titleTextStyle: TextStyle(
        fontFamily: displayFont,
        fontWeight: FontWeight.w600,
        fontSize: 24,
        color: KomColors.paper,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(96, 48),
        textStyle: buttonText,
        shape: buttonShape,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(96, 48),
        foregroundColor: KomColors.paper,
        side: const BorderSide(color: Color(0x99FDFCF7)),
        textStyle: buttonText,
        shape: buttonShape,
      ),
    ),
  );
}
