/// Sprachen der App. Ihr [label] steht in der eigenen Sprache, damit jeder
/// seine wiederfindet.
enum Language {
  german('de', 'Deutsch'),
  english('en', 'English');

  const Language(this.code, this.label);

  /// Kürzel nach ISO 639.
  final String code;
  final String label;

  /// Die passende zu den [codes], die auf dem Gerät eingestellt sind, die
  /// liebste zuerst. Gibt es keine davon, gilt Englisch.
  static Language preferred(Iterable<String> codes) {
    for (final code in codes) {
      for (final language in values) {
        if (language.code == code) return language;
      }
    }
    return english;
  }
}

/// Die Sprache, in der [tr] gerade Texte liefert. Jedes Gerät hat seine eigene,
/// auch am gemeinsamen Tisch: Über das Netz gehen keine fertigen Texte.
Language language = Language.german;

/// Der Text in der gewählten [language]. Beide Fassungen stehen dort im Code, wo
/// sie gebraucht werden. Eine weitere Sprache bekommt hier einen Parameter,
/// dann zeigt der Compiler jede Stelle, an der sie noch fehlt.
///
/// Das Ergebnis nicht in `static final` oder auf oberster Ebene aufheben, sonst
/// bleibt es nach dem Umschalten stehen.
String tr(String german, String english) => switch (language) {
      Language.german => german,
      Language.english => english,
    };
