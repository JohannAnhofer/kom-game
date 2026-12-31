part of 'krone_controller.dart';

/// Was am Tisch von Kingsrush zu den Fähigkeiten zu lesen ist.
extension _KroneTexts on KroneController {
  /// Was gelegte Karten bedeuten, wenn man es ihnen nicht ansieht.
  String? _explain(KronePlayed play) {
    final count = play.size == 1 ? '' : '${play.size} × ';
    if (play.mimicked case final mimicked?) {
      return tr(
        'Der Doppelgänger wirkt wie: ${kroneAbilityOf(mimicked)!.label}',
        'The doppelganger works like: ${kroneAbilityOf(mimicked)!.label}',
      );
    }
    final copied = play.copied;
    if (copied != null) {
      final ability = situation.ownAbilityOf(copied);
      return tr(
        'Der Gestaltwandler zählt als $count${rankName(play.rank)}'
            '${ability == null ? '' : ' mit ${ability.label}'}',
        'The shapeshifter counts as '
            '$count${rankName(play.rank)}${ability == null ? '' : ' with ${ability.label}'}',
      );
    }
    return play.size == play.cards.length &&
            play.cards.every((c) => c.rank == play.rank)
        ? null
        : tr(
            'Zählt als $count${rankName(play.rank)}',
            'Counts as $count${rankName(play.rank)}',
          );
  }

