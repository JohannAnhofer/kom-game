# kom-game

Kartenspiel „KoM“ (Arbeitstitel): Präsident mit Rommé-Karten (je Päckchen 52 Karten + 3 Joker) für Android und iOS.
Gespielt wird gegen KI-Gegner, lokal am Tisch (WLAN, später Bluetooth) oder online.

Konzept: siehe Projektdokument „Kartenspiel KoM – Erstes App-Konzept“.

## Aufbau

| Ordner | Inhalt |
| --- | --- |
| `packages/praesident_core` | Spielkern in reinem Dart: Karten, Regeln, Rundenablauf, Kartentausch, Wertung, KI und Tischleitung für mehrere Geräte. Läuft in App und später auf dem Server. |
| `apps/kom_app` | Flutter-App (Android, iOS, Web): Kartentisch mit Animationen, du gegen 2 bis 7 KI-Gegner in den Stufen Leicht, Mittel und Schwer, oder gemeinsam im WLAN. Einstellungen und Spielstand (nach jeder Runde) bleiben auf dem Gerät. |

## Spielkern testen

Voraussetzung: [Dart SDK](https://dart.dev/get-dart) 3.6 oder neuer (oder Flutter, das Dart mitbringt).

```sh
cd packages/praesident_core
dart pub get
dart test                         # alle Tests
dart run bin/simulate.dart 200    # 200 Partien KI „Mittel“ gegen „Leicht“
dart run bin/simulate.dart 14 1 schwer mittel    # Partien, Seed, Stufen
```

## App starten

Voraussetzung: [Flutter](https://docs.flutter.dev/get-started/install).

```sh
cd apps/kom_app
flutter pub get
dart run tool/build_browser_guest.dart   # Web-Version für Mitspieler ohne App, vor jedem Android- oder iOS-Build
flutter run              # auf angeschlossenem Handy oder Emulator
flutter run -d chrome    # im Browser
flutter test
```

## Gemeinsam im WLAN

Ein Handy eröffnet den Tisch und leitet die Partie (`TableHost`), die anderen verbinden sich per WebSocket (Port 47155).
Nur der Gastgeber kennt alle Karten und prüft jeden Zug; jedes Gerät bekommt nur, was sein Spieler sehen darf.

- **Finden:** über Bonjour (`_kom-game._tcp`) oder mit dem Tischcode, der die Adresse des Gastgebers enthält.
- **Freie Plätze** übernimmt die KI in der gewählten Spielstärke.
- **Verbindung weg:** Der Platz bleibt reserviert. Ist die Person dran, wartet der Tisch 20 Sekunden, dann spielt die KI für sie, bis sie zurück ist. Verlässt sie den Tisch, übernimmt die KI sofort.
- **Gastgeber weg:** Beendet er die App, ist die Partie für alle vorbei. Partien im WLAN werden nicht gespeichert.
- **Ohne App mitspielen:** Das Handy des Gastgebers liefert Browsern im selben WLAN eine eigene Web-Version aus. Der Warteraum zeigt dafür QR-Code und Adresse. Internet braucht es nicht.
- **Öffentliche Web-Version:** Sie kann keinem WLAN-Tisch beitreten, weil Seiten über https keine Verbindung ins WLAN aufbauen dürfen.

Bei Änderungen an den Nachrichten in `protocol.dart` die `tableProtocolVersion` erhöhen.

## Web-Version

Bei jedem Push auf `main` baut der Workflow `.github/workflows/web.yml` die App als Web-App und stellt sie auf GitHub Pages bereit:
https://johannanhofer.github.io/kom-game/

Einmalig nötig: unter *Settings → Pages → Build and deployment → Source* „GitHub Actions“ wählen.
GitHub Pages für private Repositories braucht ein kostenpflichtiges GitHub-Konto (Pro); bei öffentlichen ist es kostenlos.
Bluetooth gibt es im Browser nicht, dort ist später nur das Online-Spiel möglich.

Lokal bauen:

```sh
cd apps/kom_app
flutter build web --release --no-web-resources-cdn --base-href /kom-game/
```

## Regeln (Stand 22.12.2026)

- Rangfolge: 3, 4, …, K, A, 2, Joker.
- Joker sind die höchste Einzelkarte; als Platzhalter in Kombinationen nur per Option (`jokersAreWild`).
- Standard: 4 Spieler mit 2 Päckchen.
- Erste Runde: links vom Geber wird ausgeteilt und angespielt. Danach teilt man vom Präsidenten abwärts aus, und der Präsident spielt an.
- Joker beenden den Stich sofort, wer sie gelegt hat, spielt neu an. Als Platzhalter neben anderen Karten nicht.
- Option `oneTurnPerTrick` (standardmäßig aus): Der Stich endet, sobald jeder einmal gelegt oder gepasst hat.
- Wer passt, ist bis zum Ende des Stichs draußen (Option `passIsFinal: false` erlaubt Wiedereinsteigen).
- Kartentausch: Arschloch gibt 2 beste Karten an den Präsidenten, Vize-Arschloch 1 an den Vize; diese geben gleich viele Karten ihrer Wahl zurück. Joker zählen als beste Karten.
- Wertung je Runde: Präsident 3, Vize 2, Volk 1, sonst 0; Standard 10 Runden.
