import 'dart:async';

import 'package:bonsoir/bonsoir.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../television.dart';
import 'table_code.dart';

const _serviceType = '_kom-game._tcp';

/// Ein im WLAN gefundener Tisch.
class FoundTable {
  const FoundTable(this.name, this.address, this.port);
  final String name;
  final String address;
  final int port;
}

/// Macht einen Tisch im WLAN sichtbar (Bonjour).
class LanAnnouncement {
  BonsoirBroadcast? _broadcast;

  /// Für den Apple TV gibt es das Plugin nicht, siehe AppDelegate.swift.
  static const _television = MethodChannel('kom/announcement');

  /// Klappt das nicht, bleibt der Tischcode als Weg zum Beitreten.
  Future<void> start(String hostName, String address, int port) async {
    try {
      if (isTelevision) {
        await _television.invokeMethod<void>('start', {
          'name': hostName,
          'type': _serviceType,
          'ip': address,
          'port': port,
        });
        return;
      }
      final broadcast = _broadcast = BonsoirBroadcast(
        service: BonsoirService(
          name: hostName,
          type: _serviceType,
          port: port,
          attributes: {'ip': address},
        ),
      );
      await broadcast.initialize();
      await broadcast.start();
    } catch (e) {
      debugPrint('Tisch lässt sich nicht ankündigen: $e');
    }
  }

  Future<void> stop() async {
    final broadcast = _broadcast;
    _broadcast = null;
    try {
      if (isTelevision) await _television.invokeMethod<void>('stop');
      await broadcast?.stop();
    } catch (e) {
      debugPrint('Ankündigung lässt sich nicht beenden: $e');
    }
  }
}

/// Sucht laufend nach Tischen im WLAN.
class LanDiscovery extends ChangeNotifier {
  LanDiscovery() {
    unawaited(_start());
  }

  final Map<String, FoundTable> _tables = {};
  BonsoirDiscovery? _discovery;
  StreamSubscription<BonsoirDiscoveryEvent>? _events;
  bool _disposed = false;

  /// Auf diesem Gerät kann nicht gesucht werden.
  bool failed = false;

  List<FoundTable> get tables => _tables.values.toList();

  Future<void> _start() async {
    try {
      final discovery = BonsoirDiscovery(type: _serviceType);
      await discovery.initialize();
      if (_disposed) return;
      _discovery = discovery;
      _events = discovery.eventStream!.listen(
        (event) => _onEvent(discovery, event),
        onError: (Object e) => debugPrint('Suche nach Tischen: $e'),
      );
      await discovery.start();
      // Während des Startens verlassen: jetzt erst lässt sie sich beenden.
      if (_disposed) await discovery.stop();
    } catch (e) {
      debugPrint('Suche nach Tischen nicht möglich: $e');
      if (_disposed) return;
      failed = true;
      notifyListeners();
    }
  }

  void _onEvent(BonsoirDiscovery discovery, BonsoirDiscoveryEvent event) {
    switch (event) {
      case BonsoirDiscoveryServiceFoundEvent(:final service):
        unawaited(_resolve(discovery, service));
      case BonsoirDiscoveryServiceResolvedEvent(:final service) ||
          BonsoirDiscoveryServiceUpdatedEvent(:final service):
        final address = [
          ?service.attributes['ip'],
          ...service.hostAddresses,
        ].where((a) => a.contains('.')).map(decodeTableCode).nonNulls;
        if (address.isEmpty) return;
        _tables[service.name] = FoundTable(
          service.name,
          address.first,
          service.port,
        );
      case BonsoirDiscoveryServiceLostEvent(:final service):
        _tables.remove(service.name);
      default:
        return;
    }
    if (!_disposed) notifyListeners();
  }

  Future<void> _resolve(
    BonsoirDiscovery discovery,
    BonsoirService service,
  ) async {
    try {
      await discovery.serviceResolver.resolveService(service);
    } catch (e) {
      debugPrint('Tisch „${service.name}“ nicht auflösbar: $e');
    }
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_events?.cancel());
    unawaited(_discovery?.stop().catchError((Object _) {}));
    super.dispose();
  }
}
