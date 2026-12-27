import 'package:material_ui/material_ui.dart';

import '../app_settings.dart';
import '../card_table_controller.dart';
import '../taunt_board.dart';
import '../taunt_voice.dart';

/// Spricht jeden Spruch, der am Tisch neu erscheint.
class TauntSound extends StatefulWidget {
  const TauntSound({super.key, required this.game, required this.child});

  final CardTableController game;
  final Widget child;

  @override
  State<TauntSound> createState() => _TauntSoundState();
}

class _TauntSoundState extends State<TauntSound> {
  final Map<int, ShownTaunt?> _last = {};
  bool _audible = false;

  @override
  void initState() {
    super.initState();
    _listen();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final settings = SettingsScope.of(context);
    _audible = settings.taunts && settings.tauntVoice;
  }

  @override
  void didUpdateWidget(TauntSound old) {
    super.didUpdateWidget(old);
    if (identical(old.game, widget.game)) return;
    old.game.taunts.removeListener(_speakNew);
    _listen();
  }

  @override
  void dispose() {
    widget.game.taunts.removeListener(_speakNew);
    super.dispose();
  }

  void _listen() {
    // Was schon dasteht, wurde bereits gesprochen.
    _last.clear();
    for (var p = 0; p < widget.game.playerCount; p++) {
      _last[p] = widget.game.taunts.of(p);
    }
    widget.game.taunts.addListener(_speakNew);
  }

  void _speakNew() {
    for (var p = 0; p < widget.game.playerCount; p++) {
      final shown = widget.game.taunts.of(p);
      final isNew = shown != null && !identical(shown, _last[p]);
      _last[p] = shown;
      if (isNew && _audible && _inForeground) tauntVoice.say(shown.taunt);
    }
  }

  /// Aus der Hosentasche soll niemand sticheln.
  static bool get _inForeground =>
      switch (WidgetsBinding.instance.lifecycleState) {
        AppLifecycleState.hidden ||
        AppLifecycleState.paused ||
        AppLifecycleState.detached => false,
        _ => true,
      };

  @override
  Widget build(BuildContext context) => widget.child;
}
