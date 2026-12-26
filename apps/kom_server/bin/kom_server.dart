import 'dart:async';
import 'dart:io';

import 'package:kom_server/kom_server.dart';

/// Startet den Online-Server auf dem Port aus der Umgebungsvariable `PORT`,
/// sonst auf 8080.
Future<void> main() async {
  await runZonedGuarded(
    () async {
      final port = int.tryParse(Platform.environment['PORT'] ?? '') ?? 8080;
      final OnlineServer server;
      try {
        server = await OnlineServer.open(port: port);
      } on SocketException catch (e) {
        stderr.writeln('Port $port lässt sich nicht öffnen: $e');
        exit(1);
      }
      print('A Card of Magic: Server läuft auf Port ${server.port}');
      for (final signal in [ProcessSignal.sigint, ProcessSignal.sigterm]) {
        signal.watch().listen((_) async {
          await server.close();
          exit(0);
        });
      }
    },
    // Ein Fehler an einem Tisch darf die anderen nicht mitreißen.
    (error, stack) => stderr.writeln('Fehler: $error\n$stack'),
  );
}
