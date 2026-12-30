import 'dart:async';

import 'package:card_core/card_core.dart' show tableShuffleTime;
import 'package:material_ui/material_ui.dart';

import '../app_settings.dart';
import '../card_sounds.dart';
import '../card_table_controller.dart';
import 'taunt_sound.dart' show isInForeground;

/// Lässt die Karten auf dem Tisch hören: mischen, austeilen, ausspielen und
/// einsammeln.
class CardSoundEffects extends StatefulWidget {
  const CardSoundEffects({super.key, required this.game, required this.child});

  final CardTableController game;
  final Widget child;

  @override
  State<CardSoundEffects> createState() => _CardSoundEffectsState();
}

class _CardSoundEffectsState extends State<CardSoundEffects> {
  Timer? _deal;
  bool _audible = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _audible = SettingsScope.of(context).cardSounds;
  }

  @override
  void initState() {
    super.initState();
    _listen();
  }

  @override
  void didUpdateWidget(CardSoundEffects old) {
    super.didUpdateWidget(old);
    if (identical(old.game, widget.game)) return;
    old.game.removeSoundListener(_hear);
    _listen();
  }

  @override
  void dispose() {
    _deal?.cancel();
    widget.game.removeSoundListener(_hear);
    super.dispose();
  }

  void _listen() {
    _deal?.cancel();
    widget.game.addSoundListener(_hear);
    // Die erste Runde beginnt, bevor der Tisch zu sehen ist.
    if (widget.game.isDealing) {
      scheduleMicrotask(() {
        if (mounted) _hear(CardSound.shuffle);
      });
    }
  }

  void _hear(CardSound sound) {
    _play(sound);
    if (sound != CardSound.shuffle) return;
    _deal?.cancel();
    _deal = Timer(
      tableShuffleTime * widget.game.pace(),
      () => _play(CardSound.deal),
    );
  }

  void _play(CardSound sound) {
    if (!_audible || !isInForeground) return;
    cardSounds.play(sound, quick: widget.game.pace() < 0.8);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
