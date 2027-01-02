"""Probiert die fertige APK im Android-Emulator aus.

Installiert sie, beginnt eine Partie gegen die KI, eröffnet einen Tisch im WLAN
und ruft dessen Seite für Mitspieler ohne App ab. Der Emulator spricht Englisch.

    python3 tool/android_smoke.py <apk> <Ordner für Bilder>
"""

import gzip
import re
import subprocess
import sys
import time
import urllib.request
import xml.etree.ElementTree as ET
from pathlib import Path

APP = 'at.anhofer.kom_app'
NAME = 'Cards of Magic'
PORT = 47155

# Steht für das Eingabefeld, seine Beschriftung nennt Android je nach Version
# an einer anderen Stelle.
FIELD = '<Eingabefeld>'


def adb(*args, check=True, binary=False):
    result = subprocess.run(['adb', *args], capture_output=True, timeout=180)
    if check and result.returncode != 0:
        sys.exit(f'adb {args} schlug fehl: {result.stdout!r} {result.stderr!r}')
    return result.stdout if binary else result.stdout.decode(errors='replace')


def picture(name):
    (pictures / f'{name}.png').write_bytes(
        adb('exec-out', 'screencap', '-p', binary=True))


def describe():
    return [label.replace('\n', ' / ') for label, _, _ in nodes()]


def nodes():
    """Was die App gerade an Texten zeigt, je mit der Mitte des Felds."""
    adb('shell', 'rm', '-f', '/sdcard/ui.xml')
    adb('shell', 'uiautomator', 'dump', '/sdcard/ui.xml', check=False)
    dump = adb('exec-out', 'cat', '/sdcard/ui.xml', check=False)
    try:
        root = ET.fromstring(dump)
    except ET.ParseError:
        return []
    found = []
    for node in root.iter('node'):
        label = node.get('content-desc') or node.get('text') or ''
        if node.get('class') == 'android.widget.EditText':
            label = FIELD
        left, top, right, bottom = map(int, re.findall(r'-?\d+', node.get('bounds')))
        if label and right > left and bottom > top:
            found.append((label, (left + right) // 2, (top + bottom) // 2))
    return found


def fail(reason):
    picture('fehler')
    print(adb('logcat', '-d', '-t', '400'))
    sys.exit(reason)


def close_foreign_dialog(seen):
    """Schließt die Meldung, dass eine andere App als unsere nicht reagiert.

    Hing der Startbildschirm schon, bevor hide_error_dialogs gesetzt war, steht
    sie trotzdem da. Hängt unsere App, bleibt die Meldung stehen und find()
    schlägt fehl.
    """
    hangs = [text for text, _, _ in seen if text.endswith("isn't responding")]
    if not hangs or hangs[0].startswith(NAME):
        return False
    for text, x, y in seen:
        if text == 'Close app':
            print('Meldung geschlossen:', hangs[0])
            adb('shell', 'input', 'tap', str(x), str(y))
            time.sleep(2)
            return True
    return False


def find(label, tries=15, scroll=False):
    seen = []
    for attempt in range(tries):
        seen = nodes()
        for text, x, y in seen:
            if text.split('\n')[0] == label:
                return x, y
        if close_foreign_dialog(seen):
            continue
        if scroll and attempt % 3 == 2:
            adb('shell', 'input', 'swipe', '500', '1400', '500', '700', '400')
        time.sleep(2)
    fail(f'„{label}“ ist nicht zu sehen, sondern: {[text for text, _, _ in seen]}')


def tap(label, **options):
    x, y = find(label, **options)
    adb('shell', 'input', 'tap', str(x), str(y))
    time.sleep(3)


def check_alive():
    pid = adb('shell', 'pidof', APP, check=False).strip()
    if not pid:
        fail('Die App läuft nicht mehr')
    if f'ANR in {APP}' in adb('logcat', '-d'):
        fail('Die App hat nicht mehr reagiert')
    for line in adb('logcat', '-d', f'--pid={pid}').splitlines():
        if any(sign in line for sign in ('FATAL', 'Fatal signal', 'Unhandled Exception')):
            fail(f'Fehler im Protokoll: {line}')


apk, pictures = sys.argv[1], Path(sys.argv[2])
pictures.mkdir(parents=True, exist_ok=True)

# Kurz nach dem Start hängt auf langsamen Rechnern gern der Startbildschirm des
# Emulators. Dessen Meldung läge sonst über der App; hängt die App selbst, steht
# das im Protokoll (check_alive).
adb('shell', 'settings', 'put', 'global', 'hide_error_dialogs', '1')
adb('logcat', '-c', check=False)
print(adb('install', apk))
print(adb('shell', 'am', 'start', '-W', '-n', f'{APP}/.MainActivity'))

find('Play together on Wi-Fi', tries=30, scroll=True)
picture('1-start')
check_alive()

tap('Play together on Wi-Fi')
# Ohne Namen kommt man nicht an den Tisch.
tap(FIELD)
adb('shell', 'input', 'text', 'Test')
adb('shell', 'input', 'keyevent', 'KEYCODE_ENTER')
time.sleep(2)
picture('2-wlan')
tap('Open table', scroll=True)
find('Waiting for players', scroll=True)
picture('3-warteraum')
print('Warteraum:', describe())
check_alive()

adb('forward', f'tcp:{PORT}', f'tcp:{PORT}')
page = urllib.request.urlopen(f'http://127.0.0.1:{PORT}/', timeout=30).read()
if page[:2] == b'\x1f\x8b':
    page = gzip.decompress(page)
if NAME.encode() not in page:
    fail('Die Seite für Mitspieler ohne App fehlt')
print('Tisch im WLAN eröffnet, die Seite für Mitspieler kommt an.')

# Neu beginnen statt den Warteraum zu verlassen: prüft auch den zweiten Start.
adb('shell', 'am', 'force-stop', APP)
adb('shell', 'am', 'start', '-W', '-n', f'{APP}/.MainActivity')
tap('New game', tries=30, scroll=True)
time.sleep(12)
picture('4-partie')
check_alive()
table = describe()
print('Partie:', table)
if not table or 'New game' in table:
    fail('Die Partie hat nicht begonnen')
print('Partie gegen die KI läuft.')
