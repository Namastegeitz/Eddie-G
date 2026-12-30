#!/usr/bin/env python3
"""Labelled contact sheet from tools/look_sheet.tscn's frames.
  python3 tools/look_sheet.py /tmp/look_portrait out.jpg [thumb_height]"""
import sys, os
from PIL import Image, ImageDraw, ImageFont

src, out = sys.argv[1], sys.argv[2]
th = int(sys.argv[3]) if len(sys.argv) > 3 else 420
cols = ["-85", "-45", "usual", "+45", "+85"]
heads = {"-85": "-85° (down)", "-45": "-45°", "usual": "Behind (usual)", "+45": "+45°", "+85": "+85° (up)"}
rows = [("open", "chase", "Behind, open"), ("canopy", "chase", "Behind, canopy"),
        ("open", "fpv", "First person, open"), ("canopy", "fpv", "First person, canopy")]
first = Image.open(os.path.join(src, "open_chase_usual.png"))
tw = int(first.width * th / first.height)
font = ImageFont.load_default(size=22) if hasattr(ImageFont, "load_default") else None
pad, top, left = 8, 40, 250
sheet = Image.new("RGB", (left + len(cols) * (tw + pad), top + len(rows) * (th + pad)), (18, 28, 22))
d = ImageDraw.Draw(sheet)
for c, col in enumerate(cols):
    d.text((left + c * (tw + pad) + 6, 10), heads[col], fill=(255, 220, 120), font=font)
for r, (place, mode, label) in enumerate(rows):
    y = top + r * (th + pad)
    d.text((8, y + th // 2 - 12), label, fill=(230, 240, 230), font=font)
    for c, col in enumerate(cols):
        f = os.path.join(src, f"{place}_{mode}_{col}.png")
        if os.path.exists(f):
            sheet.paste(Image.open(f).convert("RGB").resize((tw, th)), (left + c * (tw + pad), y))
sheet.save(out, quality=88)
print("sheet", out, sheet.size)
