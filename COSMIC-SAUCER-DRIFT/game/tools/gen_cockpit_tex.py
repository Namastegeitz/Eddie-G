#!/usr/bin/env python3
"""Surface textures and the label sheet for the realistic cockpit (made in code).

  python3 tools/gen_cockpit_tex.py        (run from game/)

Writes assets/cockpit/:
  leather.png metal.png paint.png carbon.png   256 px tiles, four things in one:
      R, G = surface normal x, y   B = roughness   A = shade (0.5 = unchanged)
  marks.png     finger smears (R) and dust (G) on the screens' glass
  labels.png    white lettering on clear, for the engraved panel labels
  labels.json   where each label sits (used by tools/blender/make_cockpit.py)
"""
import json
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

OUT = "assets/cockpit"
N = 256
FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"


def normal_xy(h, k):
    """Tileable height map -> normal x, y in 0..1."""
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * k
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * k
    ln = np.sqrt(dx * dx + dy * dy + 1.0)
    return 0.5 - 0.5 * dx / ln, 0.5 + 0.5 * dy / ln


def noise(rng, cells, n=N):
    """Smooth tileable value noise, 0..1."""
    g = rng.random((cells, cells))
    t = np.arange(n) / n * cells
    i = t.astype(int)
    f = t - i
    f = f * f * (3 - 2 * f)
    a, b = i % cells, (i + 1) % cells
    fx, fy = f[None, :], f[:, None]
    return ((g[np.ix_(a, a)] * (1 - fx) + g[np.ix_(a, b)] * fx) * (1 - fy)
            + (g[np.ix_(b, a)] * (1 - fx) + g[np.ix_(b, b)] * fx) * fy)


def worley(rng, count):
    """Tileable distances to the nearest and second nearest of `count` points."""
    p = rng.random((count, 2))
    y, x = np.mgrid[0:N, 0:N] / N
    d1 = np.full((N, N), 9.0)
    d2 = np.full((N, N), 9.0)
    for px, py in p:
        dx = np.abs(x - px)
        dy = np.abs(y - py)
        d = np.hypot(np.minimum(dx, 1 - dx), np.minimum(dy, 1 - dy))
        d2 = np.where(d < d1, d1, np.minimum(d2, d))
        d1 = np.minimum(d1, d)
    return d1, d2


def save(name, h, k, rough, shade):
    nx, ny = normal_xy(h, k)
    a = np.stack([nx, ny, np.clip(rough, 0, 1), np.clip(shade, 0, 1)], 2)
    Image.fromarray((a * 255 + 0.5).astype(np.uint8), "RGBA").save(f"{OUT}/{name}.png", optimize=True)


def leather():
    rng = np.random.default_rng(4)
    d1, d2 = worley(rng, 420)
    crease = np.clip((d2 - d1) * 42, 0, 1)
    grain = crease ** 0.6
    h = grain * 1.0 + noise(rng, 64) * 0.18 + noise(rng, 6) * 0.5
    save("leather", h, 1.5, 0.52 + 0.2 * (1 - grain) + 0.1 * noise(rng, 9), 0.34 + 0.17 * grain + 0.06 * noise(rng, 7))


def metal():
    rng = np.random.default_rng(8)
    row = rng.random(N)
    streak = np.zeros((N, N))
    for w, amp in ((1, 0.5), (3, 0.3), (9, 0.2)):
        r = np.convolve(np.tile(row if w == 1 else rng.random(N), 3), np.ones(w) / w, "same")[N:2 * N]
        streak += amp * r[:, None]
    streak = streak * (0.75 + 0.5 * noise(rng, 5))
    save("metal", streak, 0.55, 0.3 + 0.34 * streak, 0.38 + 0.2 * streak)