  /// Was der Wurf für [cast] ergibt.
  String _castText(KroneCast cast) {
    final KroneCast(:player, :value) = cast;
    final length = KroneController.rounds(cast.rounds);
    final others = player == human
        ? tr('deine Mitspieler', 'the other players')
        : tr('alle außer ', 'everyone except ');
    final but = player == human ? '' : nameOf(player);
    return switch (cast.ability) {
      KroneAbility.gambler => switch (cast.roll) {
        <= 2 =>
          player == human
              ? tr('Es trifft dich selbst', 'It hits you yourself')
              : tr(
                  'Es trifft ${nameOf(player)} selbst',
                  'It hits ${nameOf(player)}',
                ),
        <= 4 => tr(
          '${does(player, 'darfst', 'darf')} jemanden sperren',
          '${does(player, 'may', 'may')} lock someone',
        ),
        _ => tr(
          '${does(player, 'sperrst', 'sperrt')} alle anderen',
          '${does(player, 'lock', 'locks')} everyone else',
        ),
      },
      KroneAbility.coiner => tr(
        '${suitName(Suit.values[value!])} zählt $length lang nicht für '
            '$others$but',
        '${suitName(Suit.values[value])} do not count for $others$but for '
            '$length',
      ),
      KroneAbility.banSeal => tr(
        '${rankName(Rank.values[value!])} ist $length lang verboten für '
            '$others$but',
        '${rankName(Rank.values[value])} is banned for $others$but for '
            '$length',
      ),
      KroneAbility.cursedRing => tr(
        '${does(player, 'hast', 'hat')} $length Zeit, den Unglücksring '
            'auszuspielen',
        '${does(player, 'have', 'has')} $length to play the cursed ring',
      ),
      KroneAbility.shackle => tr(
        '${does(cast.target!, 'darfst', 'darf')} $length lang nur mit '
            '${nameOfCard(cast.card!)} legen',
        '${does(cast.target!, 'may', 'may')} only play with '
            '${nameOfCard(cast.card!)} for $length',
      ),
      KroneAbility.warBanner => tr(
        '${does(player, 'legst', 'legt')} $length lang bis zu zwei Karten '
            'mehr',
        '${whose(player, first: true)} cards count as up to two more for '
            '$length',
      ),
      KroneAbility.tavern =>
        '${player == human ? tr('Deine Karten', 'Your cards') : tr('Die Karten von ${nameOf(player)}', "${nameOf(player)}'s cards")} '
            '${switch (value) {
              1 => tr('sind in dieser Runde höher', 'are higher in this round'),
              2 => tr('zählen in dieser Runde mehrfach', 'count as more in this round'),
              _ => tr('sind in dieser Runde höher und zählen mehrfach', 'are higher and count as more in this round'),
            }}',
      KroneAbility.dungeon =>
        handSizes[cast.target!] == 0
            ? tr(
                '${nameOf(cast.target!)} ist schon fertig, das Verlies bleibt leer',
                '${nameOf(cast.target!)} is already finished, the dungeon stays '
                    'empty',
              )
            : tr(
                'Das Verlies sperrt ${_them([cast.target!])} für $length',
                'The dungeon locks ${_them([cast.target!])} for $length',
              ),
      KroneAbility.pirateTreasure => tr(
        '${does(player, 'bist', 'ist')} verflucht: '
            '$length lang um zwei niedriger',
        '${does(player, 'are', 'is')} cursed: two lower for $length',
      ),
      KroneAbility.echo =>
        cast.target == human
            ? tr(
                'Was du anderen antust, trifft $length lang dich selbst',
                'For $length, whatever you do to others hits you instead',
              )
            : tr(
                'Was ${nameOf(cast.target!)} anderen antut, kommt $length lang '
                    'zurück',
                'For $length, whatever ${nameOf(cast.target!)} does to others '
                    'comes back',
              ),
      KroneAbility.ironDwarf => tr(
        '${does(player, 'verteilst', 'verteilt')} $length Sperre',
        '${does(player, 'hand', 'hands')} out $length of lock',
      ),
      KroneAbility.pitLord => tr(
        '${does(player, 'borgst dir', 'borgt sich')} $length lang, was den '
            'anderen nützt',
        '${does(player, 'borrow', 'borrows')} what helps the others for '
            '$length',
      ),
      KroneAbility.blackCat => tr(
        '${cast.target == human ? 'Deine Karten' : 'Die Karten von ${nameOf(cast.target!)}'} '
            'zählen $length lang als zwei weniger',
        '${whose(cast.target!, first: true)} cards count as two fewer for '
            '$length',
      ),
      KroneAbility.midnight => tr(
        'Mitternacht: ${KroneController.rounds(cast.rounds)} lang vergeht keine Zeit',
        'Midnight: no time passes for ${KroneController.rounds(cast.rounds)}',
      ),
      KroneAbility.secretSociety => tr(
        'Hinter ${nameOfCard(cast.card!)} von ${_whom(player)} steht jetzt der '
            'Geheimbund: bis zu ${KroneController._cards(kroneOneAsFive(cast.roll))} mehr',
        'The secret society now stands behind ${whose(player)} '
            '${nameOfCard(cast.card!)}: up to '
            '${KroneController._cards(kroneOneAsFive(cast.roll))} more',
      ),
      KroneAbility.secretPassage => tr(
        'Die Orte der anderen gehören $length lang ${_whom(player)}',
        'The places of the others belong to ${_whom(player)} for $length',
      ),
      KroneAbility.privyCouncil => tr(
        '${does(player, 'bestimmst', 'bestimmt')} $length lang die '
            'Reihenfolge',
        '${does(player, 'decide', 'decides')} the order for $length',
      ),
      KroneAbility.phantom => tr(
        '${does(player, 'behältst', 'behält')} das Phantom höchstens $length '
            'lang',
        '${does(player, 'keep', 'keeps')} the phantom for $length at most',
      ),
      KroneAbility.archmage => tr(
        'Der Erzmagier zaubert $length lang für ${_them([player])}',
        'The archmage casts for ${_them([player])} for $length',
      ),
      KroneAbility.sphinx => switch (value) {
        1 => tr(
          'Die Sphinx macht ${player == human ? 'deine Karten' : 'die Karten von ${nameOf(player)}'} '
              'für diese Runde niedriger',
          'The sphinx makes ${whose(player)} cards lower for this round',
        ),
        2 => tr(
          'Wegen der Sphinx zählen ${player == human ? 'deine Karten' : 'die Karten von ${nameOf(player)}'} '
              'diese Runde als zwei weniger',
          'Because of the sphinx, ${whose(player)} cards count as two fewer '
              'this round',
        ),
        _ => tr(
          'Die Sphinx nimmt ${_whom(player)} für diese Runde alle Fähigkeiten',
          'The sphinx takes all abilities from ${_whom(player)} for this '
              'round',
        ),
      },
      KroneAbility.tallier =>
        '${player == human ? tr('Deine Karten', 'Your cards') : tr('Die Karten von ${nameOf(player)}', "${nameOf(player)}'s cards")} '
            '${switch (value) {
              0 => tr('sind $length lang um zwei höher', 'are two higher for $length'),
              1 => tr('zählen $length lang als bis zu zwei mehr', 'count as up to two more for $length'),
              _ => tr('sind $length lang um eins höher und zählen als eine mehr', 'are one higher and count as one more for $length'),
            }}',
      KroneAbility.rockfall => tr(
        'Jeder Stich von ${_whom(player)} sperrt $length lang alle, die davor '
            'gelegt haben',
        'For $length, whenever '
            '${player == human ? 'you beat' : '${nameOf(player)} beats'} a '
            'trick, everyone who played before is locked',
      ),
      _ =>
        player == human
            ? tr(
                'Deine Karten sind $length lang um vier höher',
                'Your cards are four higher for $length',
              )
            : tr(
                'Die Karten von ${nameOf(player)} sind $length lang um vier '
                    'höher',
                "${nameOf(player)}'s cards are four higher for $length",
              ),
    };
  }

  /// Was [event] bewirkt.
  String _featText(KroneFeat event) {
    final KroneFeat(:player, :target, :other) = event;
    return switch (event.ability) {
      KroneAbility.spy => tr(
        '${does(player, 'siehst', 'sieht')} die Karten der anderen',
        '${does(player, 'see', 'sees')} the cards of the others',
      ),
      KroneAbility.trapper => tr(
        '${does(player, 'stellst', 'stellt')} eine Falle auf',
        '${does(player, 'set', 'sets')} a trap',
      ),
      KroneAbility.stringPuller || KroneAbility.mutineer => tr(
        '${does(player, 'bestimmst', 'bestimmt')} bei ${_whom(target!)}: '
            '${other!.label}',
        '${does(player, 'decide', 'decides')} for ${_whom(target)}: '
            '${other.label}',
      ),
      KroneAbility.worldKey => tr(
        '${does(player, 'eröffnest', 'eröffnet')} eine Nebenrunde',
        '${does(player, 'open', 'opens')} a side round',
      ),
      KroneAbility.treasury => tr(
        '${does(player, 'gehst', 'geht')} an die Schatzkammer',
        '${does(player, 'go', 'goes')} to the treasury',
      ),
      KroneAbility.masterBuilder when target == null => tr(
        '${does(player, 'baust', 'baut')} aus: ${other!.label}',
        '${does(player, 'extend', 'extends')}: ${other.label}',
      ),
      KroneAbility.masterBuilder => tr(
        '${does(player, 'reißt', 'reißt')} ab: ${other!.label} von '
            '${_whom(target!)}',
        '${does(player, 'tear', 'tears')} down: ${whose(target)} '
            '${other.label}',
      ),
      KroneAbility.hotSpring => tr(
        'Die Heilquelle verkürzt, was ${_whom(player)} schadet',
        'The healing spring shortens what harms ${_whom(player)}',
      ),
      KroneAbility.captain => tr(
        '${other!.label} von ${_whom(target!)} wechselt zu '
            '${_whom(player)}',
        '${other.label} moves from ${_whom(target)} to ${_whom(player)}',
      ),
      KroneAbility.seaDog => tr(
        'Der Seebär schützt ${player == human ? 'dich' : nameOf(player)} '
            'diese Runde lang',
        'The sea dog protects ${_whom(player)} for this round',
      ),
      KroneAbility.ricochet || KroneAbility.echo => tr(
        '${event.ability.label}: ${other!.label} trifft '
            '${_them([target!])} selbst',
        '${event.ability.label}: ${other.label} hits ${_them([target])} '
            'instead',
      ),
      KroneAbility.aftershock => tr(
        '${does(player, 'stichst', 'sticht')} mit dem Nachbeben noch '
            'einmal',
        '${does(player, 'beat', 'beats')} once more with the aftershock',
      ),
      KroneAbility.goldDwarf when target == null && other != null => tr(
        '${does(player, 'nutzt', 'nutzt')} noch einmal: ${other.label}',
        '${does(player, 'use', 'uses')} once more: ${other.label}',
      ),
      KroneAbility.rebel => tr(
        'Die Rebellin befreit ${_them([player])} von allem, was schadet',
        'The rebel frees ${_them([player])} from everything harmful',
      ),
      KroneAbility.conqueror => tr(
        '${does(player, 'eroberst', 'erobert')} von '
            '${_whom(target!)}: ${other!.label}',
        '${does(player, 'conquer', 'conquers')} from ${_whom(target)}: '
            '${other.label}',
      ),
      KroneAbility.archmage => tr(
        '${player == human ? 'Dein Erzmagier' : 'Der Erzmagier von ${nameOf(player)}'} '
            'nutzt: ${other!.label}',
        '${whose(player, first: true)} archmage uses: ${other.label}',
      ),
      KroneAbility.duelist => tr(
        '${does(player, 'bist', 'ist')} mit dem Duellanten noch einmal '
            'dran',
        '${does(player, 'get', 'gets')} another turn with the duelist',
      ),
      KroneAbility.leadDwarf when other == null && target != null => tr(
        '${target == human ? 'Deine Karten' : 'Die Karten von ${nameOf(target)}'} '
            'sind ab jetzt niedriger',
        '${whose(target, first: true)} cards are lower from now on',
      ),
      final ability when event.cards.isNotEmpty => tr(
        '${does(player, 'beendest', 'beendet')} mit dem '
            '${ability.label}: ${nameOfCard(event.cards.single)}',
        '${does(player, 'use', 'uses')} the ${ability.label} to end: '
            '${nameOfCard(event.cards.single)}',
      ),
      KroneAbility.basilisk =>
        player == human
            ? tr(
                'Dein Basilisk versteinert alle anderen',
                'Your basilisk petrifies everyone else',
              )
            : tr(
                'Der Basilisk von ${nameOf(player)} versteinert alle '
                    'anderen',
                "${nameOf(player)}'s basilisk petrifies everyone else",
              ),
      _ => tr(
        '${does(player, 'verhinderst', 'verhindert')} mit dem '
            '${event.ability.label}: ${other!.label}',
        '${does(player, 'use', 'uses')} the ${event.ability.label} to '
            'prevent: ${other.label}',
      ),
    };
  }

  /// Woher die Karten in [event] kommen.
  String _takenText(KroneTaken event) {
    final KroneTaken(:player, :cards) = event;
    final names = KroneController.inWords([
      for (final c in cards) nameOfCard(c),
    ]);
    return switch (event.ability) {
      KroneAbility.fence => tr(
        '${does(player, 'bekommst', 'bekommt')} vom Hehler $names',
        '${does(player, 'get', 'gets')} $names from the fence',
      ),
      KroneAbility.graveRobber => tr(
        '${does(player, 'holst dir', 'holt sich')} $names aus früheren '
            'Stichen',
        '${does(player, 'take', 'takes')} $names from earlier tricks',
      ),
      KroneAbility.postStation => tr(
        '${does(player, 'nimmst', 'nimmt')} $names aus dem Stich',
        '${does(player, 'take', 'takes')} $names from the trick',
      ),
      KroneAbility.scholar => tr(
        'Der Gelehrte kommt zu ${_whom(player)} zurück',
        'The scholar returns to ${_whom(player)}',
      ),
      KroneAbility.phantom => tr(
        'Das Phantom geht an ${_them([player])}',
        'The phantom goes to ${_them([player])}',
      ),
      KroneAbility.nameless => tr(
        'Der Namenlose geht an ${_them([player])}',
        'The nameless one goes to ${_them([player])}',
      ),
      KroneAbility.seer => tr(
        'Die Seherin hatte recht: ${does(player, 'bekommst', 'bekommt')} '
            '$names',
        'The seer was right: '
            '${player == human ? 'you get' : '${nameOf(player)} gets'} $names',
      ),
      KroneAbility.shipRat => tr(
        'Die Schiffsratte kommt zu ${_whom(player)} zurück',
        "The ship's rat returns to ${_whom(player)}",
      ),
      KroneAbility.mineRescue => tr(
        '${does(player, 'holst dir', 'holt sich')} mit der '
            'Grubenrettung $names',
        '${does(player, 'get', 'gets')} $names with the mine rescue',
      ),
      final ability when ability == KroneAbility.captain || ability.isPirate =>
        tr(
          '${does(player, 'nimmst dir', 'nimmt sich')} den Piratenschatz',
          '${does(player, 'take', 'takes')} the pirate treasure',
        ),
      _ => tr(
        '${does(player, 'nimmst', 'nimmt')} $names zurück',
        '${does(player, 'take', 'takes')} back $names',
      ),
    };
  }
}
