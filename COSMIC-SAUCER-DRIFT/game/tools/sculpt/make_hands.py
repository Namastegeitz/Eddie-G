#!/usr/bin/env python3
"""The alien driver's right hand on the yoke's grip, and the suit's sleeve.

  python3 tools/sculpt/make_hands.py [--fast]     (run from game/)

Writes assets/cockpit/hand.glb (Hand, Sleeve) with hand.png and sleeve.png
(see sculpt.py for the layout). The left hand is the same one mirrored in the game.

Hand space: origin at the middle of the grip, y up along it, x away from the
yoke's hub, z towards the driver (Godot's axes, metres in the cabin).
Vertex colour of the hand: R how far along its finger (bend weight),
G which finger (0.25 thumb, 0.5 trigger finger, 0.75, 1.0), B how thin the
flesh is (light shines through), A 1. Texture A: nail.
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from sculpt import *   # noqa: E402,F403

FAST = "--fast" in sys.argv
OUT = "assets/cockpit"
GR = (0.0255, 0.0310)                       # the grip's half thickness, x and z


def ring(deg, y, out=0.0):
    """A point round the grip: 0 deg = outer side, 90 = ahead, 180 = hub side."""
    a = np.radians(deg)
    return v3(np.cos(a) * (GR[0] + 0.0118 + out), y, -np.sin(a) * (GR[1] + 0.0118 + out))


# The sleeve: a line from the cuff to past the elbow.
ELBOW = v3(-0.060, -0.290, 0.470)
CUFF = v3(0.0435, -0.0345, 0.124)
AX = (ELBOW - CUFF) / ln(ELBOW - CUFF)
WRIST = v3(0.049, -0.018, 0.098)
# finger: joints from knuckle to tip, and thickness at each
FINGERS = [
    ([v3(0.043, 0.010, 0.076), v3(0.031, 0.047, 0.066), v3(0.012, 0.077, 0.058), v3(-0.010, 0.097, 0.047)], [0.0150, 0.0125, 0.0098, 0.0092]),
    ([v3(0.049, 0.050, 0.006), ring(48, 0.066, 0.011), ring(98, 0.075, 0.007), ring(150, 0.073, 0.002), ring(172, 0.070, 0.000)], [0.0130, 0.0108, 0.0094, 0.0086, 0.0088]),
    ([v3(0.053, 0.020, 0.000), ring(44, 0.031, 0.012), ring(98, 0.036, 0.003), ring(158, 0.032, 0.000), ring(204, 0.028, 0.000)], [0.0132, 0.0112, 0.0097, 0.0090, 0.0092]),
    ([v3(0.050, -0.014, 0.004), ring(42, -0.012, 0.010), ring(96, -0.010, 0.002), ring(156, -0.013, 0.000), ring(200, -0.016, 0.000)], [0.0125, 0.0104, 0.0090, 0.0084, 0.0086]),
]


def finger(p, js, rs):
    d = np.full(len(p), 9.0, F)
    for k in range(len(js) - 1):
        d = su(d, cone(p, js[k], js[k + 1], rs[k], rs[k + 1]), 0.003)
    for k in range(1, len(js) - 1):                      # bony joints
        d = su(d, sphere(p, js[k], rs[k] * 1.09), 0.005)
    # a soft round pad at the end
    tip = js[-1] + (js[-1] - js[-2]) / ln(js[-1] - js[-2]) * 0.002
    d = su(d, sphere(p, tip, rs[-1] * 1.13), 0.006)
    return d


def nail_place(k):
    """Centre, forward, outward of finger k's nail."""
    js, rs = FINGERS[k]
    fwd = js[-1] - js[-2]
    fwd /= ln(fwd)
    mid = js[-1]
    out = v3(mid[0], 0, mid[2]) if k else v3(0.35, 0.35, 1.0)
    out = out - fwd * (out @ fwd)
    out /= ln(out)
    return mid + out * rs[-1] * 0.86 + fwd * 0.003, fwd, out, rs[-1]


def nails(p):
    d = np.full(len(p), 9.0, F)
    for k in range(4):
        c, fwd, out, r = nail_place(k)
        rot = np.stack([np.cross(out, fwd), out, fwd], -1).astype(F)
        d = np.minimum(d, ellipsoid(p, c, (r * 0.66, r * 0.34, r * 1.12), rot))
    return d