def paint():
    rng = np.random.default_rng(15)
    h = noise(rng, 80) * 0.25 + noise(rng, 34) * 0.3
    img = Image.new("L", (N * 3, N * 3), 0)
    d = ImageDraw.Draw(img)
    for _ in range(46):                      # hairline scratches, wrapped round the edges
        x, y = rng.random(2) * N
        a = rng.normal(0.4, 0.7)
        ln = 8 + rng.random() ** 2 * 70
        v = int(60 + rng.random() * 150)
        for ox in range(3):
            for oy in range(3):
                x0, y0 = x + ox * N, y + oy * N
                d.line([(x0, y0), (x0 + np.cos(a) * ln, y0 + np.sin(a) * ln)], fill=v, width=1)
    s = np.asarray(img)[N:2 * N, N:2 * N] / 255.0
    chips = (worley(rng, 34)[0] < 0.005 * (0.6 + noise(rng, 20))).astype(float)
    h = h * 0.6 - s * 0.22 - chips * 0.2
    smudge = noise(rng, 4) * 0.6 + noise(rng, 11) * 0.4
    save("paint", h, 0.9, 0.42 + 0.26 * smudge + 0.2 * s, 0.44 + 0.1 * smudge + 0.07 * s + 0.05 * chips)


def carbon():
    y, x = np.mgrid[0:N, 0:N]
    c = N // 16
    cx, cy = x // c, y // c
    over = ((cx + cy) % 4) < 2                # 2x2 twill
    u = (x % c) / c - 0.5
    v = (y % c) / c - 0.5
    h = np.where(over, 1 - (v * 2) ** 2, 1 - (u * 2) ** 2)
    fibre = np.where(over, np.sin(y * 2.2), np.sin(x * 2.2)) * 0.05
    save("carbon", h + fibre, 0.8, np.where(over, 0.32, 0.46), np.where(over, 0.5, 0.36) + fibre)


# ---------------------------------------------------------------- labels
WORDS = ["CAUTION", "MASTER", "EJECT", "CABIN O2", "GRAV", "LIFT", "NAV", "COM 1", "COM 2", "DIM", "BRT",
         "ARM", "SAFE", "ON", "OFF", "PUMP A", "PUMP B", "CORE", "VENT", "HEAT", "COOL", "TRIM", "FLAPS",
         "THRUST", "MAX", "IDLE", "REV", "GLIDE", "PULL", "FIRE", "TEST", "AUX", "BUS 1", "BUS 2", "WARP",
         "SHIELD", "DRIFT", "SLIP", "LIGHTS", "SEAT", "DARK MATTER", "NO STEP", "PRESS", "LOCK", "FUEL", "TEMP",
         "FN1", "FN2", "FN3", "FN4", "FN5", "MAP", "SYS", "ENG", "WPN", "CAM"]
SPECIAL = {"dial": 110, "ticks": 110}


def glyph(d, x, y, s, rng, w):
    """One letter of the pilots' own script: a stem, a hook and a dot."""
    k = rng.integers(0, 6)
    if k in (0, 3, 5):
        d.line([(x + s * 0.2, y), (x + s * 0.2, y + s)], fill=255, width=w)
    if k in (1, 4):
        d.line([(x, y + s), (x + s * 0.35, y), (x + s * 0.7, y + s)], fill=255, width=w, joint="curve")
    if k in (0, 2, 4):
        d.arc([x + s * 0.1, y + s * 0.05, x + s * 0.75, y + s * 0.7], int(rng.integers(0, 4)) * 90, 270 + int(rng.integers(0, 2)) * 60, fill=255, width=w)
    if k in (3, 1):
        d.line([(x + s * 0.1, y + s * 0.5), (x + s * 0.7, y + s * 0.5)], fill=255, width=w)
    if rng.random() < 0.6:
        cx, cy = x + s * (0.45 + 0.2 * rng.random()), y + s * (0.15 + 0.7 * rng.random())
        d.ellipse([cx - w, cy - w, cx + w, cy + w], fill=255)


def marks():
    """Finger smears (R) and dust (G) for the glass of the screens."""
    rng = np.random.default_rng(77)
    im = Image.new("L", (N * 2, N * 2), 0)
    d = ImageDraw.Draw(im)
    for _ in range(26):
        x, y = rng.uniform(0, N * 2, 2)
        a = rng.uniform(-1.9, -1.2)
        ln = rng.uniform(4, 90) if rng.random() < 0.45 else 6
        w = int(rng.uniform(16, 26))
        for ox in (-2 * N, 0, 2 * N):
            for oy in (-2 * N, 0, 2 * N):
                d.line([(x + ox, y + oy), (x + ox + np.cos(a) * ln, y + oy + np.sin(a) * ln)], fill=int(rng.uniform(90, 210)), width=w)
    sm = np.asarray(im.filter(ImageFilter.GaussianBlur(3)).resize((N, N), Image.LANCZOS), float) / 255
    ridges = 0.7 + 0.3 * np.sin(np.arange(N)[None, :] * 1.9 + noise(rng, 6) * 9)
    sm = np.clip(sm * ridges * (0.6 + 0.6 * noise(rng, 12)) + 0.14 * noise(rng, 4), 0, 1)
    dust = np.clip(1 - worley(rng, 900)[0] * N / 1.1, 0, 1) * (rng.random((N, N)) * 0.6 + 0.4)
    a = np.stack([sm, dust, np.zeros_like(sm)], -1)
    Image.fromarray((a * 255 + 0.5).astype(np.uint8), "RGB").save(f"{OUT}/marks.png", optimize=True)


