import 'package:krone_core/krone_core.dart';
import 'package:praesident_core/praesident_core.dart';
import 'package:schnapsen_core/schnapsen_core.dart';
import 'package:tarock_core/tarock_core.dart';
import 'package:whist_core/whist_core.dart';

import 'game_setup.dart';
import 'krone_setup.dart';
import 'praesident_setup.dart';
import 'schnapsen_setup.dart';
import 'tarock_setup.dart';
import 'whist_setup.dart';

/// Die Spiele der App. Ein neues Spiel bekommt hier einen Eintrag.
enum GameKind {
  praesident(
    'Präsident',
    'President',
    ids: {PraesidentGame.gameId},
    readSetup: PraesidentSetup.fromJson,
    readSaved: SavedPraesident.fromJson,
  ),
  whist(
    'Whist',
    'Whist',
    ids: {
      WhistGame.gameId,
      DuelGame.gameId,
      KnockoutGame.gameId,
      SoloGame.gameId,
    },
    readSetup: WhistSetup.fromJson,
    readSaved: SavedWhist.fromJson,
  ),
  schnapsen(
    'Schnapsen',
    'Schnapsen',
    ids: {SchnapsenGame.gameId, ContractGame.threeId, ContractGame.fourId},
    readSetup: SchnapsenSetup.fromJson,
    readSaved: SavedSchnapsen.fromJson,
  ),
  tarock(
    'Tarock',
    'Tarock',
    ids: {TarockGame.gameId},
    readSetup: TarockSetup.fromJson,
    readSaved: SavedTarock.fromJson,
  ),
  krone(
    'Kingsrush',
    'Kingsrush',
    ids: {KroneGame.gameId},
    readSetup: KroneSetup.fromJson,
    readSaved: SavedKrone.fromJson,
  );

  const GameKind(
    this._german,
    this._english, {
    required this.ids,
    required this.readSetup,
    required this.readSaved,
  });

  final String _german;
  final String _english;
  String get label => tr(_german, _english);

  /// Kennungen in den Nachrichten der Tischleitung, eine je Spielart.
  final Set<String> ids;

  /// Lesen, was `toJson` geschrieben hat. Werfen bei unbrauchbaren Daten.
  final GameSetup Function(Map<String, Object?> json) readSetup;
  final SavedGame Function(Map<String, Object?> json) readSaved;

  /// Das Spiel zu einer Kennung aus den Nachrichten der Tischleitung.
  static GameKind? byId(String id) =>
      values.where((kind) => kind.ids.contains(id)).firstOrNull;

  /// Was gilt, solange noch nichts gewählt wurde.
  GameSetup get defaultSetup => switch (this) {
    praesident => const PraesidentSetup(),
    whist => const WhistSetup(),
    schnapsen => const SchnapsenSetup(),
    tarock => const TarockSetup(),
    krone => KroneSetup(),
  };
}
