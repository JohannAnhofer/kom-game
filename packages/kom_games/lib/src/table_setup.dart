import 'package:card_core/card_core.dart';

import 'game_setup.dart';

/// Welches Spiel mit welchen Regeln an einem gemeinsamen Tisch gespielt wird.
class TableSetup {
  TableSetup.praesident(GameSetup setup)
    : this._(
        GameKind.praesident,
        setup.tableGame,
        setup.players,
        setup.toJson(),
      );

  TableSetup.whist(WhistSetup setup)
    : this._(GameKind.whist, setup.tableGame(), setup.players, setup.toJson());

  TableSetup.schnapsen(SchnapsenSetup setup)
    : this._(
        GameKind.schnapsen,
        setup.tableGame(),
        setup.players,
        setup.toJson(),
      );

  TableSetup.krone(KroneSetup setup)
    : this._(GameKind.krone, setup.tableGame(), setup.players, setup.toJson());

  TableSetup._(this.kind, this.game, this.size, this._setup);

  /// Wirft [FormatException], wenn [json] nicht verständlich ist.
  factory TableSetup.fromJson(Map<String, Object?> json) => parseMessage(() {
    final setup = (json['setup']! as Map).cast<String, Object?>();
    return switch (GameKind.values.byName(json['game']! as String)) {
      GameKind.praesident => TableSetup.praesident(GameSetup.fromJson(setup)),
      GameKind.whist => TableSetup.whist(WhistSetup.fromJson(setup)),
      GameKind.schnapsen => TableSetup.schnapsen(
        SchnapsenSetup.fromJson(setup),
      ),
      GameKind.krone => TableSetup.krone(KroneSetup.fromJson(setup)),
    };
  });

  final GameKind kind;
  final TableGame game;

  /// Plätze am Tisch.
  final int size;
  final Map<String, Object?> _setup;

  Map<String, Object?> toJson() => {'game': kind.name, 'setup': _setup};
}
