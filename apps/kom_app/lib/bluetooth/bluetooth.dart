import 'dart:async';
import 'dart:math';

import 'package:card_core/card_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../television.dart';
import 'bluetooth_link.dart';

/// Ob dieses Gerät über Bluetooth spielen kann. Vorerst nur iPhone und iPad.
/// Ein Apple TV darf keinen Tisch anbieten, siehe `CBPeripheralManager`.
bool get canUseBluetooth =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS && !isTelevision;

/// Ob sich Bluetooth gerade benutzen lässt.
enum BluetoothAccess {
  /// Das Gerät hat noch nicht geantwortet, oder iOS fragt gerade.
  waiting,
  ready,
  off,
  denied,
  unsupported,
}

/// Ein Tisch in der Nähe.
@immutable
class NearbyTable {
  const NearbyTable(this.id, this.name);
  final String id;
  final String name;
}

/// Bluetooth dieses Geräts: Tische anbieten, suchen und beitreten.
///
/// Der Teil auf dem Gerät steht in `ios/Runner/BluetoothTable.swift`. Tische
/// werden über ihre Kennung gefunden, nicht über die Adresse des Geräts, denn
/// die wechselt aus Datenschutz immer wieder.
class Bluetooth extends ChangeNotifier {
  Bluetooth({String channel = 'kom/bluetooth'})
    : _channel = MethodChannel(channel) {
    _channel.setMethodCallHandler(_onCall);
  }

  /// Das eine Bluetooth des Geräts.
  static final Bluetooth device = Bluetooth();

  final MethodChannel _channel;

  /// Kennung des eigenen Tisches. Sie gilt, solange die App läuft.
  late final String ownId = [
    for (var i = 0; i < 8; i++)
      Random.secure().nextInt(256).toRadixString(16).padLeft(2, '0'),
  ].join();

  BluetoothAccess access = BluetoothAccess.waiting;
  List<NearbyTable> tables = const [];

  final Map<int, BluetoothLink> _links = {};
  void Function(TableLink)? _onConnect;

  Future<void> _onCall(MethodCall call) async {
    final arguments = (call.arguments as Map).cast<String, Object?>();
    switch (call.method) {
      case 'access':
        access =
            BluetoothAccess.values.asNameMap()[arguments['access']] ??
            BluetoothAccess.waiting;
        notifyListeners();
      case 'tables':
        tables = [
          for (final table in arguments['tables']! as List)
            if (table case {'id': final String id, 'name': final String name}
                when id != ownId)
              NearbyTable(id, name),
        ];
        notifyListeners();
      case 'link':
        final number = arguments['link']! as int;
        final link = _links[number] = BluetoothLink(
          write: (bytes) => _tell('send', {'link': number, 'data': bytes}),
          hangUp: () {
            _links.remove(number);
            _tell('hangUp', {'link': number});
          },
        );
        if (arguments['incoming'] == true) {
          final onConnect = _onConnect;
          onConnect == null ? link.close() : onConnect(link);
        }
      case 'data':
        _links[arguments['link']]?.received(arguments['data']! as Uint8List);
      case 'gone':
        _links.remove(arguments['link'])?.gone();
    }
  }

  void _tell(String method, [Map<String, Object?>? arguments]) => unawaited(
    _channel
        .invokeMethod<void>(method, arguments)
        .catchError((Object e) => debugPrint('Bluetooth, $method: $e')),
  );

  /// Bietet den eigenen Tisch an. Schlägt fehl, wenn Bluetooth nicht geht.
  Future<void> open(String name, void Function(TableLink) onConnect) {
    _onConnect = onConnect;
    return _channel.invokeMethod<void>('open', {'id': ownId, 'name': name});
  }

  /// Nimmt nichts Neues mehr an; stehende Verbindungen laufen weiter. Steht
  /// inzwischen ein neuer Tisch mit einem anderen [onConnect], bleibt er offen.
  void close(void Function(TableLink) onConnect) {
    if (_onConnect != onConnect) return;
    _onConnect = null;
    _tell('close');
  }

  /// Sucht laufend nach Tischen, bis [stopSearch] kommt.
  void search() => _tell('search');

  void stopSearch() => _tell('stopSearch');

  /// Setzt sich mit dem Tisch [id] in Verbindung, auch wenn die Suche gerade
  /// nicht läuft.
  Future<TableLink> join(String id, {required Duration timeout}) async {
    final number = await _channel.invokeMethod<int>('join', {
      'id': id,
      'timeout': timeout.inMilliseconds / 1000,
    });
    final link = _links[number];
    if (link == null) throw StateError('Verbindung schon wieder weg');
    return link;
  }

  /// Bricht [join] ab, falls es noch läuft.
  void stopJoining() => _tell('stopJoining');
}
