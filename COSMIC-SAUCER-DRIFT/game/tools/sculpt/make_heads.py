#!/usr/bin/env python3
"""The sixteen pilots as realistic aliens, for the cockpit's pilot camera.

  python3 tools/sculpt/make_heads.py [--fast] [zib nova ...]     (run from game/)

Writes assets/pilots/<id>.glb (Head: living skin; Gear: hats, goggles, horns'
rings and the like, coloured per vertex) and <id>.png (relief, see sculpt.py;
A up to 0.8 = second colour: lips, horns, markings; 1 = tusks and fangs), assets/pilots/bust.glb/.png (suit
and seat), mouth.glb (teeth and tongue) and content/heads.json (where the
eyes and the mouth are, for scripts/gfx/alien_head.gd).

Head space: the skull is about 1 across from the middle, y up, the face looks
along -z (Godot's axes). Vertex colour of Head: R jaw (moves with the lower
jaw), G mouth corner (smile), B brow, A how thin the flesh is.
"""
import json
import os
import sys
from concurrent.futures import ProcessPoolExecutor

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from sculpt import *   # noqa: E402,F403

FAST = "--fast" in sys.argv
OUT = "assets/pilots"

# cr: cranium half sizes (x, y, z) and its height; jw: jaw width; chin; cheek; brow:
# how heavy; er: eye radius; eyes: places on the face; open: how tall the eye
# opening is; my, mw: mouth height and half width; lip; nose; skin: relief; acc: extras.
BASE = dict(cr=(0.86, 0.82, 0.88), cy=0.20, jw=0.56, jl=0.0, chin=0.16, cheek=0.10, brow=0.06, er=0.25, eyes=[(0.38, 0.10)],
            open=0.62, slant=10, my=-0.46, mw=0.30, lip=0.040, nose="slits", skin="pores", acc=[], neck=0.32, fold=1.0)
SPEC = {
    "zib": dict(cr=(0.90, 0.92, 0.92), cy=0.28, jw=0.48, chin=0.13, er=0.27, open=0.72, slant=16, mw=0.25, lip=0.030, brow=0.045, acc=["antennae", "earholes"]),
    "nova": dict(jw=0.58, er=0.25, open=0.66, slant=12, nose="button", lip=0.046, acc=["goggles", "fins"]),
    "gloop": dict(cr=(0.80, 0.98, 0.80), cy=0.22, jw=0.78, chin=0.05, cheek=0.0, brow=0.05, er=0.42, eyes=[(0.0, 0.17)], open=0.80, slant=0, my=-0.60, mw=0.32, nose="none", skin="slime", acc=["bubbles"], neck=0.6, fold=0.4),
    "krell": dict(cr=(1.00, 0.76, 0.86), cy=0.18, jw=0.82, chin=0.22, cheek=0.16, brow=0.12, er=0.185, eyes=[(0.52, 0.30), (0.30, -0.05)], open=0.56, slant=-14, my=-0.56, mw=0.40, lip=0.045, nose="slits", skin="scales", acc=["cap", "tusks"], neck=0.42),
    "vexa": dict(cr=(0.82, 0.84, 0.88), jw=0.48, chin=0.14, cheek=0.13, brow=0.04, er=0.25, open=0.64, slant=20, nose="button", mw=0.25, lip=0.060, acc=["crest", "rings"]),
    "bleep": dict(robot=True, er=0.36, eyes=[(0.0, 0.14)], my=-0.52, mw=0.34),
    "zorba": dict(cr=(0.92, 0.80, 0.86), jw=0.74, chin=0.17, cheek=0.17, brow=0.05, er=0.20, eyes=[(0.44, 0.06), (0.0, 0.42)], open=0.62, slant=6, my=-0.50, mw=0.31, lip=0.058, nose="button", acc=["scarf", "rings"]),
    "comet": dict(cr=(0.84, 0.76, 0.84), cy=0.22, jw=0.56, chin=0.08, cheek=0.08, brow=0.07, er=0.21, eyes=[(0.36, 0.17)], open=0.72, slant=8, my=-0.50, mw=0.30, lip=0.026, nose="snout", skin="fur", acc=["dogears"], fold=0.0),
    "imp": dict(cr=(0.86, 0.80, 0.86), jw=0.56, chin=0.19, cheek=0.16, brow=0.12, er=0.22, open=0.52, slant=22, mw=0.34, nose="slits", skin="scales", acc=["horns", "fangs", "pointears"]),
    "moth": dict(cr=(0.80, 0.80, 0.82), jw=0.50, chin=0.08, cheek=0.0, brow=0.02, er=0.34, eyes=[(0.42, 0.10)], open=0.94, slant=14, my=-0.55, mw=0.17, lip=0.022, nose="none", skin="fur", acc=["plumes", "ruff"], fold=0.0),
    "seer": dict(tris=9000, cr=(0.80, 0.92, 0.82), cy=0.22, jw=0.52, chin=0.14, brow=0.05, er=0.20, eyes=[(0.42, 0.06), (0.0, 0.42)], open=0.66, slant=12, mw=0.22, lip=0.028, nose="none", skin="facets", acc=["crystals"], fold=0.0),
    "squid": dict(cr=(0.74, 1.10, 0.78), cy=0.42, jw=0.60, chin=0.02, cheek=0.0, brow=0.07, er=0.25, eyes=[(0.42, 0.06)], open=0.62, slant=-8, my=-0.50, mw=0.20, lip=0.030, nose="none", skin="slime", acc=["beard", "mantlefins"], neck=0.5, fold=0.0),
    "jelly": dict(cr=(1.02, 0.74, 1.00), cy=0.26, jw=0.62, chin=0.04, cheek=0.0, brow=0.0, er=0.25, eyes=[(0.38, 0.02)], open=0.80, slant=4, my=-0.46, mw=0.18, lip=0.024, nose="none", skin="slime", acc=["fringe"], neck=0.4, fold=0.0),
    "wraith": dict(cr=(0.78, 0.86, 0.84), jw=0.42, chin=0.15, cheek=0.17, brow=0.09, er=0.22, open=0.50, slant=18, mw=0.24, lip=0.022, nose="slits", skin="gaunt", acc=["hood"]),
    "troll": dict(cr=(0.98, 0.76, 0.86), cy=0.14, jw=0.84, chin=0.24, cheek=0.17, brow=0.14, er=0.18, eyes=[(0.40, 0.12)], open=0.54, slant=-10, my=-0.58, mw=0.38, lip=0.050, nose="big", skin="warts", acc=["tusks", "bigears"], neck=0.46),
    "hive": dict(cr=(0.78, 0.92, 0.84), cy=0.24, jw=0.46, chin=0.06, cheek=0.0, brow=0.05, er=0.225, eyes=[(0.44, 0.30), (0.30, -0.10)], open=0.92, slant=24, my=-0.62, mw=0.18, lip=0.016, nose="none", skin="chitin", acc=["feelers", "mandibles"], fold=0.0),
}


def mir(p):
    q = p.copy()
    q[:, 0] = np.abs(q[:, 0])
    return q


