#!/usr/bin/env python3
"""Pack the Google Play developer kit (Eddie G) into two zips in builds/developer-profile/files/:
the kit (icon, header, texts, the .aab: small enough to email) and the extras.
Needs: tools/dev-icons*.mjs + tools/dev-header.mjs outputs and the 1.3.0 Android build."""
import os, zipfile
from PIL import Image, ImageDraw

base = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..'))
dp, app = f'{base}/store-launch/developer-profile', f'{base}/builds/android/files'
outdir = f'{base}/builds/developer-profile/files'
os.makedirs(outdir, exist_ok=True)

# Icon preview: square, Play's circle, and small sizes.
im = Image.open(f'{dp}/final/developer-icon-512.png').convert('RGBA')
pv = Image.new('RGB', (1200, 560), (245, 245, 247))
pv.paste(im, (24, 24), im)
m = Image.new('L', (512, 512), 0)
ImageDraw.Draw(m).ellipse((0, 0, 511, 511), fill=255)
pv.paste(im, (560, 24), m)
y = 24
for sz in (96, 64, 48, 32):
    pv.paste(im.resize((sz, sz), Image.LANCZOS), (1096 + (96 - sz) // 2, y), m.resize((sz, sz), Image.LANCZOS))
    y += sz + 28
pv.save(f'{dp}/final/icon-preview.png', optimize=True)

KIT = 'Eddie-G-Play-Developer-Kit'
MAIN = [
    ('README.txt', f'{dp}/README.txt'),
    ('1-developer-icon-512x512.png', f'{dp}/final/developer-icon-512.png'),
    ('2-header-image-4096x2304.jpg', f'{dp}/final/developer-header-4096x2304.jpg'),
    ('3-promotional-text.txt', f'{dp}/promotional-text.txt'),
    ('4-website.txt', f'{dp}/website.txt'),
    ('5-app-for-google-play/AlienSudoku-1.3.0-play.aab', f'{app}/AlienSudoku-1.3.0-play.aab'),
]
EXTRAS = [
    ('header-image-4096x2304.png', f'{dp}/final/developer-header-4096x2304.png'),
    ('icon-preview.png', f'{dp}/final/icon-preview.png'),
    ('AlienSudoku-1.3.0.apk', f'{app}/AlienSudoku-1.3.0.apk'),
    ('icon-round1-choices.jpg', f'{dp}/icons-round1/sheet.jpg'),
    ('icon-round2-choices.jpg', f'{dp}/icons-round2/sheet.jpg'),
]

# Google's specs, checked before packing.
ic, hd = Image.open(MAIN[1][1]), Image.open(MAIN[2][1])
assert ic.size == (512, 512) and ic.mode == 'RGBA', (ic.size, ic.mode)
assert hd.size == (4096, 2304) and hd.mode == 'RGB', (hd.size, hd.mode)
promo = open(f'{dp}/promotional-text.txt').read().split('\n')[3]
assert len(promo) <= 140, len(promo)

def pack(name, items):
    path = f'{outdir}/{name}.zip'
    with zipfile.ZipFile(path, 'w', zipfile.ZIP_DEFLATED, compresslevel=9) as z:
        for arc, src in items:
            ct = zipfile.ZIP_STORED if src.endswith(('.png', '.jpg', '.aab', '.apk')) else zipfile.ZIP_DEFLATED
            z.write(src, f'{name}/{arc}', compress_type=ct)
    with zipfile.ZipFile(path) as z:
        assert z.testzip() is None
    print(f'{path}  {os.path.getsize(path) / 1e6:.1f} MB  {len(items)} files')

pack(KIT, MAIN)
pack(KIT + '-Extras', EXTRAS)
print('promo:', len(promo), 'chars')
