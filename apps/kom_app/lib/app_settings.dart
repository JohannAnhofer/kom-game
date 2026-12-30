import 'dart:convert';
import 'dart:math';

import 'package:card_core/card_core.dart' show tr;
import 'package:flutter/widgets.dart';
import 'package:kom_games/kom_games.dart';
import 'package:praesident_core/praesident_core.dart' as core;
import 'package:shared_preferences/shared_preferences.dart';

import 'player_photo.dart';
import 'theme.dart';

/// Tempo von Animationen und KI-Zügen.
enum Pace {
  relaxed('Gemütlich', 'Relaxed', 1.6),
  normal('Normal', 'Normal', 1),
  fast('Schnell', 'Fast', 0.5);

  const Pace(this._german, this._english, this.factor);
  final String _german;
  final String _english;
  String get label => tr(_german, _english);
  final double factor;
}

/// Alles, was die App auf dem Gerät behält: Anzeige-Einstellungen,
/// die zuletzt gewählte Partie und ein angefangener Spielstand.
class AppSettings extends ChangeNotifier {
  AppSettings(this._prefs) {
    core.language = _enum(
      'language',
      core.Language.values,
      core.Language.preferred([
        for (final locale in WidgetsBinding.instance.platformDispatcher.locales)
          locale.languageCode,
      ]),
    );
    _cloth = _enum('cloth', Cloth.values, Cloth.petrol);
    _pace = _enum('pace', Pace.values, Pace.normal);
    _politeTitles = _bool('politeTitles', false);
    _quickSelect = _bool('quickSelect', true);
    _haptics = _bool('haptics', true);
    _cardSounds = _bool('cardSounds', true);
    _taunts = _bool('taunts', true);
    _tauntVoice = _bool('tauntVoice', true);
    _playerName = switch (_prefs.get('playerName')) {
      final String name => core.cleanName(name),
      _ => '',
    };
    _playerPicture = switch (_prefs.get('playerPicture')) {
      final String picture when core.isPicture(picture) => picture,
      _ => null,
    };
    ownImage = imageOfPicture(_playerPicture);
    _onlineTable = _json('onlineTable', _OnlineTable.fromJson);
    _setup = _json('setup', GameSetup.fromJson) ?? const GameSetup();
    _savedGame = _json('savedGame', SavedGame.fromJson);
    _game = _enum('game', GameKind.values, GameKind.praesident);
    _whistSetup =
        _json('whistSetup', WhistSetup.fromJson) ?? const WhistSetup();
    _savedWhist = _json('savedWhist', SavedWhist.fromJson);
    _schnapsenSetup =
        _json('schnapsenSetup', SchnapsenSetup.fromJson) ??
        const SchnapsenSetup();
    _savedSchnapsen = _json('savedSchnapsen', SavedSchnapsen.fromJson);
    _kroneSetup = _json('kroneSetup', KroneSetup.fromJson) ?? KroneSetup();
    _savedKrone = _json('savedKrone', SavedKrone.fromJson);
  }

  static Future<AppSettings> load() async =>
      AppSettings(await SharedPreferences.getInstance());

  final SharedPreferences _prefs;

  /// Sprache der App. Ohne eigene Wahl die des Geräts, sonst Englisch. Sie
  /// gilt für alle Texte aus `tr`, darum steht sie nicht nur hier.
  core.Language get language => core.language;
  set language(core.Language v) => _store('language', (core.language = v).name);

  late Cloth _cloth;
  Cloth get cloth => _cloth;
  set cloth(Cloth v) => _store('cloth', (_cloth = v).name);

  late Pace _pace;
  Pace get pace => _pace;
  set pace(Pace v) => _store('pace', (_pace = v).name);

  /// „Bettler“ statt „Arschloch“.
  late bool _politeTitles;
  bool get politeTitles => _politeTitles;
  set politeTitles(bool v) => _store('politeTitles', _politeTitles = v);

