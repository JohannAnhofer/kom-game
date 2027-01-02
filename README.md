# Cards of Magic

Kartenspiele für Android und iOS: Präsident mit Rommé-Karten (je Päckchen 52 Karten + 3 Joker), Whist zu viert, zu zweit, als Knock-out-Whist und als Solo-Whist, Schnapsen zu zweit, zu dritt und zu viert, Tarock (Königrufen zu viert) und Kingsrush mit bis zu zehn Packs und Würfeln.
Gespielt wird gegen KI-Gegner, lokal am Tisch (WLAN, zwischen iPhones und iPads auch Bluetooth) oder online.

Repository, Pakete und Bundle-ID tragen weiter das frühere Kürzel `kom`. Den Namen der App legt `appName` in `apps/kom_app/lib/app_version.dart` fest; ein Test nennt jede weitere Stelle, an der er stehen muss.

Konzept: siehe Projektdokument „Kartenspiel KoM – Erstes App-Konzept“.

## Aufbau

| Ordner | Inhalt |
| --- | --- |
| `packages/card_core` | Gemeinsamer Teil aller Spiele in reinem Dart: Karten, Tischleitung für mehrere Geräte, Nachrichten. Läuft in App und Online-Server. |
| `packages/praesident_core` | Präsident: Regeln, Rundenablauf, Kartentausch, Wertung und KI. |
| `packages/whist_core` | Whist: das klassische Spiel zu viert (`Whist*`), das Spiel zu zweit mit Stapel (`Duel*`), Knock-out-Whist (`Knockout*`) und Solo-Whist (`Solo*`), je mit Wertung und KI. |
| `packages/schnapsen_core` | Schnapsen: das Spiel zu zweit mit Talon und die Spiele zu dritt und zu viert mit Ansagen, je mit Wertung und KI. |
| `packages/krone_core` | Kingsrush: Ablegen wie bei Präsident mit zehn verschiedenen Packs, Tribut, Almosen und Würfeln, mit Wertung und KI. Die Stufe „Schwer“ schätzt Spielstände mit einem kleinen neuronalen Netz (`tool/README.md`). Fähigkeiten haben Bube, Dame, König und Joker aus allen zehn Packs (`abilities.dart`). |
| `packages/tarock_core` | Tarock: das Blatt mit 54 Karten (`TarockCard`) und Königrufen zu viert mit Lizitation, Talon, Wertung und KI. |
| `packages/kom_games` | Alle Spiele mit dem, was man vor einer Partie wählt (Spiel, Regeln, Spielstärke). Damit legen App und Server dieselben Partien an. |
| `apps/kom_server` | Online-Server in reinem Dart: viele Tische zugleich, Beitritt mit Tischcode. |
| `apps/kom_app` | Flutter-App (Android, iOS, Web, Apple TV): Spielauswahl, Kartentisch mit Animationen, gegen die KI in den Stufen Leicht, Mittel und Schwer oder gemeinsam im WLAN oder online. Einstellungen und Spielstand (nach jeder Runde) bleiben auf dem Gerät. |
| `art/kronenkampf` | Bilder und Zeichen der Figuren von Kingsrush, gezeichnet in Python, samt Skript, das sie in die App schreibt. |
| `art/tarock` | Bilder des Tarockblatts: die 22 Tarock und die 16 Figuren, ebenso gezeichnet. |

### Ein weiteres Spiel einbauen

1. Neues Paket neben `whist_core` mit Regeln, KI und Tests. Die Partie erfüllt `CardMatch`, die KI `TableBot`, und ein Nachkomme von `CardGame` verbindet beide mit der Tischleitung (alles aus `card_core`). Damit läuft das Spiel sofort allein und gemeinsam. Ein anderes Blatt als Rommé-Karten bekommt eine eigene Kartenklasse neben `Card` (beide sind `TableCard`) und sein Aussehen in `playing_card.dart`.
2. In `packages/kom_games` ein `GameSetup` für die Auswahl vor der Partie, ein `SavedGame` für den Spielstand und ein Eintrag in `GameKind`. Der Compiler zeigt danach jede Stelle in der App, an der das neue Spiel noch fehlt.
3. In der App ein Controller (`HostedTableController`, für Stichspiele `TrickTableController`) und ein Tisch (`GameTable` mit `TableScaffold` und `TableView`). Beide bekommen je eine Zeile in `game_tables.dart`. Bildschirm, Speichern und die gemeinsamen Tische gehen dann von selbst.

### Sprachen

Die App spricht Deutsch und Englisch. Ohne eigene Wahl gilt die Sprache des Geräts, sonst Englisch; umschalten lässt sich in den Einstellungen, auch mitten in einer Partie.

- Jeder sichtbare Text steht als `tr('Deutsch', 'English')` dort im Code, wo er gebraucht wird (`packages/card_core/lib/src/language.dart`). Das Ergebnis nicht in `static final` oder auf oberster Ebene aufheben, sonst bleibt es nach dem Umschalten stehen.
- Eine weitere Sprache kommt in `Language` dazu und bekommt in `tr` einen eigenen Parameter. Der Compiler zeigt danach jede Stelle, an der sie noch fehlt. Außerdem: `InfoPlist.strings` unter `ios` und `tvos` und der Ladetext in `web/index.html`.
- Am gemeinsamen Tisch hat jedes Gerät seine eigene Sprache. Über das Netz gehen deshalb nur Kennungen, nie fertige Texte.
- Beim Schnapsen und beim Tarock behalten die Spiele (Bettler, Gang, Rufer, Trischaken …) auch auf Englisch ihren Namen. Die Aufnahmen der Sprüche gibt es nur auf Deutsch.

## Spielkern testen

