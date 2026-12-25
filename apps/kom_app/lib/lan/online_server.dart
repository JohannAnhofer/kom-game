/// Adresse des Online-Servers, z. B. `ws://192.168.1.5:8080` zum Testen oder
/// später `wss://…`. Kommt beim Bauen dazu:
///
///     flutter run --dart-define=KOM_SERVER=ws://192.168.1.5:8080
///
/// `null`, solange es keinen Server gibt; dann bietet die App kein
/// Online-Spiel an.
final Uri? onlineServer = _address.isEmpty ? null : Uri.parse(_address);

const _address = String.fromEnvironment('KOM_SERVER');