  /// Ein Tipp wählt gleich alle passenden Karten eines Rangs.
  late bool _quickSelect;
  bool get quickSelect => _quickSelect;
  set quickSelect(bool v) => _store('quickSelect', _quickSelect = v);

  late bool _haptics;
  bool get haptics => _haptics;
  set haptics(bool v) => _store('haptics', _haptics = v);

  /// Mischen, Austeilen, Ausspielen und Einsammeln hören.
  late bool _cardSounds;
  bool get cardSounds => _cardSounds;
  set cardSounds(bool v) => _store('cardSounds', _cardSounds = v);

  /// Sprüche der Mitspieler zeigen und selbst welche bringen.
  late bool _taunts;
  bool get taunts => _taunts;
  set taunts(bool v) => _store('taunts', _taunts = v);

  /// Sprüche auch hören, soweit es Aufnahmen gibt.
  late bool _tauntVoice;
  bool get tauntVoice => _tauntVoice;
  set tauntVoice(bool v) => _store('tauntVoice', _tauntVoice = v);

  /// Name am gemeinsamen Tisch; leer, solange keiner eingegeben wurde.
  late String _playerName;
  String get playerName => _playerName;
  set playerName(String v) =>
      _store('playerName', _playerName = core.cleanName(v));

  /// Das eigene Bild: eine Figur oder ein Foto, siehe [core.isPicture].
  String? _playerPicture;
  String? get playerPicture => _playerPicture;
  set playerPicture(String? v) {
    _playerPicture = v;
    ownImage = imageOfPicture(v);
    _store('playerPicture', v);
  }

  /// [playerPicture] zum Anzeigen.
  ImageProvider? ownImage;

  /// Zufällige Kennung dieses Geräts für den gemeinsamen Tisch. Nur die
  /// Tischleitung bekommt sie, damit man nach einem Abbruch seinen Platz
  /// zurückbekommt.
  late final String deviceToken = switch (_prefs.get('deviceToken')) {
    final String token => token,
    _ => _newDeviceToken(),
  };

  String _newDeviceToken() {
    final random = Random.secure();
    final token = [
      for (var i = 0; i < 16; i++)
        random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ].join();
    _prefs.setString('deviceToken', token);
    return token;
  }

  _OnlineTable? _onlineTable;

  /// Code des Tisches auf [server], an dem dieses Gerät zuletzt saß. Der
  /// Server hält den Platz frei, solange es den Tisch gibt.
  String? tableToRejoin(Uri server) => switch (_onlineTable) {
    final table?
        when table.server == '$server' &&
            DateTime.now().difference(table.since) < _OnlineTable.lifetime =>
      table.code,
    _ => null,
  };

  void rememberTable(Uri server, String code) {
    if (tableToRejoin(server) == code) return;
    _storeTable(_OnlineTable('$server', code, DateTime.now()));
  }

  /// Zum Tisch [code] führt kein Weg mehr zurück.
  void forgetTable(String code) {
    if (_onlineTable?.code == code) _storeTable(null);
  }

  void _storeTable(_OnlineTable? table) {
    _onlineTable = table;
    _store('onlineTable', table == null ? null : jsonEncode(table.toJson()));
  }

  /// Das zuletzt gewählte Spiel.
  late GameKind _game;
  GameKind get game => _game;
  set game(GameKind v) => _store('game', (_game = v).name);

  /// Das gewählte Spiel mit seinen Regeln, für einen gemeinsamen Tisch.
  TableSetup get tableSetup => switch (game) {
    GameKind.praesident => TableSetup.praesident(setup),
    GameKind.whist => TableSetup.whist(whistSetup),
    GameKind.schnapsen => TableSetup.schnapsen(schnapsenSetup),
    GameKind.krone => TableSetup.krone(kroneSetup),
  };

  late WhistSetup _whistSetup;
  WhistSetup get whistSetup => _whistSetup;
  set whistSetup(WhistSetup v) {
    _whistSetup = v;
    _store('whistSetup', jsonEncode(v.toJson()));
  }

