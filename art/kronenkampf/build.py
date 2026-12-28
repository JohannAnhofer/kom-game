"""Baut die Bilder und die Schrift der Randzeichen für die App.

    pip install pillow fonttools skia-pathops playwright
    playwright install chromium   # oder CHROMIUM=Pfad setzen
    python3 art/kronenkampf/build.py [Ordner für die großen Vorlagen]

Schlüssel in den Packs und in `signs.py` ist der Name in `KroneAbility`. Neue
Zeichen in `signs.py` immer hinten anfügen: Ihre Reihenfolge bestimmt die
Nummer in der Schrift, die in `krone_figures.dart` steht.
"""
import io, os, sys
from pathlib import Path
from PIL import Image, ImageDraw
from playwright.sync_api import sync_playwright
import pack1, pack2, pack3, pack4, pack5, pack6, pack7, pack8, pack9, pack10, signs
from style import wrap

APP = Path(__file__).resolve().parents[2] / 'apps/kom_app'
# So groß ist das Feld auf der Karte, gemessen in Kartenbreiten (playing_card.dart).
WIDTH, HEIGHT, RADIUS = 0.55, 0.9025, 0.05
PIXELS = 400

masters = Path(sys.argv[1]) if len(sys.argv) > 1 else None
figures = {**pack1.F, **pack2.F, **pack3.F, **pack4.F, **pack5.F, **pack6.F, **pack7.F, **pack8.F, **pack9.F, **pack10.F}
assert set(figures) == set(signs.G)

with sync_playwright() as p:
    browser = p.chromium.launch(executable_path=os.environ.get('CHROMIUM'))
    page = browser.new_page(viewport={'width': 1000, 'height': 1600})
    for name, figure in figures.items():
        svg = wrap(*figure)
        page.set_content('<style>*{margin:0}svg{display:block}</style>' + svg)
        png = page.screenshot()
        if masters:
            (masters / f'{name}.svg').write_text(svg)
            (masters / f'{name}.png').write_bytes(png)
        image = Image.open(io.BytesIO(png)).convert('RGB')
        # Seitlich beschneiden, bis das Bild genau ins Feld passt, und die
        # Ecken gleich abrunden: Die App muss dann nur noch kopieren.
        crop = (1000 - 1600 * WIDTH / HEIGHT) / 2
        size = (PIXELS, round(PIXELS * HEIGHT / WIDTH))
        image = image.resize(size, Image.LANCZOS, box=(crop, 0, 1000 - crop, 1600))
        mask = Image.new('L', (size[0] * 4, size[1] * 4), 0)
        ImageDraw.Draw(mask).rounded_rectangle(
            (0, 0, size[0] * 4 - 1, size[1] * 4 - 1), PIXELS * 4 * RADIUS / WIDTH, 255)
        image.putalpha(mask.resize(size, Image.LANCZOS))
        image.save(APP / f'assets/figures/{name}.webp', quality=86, method=6)
    browser.close()

signs.font(APP / 'fonts/KroneZeichen.ttf', list(signs.G))
