#!/usr/bin/env python3
"""Store art for Steam and itch.io from the game's own key art.

  python3 stores/key-art/make_store_art.py

Key art: the game's 3D title scene rendered at 3840x2160 without the menu
(game/tests/menu_shots.tscn with `title x size=3840x2160 noui`), saved as
keyart_3840x2160.jpg. The logo uses the game's title colours and the DejaVu
Sans Bold font that ships with the game (game/assets/fonts, Bitstream Vera
licence: fine for artwork). Steam rules followed: every capsule shows the
game's name and nothing else as text; the library hero has no text or logo;
the library logo is a transparent PNG.
"""
import os

from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
STORES = os.path.dirname(HERE)
FONT = os.path.join(STORES, "..", "game", "assets", "fonts", "DejaVuSans-Bold.ttf")
ART = Image.open(os.path.join(HERE, "keyart_3840x2160.jpg")).convert("RGB")
SAUCER = (0.5, 0.48)          # where the saucer sits in the key art (fractions)
CYAN = (77, 235, 255)
PINK = (255, 89, 204)
INK = (5, 0, 15)


def crop(w, h, focus_x, focus_y, zoom=1.0):
    """Crop the key art to w:h with the saucer at (focus_x, focus_y) of the result."""
    W, H = ART.size
    cw = W / zoom
    ch = cw * h / w
    if ch > H:
        ch = H
        cw = ch * w / h
    sx, sy = SAUCER[0] * W, SAUCER[1] * H
    x0 = min(max(sx - focus_x * cw, 0), W - cw)
    y0 = min(max(sy - focus_y * ch, 0), H - ch)
    return ART.crop((int(x0), int(y0), int(x0 + cw), int(y0 + ch))).resize((w, h), Image.LANCZOS)


def logo(width):
    """The title logo on a transparent canvas, `width` pixels wide."""
    big = 4  # draw large, then scale down for clean edges
    f1 = ImageFont.truetype(FONT, 100 * big)
    f2 = ImageFont.truetype(FONT, 74 * big)
    l1, l2 = "COSMIC SAUCER", "D R I F T"
    d = ImageDraw.Draw(Image.new("L", (1, 1)))
    b1 = d.textbbox((0, 0), l1, font=f1, stroke_width=10 * big)
    b2 = d.textbbox((0, 0), l2, font=f2, stroke_width=10 * big)
    w1, h1 = b1[2] - b1[0], b1[3] - b1[1]
    w2, h2 = b2[2] - b2[0], b2[3] - b2[1]
    pad = 40 * big
    W = max(w1, w2) + pad * 2
    H = h1 + h2 + 24 * big + pad * 2
    text = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    td = ImageDraw.Draw(text)
    y1 = pad - b1[1]
    y2 = pad + h1 + 24 * big - b2[1]
    td.text(((W - w1) // 2 - b1[0], y1), l1, font=f1, fill=CYAN, stroke_width=10 * big, stroke_fill=INK)
    td.text(((W - w2) // 2 - b2[0], y2), l2, font=f2, fill=PINK, stroke_width=10 * big, stroke_fill=INK)
    # soft cyan glow behind the letters
    glow = Image.new("RGBA", (W, H), CYAN + (0,))
    glow.putalpha(text.split()[3].filter(ImageFilter.GaussianBlur(18 * big)).point(lambda a: int(a * 0.55)))
    out = Image.alpha_composite(glow, text)
    return out.resize((width, int(H * width / W)), Image.LANCZOS)


def place(img, lg, cx, cy):
    """Paste logo `lg` centred at (cx, cy) fractions of img."""
    img = img.convert("RGBA")
    x = int(cx * img.width - lg.width / 2)
    y = int(cy * img.height - lg.height / 2)
    img.alpha_composite(lg, (max(0, x), max(0, y)))
    return img.convert("RGB")


def shade(img, top=0.0, bottom=0.0):
    """Darken the top and/or bottom so the logo reads on busy art."""
    img = img.convert("RGBA")
    grad = Image.new("L", (1, img.height))
    for y in range(img.height):
        t = y / max(1, img.height - 1)
        a = max(top * max(0.0, 1 - t / 0.45), bottom * max(0.0, (t - 0.55) / 0.45))
        grad.putpixel((0, y), int(255 * a))
    mask = grad.resize(img.size)
    dark = Image.new("RGBA", img.size, INK + (255,))
    dark.putalpha(mask)
    return Image.alpha_composite(img, dark).convert("RGB")


def save(img, folder, name):
    os.makedirs(folder, exist_ok=True)
    p = os.path.join(folder, name)
    img.save(p, optimize=True) if name.endswith(".png") else img.save(p, quality=92)
    print("%-48s %dx%d" % (os.path.relpath(p, STORES), img.width, img.height))


steam = os.path.join(STORES, "steam", "art")
itch = os.path.join(STORES, "itch-io", "art")

# Steam store capsules (name/logo must be readable at these sizes)
save(place(shade(crop(920, 430, 0.72, 0.52, zoom=1.7), top=0.7), logo(450), 0.29, 0.42), steam, "header_capsule_920x430.png")
save(place(shade(crop(462, 174, 0.80, 0.50, zoom=2.2), top=0.6), logo(270), 0.32, 0.50), steam, "small_capsule_462x174.png")
save(place(shade(crop(1232, 706, 0.70, 0.56, zoom=1.6), top=0.7), logo(600), 0.30, 0.36), steam, "main_capsule_1232x706.png")
save(place(shade(crop(748, 896, 0.5, 0.64, zoom=2.6), top=0.85), logo(660), 0.5, 0.17), steam, "vertical_capsule_748x896.png")
# Steam library
save(place(shade(crop(600, 900, 0.5, 0.64, zoom=2.9), top=0.85), logo(540), 0.5, 0.15), steam, "library_capsule_600x900.png")
save(crop(3840, 1240, 0.5, 0.52), steam, "library_hero_3840x1240.jpg")   # no text or logo, by Steam's rule
save(logo(1280), steam, "library_logo_1280w_transparent.png")
save(crop(1438, 810, 0.5, 0.5).filter(ImageFilter.GaussianBlur(6)).point(lambda v: int(v * 0.55)), steam, "page_background_1438x810.jpg")
# itch.io cover
save(place(shade(crop(630, 500, 0.5, 0.64, zoom=2.0), top=0.85), logo(560), 0.5, 0.19), itch, "cover_630x500.png")
