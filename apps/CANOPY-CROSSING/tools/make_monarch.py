#!/usr/bin/env python3
"""Draws the monarch butterfly wing used by the 3D butterflies
(assets/world/monarch_wing.png): one right wing, hinge on the left edge,
front at the top. Orange with black veins, a black border dotted white, a
black forewing tip with white and pale orange spots. The left wing is the
same picture mirrored, and the underside is drawn paler in the shader.

    python3 tools/make_monarch.py
"""
from pathlib import Path
import math
from PIL import Image, ImageDraw, ImageFilter

S = 512          # drawn big, then shrunk for smooth edges
OUT = 128
ORANGE = (246, 128, 24, 255)
ORANGE_HI = (255, 168, 48, 255)
BLACK = (22, 16, 12, 255)
WHITE = (250, 248, 240, 255)
PALE = (255, 206, 120, 255)


def P(x, y):
    return (x * S, y * S)


def smooth(pts, n=6):
    """Chaikin rounding of a closed outline."""
    for _ in range(n // 2):
        out = []
        for i in range(len(pts)):
            a, b = pts[i], pts[(i + 1) % len(pts)]
            out.append((a[0] * 0.75 + b[0] * 0.25, a[1] * 0.75 + b[1] * 0.25))
            out.append((a[0] * 0.25 + b[0] * 0.75, a[1] * 0.25 + b[1] * 0.75))
        pts = out
    return pts


FORE = smooth([P(0.03, 0.10), P(0.40, 0.03), P(0.97, 0.06), P(0.93, 0.22), P(0.78, 0.52), P(0.30, 0.55), P(0.04, 0.44)])
HIND = smooth([P(0.03, 0.40), P(0.42, 0.42), P(0.68, 0.55), P(0.70, 0.78), P(0.48, 0.97), P(0.18, 0.95), P(0.03, 0.74)])


def inset(pts, cx, cy, k):
    return [(cx + (x - cx) * k, cy + (y - cy) * k) for x, y in pts]


def main() -> None:
    im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    # black wing, then the orange panels inset from the edge
    for wing in (HIND, FORE):
        d.polygon(wing, fill=BLACK)
    fore_in = inset(FORE, 0.05 * S, 0.30 * S, 0.88)
    hind_in = inset(HIND, 0.06 * S, 0.66 * S, 0.86)
    d.polygon(hind_in, fill=ORANGE)
    d.polygon(fore_in, fill=ORANGE)
    # lighter glow toward the middle of each panel
    glow = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    gd.ellipse([P(0.18, 0.18)[0], P(0.18, 0.18)[1], P(0.62, 0.42)[0], P(0.62, 0.42)[1]], fill=ORANGE_HI)
    gd.ellipse([P(0.14, 0.55)[0], P(0.14, 0.55)[1], P(0.50, 0.82)[0], P(0.50, 0.82)[1]], fill=ORANGE_HI)
    glow = glow.filter(ImageFilter.GaussianBlur(S * 0.06))
    mask = Image.new("L", (S, S), 0)
    md = ImageDraw.Draw(mask)
    md.polygon(fore_in, fill=150)
    md.polygon(hind_in, fill=150)
    im.paste(glow, (0, 0), Image.composite(glow.split()[3], Image.new("L", (S, S), 0), mask).point(lambda v: min(v, 150)))
    # the forewing tip: black, with pale spots
    tip = [P(0.70, 0.05), P(0.97, 0.06), P(0.93, 0.24), P(0.82, 0.38), P(0.70, 0.30)]
    d.polygon(smooth(tip, 4), fill=BLACK)
    for x, y, r, c in [(0.80, 0.12, 0.022, PALE), (0.87, 0.15, 0.02, PALE), (0.76, 0.20, 0.018, PALE),
                       (0.90, 0.24, 0.014, WHITE), (0.84, 0.29, 0.014, WHITE), (0.78, 0.33, 0.012, WHITE)]:
        d.ellipse([P(x - r, y - r), P(x + r, y + r)], fill=c)
    # veins: dark lines fanning out from the hinge across both panels
    w = max(2, int(S * 0.012))
    for ang, ln in [(-0.12, 0.62), (0.02, 0.72), (0.16, 0.76), (0.30, 0.70), (0.46, 0.55)]:
        x0, y0 = 0.04, 0.12 + ang * 0.25
        d.line([P(x0, y0), P(x0 + math.cos(ang) * ln, y0 + math.sin(ang) * ln * 0.6)], fill=BLACK, width=w)
    for ang, ln in [(0.25, 0.55), (0.55, 0.58), (0.85, 0.55), (1.15, 0.50), (1.40, 0.45)]:
        x0, y0 = 0.04, 0.46
        d.line([P(x0, y0), P(x0 + math.cos(ang) * ln * 0.95, y0 + math.sin(ang) * ln * 0.95)], fill=BLACK, width=w)
    d.line([P(0.04, 0.30), P(0.55, 0.40), P(0.72, 0.48)], fill=BLACK, width=w)
    d.line([P(0.06, 0.62), P(0.40, 0.62)], fill=BLACK, width=w)
    # re-cut the outline (veins must not poke past the wing)
    cut = Image.new("L", (S, S), 0)
    cd = ImageDraw.Draw(cut)
    cd.polygon(FORE, fill=255)
    cd.polygon(HIND, fill=255)
    im.putalpha(Image.composite(im.split()[3], Image.new("L", (S, S), 0), cut))
    # white dots in two rows along the black border
    def dots(pts, k, r):
        n = len(pts)
        for i in range(0, n, max(1, n // 22)):
            x, y = pts[i]
            cx, cy = 0.05 * S, 0.5 * S
            px, py = cx + (x - cx) * k, cy + (y - cy) * k
            if px > 0.12 * S:
                d.ellipse([px - r * S, py - r * S, px + r * S, py + r * S], fill=WHITE)
    dots(HIND, 0.955, 0.011)
    dots(HIND, 0.915, 0.008)
    dots([p for p in FORE if p[0] > 0.66 * S and p[1] > 0.2 * S], 0.955, 0.010)
    # the body side of the hinge stays dark (the body covers it)
    d.rectangle([P(0.0, 0.0), P(0.035, 1.0)], fill=(0, 0, 0, 0))
    out = im.resize((OUT, OUT), Image.LANCZOS)
    path = Path(__file__).resolve().parent.parent / "assets/world/monarch_wing.png"
    out.save(path, optimize=True)
    print("wrote", path, path.stat().st_size, "bytes")


if __name__ == "__main__":
    main()
