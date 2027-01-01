import 'package:krone_core/krone_core.dart';
import 'package:material_ui/material_ui.dart' show Widget;
import 'package:praesident_core/praesident_core.dart';
import 'package:schnapsen_core/schnapsen_core.dart';
import 'package:tarock_core/tarock_core.dart';
import 'package:whist_core/whist_core.dart';

import 'contract_controller.dart';
import 'duel_controller.dart';
import 'hosted_table_controller.dart';
import 'knockout_controller.dart';
import 'krone_controller.dart';
import 'praesident_controller.dart';
import 'schnapsen_controller.dart';
import 'solo_controller.dart';
import 'tarock_controller.dart';
import 'whist_controller.dart';
import 'widgets/contract_table.dart';
import 'widgets/duel_table.dart';
import 'widgets/knockout_table.dart';
import 'widgets/krone_table.dart';
import 'widgets/praesident_table.dart';
import 'widgets/schnapsen_table.dart';
import 'widgets/solo_table.dart';
import 'widgets/tarock_table.dart';
import 'widgets/whist_table.dart';

/// So lassen sich alle Tische eröffnen.
typedef _Opening<S extends MatchSnapshot> =
    HostedTableController<S, TableCard> Function({
      required S first,
      required void Function(PlayerMessage) send,
      void Function()? onNextRound,
      void Function(MatchSnapshot table)? onRoundEnd,
      double Function() pace,
      bool Function() quickSelect,
      bool watching,
    });

/// Der Tisch für das Spiel mit der Kennung [id] und dem ersten Stand [body];
/// `null`, wenn diese App das Spiel nicht kennt. Wirft [FormatException], wenn
/// der Stand unlesbar ist.
///
/// Ein neues Spiel bekommt hier und in [showTable] je eine Zeile.
HostedTableController? openTable(
  String id,
  Map<String, Object?> body, {
  required void Function(PlayerMessage) send,
  void Function()? onNextRound,
  void Function(MatchSnapshot table)? onRoundEnd,
  required double Function() pace,
  required bool Function() quickSelect,
  bool watching = false,
}) {
  HostedTableController open<S extends MatchSnapshot>(
    S Function(Map<String, Object?> json) read,
    _Opening<S> create,
  ) => create(
    first: read(body),
    send: send,
    onNextRound: onNextRound,
    onRoundEnd: onRoundEnd,
    pace: pace,
    quickSelect: quickSelect,
    watching: watching,
  );

  return switch (id) {
    PraesidentGame.gameId => open(
      PraesidentSnapshot.fromJson,
      PraesidentController.new,
    ),
    WhistGame.gameId => open(WhistSnapshot.fromJson, WhistController.new),
    DuelGame.gameId => open(DuelSnapshot.fromJson, DuelController.new),
    KnockoutGame.gameId => open(
      KnockoutSnapshot.fromJson,
      KnockoutController.new,
    ),
    SoloGame.gameId => open(SoloSnapshot.fromJson, SoloController.new),
    SchnapsenGame.gameId => open(
      SchnapsenSnapshot.fromJson,
      SchnapsenController.new,
    ),
    ContractGame.threeId || ContractGame.fourId => open(
      ContractSnapshot.fromJson,
      ContractController.new,
    ),
    TarockGame.gameId => open(TarockSnapshot.fromJson, TarockController.new),
    KroneGame.gameId => open(KroneSnapshot.fromJson, KroneController.new),
    _ => null,
  };
}

/// So lassen sich alle Spielflächen bauen.
typedef _Drawing<G extends HostedTableController> = Widget Function({
  required G game,
  required List<Widget> matchOverActions,
  String? nextRoundHint,
  Widget? banner,
});

/// Die Spielfläche zu einem Tisch aus [openTable].
Widget showTable(
  HostedTableController game, {
  required List<Widget> matchOverActions,
  String? nextRoundHint,
  Widget? banner,
}) {
  Widget draw<G extends HostedTableController>(G game, _Drawing<G> create) =>
      create(
        game: game,
        matchOverActions: matchOverActions,
        nextRoundHint: nextRoundHint,
        banner: banner,
      );

  return switch (game) {
    PraesidentController() => draw(game, PraesidentTable.new),
    WhistController() => draw(game, WhistTable.new),
    DuelController() => draw(game, DuelTable.new),
    KnockoutController() => draw(game, KnockoutTable.new),
    SoloController() => draw(game, SoloTable.new),
    SchnapsenController() => draw(game, SchnapsenTable.new),
    ContractController() => draw(game, ContractTable.new),
    TarockController() => draw(game, TarockTable.new),
    KroneController() => draw(game, KroneTable.new),
    _ => throw ArgumentError.value(game, 'game', 'unbekannter Tisch'),
  };
}