  SavedWhist? _savedWhist;
  SavedWhist? get savedWhist => _savedWhist;
  set savedWhist(SavedWhist? v) {
    _savedWhist = v;
    _store('savedWhist', v == null ? null : jsonEncode(v.toJson()));
  }

  late SchnapsenSetup _schnapsenSetup;
  SchnapsenSetup get schnapsenSetup => _schnapsenSetup;
  set schnapsenSetup(SchnapsenSetup v) {
    _schnapsenSetup = v;
    _store('schnapsenSetup', jsonEncode(v.toJson()));
  }

  SavedSchnapsen? _savedSchnapsen;
  SavedSchnapsen? get savedSchnapsen => _savedSchnapsen;
  set savedSchnapsen(SavedSchnapsen? v) {
    _savedSchnapsen = v;
    _store('savedSchnapsen', v == null ? null : jsonEncode(v.toJson()));
  }

  late KroneSetup _kroneSetup;
  KroneSetup get kroneSetup => _kroneSetup;
  set kroneSetup(KroneSetup v) {
    _kroneSetup = v;
    _store('kroneSetup', jsonEncode(v.toJson()));
  }

  SavedKrone? _savedKrone;
  SavedKrone? get savedKrone => _savedKrone;
  set savedKrone(SavedKrone? v) {
    _savedKrone = v;
    _store('savedKrone', v == null ? null : jsonEncode(v.toJson()));
  }

  late GameSetup _setup;
  GameSetup get setup => _setup;
  set setup(GameSetup v) {
    _setup = v;
    _store('setup', jsonEncode(v.toJson()));
  }

  SavedGame? _savedGame;
  SavedGame? get savedGame => _savedGame;
  set savedGame(SavedGame? v) {
    _savedGame = v;
    _store('savedGame', v == null ? null : jsonEncode(v.toJson()));
  }

  String titleLabel(core.Title title) {
    if (!_politeTitles) return title.label;
    return switch (title) {
      core.Title.scum => tr('Bettler', 'Beggar'),
      core.Title.viceScum => tr('Vize-Bettler', 'Vice Beggar'),
      _ => title.label,
    };
  }

  bool _bool(String key, bool fallback) {
    final v = _prefs.get(key);
    return v is bool ? v : fallback;
  }

  T _enum<T extends Enum>(String key, List<T> values, T fallback) {
    final name = _prefs.get(key);
    return values.where((v) => v.name == name).firstOrNull ?? fallback;
  }

  /// Unlesbare Daten (z. B. aus einer älteren Version) werden ignoriert.
  T? _json<T>(String key, T Function(Map<String, Object?>) parse) {
    final text = _prefs.get(key);
    if (text is! String) return null;
    try {
      return parse(jsonDecode(text) as Map<String, Object?>);
    } catch (e) {
      debugPrint('Gespeicherter Wert „$key“ ist unlesbar: $e');
      return null;
    }
  }

  void _store(String key, Object? value) {
    switch (value) {
      case bool v:
        _prefs.setBool(key, v);
      case String v:
        _prefs.setString(key, v);
      default:
        _prefs.remove(key);
    }
    notifyListeners();
  }
}

/// Der letzte Tisch auf einem Online-Server.
class _OnlineTable {
  const _OnlineTable(this.server, this.code, this.since);

  _OnlineTable.fromJson(Map<String, Object?> json)
    : this(
        json['server']! as String,
        json['code']! as String,
        DateTime.fromMillisecondsSinceEpoch(json['since']! as int),
      );

  /// Länger dauert kein Spieleabend.
  static const lifetime = Duration(hours: 12);

  final String server;
  final String code;
  final DateTime since;

  Map<String, Object?> toJson() => {
    'server': server,
    'code': code,
    'since': since.millisecondsSinceEpoch,
  };
}

/// Stellt die [AppSettings] allen Bildschirmen bereit.
class SettingsScope extends InheritedNotifier<AppSettings> {
  const SettingsScope({
    super.key,
    required AppSettings settings,
    required super.child,
  }) : super(notifier: settings);

  static AppSettings of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SettingsScope>()!.notifier!;
}