def hand(p):
    # The palm: long bones from the wrist to the knuckles, flesh between.
    d = cone(p, WRIST, v3(0.050, 0.012, 0.050), 0.0225, 0.0190)
    for js, rs in FINGERS[1:]:
        d = su(d, cone(p, WRIST + (js[0] - WRIST) * 0.25, js[0], 0.0160, rs[0] * 1.02), 0.016)
    d = su(d, ellipsoid(p, v3(0.046, 0.016, 0.034), (0.0165, 0.036, 0.040)), 0.012)
    d = su(d, cone(p, WRIST, CUFF + AX * 0.022, 0.0205, 0.0265), 0.014)
    d = su(d, sphere(p, WRIST + v3(0.012, 0.010, 0.004), 0.0125), 0.012)       # wrist bone
    # The ball of the thumb and the web to the first finger.
    d = su(d, ellipsoid(p, v3(0.040, 0.012, 0.070), (0.017, 0.026, 0.024), rot_xyz(20, 0, 20)), 0.014)
    d = su(d, cone(p, FINGERS[0][0][1], v3(0.047, 0.042, 0.022), 0.0085, 0.0100), 0.020)
    for k, (js, rs) in enumerate(FINGERS):
        d = su(d, finger(p, js, rs), 0.010 if k == 0 else 0.0065)
    # Knuckles and tendons standing out on the back of the hand.
    for js, rs in FINGERS[1:]:
        kn = js[0] + v3(0.0055, 0.002, 0.0)
        d = su(d, sphere(p, kn, rs[0] * 0.92), 0.008)
        d = su(d, cone(p, WRIST + v3(0.017, 0.004, -0.02), kn + v3(0.0035, 0, 0.006), 0.0040, 0.0042), 0.009)
    n = nails(p)
    d = su(d, n - 0.0002, 0.0012)
    return d


VEINS = [[v3(0.069, -0.010, 0.085), v3(0.069, 0.012, 0.062), v3(0.068, 0.026, 0.040), v3(0.063, 0.036, 0.018)],
         [v3(0.071, 0.012, 0.062), v3(0.070, 0.000, 0.040), v3(0.066, 0.004, 0.018)],
         [v3(0.060, 0.006, 0.100), v3(0.055, 0.028, 0.078), v3(0.052, 0.040, 0.055), v3(0.054, 0.050, 0.030)],
         [v3(0.066, -0.022, 0.104), v3(0.069, -0.010, 0.085)]]


def hand_detail(p):
    """Fine relief: folds over the joints, veins, creases, pores."""
    h = np.zeros(len(p), F)
    wob = noise(p, 90.0) * 0.0035
    for js, rs in FINGERS:
        for k in range(1, len(js) - 1):
            ax = js[k + 1] - js[k - 1]
            ax /= ln(ax)
            q = p - js[k]
            s = q @ ax + wob
            near = sat(1 - np.abs(s) / 0.0085) * (ln(q) < rs[k] * 2.0)
            h -= near ** 0.7 * (0.5 + 0.5 * np.cos(s * 2 * np.pi / 0.0030)) ** 3 * 0.00055
        # faint rings along the whole finger
        a, b = js[-2], js[-1]
        s = along(p, a, b) * ln(b - a)
        d = cone(p, a, b, rs[-2], rs[-1])
        h -= (d < 0.004) * 0.00010 * (0.5 + 0.5 * np.cos((s + wob) * 2 * np.pi / 0.0021)) ** 4
    d = np.full(len(p), 9.0, F)
    bend = p + (np.stack([noise(p, 60.0), noise(p + 5, 60.0), noise(p + 9, 60.0)], -1) - 0.5) * 0.009
    for line in VEINS:
        for a, b in zip(line, line[1:]):
            q = bend - a
            ba = b - a
            t = np.clip((q @ ba) / (ba @ ba), 0, 1)
            d = np.minimum(d, ln(q - t[:, None] * ba))
    h += 0.0011 * np.exp(-(d / 0.0024) ** 2) * (p[:, 0] > 0.03)
    # Skin: a net of tiny creases with a pore here and there; none on nails.
    c1, c2 = cells(p, 560.0)
    skin = smooth(-0.0004, 0.0010, nails(p))
    h += (np.minimum(c2 - c1, 0.35) * 0.00040 + (noise(p, 240.0) - 0.5) * 0.00035) * skin
    # The groove round a nail.
    n = nails(p)
    h -= 0.0005 * np.exp(-((n - 0.0004) / 0.0004) ** 2)
    return h


def grip(p):
    return ellipsoid(p, v3(0, 0, 0), (GR[0], 0.5, GR[1]))


