import 'package:card_core/card_core.dart';

import 'game_kind.dart';
import 'game_setup.dart';

/// Welches Spiel mit welchen Regeln an einem gemeinsamen Tisch gespielt wird.
class TableSetup {
  TableSetup(this._setup);

  /// Wirft [FormatException], wenn [json] nicht verständlich ist.
  factory TableSetup.fromJson(Map<String, Object?> json) => parseMessage(() {
    final kind = GameKind.values.byName(json['game']! as String);
    return TableSetup(kind.readSetup((json['setup']! as Map).cast()));
  });

  final GameSetup _setup;

  GameKind get kind => _setup.kind;
  late final TableGame game = _setup.tableGame();

  /// Plätze am Tisch.
  int get size => _setup.players;

  Map<String, Object?> toJson() => {
    'game': kind.name,
    'setup': _setup.toJson(),
  };
}
