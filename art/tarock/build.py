"""Baut die Bilder für das Tarockblatt.

    pip install pillow fonttools playwright
    playwright install chromium   # oder CHROMIUM=Pfad setzen
    python3 art/tarock/build.py [Ordner für die großen Vorlagen] [Namen ...]

Die Namen sind die Dateinamen in der App: `t1` bis `t22` für die Tarock und zum
Beispiel `hearts7` für die Herz-Dame (Farbe und Stärke wie in `TarockCard`).
"""
import io, os, sys
from pathlib import Path
ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / 'art/kronenkampf'))
from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.ttLib import TTFont
from PIL import Image, ImageDraw
from playwright.sync_api import sync_playwright
import figuren, szenen
from style import GOLD, defs

APP = ROOT / 'apps/kom_app'
# So groß ist das Feld auf der Karte, gemessen in Kartenbreiten (playing_card.dart).
WIDTH, HEIGHT, RADIUS = 0.55, 0.9025, 0.05
PIXELS = 400
GREEN, GREEN2 = '#1B6B52', '#124A3A'

font = TTFont(APP / 'fonts/Rokkitt-800.ttf')
glyphs, cmap = font.getGlyphSet(), font.getBestCmap()


def numeral(n):
    """Römische Zahl wie `TarockCard.numeral`: IIII, aber XIV und XIX."""
    if n == 4: return 'IIII'
    out = ''
    for value, sign in ((10, 'X'), (9, 'IX'), (5, 'V'), (4, 'IV'), (1, 'I')):
        while n >= value:
            out += sign
            n -= value
    return out


def plate(text, size=225, y=1408):
    """Grünes Schild mit der Zahl am unteren Rand."""
    scale, x, body = size / font['head'].unitsPerEm, 0, ''
    for ch in text:
        pen = SVGPathPen(glyphs)
        glyph = glyphs[cmap[ord(ch)]]
        glyph.draw(pen)
        body += f'<path transform="translate({x} 0)" d="{pen.getCommands()}"/>'
        x += glyph.width
    height = font['OS/2'].sCapHeight * scale
    w = max(x * scale + 120, 260)
    return (f'<rect x="{500-w/2:.0f}" y="{y-106}" width="{w:.0f}" height="212" rx="38" fill="{GREEN}" stroke="{GOLD}" stroke-width="14"/>'
            f'<g fill="#FDFCF7" transform="translate({500-x*scale/2:.1f} {y+height/2:.1f}) scale({scale} {-scale})">{body}</g>')


def scene(n):
    body = szenen.T[n] + (plate(numeral(n)) if n < 22 else '')
    return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1000 1600" width="1000" height="1600">{defs("jack")}{body}</svg>'


pictures = {**{f't{n}': scene(n) for n in szenen.T}, **figuren.pictures()}
masters = Path(sys.argv[1]) if len(sys.argv) > 1 else None
names = sys.argv[2:] or list(pictures)
(APP / 'assets/tarock').mkdir(exist_ok=True)

with sync_playwright() as p:
    browser = p.chromium.launch(executable_path=os.environ.get('CHROMIUM'))
    page = browser.new_page(viewport={'width': 1000, 'height': 1600})
    for name in names:
        svg = pictures[name]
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
        image.save(APP / f'assets/tarock/{name}.webp', quality=86, method=6)
    browser.close()
