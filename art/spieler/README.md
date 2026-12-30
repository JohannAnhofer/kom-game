# Figuren für die Spieler

Die KI bekommt an jedem Tisch zufällig welche davon, Menschen können sich eine aussuchen. Selbst gezeichnet, als SVG aus Python heraus.

| Datei | Inhalt |
| --- | --- |
| `figuren.py` | Alle Figuren, Feld 400 x 400, gezeigt wird der Kreis |
| `build.py` | Schreibt `assets/players/*.webp` in die App |

Eine neue Figur braucht außerdem ihren Namen in `playerFaces` (`packages/card_core`) und den deutschen in `picture_screen.dart`.