def tube(p, pts, r0, r1, k=0.02):
    """A bent, tapering horn or tentacle through the points."""
    n = len(pts) - 1
    d = np.full(len(p), 9.0, F)
    for i in range(n):
        a, b = r0 + (r1 - r0) * i / n, r0 + (r1 - r0) * (i + 1) / n
        c = cone(p, v3(*pts[i]), v3(*pts[i + 1]), a, b)
        d = su(d, c, k) if i else c
    return d


def bend(fn, n=9):
    return [tuple(fn(i / (n - 1))) for i in range(n)]


class Head:
    def __init__(self, name):
        self.name = name
        self.s = {**BASE, **SPEC[name]}
        s = self.s
        self.robot = s.get("robot", False)
        self.eyes = []           # (centre, radius, axes) for x >= 0
        for x, y in s["eyes"]:
            r = s["er"] * (1.0 if len(s["eyes"]) < 2 or y > 0 or self.name != "krell" else 0.92)
            z = self.front(x, y)
            c = v3(x, y, z + r * (0.62 if not self.robot else 0.30))
            d = v3(x * 0.42, 0.0, -1.0)
            d /= ln(d)
            sl = np.radians(s["slant"] if x > 0.05 else 0)
            rt = np.cross(d, v3(0, 1, 0))
            rt /= ln(rt)
            up = np.cross(rt, d)
            u = rt * np.cos(sl) + up * np.sin(sl)
            self.eyes.append((c, r, np.stack([u, np.cross(u, d), -d], -1).astype(F)))
        self.mz = self.front(0, s["my"])

    def front(self, x, y):
        """The skull's front surface at x, y."""
        zs = np.linspace(-1.6, 0.0, 400, dtype=F)
        p = np.stack([np.full_like(zs, x), np.full_like(zs, y), zs], -1)
        return float(zs[np.argmax(self.skull(p) < 0)])

    # ------------------------------------------------ big shapes
    def skull(self, p):
        s = self.s
        q = mir(p)
        if self.robot:
            return rbox(p, v3(0, 0.02, 0.02), (0.92, 0.80, 0.80), 0.16)
        cr = s["cr"]
        if s["skin"] == "facets":
            return self.crystal(p)
        d = ellipsoid(p, v3(0, s["cy"], 0.08), cr)
        jaw = ellipsoid(p, v3(0, -0.36, -0.10), (s["jw"], 0.52, 0.66))
        d = su(d, jaw, 0.42)
        if s["chin"] > 0.03:
            d = su(d, sphere(q, v3(0.05, -0.76, -0.50), s["chin"]), 0.22)
        if s["cheek"] > 0:
            d = su(d, ellipsoid(q, v3(s["jw"] * 0.86, -0.13, -0.56), (0.17, s["cheek"], 0.15), rot_xyz(0, -35, -18)), 0.20)
        # temples pinch in a little
        d = ss(d, ellipsoid(q, v3(cr[0] * 1.10, 0.18, -0.40), (0.20, 0.26, 0.24)), 0.22)
        d = su(d, cone(p, v3(0, -0.62, 0.16), v3(0, -1.6, 0.26), s["neck"], s["neck"] * 1.12), 0.20)
        return d

    def crystal(self, p):
        """A cut gem: planes at scattered angles round an egg."""
        s = self.s
        g = np.random.default_rng(4)
        d = np.full(len(p), -9.0, F)
        n = 34
        for i in range(n):
            y = 1 - 2 * (i + 0.5) / n
            a = i * 2.39996 + g.uniform(-0.15, 0.15)
            r = np.sqrt(1 - y * y)
            nn = v3(np.sin(a) * r, y, np.cos(a) * r)
            sup = float(ln(nn * v3(0.80, 0.98, 0.82)))
            d = np.maximum(d, (p - v3(0, 0.02, 0.02)) @ nn - sup * g.uniform(0.95, 1.03))
        d = np.maximum(d, -9)
        return su(d, cone(p, v3(0, -0.6, 0.16), v3(0, -1.6, 0.26), 0.30, 0.34), 0.06)

    def mouth_y(self, x):
        """The line between the lips."""
        s = self.s
        return s["my"] + 0.10 * (np.abs(x) / max(s["mw"], 0.05)) ** 2 * s["mw"]

    def field(self, p):
        s = self.s
        q = mir(p)
        d = self.skull(p)
        if self.robot:
            return self.robot_field(p, q, d)
        # Brow, and lids round every eye.
        for c, r, ax in self.eyes:
            e = (q - c) @ ax                       # x along the slant, y up, z back
            if s["brow"] > 0:
                top = [c + ax @ v3(*o) * r for o in ((-1.15, 0.80, -0.35), (-0.3, 1.16, -0.62), (0.65, 1.08, -0.45), (1.35, 0.55, 0.05))]
                b = np.minimum.reduce([cone(q, top[i], top[i + 1], s["brow"] * (1.1 - 0.15 * i), s["brow"] * (0.95 - 0.15 * i)) for i in range(3)])
                d = su(d, b, 0.13)
            lid = sphere(q, c, r * 1.17)
            d = su(d, lid, 0.10)
            # bag under the eye, crease above
            under = ln(np.stack([e[:, 0] * 0.8, e[:, 1] + r * 1.28, e[:, 2] + r * 0.45], -1)) - r * 0.30
            d = su(d, under, 0.12) if s["fold"] > 0 else d
            crease = np.abs(ln(e / v3(1.12, 1.0, 1.0)) - r * 1.24) - r * 0.02
            d = np.where(e[:, 1] > r * 0.45, ss(d, np.maximum(crease, e[:, 2] - r * 0.1), 0.05), d)
        d = self.nose(p, q, d)
        # Lips, then the mouth between them.
        mw, lp = s["mw"], s["lip"]
        t = np.clip(q[:, 0], 0, mw)
        ly = self.mouth_y(t)
        lz = self.mz + (0.30 if s["nose"] != "snout" else 0.62) * t * t + 0.0
        thick = lp * (1.0 - 0.72 * (t / mw) ** 2)
        if s["nose"] == "snout":
            lz = lz - 0.48 + 0.55 * t
        bow = 0.35 * lp * np.exp(-((q[:, 0] - 0.07) / 0.06) ** 2)
        for sg, big in ((1, 0.9), (-1, 1.15)):
            c = np.stack([t, ly + sg * (thick * 0.95 + 0.012) + (bow if sg > 0 else 0), lz + 0.012 + lp * 0.35], -1)
            d = su(d, ln(q - c) - thick * big, 0.045)
        slit = np.maximum(np.maximum(np.abs(q[:, 1] - ly) - 0.0145, q[:, 0] - mw * 0.97), np.maximum(q[:, 2] - lz - 0.36, lz - 0.3 - q[:, 2]))
        d = ss(d, slit, 0.018)
        d = ss(d, ellipsoid(p, v3(0, s["my"] + 0.01, self.mz + (0.30 if s["nose"] != "snout" else 0.02)), (mw * 0.88, 0.115, 0.24)), 0.02)
        # The fold from the nose to the corner of the mouth.
        if s["fold"] > 0:
            a, b = v3(0.15, -0.20, self.front(0.15, -0.20)), v3(mw + 0.09, s["my"] + 0.02, self.front(mw + 0.09, s["my"]))
            d = ss(d, cone(q, a, b, 0.006, 0.018 * s["fold"]), 0.07)
        d = self.extras(p, q, d)
        # Open the eyes: an almond, the ball's own room behind it.
        for c, r, ax in self.eyes:
            e = (q - c) @ ax
            o = s["open"]
            # two arcs meeting at the corners
            w = 1.02
            R = (w * w + o * o) / (2 * o)
            al = np.maximum(np.hypot(e[:, 0], e[:, 1] - (o - R) * r) - R * r, np.hypot(e[:, 0], e[:, 1] + (o * 0.82 - R) * r) - R * r)
            d = ss(d, np.maximum(al, e[:, 2] + r * 0.05), 0.018)
            d = ss(d, sphere(q, c, r * 1.025), 0.008)
        return d

    def nose(self, p, q, d):
        s = self.s
        k = s["nose"]
        if k == "slits":
            z = self.front(0, -0.17)
            d = su(d, cone(p, v3(0, 0.12, self.front(0, 0.12) + 0.05), v3(0, -0.17, z + 0.02), 0.045, 0.075), 0.13)
            d = ss(d, cone(q, v3(0.030, -0.135, z - 0.09), v3(0.062, -0.225, z - 0.05), 0.010, 0.017), 0.022)
        elif k == "button":
            z = self.front(0, -0.17)
            d = su(d, cone(p, v3(0, 0.14, self.front(0, 0.14) + 0.03), v3(0, -0.13, z - 0.045), 0.045, 0.070), 0.12)
            d = su(d, sphere(p, v3(0, -0.165, z - 0.085), 0.078), 0.06)
            d = su(d, ellipsoid(q, v3(0.085, -0.185, z - 0.035), (0.050, 0.048, 0.066)), 0.04)
            d = ss(d, ellipsoid(q, v3(0.050, -0.232, z - 0.075), (0.026, 0.026, 0.034)), 0.016)
        elif k == "big":
            z = self.front(0, -0.12)
            d = su(d, cone(p, v3(0, 0.16, self.front(0, 0.16)), v3(0, -0.16, z - 0.20), 0.09, 0.155), 0.14)
            d = su(d, ellipsoid(p, v3(0, -0.20, z - 0.24), (0.17, 0.155, 0.17)), 0.08)
            d = su(d, ellipsoid(q, v3(0.17, -0.22, z - 0.10), (0.095, 0.085, 0.12)), 0.06)
            d = ss(d, ellipsoid(q, v3(0.085, -0.335, z - 0.20), (0.045, 0.040, 0.055)), 0.03)
        elif k == "snout":
            z = self.front(0, -0.25)
            d = su(d, cone(p, v3(0, -0.16, z + 0.12), v3(0, -0.27, z - 0.40), 0.30, 0.205), 0.20)
            d = su(d, ellipsoid(q, v3(0.13, -0.38, z - 0.36), (0.155, 0.135, 0.19)), 0.07)
            d = su(d, cone(p, v3(0, -0.60, z + 0.05), v3(0, -0.565, z - 0.32), 0.17, 0.10), 0.10)
            d = su(d, ellipsoid(p, v3(0, -0.145, z - 0.575), (0.125, 0.092, 0.085)), 0.02)
            d = ss(d, ellipsoid(q, v3(0.055, -0.155, z - 0.655), (0.027, 0.024, 0.032)), 0.014)
            d = ss(d, cone(p, v3(0, -0.24, z - 0.62), v3(0, -0.44, z - 0.565), 0.008, 0.008), 0.03)
        return d

    def extras(self, p, q, d):
        s = self.s
        for a in s["acc"]:
            if a == "antennae":
                pts = bend(lambda t: (0.34 + 0.34 * t, 0.98 + 0.62 * t - 0.12 * t * t, -0.10 - 0.42 * t * t), 7)
                d = su(d, tube(q, pts, 0.070, 0.030), 0.10)
                d = su(d, sphere(q, v3(*pts[-1]), 0.085), 0.03)
            elif a == "earholes":
                d = su(d, ellipsoid(q, v3(0.86, -0.02, 0.05), (0.06, 0.14, 0.12)), 0.06)
                d = ss(d, ellipsoid(q, v3(0.93, -0.02, 0.02), (0.05, 0.07, 0.06)), 0.04)
            elif a == "fins":
                for k in range(3):
                    pts = [(0.78, 0.02 - 0.12 * k, 0.05), (1.08, 0.20 - 0.20 * k, 0.22), (1.26, 0.34 - 0.27 * k, 0.36)]
                    d = su(d, tube(q, pts, 0.055, 0.016), 0.05)
                web = np.abs((q[:, 2] - 0.05) - (q[:, 0] - 0.78) * 0.62) - 0.013
                area = np.maximum(np.hypot(q[:, 0] - 0.80, q[:, 1] + 0.05) - 0.46, 0.74 - q[:, 0])
                area = np.maximum(area, np.abs(q[:, 1] + 0.06) - 0.10 - (q[:, 0] - 0.78) * 0.52)
                d = su(d, np.maximum(web, area) * 0.8, 0.03)
            elif a == "crest":
                for k in range(5):
                    y0 = 0.96 - 0.10 * k * k * 0.35
                    z0 = -0.38 + 0.26 * k
                    pts = bend(lambda t: (0.0, y0 + (0.55 - 0.06 * k) * t, z0 + 0.42 * t * t + 0.10 * t), 5)
                    d = su(d, tube(p, pts, 0.085, 0.018), 0.07)
                    if k in (1, 2, 3):
                        pts = bend(lambda t: (0.26 + 0.14 * t, y0 - 0.08 + (0.36 - 0.05 * k) * t, z0 + 0.40 * t * t + 0.12 * t), 5)
                        d = su(d, tube(q, pts, 0.070, 0.016), 0.07)
            elif a == "horns":
                pts = bend(lambda t: (0.44 + 0.34 * np.sin(t * 1.9), 0.82 + 0.62 * t, -0.24 - 0.10 * t + 0.34 * t * t), 8)
                d = su(d, tube(q, pts, 0.135, 0.018), 0.05)
            elif a == "pointears":
                e = ellipsoid(q, v3(0.98, 0.10, 0.12), (0.30, 0.10, 0.045), rot_xyz(0, -38, 32))
                d = su(d, e, 0.06)
                d = ss(d, ellipsoid(q, v3(1.00, 0.11, 0.075), (0.21, 0.055, 0.035), rot_xyz(0, -38, 32)), 0.03)
            elif a == "bigears":
                e = ellipsoid(q, v3(1.10, 0.02, 0.14), (0.30, 0.24, 0.06), rot_xyz(0, -30, 14))
                d = su(d, e, 0.08)
                d = ss(d, ellipsoid(q, v3(1.12, 0.02, 0.08), (0.20, 0.15, 0.05), rot_xyz(0, -30, 14)), 0.05)
            elif a == "dogears":
                pts = bend(lambda t: (0.66 + 0.36 * np.sin(t * 2.0), 0.72 - 0.98 * t * t + 0.10 * t, 0.10 - 0.16 * t), 7)
                e = np.full(len(p), 9.0, F)
                for i in range(6):
                    a0, a1 = v3(*pts[i]), v3(*pts[i + 1])
                    w = 0.10 + 0.11 * np.sin((i + 0.5) / 6 * np.pi)
                    m = (q - a0) * v3(1.6, 1, 0.55)
                    e = su(e, cone(m, v3(0, 0, 0), (a1 - a0) * v3(1.6, 1, 0.55), w, w), 0.05)
                d = su(d, e * 0.7, 0.05)
            elif a == "plumes":
                pts = bend(lambda t: (0.26 + 0.52 * t, 0.84 + 0.72 * t - 0.28 * t * t, -0.36 - 0.22 * t), 7)
                d = su(d, tube(q, pts, 0.034, 0.014), 0.04)
                ax0, ax1 = v3(*pts[0]), v3(*pts[-1])
                for i in range(1, 7):
                    for sd in (-1, 1):
                        b = v3(*pts[i])
                        L = 0.24 * np.sin(np.pi * (i + 0.6) / 7.6)
                        tip = b + v3(sd * L * 0.75 + 0.05, L * (0.62 if sd < 0 else -0.10) + 0.05, 0.03)
                        d = su(d, cone(q, b, tip, 0.020, 0.008), 0.02)
            elif a == "ruff":
                for i in range(7):
                    an = -1.9 + i * 0.633
                    c = v3(np.sin(an) * 0.52, -1.02 + 0.05 * (i % 2), 0.12 - np.cos(an) * 0.46)
                    d = su(d, ellipsoid(p, c, (0.24, 0.24, 0.22)), 0.10)
            elif a == "crystals":
                for (x, y, z, l, w, tx) in ((0.50, 0.80, 0.0, 0.42, 0.12, 0.45), (0.22, 0.98, 0.10, 0.62, 0.13, 0.14), (0.72, 0.44, 0.16, 0.34, 0.10, 0.85)):
                    up = v3(tx, 1.0, 0.18)
                    up /= ln(up)
                    r = np.cross(up, v3(0, 0, 1))
                    r /= ln(r)
                    f = np.cross(r, up)
                    m = q - v3(x, y, z)
                    u, a1, b1 = m @ up, m @ r, m @ f
                    hexa = np.maximum.reduce([np.abs(a1), np.abs(a1 * 0.5 + b1 * 0.866), np.abs(a1 * 0.5 - b1 * 0.866)])
                    c = np.maximum(hexa - w * 0.86, (u - l) * 0.52 + hexa * 0.86)
                    d = np.minimum(d, np.maximum(c, -u - 0.3))
            elif a == "beard":
                for i, (x, r0, L, ph) in enumerate(((0.10, 0.085, 0.70, 0.0), (0.27, 0.095, 0.82, 1.3), (0.46, 0.10, 0.86, 2.2), (0.62, 0.09, 0.80, 3.7))):
                    pts = bend(lambda t: (x + 0.20 * t * x + 0.06 * np.sin(t * 5 + ph), -0.66 - L * t, -0.52 + 0.55 * x * x - 0.16 * np.sin(t * 3.1 + ph * 0.5)), 8)
                    d = su(d, tube(q, pts, r0, 0.030), 0.07)
            elif a == "mantlefins":
                e = ellipsoid(q, v3(0.74, 0.92, 0.16), (0.36, 0.26, 0.05), rot_xyz(0, -14, 48))
                d = su(d, e, 0.10)
            elif a == "fringe":
                rim = np.hypot(np.hypot(p[:, 0], p[:, 2] - 0.08) - 0.99, p[:, 1] - 0.10) - 0.085
                back = smooth(-0.55, -0.15, p[:, 2])
                d = np.where(back > 0, su(d, rim + (1 - back) * 0.2, 0.10), d)
                for i in range(13):
                    an = 0.95 + i * (2 * np.pi - 1.9) / 12
                    x, z = np.sin(an), 0.08 - np.cos(an)
                    pts = bend(lambda t: (x * (0.96 + 0.10 * np.sin(t * 6 + i)), 0.08 - (0.95 + 0.3 * (i % 3)) * t, z * 0.96 + 0.05 * np.sin(t * 5 + i * 2)), 7)
                    d = su(d, tube(p, pts, 0.060, 0.018), 0.05)
            elif a == "bubbles":
                g = np.random.default_rng(3)
                for i in range(13):
                    an, y = g.uniform(0.9, 5.4), g.uniform(-0.5, 1.0)
                    r = g.uniform(0.05, 0.13)
                    w = 0.78 * np.sqrt(max(0.05, 1 - (abs(y - 0.1) / 1.1) ** 2))
                    d = su(d, sphere(p, v3(np.sin(an) * w, y, -np.cos(an) * w), r), 0.05)
                pts = [(0.62, 0.0, -0.40), (0.66, -0.25, -0.44), (0.64, -0.42, -0.44)]
                d = su(d, tube(q, pts, 0.03, 0.07), 0.07)
            elif a == "tusks":
                z = self.mz
                w = s["mw"] * 0.80
                pts = bend(lambda t: (w + 0.07 * t, s["my"] - 0.05 + 0.34 * t, z - 0.045 + 0.30 * w * w - 0.07 * np.sin(t * 2.6)), 6)
                d = su(d, tube(q, pts, 0.058, 0.010), 0.012)
            elif a == "fangs":
                w = s["mw"] * 0.62
                pts = bend(lambda t: (w - 0.01 * t, s["my"] + 0.02 - 0.17 * t, self.mz - 0.035 + 0.30 * w * w - 0.02 * t), 4)
                d = su(d, tube(q, pts, 0.036, 0.006), 0.008)
            elif a == "feelers":
                pts = bend(lambda t: (0.20 + 0.48 * t, 0.92 + 0.66 * t - 0.40 * t * t, -0.44 - 0.40 * np.sin(t * 2.2)), 9)
                d = su(d, tube(q, pts, 0.042, 0.018), 0.04)
            elif a == "mandibles":
                pts = bend(lambda t: (0.42 - 0.02 * t - 0.26 * t * t, -0.50 - 0.38 * t, self.mz + 0.18 - 0.36 * np.sin(t * 1.9)), 7)
                d = su(d, tube(q, pts, 0.105, 0.022), 0.05)
        return d

    def robot_field(self, p, q, d):
        """Bleep-0: a machined housing with a lens, a speaker slot and bolts."""
        face = -0.78
        d = ss(d, rbox(p, v3(0, 0.0, face - 0.04), (0.76, 0.66, 0.075), 0.07), 0.015)
        c, r, _ = self.eyes[0]
        ring = np.hypot(p[:, 0] - c[0], p[:, 1] - c[1])
        hood = np.maximum(ring - r * 1.30, np.abs(p[:, 2] - face + 0.05) - 0.15)
        d = su(d, hood, 0.02)
        d = np.minimum(d, np.maximum(np.abs(ring - r * 1.18) - 0.035, np.abs(p[:, 2] - face + 0.16) - 0.09))
        d = ss(d, np.maximum(ring - r * 1.03, p[:, 2] + 0.45), 0.012)
        d = ss(d, rbox(p, v3(0, -0.52, face - 0.02), (0.36, 0.085, 0.11), 0.05), 0.015)
        for x in (0.86,):
            d = su(d, np.maximum(np.hypot(q[:, 1] - 0.02, q[:, 2] - 0.05) - 0.26, np.abs(q[:, 0] - 0.98) - 0.10), 0.02)
            d = ss(d, np.maximum(np.abs(np.hypot(q[:, 1] - 0.02, q[:, 2] - 0.05) - 0.17) - 0.02, 1.03 - q[:, 0]), 0.01)
        for x in (0.66,):
            for y in (0.58, -0.56):
                d = np.minimum(d, np.maximum(np.hypot(q[:, 0] - x, p[:, 1] - y) - 0.045, np.abs(p[:, 2] - face + 0.0) - 0.05))
        d = su(d, tube(p, [(0.45, 0.80, 0.1), (0.47, 1.02, 0.12), (0.50, 1.42, 0.16)], 0.045, 0.020), 0.03)
        d = su(d, sphere(p, v3(0.50, 1.46, 0.165), 0.065), 0.01)
        nk = np.hypot(p[:, 0], p[:, 2] - 0.18)
        neck = np.maximum(nk - 0.33 - 0.035 * np.sin(p[:, 1] * 42), np.abs(p[:, 1] + 1.15) - 0.45)
        return su(d, neck * 0.7, 0.02)

    # ------------------------------------------------ fine relief
    def detail(self, p):
        s = self.s
        q = mir(p)
        k = s["skin"]
        if self.robot:
            h = -0.010 * np.exp(-(np.abs(p[:, 0] - 0.30) / 0.008) ** 2) * (p[:, 2] > -0.6)
            h -= 0.010 * np.exp(-(np.abs(p[:, 1] - 0.36) / 0.008) ** 2) * (p[:, 2] > -0.6)
            h -= 0.010 * np.exp(-(np.abs(p[:, 2] - 0.20) / 0.008) ** 2)
            grille = (np.abs(p[:, 1] + 0.52) < 0.10) & (np.abs(p[:, 0]) < 0.36) & (p[:, 2] < -0.6)
            h += grille * 0.012 * np.sin(p[:, 0] * 150)
            h += (noise(p * v3(1, 14, 1), 9.0) - 0.5) * 0.0016 - 0.006 * (noise(p, 22.0) > 0.86)
            return h.astype(F)
        eye = np.full(len(p), 9.0, F)
        h = np.zeros(len(p), F)
        for c, r, ax in self.eyes:
            e = (q - c) @ ax
            de = ln(e) - r * 1.17
            eye = np.minimum(eye, de)
            # fine rings of folds round the eye
            rr = ln(e[:, :2])
            w = np.exp(-((rr - r * 1.32) / (r * 0.24)) ** 2) * (e[:, 2] < r * 0.4)
            h -= 0.0022 * w * (0.5 + 0.5 * np.sin(rr * 160 + 5 * noise(p, 7.0))) ** 3 * (1.0 if s["fold"] > 0 else 0.4)
        lipd = np.abs(q[:, 1] - self.mouth_y(np.clip(q[:, 0], 0, s["mw"])))
        lip = smooth(s["lip"] * 2.4, s["lip"] * 1.4, lipd) * smooth(s["mw"] * 1.05, s["mw"] * 0.9, q[:, 0]) * (p[:, 2] < self.mz + 0.18)
        if k in ("pores", "warts", "gaunt", "scales"):
            # forehead lines
            fw = smooth(0.34, 0.55, p[:, 1]) * smooth(0.95, 0.70, p[:, 1]) * smooth(-0.35, -0.6, p[:, 2])
            h -= 0.0045 * fw * (0.5 + 0.5 * np.sin(p[:, 1] * 62 + 2.5 * noise(p, 4.0) + 3 * q[:, 0] ** 2)) ** 4 * (0.6 if k == "pores" else 1.0)
        # lips: small upright creases
        h -= lip * 0.0022 * (0.5 + 0.5 * np.sin(p[:, 0] * 210 + 3 * noise(p, 20.0))) ** 3
        rest = 1 - lip
        if k in ("pores", "gaunt", "warts"):
            c1, c2 = cells(p, 30.0)
            h += rest * (np.minimum(c2 - c1, 0.4) * 0.0070 - 0.0042 * smooth(0.20, 0.05, c1))
            h += rest * (fbm(p, 9.0) - 0.5) * 0.016
            if k == "warts":
                w1, _ = cells(p, 5.0)
                h += rest * 0.050 * smooth(0.30, 0.05, w1) * smooth(-0.02, 0.10, eye)
            if k == "gaunt":
                h -= 0.010 * (1 - np.abs(2 * fbm(p * v3(1, 0.5, 1), 5.0) - 1)) ** 6
        elif k == "scales":
            c1, c2 = cells(p, 11.0)
            c3, c4 = cells(p, 36.0)
            big = smooth(0.0, 0.25, q[:, 0] - 0.18 + np.maximum(p[:, 1] - 0.25, 0))
            h += rest * (big * smooth(0.0, 0.22, c2 - c1) * 0.0095 + smooth(0.0, 0.25, c4 - c3) * 0.0032)
        elif k == "slime":
            h += rest * ((fbm(p, 4.0) - 0.5) * 0.030 + (noise(p, 24.0) - 0.5) * 0.004)
        elif k == "chitin":
            c1, c2 = cells(p, 24.0)
            h += (fbm(p, 7.0) - 0.5) * 0.010 - 0.006 * smooth(0.24, 0.05, c1)
            for y0 in (0.62, 0.88, -0.30):
                ln0 = np.abs(p[:, 1] - y0 + 0.22 * q[:, 0] ** 2)
                h -= 0.022 * np.exp(-(ln0 / 0.016) ** 2) * (p[:, 2] < 0.6)
            h -= 0.018 * np.exp(-(p[:, 0] / 0.013) ** 2) * (p[:, 1] > 0.15)
        elif k == "facets":
            h += (noise(p, 40.0) - 0.5) * 0.0015
        elif k == "fur":
            # strands that sweep back from the nose
            fl = p + (np.stack([noise(p, 3.0), noise(p + 7, 3.0), noise(p + 3, 3.0)], -1) - 0.5) * 0.30
            st = noise(fl * v3(1.0, 0.32, 0.5), 62.0) * 0.6 + noise(fl * v3(1.0, 0.25, 0.4), 120.0) * 0.4
            bare = 1.0
            if s["nose"] == "snout":
                z = self.front(0, -0.25)
                bare = smooth(0.0, 0.03, ellipsoid(p, v3(0, -0.145, z - 0.575), (0.125, 0.092, 0.085)) - 0.004)
                c1, c2 = cells(p, 34.0)
                h += (1 - bare) * np.minimum(c2 - c1, 0.3) * 0.016
            h += rest * bare * (st - 0.5) * 0.024 * smooth(-0.03, 0.05, eye)
        if "horns" in s["acc"]:
            hz = smooth(0.90, 1.0, p[:, 1]) * (q[:, 0] > 0.3)
            h += hz * 0.016 * np.sin(p[:, 1] * 70 + 3 * p[:, 2])
        return h.astype(F)

    def mask(self, p):
        """Where the second colour goes."""
        s = self.s
        q = mir(p)
        if self.robot:
            c, r, _ = self.eyes[0]
            ring = np.hypot(p[:, 0] - c[0], p[:, 1] - c[1])
            m = smooth(r * 1.34, r * 1.28, ring) * (p[:, 2] < -0.5)
            m = np.maximum(m, (np.abs(p[:, 0]) < 0.37) * (np.abs(p[:, 1] + 0.52) < 0.09) * (p[:, 2] > -0.80) * (p[:, 2] < -0.5))
            return 0.8 * np.maximum(m, smooth(1.36, 1.40, p[:, 1])).astype(F)
        lipd = np.abs(q[:, 1] - self.mouth_y(np.clip(q[:, 0], 0, s["mw"])))
        z_ok = p[:, 2] < self.mz + 0.16
        m = 0.85 * smooth(s["lip"] * 2.6, s["lip"] * 1.6, lipd) * smooth(s["mw"] * 1.08, s["mw"] * 0.94, q[:, 0]) * z_ok
        a = s["acc"]
        for c, r, ax in self.eyes:
            e = (q - c) @ ax
            m = np.maximum(m, 0.6 * smooth(r * 1.36, r * 1.10, ln(e)) * (e[:, 2] < 0))
        if "horns" in a:
            m = np.maximum(m, smooth(0.86, 0.96, p[:, 1]) * (q[:, 0] > 0.28) * smooth(0.02, -0.02, tube(q, bend(lambda t: (0.44 + 0.34 * np.sin(t * 1.9), 0.82 + 0.62 * t, -0.24 - 0.10 * t + 0.34 * t * t), 8), 0.135, 0.018) - 0.02))
        if "crest" in a:
            m = np.maximum(m, smooth(0.98, 1.30, p[:, 1]))
        if "fins" in a:
            m = np.maximum(m, smooth(0.92, 1.2, q[:, 0]))
        if s["nose"] == "snout":
            z = self.front(0, -0.25)
            m = np.maximum(m, smooth(0.012, 0.0, ellipsoid(p, v3(0, -0.145, z - 0.575), (0.125, 0.092, 0.085))))
            m = np.maximum(m, 0.6 * smooth(0.80, 0.95, q[:, 0]))
        if "mandibles" in a:
            m = np.maximum(m, smooth(-0.62, -0.78, p[:, 1]) * (p[:, 2] < -0.35) * (q[:, 0] > 0.06))
        if "beard" in a:
            m = np.maximum(m, 0.8 * smooth(-0.9, -1.4, p[:, 1]) * (p[:, 2] < 0.0))
        if "plumes" in a:
            m = np.maximum(m, smooth(0.95, 1.15, p[:, 1]))
        if "crystals" in a:
            m = np.maximum(m, smooth(0.80, 1.05, p[:, 1] + 0.3 * q[:, 0]))
        m = m * 0.8
        t = self.teeth_out(q)
        return np.maximum(m, smooth(0.006, 0.002, t)).astype(F)

    def teeth_out(self, q):
        """Distance to tusks and fangs (bone, not skin)."""
        s = self.s
        d = np.full(len(q), 9.0, F)
        z = self.mz
        if "tusks" in s["acc"]:
            w = s["mw"] * 0.80
            d = np.minimum(d, tube(q, bend(lambda t: (w + 0.07 * t, s["my"] - 0.05 + 0.34 * t, z - 0.045 + 0.30 * w * w - 0.07 * np.sin(t * 2.6)), 6), 0.058, 0.010))
        if "fangs" in s["acc"]:
            w = s["mw"] * 0.62
            d = np.minimum(d, tube(q, bend(lambda t: (w - 0.01 * t, s["my"] + 0.02 - 0.17 * t, z - 0.035 + 0.30 * w * w - 0.02 * t), 4), 0.036, 0.006))
        return d

    def weights(self, v, n):
        s = self.s
        q = mir(v)
        c = np.zeros((len(v), 4), F)
        if self.robot:
            return c
        mw = s["mw"]
        ly = self.mouth_y(np.clip(q[:, 0], 0, mw * 1.4))
        out = np.maximum(q[:, 0] - mw * 0.86, 0)
        span = 0.004 + out * 1.1
        low = smooth(0.5, -0.5, (v[:, 1] - ly) / np.maximum(span, 0.004))
        front = smooth(0.20, -0.35, v[:, 2])
        neck = smooth(-1.18, -0.86, v[:, 1])
        # The lips stay together at the corners, so an open mouth is round.
        corner = 0.5 * smooth(0.25, 1.0, q[:, 0] / mw) * np.exp(-((v[:, 1] - ly) / 0.17) ** 2)
        c[:, 0] = (low * (1 - corner) + (1 - low) * corner) * front * neck
        z0 = self.mz + 0.3 * mw * mw
        c[:, 1] = np.exp(-(((q[:, 0] - mw) / 0.20) ** 2 + ((v[:, 1] - self.mouth_y(mw)) / 0.17) ** 2)) * smooth(z0 + 0.45, z0 + 0.15, v[:, 2])
        for e, r, ax in self.eyes:
            d = (q - e) @ ax
            c[:, 2] = np.maximum(c[:, 2], np.exp(-(((d[:, 0]) / (r * 1.5)) ** 2 + ((d[:, 1] - r * 1.35) / (r * 0.55)) ** 2)) * (d[:, 2] < r))
        if "tusks" in s["acc"]:
            m = tube(q, bend(lambda t: (mw * 0.8 + 0.07 * t, s["my"] - 0.05 + 0.34 * t, self.mz - 0.045 + 0.30 * (mw * 0.8) ** 2 - 0.07 * np.sin(t * 2.6)), 6), 0.058, 0.010) < 0.006
            c[m, 0] = 1.0
            c[m, 1] *= 0.3
        if "fangs" in s["acc"]:
            w = mw * 0.62
            m = tube(q, bend(lambda t: (w - 0.01 * t, s["my"] + 0.02 - 0.17 * t, self.mz - 0.035 + 0.30 * w * w - 0.02 * t), 4), 0.036, 0.006) < 0.006
            c[m, 0] = 0.0
        c[:, 3] = 1 - sat(-self.field(v - n * 0.14) / 0.14)
        return c

    # ------------------------------------------------ gear: (field, colour, code) parts
    def gear(self):
        """Hard or cloth things worn; colour None = the pilot's trim colour.
        code: 0 matt, 0.35 metal, 0.7 glass, 1 glowing."""
        s = self.s
        out = []
        cr, cy = s.get("cr", (0.9,) * 3), s["cy"]
        for a in s["acc"]:
            if a == "goggles":
                y, r = 0.60, 0.205
                z = self.front(0.24, y)
                for x in (0.255,):
                    ax = v3(x * 0.55, 0.30, -1.0)
                    ax /= ln(ax)
                    c = v3(x, y, z + 0.03)

                    def rim(p, c=c, ax=ax):
                        m = mir(p) - c
                        u = m @ ax
                        w = ln(m - u[:, None] * ax)
                        return np.maximum(np.abs(w - r * 0.98) - 0.036, np.abs(u - 0.06) - 0.10) - 0.012

                    def lens(p, c=c, ax=ax):
                        m = mir(p) - c
                        u = m @ ax
                        w = ln(m - u[:, None] * ax)
                        return np.maximum(w - r * 0.96, np.abs(u - 0.09 + w * w * 0.7) - 0.014)
                    out += [(rim, (0.30, 0.31, 0.34), 0.35), (lens, None, 0.7)]

                def band(p):
                    d = np.abs(ellipsoid(p, v3(0, cy, 0.08), (cr[0] + 0.015, cr[1] + 0.015, cr[2] + 0.015))) - 0.016
                    return np.maximum(d, np.abs(p[:, 1] - 0.54 - 0.16 * p[:, 2] * -1) - 0.075)
                out.append((band, (0.06, 0.06, 0.07), 0.0))
            elif a == "cap":
                def crown(p):
                    d = ellipsoid(p, v3(0, 0.74, 0.10), (1.02, 0.36, 0.96))
                    d = su(d, ellipsoid(p, v3(0, 0.95, -0.16), (0.98, 0.20, 0.86), rot_xyz(-16)), 0.08)
                    return np.maximum(d, 0.60 + 0.13 * p[:, 2] - p[:, 1])

                def peak(p):
                    m = p - v3(0, 0.51, -0.66)
                    m = m @ rot_xyz(-20)
                    return np.maximum(np.hypot(m[:, 0] / 1.25, m[:, 2] - 0.12) - 0.56, np.abs(m[:, 1] + 0.10 * m[:, 0] ** 2) - 0.020) * 0.8

                def cord(p):
                    d = np.abs(np.hypot(p[:, 0] / 1.03, (p[:, 2] - 0.10) / 0.97) - 1.0) - 0.022
                    return np.maximum(d, np.abs(p[:, 1] - 0.645 - 0.13 * p[:, 2]) - 0.050) * 0.8

                def badge(p):
                    m = p - v3(0, 0.90, -0.955)
                    m = m @ rot_xyz(-10)
                    a5 = np.arctan2(m[:, 0], m[:, 1])
                    r5 = np.hypot(m[:, 0], m[:, 1])
                    return np.maximum(r5 * (1 + 0.32 * np.cos(a5 * 5 + np.pi)) - 0.125, np.abs(m[:, 2]) - 0.045) * 0.7
                out += [(crown, (0.075, 0.085, 0.125), 0.0), (peak, (0.02, 0.02, 0.025), 0.7), (cord, (0.85, 0.62, 0.2), 0.35), (badge, (0.95, 0.72, 0.25), 0.35)]
            elif a == "rings":
                def ear(p):
                    q = mir(p) - v3(s["cr"][0] * 0.98, -0.34, 0.0)
                    return np.hypot(np.hypot(q[:, 1], q[:, 2]) - 0.12, q[:, 0]) - 0.018
                out.append((ear, (0.95, 0.72, 0.28), 0.35))
            elif a == "scarf":
                def scarf(p):
                    w = np.hypot(p[:, 0] * 0.92, p[:, 2] - 0.12)
                    d = np.hypot(w - 0.60, (p[:, 1] + 1.05 + 0.10 * np.cos(np.arctan2(p[:, 0], -p[:, 2]))) * 0.75) - 0.16
                    an = np.arctan2(p[:, 0], p[:, 2])
                    return (d + 0.024 * np.sin(p[:, 1] * 26 + an * 2.2 + 2 * noise(p, 3.0))) * 0.75

                def bow(p):
                    q = mir(p) - v3(0.17, 1.03, -0.10)
                    return ellipsoid(q, v3(0, 0, 0), (0.17, 0.12, 0.07), rot_xyz(0, 0, 18)) * 0.8
                out += [(scarf, None, 0.0), (bow, None, 0.0)]
            elif a == "hood":
                def hood(p):
                    d = np.abs(ellipsoid(p, v3(0, 0.10, 0.20), (1.05, 1.18, 1.16))) - 0.035
                    d = np.maximum(d, -ellipsoid(p, v3(0, -0.10, -1.05), (0.78, 1.02, 0.72)))
                    d = np.maximum(d, -1.25 - p[:, 1])
                    an = np.arctan2(p[:, 0], p[:, 1])
                    d = d + 0.020 * np.sin(an * 9 + 3 * noise(p, 2.2)) * smooth(-0.6, 0.2, p[:, 2])
                    edge = ellipsoid(p, v3(0, -0.10, -1.05), (0.78, 1.02, 0.72))
                    lipr = np.hypot(edge, np.abs(ellipsoid(p, v3(0, 0.10, 0.20), (1.05, 1.18, 1.16)))) - 0.055
                    return su(d, np.maximum(lipr, -1.25 - p[:, 1]), 0.03) * 0.75
                out.append((hood, (0.035, 0.037, 0.065), 0.0))
            elif a == "antennae":
                tip = v3(0.68, 0.98 + 0.50, -0.52)
                out.append((lambda p: sphere(mir(p), tip, 0.105), None, 1.0))
            elif a == "feelers":
                pts = bend(lambda t: (0.20 + 0.48 * t, 0.92 + 0.66 * t - 0.40 * t * t, -0.44 - 0.40 * np.sin(t * 2.2)), 9)
                out.append((lambda p: ellipsoid(mir(p), v3(*pts[-1]), (0.045, 0.045, 0.045)), None, 1.0))
        if self.robot:
            out.append((lambda p: sphere(p, v3(0.50, 1.46, 0.165), 0.075), None, 1.0))
        return out

    def build(self):
        st, px, tr = (0.022, 256, 5000) if FAST else (0.0135, 512, 5200)
        lo, hi = [-1.45, -1.62, -1.62], [1.45, 1.75, 1.30]
        m, tex = build(self.field, self.detail, (lo, hi), st, max(tr, self.s.get("tris", 0)), px, mask=self.mask, colour=self.weights, reach=0.22, eps=0.006)
        out = {"Head": m}
        gs = []
        for f, col, code in self.gear():
            v, fc = surface(f, lo, hi, st * 0.9)
            v, fc = simplify(v, fc, int(np.clip(len(fc) * 0.06, 300, 2600)))
            n = grad(f, v, 0.008)
            c = np.zeros((len(v), 4), F)
            c[:, :3] = col if col is not None else (0, 0, 0)
            c[:, 3] = code * 0.4 + (0.5 if col is None else 0.0)
            gs.append((v, fc, n, c))
        if gs:
            off = np.cumsum([0] + [len(g[0]) for g in gs])
            v = np.concatenate([g[0] for g in gs])
            ao = openness(lambda p: np.minimum(self.field(p), np.minimum.reduce([g[0](p) for g in self.gear()])), v, np.concatenate([g[2] for g in gs]), 0.2)
            out["Gear"] = {"v": v, "f": np.concatenate([g[1] + o for g, o in zip(gs, off)]), "n": np.concatenate([g[2] for g in gs]),
                           "uv": np.stack([ao, np.zeros_like(ao)], -1), "t": np.tile(v3(1, 0, 0, 1), (len(v), 1)), "c": np.concatenate([g[3] for g in gs])}
        tex.save(f"{OUT}/{self.name}.png", optimize=True)
        write_glb(f"{OUT}/{self.name}.glb", out)
        eyes = []
        for c, r, ax in self.eyes:
            for sx in ((1, -1) if c[0] > 0.05 else (1,)):
                eyes.append({"at": [round(float(c[0] * sx), 4), round(float(c[1]), 4), round(float(c[2]), 4)], "r": round(float(r), 4),
                             "yaw": round(float(np.arctan2(-c[0] * sx * 0.42, 1.0)), 4), "slant": self.s["slant"] * sx if c[0] > 0.05 else 0})
        return self.name, {"eyes": eyes, "open": self.s["open"], "mouth": [round(self.s["my"], 4), round(self.mz, 4), self.s["mw"]], "snout": self.s["nose"] == "snout", "robot": self.robot}