def labels():
    W, H = 1024, 512
    img = Image.new("L", (W, H), 0)
    d = ImageDraw.Draw(img)
    f = ImageFont.truetype(FONT, 26)
    at = {}
    x, y, row = 4, 4, 36
    for w in WORDS:
        ln = int(d.textlength(w, font=f)) + 8
        if x + ln > W - 4:
            x, y = 4, y + row
        d.text((x + 4, y + 1), w, font=f, fill=255)
        at[w] = [x, y, ln, 32]
        x += ln + 6
    rng = np.random.default_rng(42)
    x, y = 4, y + row
    for k in range(16):                       # words in the pilots' own script
        n = int(rng.integers(3, 7))
        ln = n * 24 + 6
        if x + ln > W - 4:
            x, y = 4, y + row
        for j in range(n):
            glyph(d, x + 4 + j * 24, y + 5, 22, rng, 3)
        at["alien%d" % k] = [x, y, ln, 32]
        x += ln + 6
    y += row + 4
    # A round gauge face and a knob's tick ring.
    s = 160
    for k, name in enumerate(("dial", "ticks")):
        ox, oy = 8 + k * (s + 12), y
        c = (ox + s / 2, oy + s / 2)
        n = 41 if name == "dial" else 11
        for i in range(n):
            a = np.radians(135 + 270 * i / (n - 1))
            big = name == "ticks" or i % 5 == 0
            r0, r1 = s * (0.36 if big else 0.41), s * 0.47
            d.line([(c[0] + np.cos(a) * r0, c[1] + np.sin(a) * r0), (c[0] + np.cos(a) * r1, c[1] + np.sin(a) * r1)],
                   fill=255, width=4 if big else 2)
            if name == "dial" and i % 10 == 0:
                t = str(i // 5)
                fs = ImageFont.truetype(FONT, 20)
                d.text((c[0] + np.cos(a) * s * 0.26, c[1] + np.sin(a) * s * 0.26), t, font=fs, fill=255, anchor="mm")
        at[name] = [ox, oy, s, s]
    # hazard stripes and a warning triangle
    ox = 8 + 2 * (s + 12)
    for k in range(-2, 14):
        d.polygon([(ox + k * 28, y + 36), (ox + k * 28 + 14, y + 36), (ox + k * 28 + 34, y + 4), (ox + k * 28 + 20, y + 4)], fill=255)
    d.rectangle([ox - 60, y, ox - 1, y + 40], fill=0)
    d.rectangle([ox + 360, y, ox + 460, y + 40], fill=0)
    for k in range(2):                        # put back what the trim above may have cut
        pass
    at["hazard"] = [ox, y + 4, 340, 32]
    t = [(ox + 30, y + 60), (ox + 4, y + 106), (ox + 56, y + 106)]
    d.line(t + [t[0], t[1]], fill=255, width=5, joint="curve")
    d.text((ox + 30, y + 90), "!", font=ImageFont.truetype(FONT, 28), fill=255, anchor="mm")
    at["warn"] = [ox, y + 54, 60, 58]
    rgba = Image.merge("RGBA", [Image.new("L", (W, H), 255)] * 3 + [img])
    rgba.save(f"{OUT}/labels.png", optimize=True)
    json.dump({"size": [W, H], "at": at}, open(f"{OUT}/labels.json", "w"), indent=0)
    assert y + s < H, "label sheet is full"


if __name__ == "__main__":
    if not os.path.isdir("assets"):
        sys.exit("run this from the game folder")
    os.makedirs(OUT, exist_ok=True)
    leather()
    metal()
    paint()
    carbon()
    marks()
    labels()
    for f in sorted(os.listdir(OUT)):
        print(f, os.path.getsize(f"{OUT}/{f}"))
