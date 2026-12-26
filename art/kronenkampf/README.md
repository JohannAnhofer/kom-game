# Figuren von Kronenkampf

Die Bilder auf den Fähigkeitskarten und die kleinen Zeichen am linken Kartenrand sind selbst gezeichnet, als SVG aus Python heraus.

| Datei | Inhalt |
| --- | --- |
| `style.py` | Gemeinsame Teile: Farben, Hintergrund, Mond, Umhang, Hände, Krone |
| `pack3.py` | Die Figuren aus Pack 3 |
| `signs.py` | Die einfarbigen Zeichen im 24er-Raster |
| `build.py` | Schreibt `assets/figures/*.webp` und `fonts/KroneZeichen.ttf` in die App |

Eine neue Figur braucht ein Bild im Pack, ein Zeichen in `signs.py` und in `krone_figures.dart` einen Eintrag in `_signs`.