# ---------------------------------------------------------------- shared parts
def bust():
    """Suit collar and shoulders with the harness, and the seat behind."""
    def torso(p):
        q = mir(p)
        d = ellipsoid(p, v3(0, -2.30, 0.30), (1.18, 0.98, 0.70))
        d = su(d, ellipsoid(q, v3(1.05, -1.98, 0.28), (0.46, 0.42, 0.46)), 0.30)
        d = su(d, cone(q, v3(1.22, -2.1, 0.22), v3(1.40, -3.1, -0.05), 0.36, 0.33), 0.12)
        w = np.hypot(p[:, 0], (p[:, 2] - 0.20))
        d = su(d, np.hypot(w - 0.50, (p[:, 1] + 1.42) * 0.8) - 0.125, 0.06)
        d = su(d, np.hypot(w - 0.53, (p[:, 1] + 1.60)) - 0.085, 0.03)
        st = np.abs(q[:, 0] - 0.55 - (p[:, 1] + 2.2) * 0.10) - 0.115
        strap = np.maximum(st, np.abs(ellipsoid(p, v3(0, -2.30, 0.30), (1.24, 1.05, 0.76))) - 0.05)
        d = np.minimum(d, np.maximum(strap, p[:, 2] - 0.6))
        return d

    def det(p):
        q = mir(p)
        h = 0.012 * (1 - np.abs(np.sin(p[:, 1] * 7 + q[:, 0] * 5 + 5 * fbm(p, 1.6)))) ** 3
        h += 0.007 * (1 - np.abs(np.sin(q[:, 0] * 11 - p[:, 1] * 4 + 6 * fbm(p, 2.3)))) ** 4
        h -= 0.020 * np.exp(-(p[:, 0] / 0.018) ** 2) * (p[:, 2] < 0)
        h += 0.012 * np.exp(-(np.abs(p[:, 0]) - 0.045) ** 2 / 0.00012) * (np.sin(p[:, 1] * 90) > -0.2) * (p[:, 2] < 0)
        h += 0.0012 * (np.sin(p[:, 0] * 260) + np.sin(p[:, 1] * 260))
        return h.astype(F)

    def msk(p):
        w = np.hypot(p[:, 0], (p[:, 2] - 0.20))
        ring = smooth(0.13, 0.10, np.hypot(w - 0.53, (p[:, 1] + 1.60)))
        q = mir(p)
        pipe = smooth(0.030, 0.020, np.abs(q[:, 0] - 0.86 - 0.16 * np.sin(p[:, 1] * 2)))
        return sat(ring + pipe * (p[:, 2] < 0.2)).astype(F)

    def seat(p):
        d = rbox(p, v3(0, -0.35, 1.45), (0.80, 0.72, 0.24), 0.22)
        d = ss(d, rbox(p, v3(0, -0.35, 1.18), (0.50, 0.46, 0.06), 0.05), 0.12)
        return su(d, rbox(p, v3(0, -2.4, 1.35), (1.35, 1.25, 0.30), 0.26), 0.10)
    print("bust")
    m, t = build(torso, det, ([-1.95, -3.0, -0.75], [1.95, -1.15, 1.15]), 0.034 if FAST else 0.022, 3200, 256 if FAST else 512, mask=msk, reach=0.25, eps=0.008)
    t.save(f"{OUT}/bust.png", optimize=True)
    m2, _ = build(seat, lambda p: np.zeros(len(p), F), ([-1.6, -3.2, 0.8], [1.6, 0.6, 2.0]), 0.04, 2400, 128, reach=0.3, eps=0.01)
    write_glb(f"{OUT}/bust.glb", {"Bust": m, "Seat": m2})


