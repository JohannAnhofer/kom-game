/// Kurzer Code für die Adresse des Gastgebers, falls die automatische Suche
/// im WLAN nichts findet. Übliche Heimnetze (192.168.x.y) brauchen nur
/// 4 Zeichen, alle anderen 7.
library;

/// Ohne I, L, O und U, die man leicht verwechselt.
const _alphabet = '0123456789ABCDEFGHJKMNPQRSTVWXYZ';

String encodeTableCode(String ipv4) {
  final parts = _parseIpv4(ipv4);
  if (parts == null) throw ArgumentError.value(ipv4, 'ipv4');
  final home = parts[0] == 192 && parts[1] == 168;
  var value = 0;
  for (final p in home ? parts.skip(2) : parts) {
    value = value * 256 + p;
  }
  var code = '';
  for (var i = 0; i < (home ? 4 : 7); i++) {
    code = _alphabet[value % 32] + code;
    value ~/= 32;
  }
  return code;
}

/// Liefert die IPv4-Adresse zu einem Code oder einer direkt eingegebenen
/// Adresse, sonst `null`.
String? decodeTableCode(String input) {
  final direct = _parseIpv4(input.trim());
  if (direct != null) return direct.join('.');
  final code = input
      .toUpperCase()
      .replaceAll(RegExp(r'[\s-]'), '')
      .replaceAll('O', '0')
      .replaceAll(RegExp('[IL]'), '1');
  if (code.length != 4 && code.length != 7) return null;
  var value = 0;
  for (final char in code.split('')) {
    final digit = _alphabet.indexOf(char);
    if (digit < 0) return null;
    value = value * 32 + digit;
  }
  final home = code.length == 4;
  if (value >= (home ? 1 << 16 : 4294967296)) return null;
  final bytes = <int>[];
  for (var i = 0; i < (home ? 2 : 4); i++) {
    bytes.insert(0, value % 256);
    value ~/= 256;
  }
  return [
    if (home) ...[192, 168],
    ...bytes,
  ].join('.');
}

List<int>? _parseIpv4(String text) {
  if (!RegExp(r'^\d{1,3}(\.\d{1,3}){3}$').hasMatch(text)) return null;
  final parts = [for (final p in text.split('.')) int.parse(p)];
  return parts.every((p) => p < 256) ? parts : null;
}
