part of 'round.dart';

/// Was nur für den laufenden Stich gilt. Der nächste beginnt mit einem neuen.
class _TrickState {
  /// Die Züge des Stichs und was davon noch auf dem Tisch liegt.
  final List<KronePlayed> plays = [];
  final List<Card> table = [];

  /// Wer schon dran war.
  final Set<int> acted = {};

  /// Wem der Siebte Sinn schon geholfen hat.
  final Set<int> sensed = {};

  /// Welche Fähigkeiten gewirkt haben.
  final Map<Card, KroneAbility> deeds = {};

  /// Wer beim Sonnentempel schon dran war.
  final Set<int> tolled = {};

  /// Wer den Duellanten oder die Flügelschuhe lieber behält, und wer sich den
  /// Stich zuletzt mit ihnen geholt hat.
  final Set<int> keepsDuel = {};
  final Set<int> keepsShoes = {};
  int? shoesWinner;

  /// Ob schon jemand mit dem Nachbeben noch einmal stechen konnte.
  bool quaked = false;

  /// Wen die Jägerin übersprungen hat.
  final Set<int> skipped = {};

  /// Orte, deren Wirkung der Runenschild verhindert hat.
  final Set<Card> quelled = {};

  /// Wer das Irrlicht gelegt hat, seit wann alle stechen müssen.
  (int, int)? forced;

  /// Wer den Stich nach jetzigem Stand gewinnt.
  int get winner => shoesWinner ?? plays.last.player;

  _TrickState copy() => _TrickState()
    ..plays.addAll(plays)
    ..table.addAll(table)
    ..acted.addAll(acted)
    ..sensed.addAll(sensed)
    ..deeds.addAll(deeds)
    ..tolled.addAll(tolled)
    ..keepsDuel.addAll(keepsDuel)
    ..keepsShoes.addAll(keepsShoes)
    ..shoesWinner = shoesWinner
    ..quaked = quaked
    ..skipped.addAll(skipped)
    ..quelled.addAll(quelled)
    ..forced = forced;
}

/// Was für einen Stich samt der Zwischenrunde danach gilt, bis der nächste
/// Stich beginnt.
class _LapState {
  /// Was jemand gelegt und bewegt hat, für den Förderkorb. In [mainPlays]
  /// fehlt die Nebenrunde.
  final List<KronePlayed> lastPlays = [];
  final List<KronePlayed> mainPlays = [];
  final List<Moved> ledger = [];

  /// Wen dank des Seebären nichts stört, was die anderen gerade bewirken, und
  /// wer schon nach dem Seebären gefragt wurde.
  final Set<int> unmoved = {};
  final Set<int> dogAsked = {};

  /// Die Reihenfolge, die der Geheimrat bestimmt hat.
  List<int>? order;

  _LapState copy() => _LapState()
    ..lastPlays.addAll(lastPlays)
    ..mainPlays.addAll(mainPlays)
    ..ledger.addAll(ledger)
    ..unmoved.addAll(unmoved)
    ..dogAsked.addAll(dogAsked)
    ..order = order?.toList();
}