def mouth():
    """Teeth and tongue for a mouth 1 wide each side. Colour R jaw, G gum, B tongue."""
    def arch(p, y, sg):
        d = np.full(len(p), 9.0, F)
        for i in range(-5, 6):
            a = i * 0.235
            c = v3(np.sin(a) * 0.92, y, 0.92 - np.cos(a) * 0.92)
            r = rot_xyz(0, -np.degrees(a), 0)
            w = 0.105 if abs(i) != 2 else 0.115
            tall = 0.17 if abs(i) != 2 else 0.22
            d = np.minimum(d, rbox(p, c + v3(0, -sg * (tall - 0.17), 0), (w, tall, 0.065), 0.055, r))
        return d

    def gum(p, y):
        w = np.hypot(p[:, 0], p[:, 2] - 0.92)
        g = np.hypot(np.maximum(np.abs(w - 0.90) - 0.02, 0), p[:, 1] - y) - 0.13
        return np.maximum(g, p[:, 2] - 0.75)
    up = lambda p: np.minimum(arch(p, 0.10, 1), gum(p, 0.36))      # noqa: E731
    dn = lambda p: np.minimum(arch(p, -0.30, -1), gum(p, -0.56))   # noqa: E731
    tg = lambda p: su(ellipsoid(p, v3(0, -0.42, 0.55), (0.52, 0.16, 0.55)), ellipsoid(p, v3(0, -0.40, 0.22), (0.38, 0.12, 0.25)), 0.1)  # noqa: E731
    parts = []
    for f, r, tongue, gy in ((up, 0.0, 0, 0.27), (dn, 1.0, 0, -0.47), (tg, 1.0, 1, 0)):
        v, fc = surface(f, [-1.2, -0.8, -0.2], [1.2, 0.6, 1.2], 0.035)
        v, fc = simplify(v, fc, 900 if not tongue else 260)
        n = grad(f, v, 0.012)
        c = np.zeros((len(v), 4), F)
        c[:, 0] = r
        c[:, 1] = 0 if tongue else (smooth(gy - 0.03, gy + 0.03, v[:, 1]) if r == 0 else smooth(gy + 0.03, gy - 0.03, v[:, 1]))
        c[:, 2] = tongue
        c[:, 3] = 1
        parts.append((v, fc, n, c))
    off = np.cumsum([0] + [len(g[0]) for g in parts])
    v = np.concatenate([g[0] for g in parts])
    write_glb(f"{OUT}/mouth.glb", {"Mouth": {"v": v, "f": np.concatenate([g[1] + o for g, o in zip(parts, off)]), "n": np.concatenate([g[2] for g in parts]),
                                             "uv": np.zeros((len(v), 2), F), "t": np.tile(v3(1, 0, 0, 1), (len(v), 1)), "c": np.concatenate([g[3] for g in parts])}})


def one(name):
    if name == "bust":
        bust()
        return None
    if name == "mouth":
        mouth()
        return None
    r = Head(name).build()
    print(name, "done", flush=True)
    return r


def main():
    os.makedirs(OUT, exist_ok=True)
    names = [a for a in sys.argv[1:] if not a.startswith("-")] or ["bust", "mouth", *SPEC]
    path = "content/heads.json"
    info = json.load(open(path)) if os.path.exists(path) else {}
    with ProcessPoolExecutor(4) as ex:
        for r in ex.map(one, names):
            if r:
                info[r[0]] = r[1]
    json.dump(info, open(path, "w"), indent=1, sort_keys=True)


if __name__ == "__main__":
    main()
