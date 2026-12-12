#!/usr/bin/env python3
"""Generates the home screen's UI art (visual upgrade, Dec 2026):

  assets/ui/wordmark.png            BUG'S-EYE VIEW in gold chitin with a bevel,
                                    rim light and two antennae over the title
  assets/ui/button_{normal,hover,pressed,focus,disabled}.png
                                    amber-glass / chitin 9-slice button skins
                                    (UIKit.theme() uses them as StyleBoxTexture)
  assets/textures/home_backdrop.png pre-blurred garden view for the window
                                    (fakes depth of field: always soft)

Like the icons, this is generated: change this file and re-run it, never
edit the PNGs by hand.
  python3 tools/generate_ui_art.py
Needs Pillow and numpy. Font: Inter Black (OFL 1.1) if installed, else
DejaVu Sans Bold.
"""
import math
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
UI = os.path.join(ROOT, "assets", "ui")
TEX = os.path.join(ROOT, "assets", "textures")
FONTS = [
    "/usr/share/fonts/opentype/inter/Inter-Black.otf",
    "/usr/share/fonts/opentype/inter/InterDisplay-Black.otf",
    "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
]


def font(size):
    for f in FONTS:
        if os.path.exists(f):
            return ImageFont.truetype(f, size)
    return ImageFont.load_default()


def blur(a, r):
    return np.asarray(Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(r)), dtype=np.float32) / 255.0


def shade(alpha, bevel_px, light=(-0.55, -0.75, 0.38)):
    """Lambert + specular shading of a bevel made from a blurred mask."""
    h = blur(alpha, bevel_px) * alpha
    gy, gx = np.gradient(h)
    k = 6.0
    nx, ny, nz = -gx * k, -gy * k, np.ones_like(h)
    ln = np.sqrt(nx * nx + ny * ny + nz * nz)
    nx, ny, nz = nx / ln, ny / ln, nz / ln
    lx, ly, lz = light
    ll = math.sqrt(lx * lx + ly * ly + lz * lz)
    lx, ly, lz = lx / ll, ly / ll, lz / ll
    diff = np.clip(nx * lx + ny * ly + nz * lz, 0, 1)
    # Blinn specular toward a viewer straight on.
    hx, hy, hz = lx, ly, lz + 1.0
    hl = math.sqrt(hx * hx + hy * hy + hz * hz)
    spec = np.clip((nx * hx + ny * hy + nz * hz) / hl, 0, 1) ** 40
    return diff, spec


def gold(diff, spec, y01):
    """Chitin gold: deep amber in shadow, honey mid, pale gold highlights."""
    deep = np.array([0.36, 0.16, 0.02])
    mid = np.array([0.90, 0.58, 0.14])
    pale = np.array([1.0, 0.95, 0.70])
    t = np.clip(diff * 1.25 + (0.5 - y01) * 0.55, 0, 1)[..., None]
    c = np.where(t < 0.6, deep + (mid - deep) * (t / 0.6), mid + (pale - mid) * ((t - 0.6) / 0.4))
    return np.clip(c + spec[..., None] * 0.85, 0, 1)


