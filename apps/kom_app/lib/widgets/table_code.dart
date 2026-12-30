import 'package:card_core/card_core.dart' show tr;
import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// Gibt den Code des gemeinsamen Tisches an die Kopfzeile jedes Spiels weiter.
class TableCodeScope extends InheritedWidget {
  const TableCodeScope({super.key, required this.code, required super.child});

  /// `null`, wenn dieses Gerät den Code nicht kennt.
  final String? code;

  static String? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<TableCodeScope>()?.code;

  @override
  bool updateShouldNotify(TableCodeScope old) => code != old.code;
}

/// Der Tischcode in der Kopfzeile: Fliegt jemand raus, können ihn die anderen
/// vorlesen.
class SmallTableCode extends StatelessWidget {
  const SmallTableCode(this.code, {super.key});
  final String code;

  @override
  Widget build(BuildContext context) => Text(
    tr('Tisch $code', 'Table $code'),
    semanticsLabel: tr(
      'Tischcode ${code.split('').join(' ')}',
      'Table code ${code.split('').join(' ')}',
    ),
    maxLines: 1,
    style: const TextStyle(
      fontSize: 14,
      height: 1.1,
      fontWeight: FontWeight.w700,
      letterSpacing: 1,
      color: KomColors.brass,
    ),
  );
}
