import 'package:card_core/card_core.dart' show tr;
import 'package:material_ui/material_ui.dart';

/// Farben, die unabhängig vom gewählten Tischtuch gleich bleiben.
abstract final class KomColors {
  /// Raum rund um den Tisch.
  static const room = Color(0xFF2B1A17);
  static const rail = Color(0xFF6B402B);
  static const railDark = Color(0xFF452719);
  static const brass = Color(0xFFE9B949);
  static const paper = Color(0xFFFDFCF7);

  /// Spielmarke eines Platzes ohne Bild.
  static const seat = Color(0xFFE9DDC8);
  static const ink = Color(0xFF1D2433);
  static const red = Color(0xFFC1272D);
  static const tarock = Color(0xFF1B6B52);
  static const plum = Color(0xFF6B2C6F);
  static const blue = Color(0xFF24508F);
}

/// Wählbare Tischtücher.
enum Cloth {
  petrol('Petrol', 'Petrol', Color(0xFF1F6067), Color(0xFF123F45)),
  bordeaux('Bordeaux', 'Burgundy', Color(0xFF7A2A3A), Color(0xFF501824)),
  green('Grün', 'Green', Color(0xFF2F6B3F), Color(0xFF1B4728)),
  night('Blau', 'Blue', Color(0xFF2E4372), Color(0xFF1B294B));

  const Cloth(this._german, this._english, this.light, this.dark);
  final String _german;
  final String _english;
  String get label => tr(_german, _english);
  final Color light;
  final Color dark;
}

const displayFont = 'Rokkitt';
const textFont = 'Cabin';

/// Aussehen der App. Auf dem Fernseher ([television]) ist die gewählte Taste
/// deutlich hell umrandet, weil nur sie sich drücken lässt.
ThemeData komTheme(Cloth cloth, {bool television = false}) {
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
  WidgetStateProperty<BorderSide?>? chosen(BorderSide? side) => television
      ? WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.focused)
              ? const BorderSide(color: Colors.white, width: 4)
              : side,
        )
      : side == null
      ? null
      : WidgetStatePropertyAll(side);
  final glow = television
      ? const WidgetStatePropertyAll(Color(0x66FFFFFF))
      : null;
  return base.copyWith(
    focusColor: television ? const Color(0x55FFFFFF) : null,
    textButtonTheme: television
        ? TextButtonThemeData(
            style: ButtonStyle(side: chosen(null), overlayColor: glow),
          )
        : null,
    iconButtonTheme: television
        ? IconButtonThemeData(
            style: ButtonStyle(side: chosen(null), overlayColor: glow),
          )
        : null,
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
      ).copyWith(side: chosen(null)),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(96, 48),
        foregroundColor: KomColors.paper,
        textStyle: buttonText,
        shape: buttonShape,
      ).copyWith(side: chosen(const BorderSide(color: Color(0x99FDFCF7)))),
    ),
  );
}
