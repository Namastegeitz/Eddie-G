#!/usr/bin/env python3
"""Make the numbered contact sheet for a round of developer icons, and make sure every
icon is a 32-bit (RGBA) PNG, which is what Google Play asks for.

python3 tools/dev-icons-sheet.py <dir> "<title>" [cols]"""
import json, sys
from PIL import Image, ImageDraw, ImageFont

folder, title = sys.argv[1], sys.argv[2]
cols = int(sys.argv[3]) if len(sys.argv) > 3 else 5
names = json.load(open(f'{folder}/names.json'))
for n in names:  # Chromium writes opaque shots as RGB; Google wants 32-bit
    f = f"{folder}/{n['n']:02d}.png"
    Image.open(f).convert('RGBA').save(f, optimize=True)

T, PAD, LAB, TOP = 300, 28, 56, 90
rows = -(-len(names) // cols)
W = cols * T + (cols + 1) * PAD
H = rows * (T + LAB) + (rows + 1) * PAD + TOP
sheet = Image.new('RGB', (W, H), (14, 8, 30))
d = ImageDraw.Draw(sheet)
def font(bold, size):
    try:
        return ImageFont.truetype(f"/usr/share/fonts/truetype/dejavu/DejaVuSans{'-Bold' if bold else ''}.ttf", size)
    except OSError:
        return ImageFont.load_default()
fb, fs, ft = font(True, 30), font(False, 20), font(True, 40 if W > 1400 else 32)
d.text((W // 2, 50), title, font=ft, fill=(230, 240, 255), anchor='mm')
mask = Image.new('L', (T, T), 0)
ImageDraw.Draw(mask).ellipse((0, 0, T - 1, T - 1), fill=255)
for i, n in enumerate(names):
    c, r = i % cols, i // cols
    x, y = PAD + c * (T + PAD), TOP + PAD + r * (T + LAB + PAD)
    im = Image.open(f"{folder}/{n['n']:02d}.png").convert('RGBA').resize((T, T), Image.LANCZOS)
    sheet.paste(im, (x, y), mask)  # shown in a circle, the way Google Play crops it
    d.ellipse((x - 2, y - 2, x + T + 1, y + T + 1), outline=(90, 70, 140), width=2)
    d.text((x + T // 2, y + T + 16), str(n['n']), font=fb, fill=(57, 255, 156), anchor='mm')
    d.text((x + T // 2, y + T + 44), n['name'], font=fs, fill=(200, 205, 230), anchor='mm')
sheet.save(f'{folder}/sheet.jpg', quality=90)
print(f'{folder}/sheet.jpg', sheet.size)