def hand_colour(v, n):
    c = np.zeros((len(v), 4), F)
    best = np.full(len(v), 9.0, F)
    for k, (js, rs) in enumerate(FINGERS):
        tot = sum(float(ln(b - a)) for a, b in zip(js, js[1:]))
        run = 0.0
        for i in range(len(js) - 1):
            a, b = js[i], js[i + 1]
            d = cone(v, a, b, rs[i], rs[i + 1])
            t = np.clip(along(v, a, b), 0, 1) * float(ln(b - a))
            m = d < best
            best = np.where(m, d, best)
            c[:, 0] = np.where(m, smooth(0.04, 0.75, (run + t) / tot), c[:, 0])
            c[:, 1] = np.where(m, 0.25 * (k + 1), c[:, 1])
            run += float(ln(b - a))
    far = best > 0.006
    c[far, 0] *= sat(1 - (best[far] - 0.006) / 0.004)
    thin = 1 - sat(-hand(v - n * 0.011) / 0.011)
    c[:, 2] = thin
    c[:, 3] = 1
    return c


# ---------------------------------------------------------------- sleeve
# Folds pinch where cloth is pushed together.
SIDE = np.cross(AX, v3(0, 1, 0))
SIDE /= ln(SIDE)
TOP = np.cross(SIDE, AX)


def sleeve(p):
    t = along(p, CUFF, ELBOW)
    r = 0.0335 + 0.0225 * smooth(0.0, 0.75, t)
    q = p - CUFF
    s = q @ AX
    c = np.clip(s, 0.0, 0.47)
    d = ln(q - c[:, None] * AX) - r
    # Big soft folds (the fine ones are in the detail).
    ang = np.arctan2(q @ TOP, q @ SIDE)
    w = s * 62.0 + 1.5 * np.sin(ang * 2 + 1.0) + 5.0 * noise(p, 14.0)
    amp = 0.0036 * (0.35 + smooth(0.02, 0.0, np.abs(s - 0.03) - 0.02) + 0.9 * smooth(0.28, 0.42, s))
    d = d - amp * np.sin(w) * smooth(0.0, 0.02, s)
    return np.maximum(d * 0.8, -(s - 0.002))


def sleeve_detail(p):
    q = p - CUFF
    s = q @ AX
    ang = np.arctan2(q @ TOP, q @ SIDE)
    warp = fbm(p, 26.0) * 7.0
    f1 = 1 - np.abs(np.sin(s * 120.0 + ang * 1.7 + warp))
    f2 = 1 - np.abs(np.sin(s * 210.0 - ang * 2.6 + warp * 1.6 + 2.0))
    h = 0.0019 * f1 ** 3 + 0.0010 * f2 ** 4
    # weave
    h += 0.00012 * (np.sin(s * 5200.0) + np.sin(ang * 0.045 * 5200.0))
    # a flat-felled seam along the top, two rows of stitches
    for at, wd in ((1.95, 0.0045),):
        a = (ang - at) * 0.045
        h = h * smooth(0.0, wd * 1.5, np.abs(a)) + 0.0012 * smooth(wd, wd * 0.7, np.abs(a))
        for o in (-0.0026, 0.0026):
            st = np.exp(-((a - o) / 0.0006) ** 2) * (np.sin(s * 2 * np.pi / 0.006) > -0.3)
            h += 0.0005 * st - 0.0003 * np.exp(-((a - o) / 0.0009) ** 2)
    return h


def sleeve_mask(p):
    """The coloured piping along the seam, and a band above the cuff."""
    q = p - CUFF
    s = q @ AX
    a = (np.arctan2(q @ TOP, q @ SIDE) - 1.95) * 0.045
    pipe = smooth(0.0022, 0.0016, np.abs(a))
    band = smooth(0.0045, 0.0038, np.abs(s - 0.150)) + smooth(0.0022, 0.0016, np.abs(s - 0.162))
    return sat(pipe + band)


def main():
    os.makedirs(OUT, exist_ok=True)
    print("hand")
    st, px = (0.0016, 512) if FAST else (0.0009, 1024)
    m1, t1 = build(hand, hand_detail, ((-0.062, -0.092, -0.075), (0.100, 0.125, 0.185)), st, 7000, px,
                   mask=lambda p: smooth(0.0005, 0.0, nails(p)), colour=hand_colour,
                   world=lambda p: np.minimum(hand(p), grip(p)), reach=0.025)
    t1.save(f"{OUT}/hand.png", optimize=True)
    print("sleeve")
    lo = np.minimum(CUFF, CUFF + AX * 0.50) - 0.075
    hi = np.maximum(CUFF, CUFF + AX * 0.50) + 0.075
    m2, t2 = build(sleeve, sleeve_detail, (lo, hi), 0.0045 if FAST else 0.0030, 3400, px, mask=sleeve_mask, reach=0.02)
    t2.save(f"{OUT}/sleeve.png", optimize=True)
    write_glb(f"{OUT}/hand.glb", {"Hand": m1, "Sleeve": m2})


if __name__ == "__main__":
    main()
