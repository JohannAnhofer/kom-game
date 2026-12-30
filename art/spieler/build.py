"""Baut die Figuren für die Spieler als Bilder für die App.

    pip install pillow playwright
    playwright install chromium   # oder CHROMIUM=Pfad setzen
    python3 art/spieler/build.py [Ordner für die großen Vorlagen]

Die Namen stehen auch in `playerFaces` (packages/card_core), ein Test der App
vergleicht beides.
"""
import io, os, sys
from pathlib import Path
from PIL import Image
from playwright.sync_api import sync_playwright
from figuren import F

APP = Path(__file__).resolve().parents[2] / 'apps/kom_app/assets/players'
PIXELS = 256

masters = Path(sys.argv[1]) if len(sys.argv) > 1 else None
APP.mkdir(exist_ok=True)

with sync_playwright() as p:
    browser = p.chromium.launch(executable_path=os.environ.get('CHROMIUM'))
    page = browser.new_page(viewport={'width': 1000, 'height': 1000})
    for name, body in F.items():
        svg = f'<svg xmlns="http://www.w3.org/2000/svg" width="1000" height="1000" viewBox="0 0 400 400">{body}</svg>'
        page.set_content('<style>*{margin:0}svg{display:block}</style>' + svg)
        png = page.screenshot()
        if masters:
            (masters / f'{name}.svg').write_text(svg)
            (masters / f'{name}.png').write_bytes(png)
        image = Image.open(io.BytesIO(png)).convert('RGB')
        image.resize((PIXELS, PIXELS), Image.LANCZOS).save(APP / f'{name}.webp', quality=88, method=6)
    browser.close()