def wordmark():
    W, H = 2300, 520
    text = "BUG'S-EYE VIEW"
    f = font(210)
    mask = Image.new("L", (W, H), 0)
    d = ImageDraw.Draw(mask)
    bb = d.textbbox((0, 0), text, font=f)
    tw, th = bb[2] - bb[0], bb[3] - bb[1]
    x0 = (W - tw) // 2 - bb[0]
    y0 = H - th - 70 - bb[1]
    d.text((x0, y0), text, font=f, fill=255)
    # Antennae: two tapered curves rising from the apostrophe, like a bug's
    # head peeking over the word, ending in small clubs.
    ap = d.textbbox((x0, y0), "BUG", font=f)[2] + 14
    top = y0 + bb[1]
    ant = Image.new("L", (W, H), 0)
    da = ImageDraw.Draw(ant)
    for side in (-1, 1):
        pts = []
        for i in range(41):
            t = i / 40
            # cubic bezier from the apostrophe up and outward
            p0 = (ap + side * 10, top + 4)
            p1 = (ap + side * 40, top - 120)
            p2 = (ap + side * 150, top - 175)
            p3 = (ap + side * 250, top - 150)
            x = (1 - t) ** 3 * p0[0] + 3 * (1 - t) ** 2 * t * p1[0] + 3 * (1 - t) * t * t * p2[0] + t ** 3 * p3[0]
            y = (1 - t) ** 3 * p0[1] + 3 * (1 - t) ** 2 * t * p1[1] + 3 * (1 - t) * t * t * p2[1] + t ** 3 * p3[1]
            pts.append((x, y, 11.0 - 7.0 * t))
        for (xa, ya, wa), (xb, yb, wb) in zip(pts, pts[1:]):
            da.line([(xa, ya), (xb, yb)], fill=255, width=max(2, int(round((wa + wb) / 2))))
        ex, ey, _ = pts[-1]
        da.ellipse([ex - 13, ey - 13, ex + 13, ey + 13], fill=255)
    m = np.maximum(np.asarray(mask, np.float32), np.asarray(ant, np.float32)) / 255.0
    diff, spec = shade(m, 11)
    yy = np.tile(np.linspace(0, 1, H)[:, None], (1, W)).astype(np.float32)
    rgb = gold(diff, spec, yy)
    # Dark chitin edge and a soft drop shadow so it reads on any backdrop.
    edge = np.clip(blur(m, 5) * 2.4, 0, 1)
    shadow = blur(np.roll(np.roll(m, 10, axis=0), 6, axis=1), 12) * 0.75
    out_a = np.clip(np.maximum(m, np.maximum(edge * 0.95, shadow)), 0, 1)
    edge_col = np.array([0.16, 0.08, 0.02])
    col = np.where(m[..., None] > 0.5, rgb, edge_col * (1 - (shadow[..., None] * 0.3)))
    col = col * np.where(m[..., None] > 0.5, 1.0, np.clip(edge[..., None], 0.25, 1.0))
    img = np.dstack([np.clip(col, 0, 1), out_a])
    # Trim to the drawn area plus a margin.
    ys, xs = np.where(out_a > 0.02)
    y1, y2, x1, x2 = max(ys.min() - 8, 0), min(ys.max() + 8, H), max(xs.min() - 8, 0), min(xs.max() + 8, W)
    mark = Image.fromarray((img[y1:y2, x1:x2] * 255 + 0.5).astype(np.uint8), "RGBA")
    # Shown at most ~560 px wide; 1200 px keeps it sharp on 2x screens.
    mark = mark.resize((1200, round(mark.height * 1200 / mark.width)), Image.LANCZOS)
    mark.save(os.path.join(UI, "wordmark.png"), optimize=True)
    print("  wordmark.png", mark.width, "x", mark.height)


def rounded(size, r, inset=0):
    m = Image.new("L", size, 0)
    ImageDraw.Draw(m).rounded_rectangle([inset, inset, size[0] - 1 - inset, size[1] - 1 - inset], r, fill=255)
    return np.asarray(m, np.float32) / 255.0


def button(name, body, body_a, rim, gloss, glow=0.0, pressed=False):
    """A flat amber-glass panel: even translucent body, a thin bright top
    edge and sheen (the glass), a warm inner glow at the bottom, and a gold
    chitin rim. 64 px, corner radius 14, 9-slice margins 18."""
    S = 64
    R = 14
    outer = rounded((S, S), R, 1)
    inner = rounded((S, S), R - 2, 3)
    y = np.tile(np.linspace(0, 1, S)[:, None], (1, S)).astype(np.float32)
    col = np.ones((S, S, 3)) * np.array(body[0])
    col = col + (np.array(body[1]) - np.array(body[0])) * y[..., None] * 0.5
    sheen_y = (1 - y) if not pressed else y
    sheen = np.clip(sheen_y - 0.55, 0, 1) / 0.45 * gloss
    col = np.clip(col + sheen[..., None] * np.array([1.0, 0.92, 0.75]), 0, 1)
    glow_y = y if not pressed else (1 - y)
    warm = np.clip(glow_y - 0.7, 0, 1) / 0.3 * 0.18
    col = np.clip(col + warm[..., None] * np.array([1.0, 0.7, 0.3]), 0, 1)
    a = inner * (body_a + sheen * 0.25)
    # Thin highlight just inside the top edge.
    edge_line = np.clip(inner - rounded((S, S), R - 3, 5), 0, 1) * (y < 0.5)
    col = np.where(edge_line[..., None] > 0.3, np.clip(col + 0.35, 0, 1), col)
    ring = np.clip(outer - inner, 0, 1)
    rim_col = np.array(rim) * (1.0 + (0.4 - y[..., None]) * 0.5)
    col = np.where(ring[..., None] > 0.01, np.clip(rim_col, 0, 1), col)
    a = np.maximum(a, ring)
    img = np.dstack([np.clip(col, 0, 1), np.clip(a, 0, 1)])
    Image.fromarray((img * 255 + 0.5).astype(np.uint8), "RGBA").save(os.path.join(UI, "button_%s.png" % name), optimize=True)