Voraussetzung: [Dart SDK](https://dart.dev/get-dart) 3.6 oder neuer (oder Flutter, das Dart mitbringt).

```sh
cd packages/praesident_core
dart pub get
dart test                         # alle Tests
dart run bin/simulate.dart 200    # 200 Partien KI „Mittel“ gegen „Leicht“
dart run bin/simulate.dart 14 1 schwer mittel    # Partien, Seed, Stufen

cd ../whist_core
dart test
dart run bin/simulate.dart 100 1 schwer mittel   # Verteilungen, Seed, Stufen
dart run bin/simulate_duel.dart 100 1 schwer mittel   # ebenso, zu zweit
dart run bin/simulate_knockout.dart 400 1 schwer mittel 4   # Partien, Seed, Stufen, Spieler
dart run bin/simulate_solo.dart 400 1 schwer mittel   # Runden, Seed, Stufen

cd ../schnapsen_core
dart test
dart run bin/simulate.dart 100 1 schwer mittel   # ebenso

cd ../tarock_core
dart test
dart run bin/simulate.dart 400 1 mittel leicht   # Runden, Seed, Stufen

cd ../krone_core
dart test
dart run bin/simulate.dart 100 1 schwer mittel 4 1,3   # Partien, Seed, Stufen, Spieler, Packs
```

## App starten

Voraussetzung: [Flutter](https://docs.flutter.dev/get-started/install).

```sh
cd apps/kom_app
flutter pub get
dart run tool/build_browser_guest.dart   # Web-Version für Mitspieler ohne App, vor jedem Build für Android, iOS und Apple TV
flutter run              # auf angeschlossenem Handy oder Emulator
flutter run -d chrome    # im Browser
flutter test
```

Auf Tablets vergrößert `ScreenScale` die ganze App je nach Bildschirm, statt eigene Maße zu verwenden. Neue Ansichten also nur für Handygrößen entwerfen und auf dem Tablet hoch und quer ansehen.

Die Version steht in `pubspec.yaml` und für den Startbildschirm noch einmal in `lib/app_version.dart`. Ein Test prüft, dass beide gleich sind.

## App für Android

Die neueste APK: <https://github.com/JohannAnhofer/kom-game/releases/latest/download/Cards-of-Magic.apk> (ab Android 7)

Der Workflow `Android` baut und unterschreibt sie, startet sie im Emulator (`tool/android_smoke.py`) und legt nach dem Merge ein Release an, sobald die Version in `pubspec.yaml` neu ist. Gleiche Version heißt: kein neues Release.

- **Schlüssel:** Android nimmt ein Update nur an, wenn es denselben Schlüssel trägt wie die installierte App. Er liegt in den Secrets `ANDROID_KEYSTORE_BASE64` und `ANDROID_KEYSTORE_PASSWORD` und gesichert außerhalb des Repositorys, nie hier. `android/release-certificate.sha256` ist nur sein öffentlicher Fingerabdruck; der Workflow vergleicht ihn bei jedem Bau.
- **Selbst gebaut:** `flutter build apk --release` unterschreibt mit dem Debug-Schlüssel des Rechners. So eine App lässt sich nicht über die heruntergeladene installieren.

## Gemeinsam im WLAN

Ein Handy eröffnet den Tisch und leitet die Partie (`TableHost`), die anderen verbinden sich per WebSocket (Port 47155).
Nur der Gastgeber kennt alle Karten und prüft jeden Zug; jedes Gerät bekommt nur, was sein Spieler sehen darf.

- **Finden:** über Bonjour (`_kom-game._tcp`) oder mit dem Tischcode, der die Adresse des Gastgebers enthält.
- **Freie Plätze** übernimmt die KI in der gewählten Spielstärke.
- **Verbindung weg:** Der Platz bleibt reserviert. Ist die Person dran, wartet der Tisch 20 Sekunden, dann spielt die KI für sie, bis sie zurück ist. Verlässt sie den Tisch, übernimmt die KI sofort.
- **Gastgeber weg:** Beendet er die App, ist die Partie für alle vorbei. Partien im WLAN werden nicht gespeichert.
- **Ohne App mitspielen:** Das Handy des Gastgebers liefert Browsern im selben WLAN eine eigene Web-Version aus. Der Warteraum zeigt dafür QR-Code und Adresse. Internet braucht es nicht.
- **Öffentliche Web-Version:** Sie kann keinem WLAN-Tisch beitreten, weil Seiten über https keine Verbindung ins WLAN aufbauen dürfen.

- **Whist:** Der Gastgeber wählt im Warteraum, wer sein Partner ist.
- **Sprüche:** Verschickt wird nur die Kennung eines Spruchs aus `Taunt`, nie freier Text. Der Gastgeber lässt je Person höchstens alle 2 Sekunden einen durch.

Bei Änderungen an den Nachrichten in den `protocol.dart`-Dateien oder `snapshot.dart` die `tableProtocolVersion` erhöhen.

## Tisch auf dem Apple TV

Der Apple TV leitet den Tisch wie sonst das Handy des Gastgebers, spielt aber nicht mit: Er zeigt alle Spieler, die gelegten Karten, Ansagen und den Punktestand, aber keine Handkarten. Gespielt wird auf Handys, Tablets und Laptops im selben WLAN, mit der App oder über den QR-Code im Browser.

- **Nur Öffentliches:** Die Tischleitung schickt dem Fernseher den Stand eines Platzes, den es nicht gibt (`TableHost.watch`, Platz = Zahl der Spieler). Was nur einen Spieler angeht, ist darin gar nicht enthalten.
- **Bedienung:** Spiel und Regeln wählen, Tisch eröffnen, starten und die nächste Runde gehen mit der Fernbedienung. Wer zuerst da war, kann dasselbe auf dem eigenen Gerät.
- **Auf anderen Geräten:** Unter „Gemeinsam im WLAN“ macht „Nur den Tisch zeigen“ aus einem iPad oder Laptop denselben Tisch.
- **Technik:** Flutter kennt kein tvOS, gebaut wird mit [flutter-tvos](https://github.com/fluttertv/flutter-tvos) (nur macOS, mit Xcode und CocoaPods). Das Projekt dafür liegt in `apps/kom_app/tvos`; dort macht `AppDelegate.swift` den Tisch über Bonjour sichtbar, weil es das Plugin `bonsoir` für tvOS nicht gibt.

```sh
git clone --branch v3.50.4-tvos.1.14.0 https://github.com/fluttertv/flutter-tvos.git
export PATH="$PWD/flutter-tvos/bin:$PATH"
cd apps/kom_app
dart run tool/build_browser_guest.dart     # sonst fehlt der QR-Code
flutter-tvos devices
flutter-tvos run -d <Gerät> --release      # braucht ein Team in Xcode, der Simulator nicht
```

Der Workflow `Apple TV` baut die App bei Änderungen, eröffnet im Simulator einen Tisch, ruft dessen Seite ab und legt Bilder davon ab.

## Online spielen

Der Server (`apps/kom_server`) leitet die Tische mit demselben `TableHost` wie das Handy im WLAN. Noch läuft er nirgends öffentlich, ein Anbieter ist nicht festgelegt. Ohne `KOM_SERVER` beim Bauen zeigt die App deshalb kein Online-Spiel an.

Lokal ausprobieren:

```sh
cd apps/kom_server
dart pub get
dart run bin/kom_server.dart             # Port 8080, sonst PORT=… davor

cd ../kom_app
flutter run -d chrome --dart-define=KOM_SERVER=ws://localhost:8080
```

Für ein Handy im selben WLAN statt `localhost` die Adresse des Rechners einsetzen. Als Container: `docker build -f apps/kom_server/Dockerfile -t kom-server .`

- **Tischcode:** Wer einen Tisch eröffnet, bekommt 5 Zeichen. Alle am Tisch sehen den Code, im Warteraum groß und während der Partie in der Kopfzeile.
- **Zurück an den Tisch:** Die App merkt sich den letzten Tisch 12 Stunden lang, auch wenn sie ganz beendet wird, und bietet auf dem Startbildschirm und unter „Online spielen“ die Rückkehr an. Der Server erkennt das Gerät und gibt ihm seinen Platz wieder.
- **Gastgeber:** Verlässt er den Tisch, übernimmt sofort der Nächste. Ist nur die Verbindung weg, nach einer Minute, im Warteraum nach fünf.
- **Verbindung weg:** wie im WLAN, nach 20 Sekunden spielt die KI bis zur Rückkehr.
- **Aufräumen:** Ein Tisch verschwindet, wenn 30 Minuten niemand verbunden ist oder 2 Stunden niemand etwas tut.
- **Schutz:** Grenzen für Tische, Verbindungen, Größe und Häufigkeit der Nachrichten stehen in `ServerLimits`.
- **Betrieb:** Alles liegt im Speicher. Es darf nur eine Instanz laufen, und ein Neustart beendet alle Partien. Verschlüsselung (`wss`) übernimmt der Anbieter davor; die öffentliche Web-Version braucht sie.

## Sprüche am Tisch

Alle Texte und Anlässe stehen in `packages/card_core/lib/src/table/taunts.dart`. Neue Sprüche brauchen dort nur eine Zeile (höchstens 31 Zeichen) und einen Platz im Menü oder bei einem Anlass.
Was die KI von sich aus sagt, rechnet jedes Gerät selbst aus dem Spielverlauf aus (`BotTalk`). Deshalb müssen alle Geräte dieselben Anlässe in derselben Reihenfolge melden, und jede Änderung daran braucht eine neue `tableProtocolVersion`.

Die Sprüche aus dem Menü gibt es auch zu hören. Eine Aufnahme liegt als `apps/kom_app/assets/taunts/<name>.mp3` (Name aus `Taunt`) und steht in `recordedTaunts` (`lib/taunt_voice.dart`). Alle anderen Sprüche bleiben stumm. Abschalten lässt sich der Ton in den Einstellungen.

## Geräusche der Karten

Mischen, austeilen, ziehen, ausspielen und einsammeln sind in jedem Spiel zu hören (`CardSound` in `apps/kom_app/lib/card_sounds.dart`). Die Aufnahmen liegen unter `apps/kom_app/assets/sounds` und stammen aus [Casino Audio](https://kenney.nl/assets/casino-audio) von Kenney (CC0).
Mischen, Ausspielen und Einsammeln meldet `CardTableController` von selbst, ein neues Spiel braucht nur `makeSound` für gezogene Karten. Vor jeder Runde ist Zeit zum Mischen (`tableShuffleTime` in `card_core`), erst danach kommen die Karten auf die Hand.
Abschalten lassen sich die Geräusche in den Einstellungen, auf iPhone und iPad auch mit dem Stummschalter.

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

## Regeln Präsident (Stand 22.12.2026)

- Rangfolge: 3, 4, …, K, A, 2, Joker.
- Joker sind die höchste Einzelkarte; als Platzhalter in Kombinationen nur per Option (`jokersAreWild`).
- Standard: 4 Spieler mit 2 Päckchen.
- Erste Runde: links vom Geber wird ausgeteilt und angespielt. Danach teilt man vom Präsidenten abwärts aus, und der Präsident spielt an.
- Joker beenden den Stich sofort, wer sie gelegt hat, spielt neu an. Als Platzhalter neben anderen Karten nicht.
- Option `oneTurnPerTrick` (standardmäßig aus): Der Stich endet, sobald jeder einmal gelegt oder gepasst hat.
- Wer passt, ist bis zum Ende des Stichs draußen (Option `passIsFinal: false` erlaubt Wiedereinsteigen).
- Kartentausch: Arschloch gibt 2 beste Karten an den Präsidenten, Vize-Arschloch 1 an den Vize; diese geben gleich viele Karten ihrer Wahl zurück. Joker zählen als beste Karten.
- Wertung je Runde: Präsident 3, Vize 2, Volk 1, sonst 0; Standard 10 Runden.

## Regeln Whist (Stand 25.12.2026)

- Vier Spieler in zwei festen Paaren, Partner gegenüber, 52 Karten ohne Joker.
- Die letzte ausgeteilte Karte bestimmt den Trumpf und gehört dem Geber. Links vom Geber wird angespielt, der Geber wechselt reihum.
- Farbe bedienen ist Pflicht, Trumpfen nicht.
- Je Stich über sechs ein Punkt. Partie bis 5, 7 oder 10 Punkte (`WhistRules.target`, Standard 5).
- Honneurs auf Wunsch (`WhistRules.honours`, Standard aus): Hat ein Paar alle vier von Ass, König, Dame und Bube in Trumpf bekommen, zählt das 4 Punkte, bei drei 2. Stiche werden zuerst gewertet. Wem vor der Runde nur ein Punkt zum Ziel fehlt, der bekommt nichts für Honneurs.
- Robber auf Wunsch (`WhistRules.rubber`, Standard aus): Es gewinnt, wer zuerst zwei Partien gewonnen hat. Jede Partie beginnt bei null, der Geber wechselt weiter reihum. Robberpunkte (einfache, doppelte und dreifache Partien) gibt es nicht.
- Renonce: Die App lässt nur Karten zu, die bedienen. Falsch bedienen geht deshalb nicht, und es gibt keine Strafe dafür.

## Regeln Whist zu zweit (Stand 24.12.2026)

Auch als „German Whist“ bekannt.

- Je 13 von 52 Karten, der Rest bildet den Stapel. Seine oberste Karte liegt offen und bestimmt für die ganze Runde den Trumpf. Wer nicht gibt, spielt an; gegeben wird abwechselnd.
- Farbe bedienen ist immer Pflicht, auch mit Stapel. Trumpfen nicht.
- Solange der Stapel reicht (13 Stiche), bekommt der Gewinner die offene Karte und der andere die verdeckte darunter. Diese Stiche zählen nicht.
- Danach werden 13 Stiche ohne Ziehen gespielt. Je Stich über sechs ein Punkt, Partie bis 5, 7 oder 10 Punkte wie zu viert.
- Die Stufe „Schwer“ merkt sich alle Karten. Ohne Stapel kennt sie damit die Hand des Gegners und rechnet die Runde genau aus.

## Regeln Knock-out-Whist (Stand 24.12.2026)

- 2 bis 7 Spieler, jeder für sich. In der ersten Runde je 7 von 52 Karten, in jeder weiteren eine weniger.
- Wer in einer Runde keinen Stich macht, scheidet aus. Der Letzte gewinnt; in der Runde mit einer Karte entscheidet der eine Stich.
- Trumpf ist in der ersten Runde eine aufgedeckte Karte. Danach bestimmt ihn, wer zuletzt die meisten Stiche hatte, nachdem er seine Karten gesehen hat. Bei Gleichstand entscheidet das Los.
- Links vom Geber wird angespielt, der Geber wechselt reihum. Farbe bedienen ist Pflicht, Trumpfen nicht.
- Gnadenkarte („dog's life“): Wer als Erster in der Partie ohne Stich bleibt, bekommt in der nächsten Runde eine einzige Karte; bei mehreren zugleich jeder eine. Er legt sie in einem Stich seiner Wahl, spätestens im letzten. Mit einem Stich ist er wieder voll dabei. Danach gibt es keine Gnadenkarten mehr.

## Regeln Solo-Whist (Stand 24.12.2026)

- 4 Spieler, jeder für sich, je 13 Karten. Die letzte Karte liegt auf, gehört dem Geber und bestimmt den Trumpf, wenn das Spiel nichts anderes verlangt.
- Spiele in aufsteigender Reihenfolge, in Klammern die Punkte je Gegner:
  - Vorschlag (1): acht Stiche zusammen mit dem, der mitgeht („Prop and Cop“).
  - Solo (1): fünf Stiche allein.
  - Misère (2): ohne Trumpf keinen Stich.
  - Abondance (3): neun Stiche mit einer eigenen Trumpffarbe, die nach der Ansage genannt wird; Abondance in Trumpf (3) mit der aufgedeckten Farbe.
  - Offene Misère (4): wie Misère, nach dem ersten Stich liegt die Hand offen.
  - Schlemm (6): alle 13 Stiche ohne Trumpf, der Spieler spielt aus.
- Links vom Geber beginnt die Ansage. Jeder sagt höher an oder passt; wer gepasst hat, ist raus, nur links vom Geber darf man noch bei einem Vorschlag mitgehen. Geht niemand mit, darf der Vorschlagende höher ansagen oder es wird zusammengeworfen.
- Wer allein spielt, bekommt die Punkte von allen drei Gegnern oder zahlt sie ihnen. Beim Vorschlag bekommt oder zahlt jeder der vier einen Punkt. Stiche über das Ziel hinaus zählen nicht.
- Die Runde endet, sobald das Ergebnis feststeht.
- Eine Partie dauert 4, 8 oder 12 Runden. Runden, in denen alle passen, zählen nicht.

## Protokoll

- Nach der Runde öffnet es die Taste „Protokoll“ neben dem Hinweis, während der Runde steht sie unter dem Punktestand. Mit den Pfeilen blättert man durch die Runden, die man in dieser Partie miterlebt hat. Gespeichert werden sie nicht.
- Es zeigt jeden Stich mit allen Karten und wer ihn macht, dazu je nach Spiel die Ansagen, den Trumpf, wer gepasst hat, den Tausch und bei Kingsrush die Fähigkeiten.
- Schnapsen: Nach der Runde kommt der Talon samt abgelegten Karten dazu, beim Auflegen auch, was jeder auf der Hand hatte. Solange die Runde läuft, verrät es nicht mehr als der Tisch: Von der Gegenseite ist nur der erste Stich offen (beim Bettler alle), Talon und Abgelegtes der anderen bleiben verdeckt. Dafür sorgt schon die Tischleitung mit `eventsFor` und `revealedTalon`.
- Alle anderen Spiele: Solange die Runde läuft, sind nur der laufende und der letzte fertige Stich offen, ältere erst nach der Runde. Das macht nur die Anzeige, die Stiche waren ja für alle zu sehen.
- Whist zu zweit: Was der Gegner verdeckt gezogen hat, steht nach der Runde da (`DuelMatch.eventsFor`).
- Präsident und Kingsrush: Vom Tausch und von verschenkten Karten sieht man auch nach der Runde nur, was man selbst gegeben oder bekommen hat.
- Teilen: „Als PDF teilen“ gibt die gezeigte Runde weiter, „Alle Runden“ alle bisher miterlebten. Auf Handy und Tablet öffnet sich das Teilen-Menü des Geräts, im Browser ebenso oder, wo es das nicht gibt, wird die Datei heruntergeladen. Im PDF steht genau das, was auch auf dem Bildschirm zu sehen ist, Verdecktes bleibt also verdeckt. Wer mit „Du“ gemeint ist, steht oben.
- Im Code: `RoundLog` ist der Inhalt einer Runde, `widgets/round_log_sheet.dart` zeigt ihn, `log_pdf.dart` macht das PDF daraus. Schnapsen und Whist bauen ihn aus den Ständen der Runden (`playedRounds`), Präsident und Kingsrush schreiben beim Abspielen mit (`roundLogs`).

## Regeln Schnapsen zu zweit (Stand 23.12.2026)

- 20 Karten: Bube 2, Dame 3, König 4, Zehner 10, Ass 11 Augen. Der Zehner sticht den König.
- Je 5 Karten, eine offene Trumpfkarte unter dem Talon. Wer nicht gibt, spielt an; gegeben wird abwechselnd.
- Mit offenem Talon ist jede Karte erlaubt. Ist er leer oder zugedreht, gilt Farb- und Stichzwang.
- Der Trumpfbube lässt sich vor dem Anspielen tauschen, solange der Talon offen ist, auch vor dem ersten Stich.
- Zudrehen geht vor dem Anspielen, solange mindestens zwei verdeckte Karten im Talon liegen. Die offene Trumpfkarte kommt dabei verdeckt auf den Talon, und niemand zieht mehr nach.
- Wer König oder Dame anspielt und das Paar hat, sagt damit automatisch 20 oder 40 an. Das zählt mit dem ersten Stich. Alle am Tisch sehen dabei das ganze Paar mit den Augen, bis der Stich abgeräumt ist, auch zu dritt und zu viert.
- Jeder zählt selbst mit. Die Augen sind erst nach der Runde zu sehen, einsehbar sind alle eigenen Stiche, vom Gegner nur der erste.
- 66 Augen muss man beim Anspielen selbst melden, auch gleich mit einem Paar: Dann ist die Runde aus, ohne dass der Gegner noch stechen kann. Wer mit mindestens einem Stich ein Paar ansagt, wird darum immer gefragt, ob er zugleich 66 meldet, egal wie viele Augen er hat. Wert: 1 Punkt, gegen weniger als 33 Augen 2, gegen keinen Stich 3. Wer sich verzählt, schenkt dem Gegner 2 Punkte, ohne Stich 3.
- Meldet sich niemand, gewinnt der letzte Stich: 1 Punkt, mit 66 Augen so viel wie gemeldet. Wer zugedreht hat, braucht auch dafür 66 Augen.
- Nach dem Zudrehen zählt der Stand des Gegners beim Zudrehen. Misslingt es, bekommt der Gegner 2 Punkte, ohne Stich beim Zudrehen 3.
- Partie bis 7 Punkte. Der Verlierer bekommt ein Bummerl, ohne Punkt zwei.

## Regeln Schnapsen zu dritt (Stand 27.12.2026)

- Einer spielt allein gegen zwei. Links vom Geber sitzt der Rufer. Er bestimmt aus seinen ersten drei Karten den Trumpf oder schlägt auf, dann entscheidet seine vierte Karte. Sie liegt offen vor ihm, bis die erste Karte ausgespielt wird, auch wenn ein Spiel ohne Trumpf gilt oder er sie abgelegt hat.
- Je 6 Karten, 2 im Talon. Der Alleinspieler nimmt den Talon und legt 2 beliebige Karten ab; sie zählen für niemanden.
- Vor dem Ablegen darf er sein angesagtes Spiel noch auf ein höheres erhöhen, das normale Spiel nicht. Überbieten kann das niemand mehr, gespritzt wird erst danach.
- Jedes Spiel geht auch von der Hand: Der Talon bleibt liegen, es zählt 1 Punkt mehr und überbietet dasselbe Spiel mit Talon. Das normale Spiel sagt so nur der Rufer an.
- Angesagt wird reihum ab dem Rufer, jede Ansage muss mehr wert sein als die letzte. Wer weiter oder das normale Spiel gesagt hat, darf in dieser Runde nichts mehr ansagen und nicht erhöhen. Ohne Ansage spielt der Rufer ein normales Spiel.
- Spiele: normal 1 bis 3, Bettler 4, Schnapser 6, Zehnergang 8, Gang 9, Bauernschnapser 12, Kontraschnapser 12, Farbenringerl 18, Kontrabauernschnapser 24, Trumpfringerl 24.
- Schnapser, Bauernschnapser und Trumpfringerl sagt nur der Rufer an, die Kontraspiele nur ein anderer.
- Bettler, Zehnergang, Gang und Farbenringerl haben keinen Trumpf, der Alleinspieler spielt an. Sonst spielt der Rufer an.
- Farb- und Stichzwang gelten immer. Beim Zehnergang ist das Ass die niedrigste Karte.
- Der Bettler wird offen gespielt: Jeder legt seine Karten in eine Reihe vor sich, und dort bleiben alle bis zum Ende der Runde liegen.
- Schnapser und Kontraschnapser: 66 Augen, ohne einen Stich abzugeben, und zwar mit einem Vierziger in zwei Stichen, mit einem Zwanziger in drei oder nur aus Stichen in vier (`ContractSeats.quickTricksWith`). Hat der Spieler schon mehr Stiche, zählt die Ansage nicht mehr und lässt sich auch nicht mehr machen. Verloren ist damit noch nichts, die Augen aus den Stichen allein können noch reichen. Für ein Ringerl müssen alle fünf Karten der Farbe schon beim Ansagen auf der Hand sein.
- Vor dem ersten Ausspielen dürfen die Gegner der Reihe nach spritzen (doppelt), danach darf der Alleinspieler zurückspritzen (vierfach). Der Zuschlag ohne Talon wird mit vervielfacht.
- Augen und Stiche sind verdeckt wie zu zweit, einsehbar sind alle Stiche der eigenen Seite, von der anderen nur der erste. Im normalen Spiel und beim Schnapser meldet man 66 selbst. Verzählt im normalen Spiel: 2 Punkte für die andere Seite, ohne Stich 3. Bei der letzten Gelegenheit, mit Ansage oder nach dem letzten erlaubten Stich, zählt ein Schnapser auch ohne Melden.
- „Aufgelegt“: Wer ein angesagtes Spiel über dem Bettler spielt, darf nach dem Spritzen, sooft er dran ist, seine Karten offen auflegen. Die Runde ist damit vorbei. `ContractProof` prüft gegen die wirklichen Karten der anderen, die gemeinsam so gut wie möglich dagegenspielen: Ist das Spiel nicht zu verlieren, zählt es als gewonnen, sonst als verloren, je mit Zuschlag und Spritzen. Die KI ab „Mittel“ legt nur auf, wenn ihr bei jeder Kartenverteilung alle Stiche sicher sind, bei Schnapser und Kontraschnapser nie.
- Verliert der Alleinspieler, bekommt jeder Gegner die Punkte. Partie bis 24 Punkte, Bummerl wie zu zweit.

## Regeln Schnapsen zu viert (Stand 27.12.2026)

- Zwei feste Paare, Partner gegenüber. Je 5 Karten, kein Talon. Der Rufer bestimmt den Trumpf wie zu dritt, angesagt wird ebenso.
- Dieselben Spiele und Punkte wie zu dritt. Schnapser und Bauernschnapser darf auch der Partner des Rufers ansagen, die Kontraspiele nur ein Gegner.
- Im normalen Spiel zählen die Stiche beider Partner zusammen. Jede Ansage muss der Spieler allein schaffen, auch ein Stich des Partners verdirbt sie. Beim Bettler setzt der Partner aus. Offen gespielt wird er wie zu dritt.
- Schnapser und Kontraschnapser: 66 Augen mit einem Vierziger in einem Stich, mit einem Zwanziger in zwei oder nur aus Stichen in drei.
- Ein Ringerl ist mit der Ansage gewonnen und wird nicht ausgespielt.
- Spritzen und 66 melden wie zu dritt. Zurückspritzen darf auch der Partner, außer beim Bettler.
- „Aufgelegt“ wie zu dritt. Der Partner hilft dabei, so gut er kann.
- Die Punkte bekommt das Paar. Partie bis 24 Punkte, Bummerl wie zu zweit.
- Nicht enthalten: Mitziehen mit einer gleichwertigen Ansage.

## Regeln Tarock: Königrufen (Stand 02.01.2027)

Werte nach den Regeln österreichischer Turniere. Was dort offen bleibt, ist unsere Wahl und mit „(Wahl)“ gekennzeichnet.

- 4 Spieler, 54 Karten, je 12 auf der Hand und 6 im Talon. Gespielt wird gegen den Uhrzeigersinn: Der Nächste sitzt am Bildschirm rechts (`seating`).
- Rechts vom Geber sitzt die Vorhand, der Spieler nach ihr beginnt zu bieten. Wer näher an der Vorhand sitzt, darf ein Gebot halten, die anderen müssen höher gehen. Passen alle, wählt die Vorhand aus allen Spielen; Rufer, Trischaken und Sechserdreier gibt es nur so. Die Vorhand spielt aus (Wahl), außer bei Piccolo und Bettler: Dort beginnt der Spieler.
- Spiele von niedrig nach hoch: Rufer 1, Trischaken 1, Sechserdreier 4 (verloren 8), Piccolo 2, Bettler 2, Solorufer 2, Besserrufer 1 und ein Vogel, Dreier 4, Farbensolo 5, Piccolo ouvert 6, Bettler ouvert 7, Solodreier 8.
- Gezählt wird in Dritteln (`tarockThirds`): 210 im Blatt, der Spieler braucht 107, also 35⅔ Punkte (Wahl).
- Gerufen werden darf auch der eigene König, dann spielt man allein (Wahl). Wer den gerufenen König hat, steht in keinem Spielstand, bis er fällt. Das gilt auch für Zuschauer und Protokoll.
- Liegt der gerufene König im offenen Talon, darf der Spieler aufgeben und jedem 1 Punkt zahlen oder allein weiterspielen. Beim Solorufer bleibt der Talon verdeckt; liegt der König darin, ist der Spieler allein, und der Talon zählt für ihn (Wahl).
- Verlegen: keine Könige, keine Trull, andere Tarock nur, wenn die Farbkarten nicht reichen, und dann offen.
- Farbe bedienen, sonst Tarock, sonst beliebig. Kaiserstich: Liegen Pagat, Mond und Sküs beisammen, sticht der Pagat.
- Stille Prämien: Trull 1, vier Könige 1, König ultimo 1, Pagat 1, Uhu 2, Kakadu 3, Quapil 4, Valat viermal das Spiel zusätzlich. Ohne Talon (Solorufer, Solodreier) doppelt. Ein verlorener Vogel oder König ultimo zählt für die Gegner (Wahl).
- Ansagerunde vor dem ersten Stich (`TarockStep.announce`), der Spieler beginnt, drei „Weiter“ hintereinander beenden sie. Wer nichts mehr sagen könnte, wird übergangen, außer es würde etwas verraten. Angesagte Prämien zählen doppelt, auch der Valat (achtmal das Spiel), und gehören den anderen, wenn sie nicht gelingen. Jede Prämie sagt nur eine Seite an, die andere kann Kontra geben (Wahl).
- Wer etwas ansagt, zeigt seine Seite. Ein Gegner des Rufers darf Prämien deshalb erst ansagen, wenn ihn alle kennen, auch gleich zusammen mit einem Kontra. König ultimo sagt nur die Seite des Spielers an (Wahl).
- Vögel sagt nur an, wer sie selbst hat (Wahl). Angesagte Vögel und der angesagte König bleiben bis zu ihrem Stich auf der Hand und müssen dort fallen, wenn es erlaubt ist. Muss vorher einer weg, ist es der höchste (`tarockKeepReserved`).
- Kontra 2-fach, Rekontra 4-fach, Subkontra 8-fach, auf das Spiel und auf jede angesagte Prämie einzeln. Es gilt für die ganze Seite, auch bei Piccolo und Bettler (Wahl). Beim Trischaken gibt es keines.
- Besserrufer: ein Rufer mit Talon, den alle bieten dürfen. Der Spieler braucht schon beim Bieten einen Vogel auf der Hand und muss mindestens einen ansagen; einer bleibt deshalb beim Verlegen (Wahl). Aufgeben kostet 3, so viel wie ein angesagter Pagat.
- Trischaken: Stichzwang, der Pagat bleibt das letzte Tarock, der Talon gehört zum letzten Stich. Wer die meisten Punkte hat, zahlt jedem 1, als Vorhand doppelt, mit mehr als der Hälfte noch einmal doppelt. Gibt es jemanden ohne Stich, bekommt nur der etwas, und zwar dreifach (Wahl).
- Piccolo und Bettler: allein genau einen oder keinen Stich, mit Stichzwang, der Pagat bleibt das letzte Tarock. Der Talon bleibt liegen, Prämien gibt es keine. Nur einer spielt, Mitgehen gibt es nicht. Mit einem Stich zu viel ist die Runde sofort vorbei (Wahl).
- Ouvert: Sobald die erste Karte zum zweiten Stich liegt, legen alle vier auf (`TarockOpened`). Die Hände stehen über dem Tisch.
- Farbensolo: allein, der Talon gehört den Gegnern. Es gewinnt die höchste Karte der angespielten Farbe. Tarock spielt man erst an, wenn man sonst nichts hat, muss es aber zugeben, wenn die Farbe fehlt. Der Kaiserstich gilt nur bei angespieltem Tarock (Wahl). Als Prämie zählt nur der Valat.
- KI: Liegen alle Hände offen, rechnen Mittel und Schwer Piccolo und Bettler genau aus (`TarockSolver`), sonst spielen sie mögliche Verteilungen nach Faustregeln durch.
- KI „Schwer“ (seit 0.42.0): Jede Karte wird in 150 möglichen Verteilungen (`TarockDealer`) durchgespielt, nach eigenen Faustregeln (`TarockHabits.sharp`), und die letzten drei bis vier Stiche werden genau ausgerechnet, mit allen Prämien und Ansagen (`TarockEndgame`). Gegen das frühere „Schwer“ holt es mit denselben Karten rund zwei Kartenpunkte und einen halben Grundwert mehr je Runde. Mehr Verteilungen bringen messbar nichts. „Mittel“ und „Leicht“ spielen nach `TarockHabits.usual` wie bisher.

## Regeln Kingsrush (Stand 28.12.2026)

Der Untertitel lautet „Der Kampf um die Krone“. Es gibt das Grundspiel und die Fähigkeiten aus allen zehn Packs.

- 4 bis 8 Spieler, jeder für sich, Rangfolge wie bei Präsident: 3, 4, …, K, A, 2, Joker.
- Zehn Packs zu je 55 Karten (`kroneDeck`), vor der Partie wählt man, welche mitspielen. Alle Karten werden reihum verteilt, übrige bekommen die Ersten links vom Geber.
- Startkarte ist die Pik-Dame aus Pack 2: Wer sie hat, legt sie ab und spielt an. Ist Pack 2 nicht dabei, würfeln alle mit einem W20, der höchste Wurf beginnt, bei Gleichstand würfeln die Besten noch einmal. Das gilt in jeder Runde.
- Im Stich ist jeder genau einmal dran: gleich viele Karten einer höheren Höhe oder passen. Joker beenden den Stich nicht vorzeitig. Wer gewinnt, spielt neu an; ist er schon fertig, dann sein linker Nachbar.
- Ränge und Punkte: König 4, Prinz 2, Bürger 1, Hofnarr und Verstoßener 0. Eine Partie dauert 3 bis 5 Runden.
- Tribut ab der zweiten Runde: Der Verstoßene gibt dem König seine 2 höchsten Karten, der Hofnarr dem Prinzen seine höchste. Stehen gleich hohe Karten zur Wahl, entscheidet, wer sie abgibt, ebenso bei allen Forderkarten.
- Almosen danach: Der König gibt dem Verstoßenen alle seine Karten einer Höhe seiner Wahl, dann ebenso der Prinz dem Hofnarren.

### Fähigkeiten

Namen und Texte der Figuren stehen in `KroneAbility`, hier das Zusammenspiel:

- Jede Fähigkeit wirkt nur einmal je Runde (`KroneRound.spent`). Zöllner, Fischhändlerin, Totenbeschwörer, Hehler, Grabräuber und Magnetstein erneuern die Karten, die sie bringen, außer wo `KroneAbility.once` das ausschließt. Wiedergänger und Doppelgänger erneuern sich selbst, der Totenbeschwörer geht zweimal.
- Dieselben Karten können Verschiedenes bedeuten (Buben, Gauklerin, Riese, Gestaltwandler, Doppelgänger, Totenbeschwörer). `KroneSituation.readings` liefert alle erlaubten Bedeutungen, ein Zug nennt immer Höhe, Anzahl, Gestalt und geborgte Fähigkeit.
- Braucht eine Fähigkeit eine Entscheidung, stellt die Runde eine `KroneQuestion`. Was danach noch kommt, wartet in `KroneRound._steps`; die Wirkungen selbst stehen in `round_abilities.dart`.
- Auf jeden Stich folgt eine Zwischenrunde. Eine Sperre von n Runden trifft n Stiche und n Zwischenrunden, ab dem nächsten Mal, wo der Spieler dran wäre. Mehrere Sperren zählen nicht zusammen.
- Die Jägerin sperrt in der Runde nach dem Überspringen. Wer in einem Stich weder gelegt noch gepasst hat und nicht gesperrt ist, darf sie auch außer der Reihe legen, allein oder mit anderen Karten (`KroneRound.mayJumpIn`). Erst muss aber jemand den Stich begonnen haben: Der Startspieler lässt sich nicht überspringen. Wer vor ihm dran gewesen wäre, ist dann übersprungen, weitere Spieler nicht. Damit ein Mensch dazu kommt, wartet die KI dann etwas länger (`kroneJumpTime`).
- Beim Poltergeist kann man auch sich selbst als Ersten bestimmen.
- Der Drache sticht Joker, aber nicht die Wächterin. Gesperrt darf man ihn nur legen, wenn die sperrende Karte im selben Stich gelegt wurde (`KroneSituation.barred`); eine Sperre aus einem früheren Stich, von einer schon liegenden Karte oder von einem Ort hält er nicht auf. Er beendet, was die anderen zuvor in diesem Stich bewirkt haben; Wirkungen aus früheren Stichen laufen weiter. Das gilt schon für die Karten, die man mit ihm legt (`KroneSituation.freed`): Eine Karte, die der Richter in diesem Stich verboten hat, darf mit ihm mit, und auch er selbst geht in diesem Stich noch. Ohne Fähigkeit hilft er nicht, und ein Verbot aus einem früheren Stich gilt weiter.
- Zuerst nimmt die Diebin Karten zurück, dann der Wiedergänger. Wer keine Karten mehr hat, bekommt keine mehr.
- Fordern (Zöllner, Totenbeschwörer) darf nur, wer in der Zwischenrunde als Erster dran ist. Hat der Totenbeschwörer nach Tribut und Almosen einmal den Besitzer gewechselt, kann niemand mehr mit ihm fordern, als 2 geht er weiterhin.
- Wer die Schmugglerin hat, gibt statt einer geforderten Karte eine beliebige andere, aber keine negative.
- Rein negative Karten (Klabautermann, Zauberlehrling) gehen weder als Tribut oder Almosen noch als Geschenk weg. Den Klabautermann kann auch niemand fordern oder ziehen. Er und der Unglücksring liegen offen, zählen aber zur Hand.
- Erhöhungen zählen nicht zusammen, die stärkste gilt; ebenso beim Erniedrigen. Beides wird miteinander verrechnet und endet bei 3 und Joker.
- Die Galionsfigur wehrt die erste Wirkung ganz ab, danach schützt sie so lange, wie der Würfel zeigt. Dauerhaftes läuft darunter weiter und trifft erst, wenn der Schutz vorbei ist.
- Die Schwarzmagierin verdoppelt nur Fähigkeiten mit `KroneAbility.doubles`, bei Dauer und Stärke nur die Dauer. Bringt das Verdoppeln nichts, bleibt sie liegen und wartet auf die nächste Fähigkeit (`_drain`). Bei geborgten Fähigkeiten zählt die geborgte. Der Zöllner bringt dann die zwei höchsten Karten, der Totenbeschwörer fordert zwei, die Krake zieht vier von jedem, der Mahlstrom nimmt sechs von jedem, und die Sirene spielt zwei Stiche lang.
- Wer seine letzte Karte legt und noch gesperrt ist, bekommt seinen Platz erst, wenn die Sperre vorbei ist.
- Die Reihenfolge nach dem Mahlstrom gilt bis zum Ende der Runde.
- Kann niemand anspielen, vergeht eine Runde ohne Stich.
- Ohne eigene Fähigkeiten (Bannkreis, Nebenrunde, Falschmünzer) wirken nur noch rein negative Karten, mit dem Verräter auf der Hand alle, die auch negativ sind. Das gilt schon beim Ausspielen.
- Karten, die liegen bleiben (`Laid`), lassen sich so oft nutzen, wie `KroneAbility.uses` sagt. Zauberspiegel und Kraftgürtel stecken in den Bedeutungen eines Zugs: Es zählt immer die, die am wenigsten davon verbraucht. Verdoppelt wird keine davon.
- Solange jemand den Runenschild hat, kündigt `KroneAnnounced` jede Fähigkeit an, sobald ihr Ziel feststeht, und die Runde fragt nur ihn. Alle anderen sehen in dieser Zeit `toMove == null`, damit niemand merkt, wer ihn hat. Was schon beim Legen zählt, kann er nicht verhindern. Gegen eigene Karten hilft er nur, wenn sie negativ sind.
- Der Drahtzieher bestimmt nur bei Fähigkeiten, bei denen es etwas zu entscheiden gibt, bei jedem Mitspieler einmal, bei der ersten oder der zweiten.
- Falschmünzer: Karten der Farbe dürfen mitgelegt werden, zählen aber nicht. Mindestens eine Karte muss zählen.
- Bannsiegel verbietet die aufgedruckte Höhe. Rein negative Karten treffen weder Bannsiegel noch Falschmünzer.
- Goldzepter erhöht eine Karte, auch die eines anderen, bis zum nächsten Austeilen und auch, wenn sie den Besitzer wechselt.
- Magnetstein: Gezeigt werden auch verbrauchte Karten, wenn sie sich erneuern lassen.
- Weltenschlüssel: Wer ihn hat, entscheidet zu Beginn der Runde. Die Nebenrunde kommt nach dem eigentlichen Stich und vor der Zwischenrunde, es vergeht dabei keine Zeit. Danach zählt weiter, wer den eigentlichen Stich gewonnen hat. Ist der Besitzer bis dahin gesperrt oder fertig, entfällt sie.
- Unglücksring: n Runden Zeit, n Runden Sperre, dann ein neuer Wurf. Er lässt sich fordern und beginnt beim neuen Besitzer von vorn.
- Nach dem Hütchenspieler trägt eine Karte überall Namen und Zeichen der Figur, deren Fähigkeit sie jetzt hat (`KroneController.nameOfCard`).
- Zauberfessel: Nach den gewürfelten Runden muss die Karte weg, sobald sie sich legen lässt.
- Kriegsbanner und Berserkeraxt: Der Nachteil dauert halb so lange wie der Vorteil, abgerundet.
- Orte (`KroneAbility.isPlace`) kommen am Ende des Stichs vor den Spieler, der erste offen, weitere verdeckt (`KroneRound.closed`). Ein Wechsel je Zwischenrunde: Bei gleicher Höhe wird der alte verdeckt, sonst ist er weg. Ist der aktive Ort weg, sucht man sich in der nächsten Zwischenrunde einen neuen aus. Diebin, Hehler und Wiedergänger können sie nicht aus dem Stich nehmen, Drache und Wellenbrecher haben keinen Zugriff darauf. Nutzen darf man sie auch, wenn man gesperrt ist oder keine Fähigkeiten hat, nur nicht nach dem eigenen Basilisken und in der Nebenrunde eines anderen.
- Der Runenschild verhindert nicht, dass ein Ort liegen bleibt, sondern ein einziges Mal, was er bewirkt (`_use`). Geht ein Zug nur dank Turnierplatz, Feenhain oder Kaserne, bleiben die Karten auf der Hand, und der Ort wirkt in diesem Stich nicht mehr. Die Stadtmauer fällt für den Stich. Aus der Schatzkammer herausnehmen kann man immer.
- Kloster, Wirtshaus und Verlies wirken zum ersten Mal zu Beginn der nächsten Runde, danach jede zweite.
- Stadtmauer geht vor Turnierplatz. Joker stechen weiter alles unter ihnen.
- Der Baumeister baut den Ort aus, neben dem er liegt (`Laid.factor`), je Ort nur einmal: Turnierplatz auch eins niedriger, Feenhain zwei Karten weniger, Kaserne bis zu vier mehr, Stadtmauer drei höher, Schatzkammer vier Karten. Kloster, Wirtshaus und Verlies wirken so stark wie sonst, aber jede Runde. Die Poststation gibt zwei Karten je Stich. Er zieht mit ihm um und geht mit ihm weg.
- In die Schatzkammer dürfen je Zwischenrunde so viele Karten, wie Platz haben. Sie zählen zur Hand und lassen sich direkt ausspielen. Ist sie nicht mehr aktiv, kommen sie auf die Hand zurück.
- Die Poststation wirkt ab dem Stich, nachdem sie gelegt wurde, und fragt nach allen anderen Fähigkeiten.
- „Schon ausgespielt“ bei Köchin, Poststation und Wirtshaus gilt für die laufende Runde, egal bei wem. Die Eilbotin zählt erst, wenn sie genutzt wurde.
- Die Eilbotin halbiert alles mit einer Dauer, auch Verbote, Schutz und Unglücksring, aber nicht den Basilisken. Angeboten wird sie auch, wenn gerade nichts läuft.
- Intrigant und Goldzepter wirken bis zum nächsten Austeilen, von jedem zählt das Stärkste, beides wird verrechnet.
- Der Gelehrte (`KroneSituation.learned`) lernt keine Orte, nichts rein Negatives, nichts, was nur Buben stärkt, und nicht Wiedergänger und Basilisk. Was liegen bleibt, lernt er auch; hat er mehreres davon, liegt er mit allem zugleich da. Mit der Bandenchefin erhöhen ihn und die Karten, die mit ihm gelegt werden, je zwei Karten um eins. Mehrere Fähigkeiten nutzt man nacheinander.
- Die Schwarzmagierin verdoppelt aus Pack 6 die Köchin nach dem Wirtshaus (zwei Karten je Mitspieler), den Intriganten (zwei Karten, zwei Würfe), den Gelehrten (vier Fähigkeiten, zwei davon auch genutzt) und beim Baumeister das Abreißen (zwei Orte).
- Basilisk: Im laufenden Stich sticht ihn niemand mehr, auch nicht der Drache. Alle anderen setzen die nächsten zwei Runden aus, und im laufenden Stich und diesen zwei Runden wirkt keine ihrer Fähigkeiten. Nichts wehrt ihn ab, verkürzt ihn oder bringt ihn zurück, und als Tribut geht er nicht weg.
- Piratenschatz: Er liegt offen, zählt aber zur Hand und lässt sich ausspielen. Eins höher und eine mehr gelten neben anderen Erhöhungen nur, wenn sie stärker sind. Er geht zu Beginn eines Stichs weiter, zwei Runden nachdem ihn jemand bekommen hat, mit der Ankerwache drei. Mehrere Piraten, die man zusammen legt, haben ihn gemeinsam gestohlen und bleiben alle liegen.
- Die Kapitänin stiehlt den Schatz wie ein Pirat. Danach kommt ein Pirat mit, der offen vor einem Mitspieler liegt, egal bei wem. Gibt es mehrere, sucht man einen aus. Gegen den Ausguck hilft weder sie noch ein anderer Pirat.
- Die Schiffsratte kommt immer zurück, wenn sie noch wirkt, auch als letzte Karte (`_swimmers`). So lange ist man nicht fertig.
- Schaluppe: Kommt ein dritter Ort dazu, sucht man aus, welcher weicht (`KroneAsk.cards` mit `cause`).
- Navigatorin: Sie ändert jede Karte mit einer Dauer, auch die Zeit von Unglücksring und Piratenschatz, aber nicht den Basilisken.
- Kaperbrief: Er wird bei der ersten Fähigkeit verbraucht, die jemand verhindern oder abwehren könnte, nicht bei Orten und Karten, die nur liegen bleiben.
- Meuterer: Er wartet auf eine Karte, bei der es etwas zu entscheiden gibt. Sirene und Drahtzieher kann er nicht lenken.
- Seebär: Solange er daliegt, fragt die App in jedem Stich einmal, zu Beginn des eigenen Zuges, bevor man legt, auch wenn man gesperrt oder übersprungen ist (`_offerDog`). Bis zum nächsten Stich gilt dann nichts von den anderen, was läuft oder daliegt: Sperren, Erhöhungen, Fallen, Stadtmauer, Schwarzer Fleck. Schutzkarten der anderen (Galionsfigur, Bannkreis, Ausguck, Wächterin) gelten weiter. Fähigkeiten, die einmal wirken, treffen einen trotzdem, zum Beispiel der Zöllner.
- Querschläger und Bergecho treffen nur Fähigkeiten aus `_turnable`. Wer dabei handelt, ist der, der sie abwendet; er wählt also zum Beispiel aus, welche Karte jemand hergibt. Der Querschläger fragt jeden Mitspieler einmal, bei seiner nächsten schädlichen Fähigkeit.
- Schwarzer Fleck: Die Sperre gilt für den Stich nach dem gewonnenen, dafür spielt an, wer ihn gelegt hat.
- Ereignisse (`KroneUse.event`) werden abgelegt, nicht ausgespielt. Wer gesperrt ist, kann sie nicht nutzen.
- Goldader zählt alle Spieler, die in dem Stich vor dem Gewinner gelegt haben. Wer niemanden gestochen hat, wird nicht gefragt.
- Stolleneinsturz gilt für jede Fähigkeit, durch die ein anderer Karten ablegt, aber nicht für das Ablegen der Karte, die gerade genutzt wird.
- Förderkorb: Er macht alles rückgängig, was die Karten dieser Runde bewirkt haben, auch Karten, die dadurch den Besitzer gewechselt haben, und die ausgelegten Orte. Wer schon fertig ist, bleibt es.
- Grubenrettung: Gefragt wird einmal, zu Beginn des ersten Stichs nach der Sperre.
- Leiterschacht: Die Karte daneben zählt mit, hat aber selbst eine andere Höhe. Ausgebaut dürfen es zwei sein.
- Dickschädel geht beim ersten eigenen Zug nach dem Austeilen oder mit den letzten Karten, beides auch zusammen mit anderen.
- Heilquelle: Mindestens eine Runde bleibt übrig, und gegen den Basilisken hilft sie nicht. Ausgebaut sind es zwei Runden.
- Zwergenstatuen lassen sich von jedem mit einer anderen Statue verhindern (`_counterStatue`). Wer eine hat, verrät die App nicht. Silberzwerg und Eisenzwerg kann nur ein anderer Zwerg verhindern.
- Bleizwerg: Er wirkt bis zum nächsten Austeilen, auch wenn Karten den Besitzer wechseln, zählt der Spieler. Joker bleiben Joker. Ist fertig, wer ihn gelegt hat, ist es vorbei.
- Goldzwerg: Gefragt wird nach jeder Fähigkeit aus `_repeats`, sobald sie gewirkt hat.
- Grubenherr: Er borgt sich, was vor den anderen liegt, ihre Fallen und was sie höher macht oder schützt. Orte, Gelehrter und Schwarzer Fleck bleiben. Nimmt er die Schaluppe, sucht der andere aus, welcher Ort verdeckt weiterliegt. Bekommt der sie zurück, gilt für den Grubenherrn dasselbe. Was andere ihm antun, ruht so lange.
- Nachbeben: Ein Zug mehr je Stich, nur mit dem Nachbeben und weiteren Jokern, auch wenn man den Stich schon gewonnen hätte.
- Riesenpirat: Sobald jemand den Riesen allein gegen mehrere Karten legt, ist er nur noch ein Joker.
- Doppelklinge: Zahlen, Ass und 2 treffen in allen Packs. Danach nennt zuerst, wer am meisten verloren hat.
- Maskierter: Er bildet auch mit Skeletten und Halunken Paare. Doppelt zählt höchstens einer.
- Fahnenträger: Er zählt selbst mit. Je zwei Buben seiner Farbe bringen eins Höhe und bis zu eins Anzahl.
- Mitternacht (`_halt`): Zwei Runden lang vergeht keine Zeit. Was läuft, dauert so viel länger, was neu beginnt, zählt erst danach. Eilbotin, Navigatorin, Mondtempel und Heilquelle ändern so lange nichts.
- Sphinx: Gewürfelt wird zu Beginn der Runde, nie zweimal hintereinander dasselbe. Bei 4 sucht man selbst aus.
- Geheimbund (`Crowd`): Er bleibt an der Karte, auch wenn sie den Besitzer wechselt, und wird mit jedem Ausspielen um eins schwächer.
- Geheimgang (`Loan`): Von jedem Mitspieler ein Ort. Was in einer fremden Schatzkammer lag, geht auf die Hand zurück. Danach ist alles wie vorher.
- Geheimrat: Er wird vor jedem Stich nach der Reihenfolge gefragt und bei jedem Zug eines Mitspielers, ob der die Karten zurücknehmen soll. Dann ist der Zug vorbei, die Fähigkeiten bleiben frisch, und der Geheimrat ist verbraucht. Gegen den Basilisken geht das nicht.
- Phantom (`_haunt`): Es geht an den Spieler davor, wenn es gelegt wurde oder die Zeit um ist. Wer es bekommt, darf es gleich weitergeben; wollte es niemand, ist es aus dem Spiel.
- Siebter Sinn: Höchstens so hoch wie eine 2. Wie Zauberspiegel und Kraftgürtel steckt er in den Bedeutungen eines Zugs (`KronePlay.sense`).
- Namenloser (`_masks`): Alle Fähigkeiten von Jokern sind im Topf, außer seiner eigenen. Auf der Hand ist er unantastbar, auf dem Tisch nicht. Gewürfelt wird um ihn, sobald er nicht mehr liegt. Was er kann, sieht nur, wer ihn hat, und alle, solange er liegt.
- Sammlerin: Sie zählt nur Stiche, die man gewinnt, während man sie auf der Hand hat. Wechselt sie den Besitzer, beginnt sie von vorn.
- Rebellin: Sie beendet alles Schädliche, was auf einen wirkt, und lässt sich weder verbieten noch stumm machen. Wer gesperrt ist, kann sie nicht legen.
- Seherin (`Prophecy`): Sie nennt eine Karte, die man selbst nicht hat. Der andere nutzt sie noch, am Ende des Stichs bekommt man sie erneuert.
- Mondtempel und Sonnentempel: „Beide gespielt“ gilt für die laufende Runde, „beide aktiv“ egal bei wem, „beide deine“ nur für den eigenen Platz. Jede Zeit lässt sich mit dem Mondtempel einmal ändern, sind beide aktiv, zweimal.
- Eroberer: Er übernimmt, was die gestochenen Karten gerade bewirkt haben, aber nicht Wächterin, Drache, Irrlicht, Basilisk, Rebellin, Sammlerin und rein Negatives.
- Tyrann: Viermal, und wer aufgefordert wird, sucht die Karte mit Fähigkeit selbst aus.
- Duellant: Am Ende des Stichs, nur für den, der schon gelegt hat, auch über die eigenen Karten. Er geht direkt aus der Hand; wer ihn vorher ausspielt, behält ihn dafür vor sich.
- Erzmagier: Er zaubert ab der nächsten Runde und ahmt nur nach, was schon ausgespielt wurde (`_isCastable`), jedes einmal.
- Minotaurus: Nicht den, der anspielt, jeden höchstens zweimal, und wer mehrere sperrt, muss noch jemanden übrig lassen.
- Hydra: Orte wirken weiter. Nach zwei Karten, deren Fähigkeit wegen ihr nicht gewirkt hat, ist ein Spieler frei.
