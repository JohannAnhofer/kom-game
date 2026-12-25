/// Zeichen für Tischcodes, die man sich zuruft oder abtippt.
library;

/// Ohne I, L, O und U, die man leicht verwechselt.
const String codeAlphabet = '0123456789ABCDEFGHJKMNPQRSTVWXYZ';

/// Vereinheitlicht einen eingetippten Code: Großbuchstaben, ohne Leerzeichen
/// und Striche, verwechselte Zeichen richtiggestellt.
String normalizeCode(String input) => input
    .toUpperCase()
    .replaceAll(RegExp(r'[\s-]'), '')
    .replaceAll('O', '0')
    .replaceAll(RegExp('[IL]'), '1');

/// So lang ist der Code eines Tisches auf dem Online-Server.
const int onlineCodeLength = 5;

/// Der Code eines Online-Tisches in einheitlicher Schreibweise; `null`, wenn
/// [input] keiner sein kann.
String? parseOnlineCode(String input) {
  final code = normalizeCode(input);
  return code.length == onlineCodeLength &&
          code.split('').every(codeAlphabet.contains)
      ? code
      : null;
}