def focus_ring():
    S = 64
    outer = rounded((S, S), 16, 1)
    inner = rounded((S, S), 13, 4)
    ring = np.clip(outer - inner, 0, 1)
    glow = np.clip(blur(ring, 2) * 1.6, 0, 1)
    a = np.maximum(ring, glow * 0.7)
    col = np.ones((S, S, 3)) * np.array([1.0, 0.86, 0.4])
    Image.fromarray((np.dstack([col, a]) * 255 + 0.5).astype(np.uint8), "RGBA").save(os.path.join(UI, "button_focus.png"), optimize=True)


def backdrop():
    """A garden through a window, completely out of focus: sky, a hedge,
    sunlit leaves and round bokeh. Blurred hard so it always reads as far."""
    W, H = 1024, 512
    rng = np.random.default_rng(7)
    y = np.tile(np.linspace(0, 1, H)[:, None], (1, W))
    sky = np.array([1.0, 0.95, 0.84]) * (1 - y[..., None]) + np.array([1.0, 0.84, 0.6]) * y[..., None]
    img = Image.fromarray((np.clip(sky, 0, 1) * 255).astype(np.uint8), "RGB")
    d = ImageDraw.Draw(img, "RGBA")
    # A low sun glow, then soft hedge and tree masses in the bottom half.
    for r, a in [(260, 70), (170, 90), (90, 120)]:
        d.ellipse([300 - r, 330 - r, 300 + r, 330 + r], fill=(255, 246, 220, a))
    for i in range(22):
        cx, cy = rng.uniform(0, W), rng.uniform(H * 0.82, H * 1.2)
        r = rng.uniform(60, 170)
        g = rng.uniform(0.3, 0.55)
        d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=(int(120 * g + 70), int(150 * g + 80), int(70 * g + 40), 235))
    for i in range(6):
        cx, cy = rng.uniform(W * 0.6, W), rng.uniform(-H * 0.2, H * 0.15)
        r = rng.uniform(70, 150)
        d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=(150, 165, 110, 150))
    img = img.filter(ImageFilter.GaussianBlur(26))
    # Bokeh: soft bright discs where sunlight gets through the leaves.
    bok = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    db = ImageDraw.Draw(bok)
    for i in range(70):
        cx, cy = rng.uniform(0, W), rng.uniform(0, H * 0.8)
        r = rng.uniform(8, 30)
        db.ellipse([cx - r, cy - r, cx + r, cy + r], fill=(255, 236, 190, int(rng.uniform(40, 110))))
    bok = bok.filter(ImageFilter.GaussianBlur(3))
    img = Image.alpha_composite(img.convert("RGBA"), bok).convert("RGB")
    img.save(os.path.join(TEX, "home_backdrop.png"), optimize=True)
    print("  home_backdrop.png", W, "x", H)


if __name__ == "__main__":
    os.makedirs(UI, exist_ok=True)
    print("Generating home screen art")
    wordmark()
    button("normal", ((0.36, 0.2, 0.05), (0.22, 0.11, 0.02)), 0.72, (0.86, 0.64, 0.24), 0.22)
    button("hover", ((0.5, 0.29, 0.07), (0.3, 0.15, 0.03)), 0.8, (1.0, 0.84, 0.38), 0.3)
    button("pressed", ((0.24, 0.12, 0.02), (0.16, 0.08, 0.01)), 0.88, (0.95, 0.72, 0.26), 0.14, pressed=True)
    button("disabled", ((0.16, 0.15, 0.13), (0.10, 0.09, 0.08)), 0.7, (0.30, 0.28, 0.24), 0.06)
    focus_ring()
    print("  button_*.png 64 x 64 (9-slice, margins 18)")
    backdrop()
