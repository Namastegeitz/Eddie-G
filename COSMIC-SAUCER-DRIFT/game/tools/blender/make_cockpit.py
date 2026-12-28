"""Builds the realistic cockpit (deck, screen frames, yoke, throttle, switches) and
bakes its light with Cycles.

  blender -b --factory-startup --python tools/blender/make_cockpit.py -- [--fast] [--preview out.png] [--nobake]
  (run from game/, after tools/gen_cockpit_tex.py)

Writes assets/cockpit/deck.glb and assets/cockpit/deck_light.png.
Sizes are the cockpit's "inner" units: the pilot's eye is the origin. P(x, up, fwd) is a point to the
right, above and ahead of the eye (Godot: x, y, -z). deck_light.png uses the second UV set:
R = open to the sky (ambient occlusion), G = light from the glow strips and keys, B = light from the
screens; each stored as a square root for finer darks. --fast: a quarter of the light samples (noisier).
Material names are the slots RealDeck (scripts/race/real_deck.gd) dresses per craft.
"""
import json
import math
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
FAST = "--fast" in ARGS
PREVIEW = ARGS[ARGS.index("--preview") + 1] if "--preview" in ARGS else ""
OUT = "assets/cockpit"
SIZE = 1024          # soft light needs no more; 2048 only adds minutes and download
SAMPLES = 24 if FAST else 96
SLOTS = ["panel", "dark", "metal", "leather", "trim", "rubber", "carbon", "strip", "key", "label", "red", "glass", "ink"]
# One surface in the game for everything solid: the slot's number travels in the vertex colour.
SOLID = ["panel", "dark", "metal", "leather", "trim", "rubber", "carbon", "key", "red", "glass"]
LAB = json.load(open(OUT + "/labels.json"))

# Screens: centre (x, up, fwd), size. RealDeck reads them from the node transforms.
SCREENS = {
    "main": ((0.0, -0.425, 0.88), (0.76, 0.36)),
    "map": ((-0.655, -0.405, 0.745), (0.30, 0.30)),
    "portrait": ((0.655, -0.405, 0.745), (0.30, 0.30)),
    "top": ((0.0, -0.212, 0.93), (0.60, 0.075)),
    "nav": ((-0.60, -0.205, 0.80), (0.34, 0.075)),
    "comms": ((0.60, -0.205, 0.80), (0.34, 0.075)),
}


def P(x, u, f):
    return Vector((x, f, u))


def face_eye(p, roll=0.0):
    """Matrix at p whose local x is right, y up and z towards the eye."""
    z = (-p).normalized()
    x = Vector((0, 0, 1)).cross(z).normalized()
    y = z.cross(x)
    m = Matrix((x, y, z)).transposed().to_4x4()
    m.translation = p
    return m @ Matrix.Rotation(roll, 4, "Z")


def frame(p, normal, up=Vector((0, 0, 1))):
    z = normal.normalized()
    x = up.cross(z)
    if x.length < 1e-4:
        x = Vector((1, 0, 0))
    x.normalize()
    m = Matrix((x, z.cross(x), z)).transposed().to_4x4()
    m.translation = p
    return m


class Kit:
    """Collects geometry into one mesh; every face knows its slot and its part."""

    def __init__(self):
        self.bm = bmesh.new()
        self.part_l = self.bm.faces.layers.int.new("part")
        self.uv = self.bm.loops.layers.uv.new("UVMap")
        self.fix_l = self.bm.faces.layers.int.new("fixuv")
        self.parts = []
        self.origin = {}
        self.cur = 0

    def part(self, name, m=None):
        if name not in self.parts:
            self.parts.append(name)
            self.origin[name] = (m or Matrix.Identity(4)).copy()
        self.cur = self.parts.index(name)

    def take(self, bm, slot, m=None):
        """Move a small bmesh in."""
        if m is not None:
            bm.transform(m)
            if m.to_3x3().determinant() < 0:
                bmesh.ops.reverse_faces(bm, faces=bm.faces)
        vmap = [self.bm.verts.new(v.co) for v in bm.verts]
        bm.verts.index_update()
        src_uv = bm.loops.layers.uv.active
        for f in bm.faces:
            try:
                nf = self.bm.faces.new([vmap[v.index] for v in f.verts])
            except ValueError:
                continue
            nf.material_index = SLOTS.index(slot)
            nf.smooth = True
            nf[self.part_l] = self.cur
            if src_uv:
                nf[self.fix_l] = 1
                for a, b in zip(nf.loops, f.loops):
                    a[self.uv].uv = b[src_uv].uv
        bm.free()

    # -------------------------------------------------- shapes
    def box(self, slot, m, size, bevel=0.006, seg=2):
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=1.0)
        for v in bm.verts:
            v.co = Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
        b = min(bevel, min(size) * 0.45)
        if b > 0:
            bmesh.ops.bevel(bm, geom=list(bm.edges), offset=b, segments=seg, profile=0.5, affect="EDGES")
        self.take(bm, slot, m)

    def lathe(self, slot, m, prof, n=16, knurl=0.0):
        """Profile [(radius, z)] turned about local z, outside facing out when z grows."""
        bm = bmesh.new()
        rings = []
        for r, z in prof:
            if r < 1e-6:
                rings.append([bm.verts.new((0, 0, z))])
            else:
                ring = []
                for k in range(n):
                    a = 2 * math.pi * k / n
                    rr = r * (1.0 - (knurl if k % 2 else 0.0))
                    ring.append(bm.verts.new((math.cos(a) * rr, math.sin(a) * rr, z)))
                rings.append(ring)
        for a, b in zip(rings, rings[1:]):
            for k in range(n):
                j = (k + 1) % n
                if len(a) == 1 and len(b) == 1:
                    continue
                if len(a) == 1:
                    bm.faces.new((a[0], b[k], b[j])[::-1] if False else (a[0], b[j], b[k])[::-1])
                elif len(b) == 1:
                    bm.faces.new((a[k], a[j], b[0]))
                else:
                    bm.faces.new((a[k], a[j], b[j], b[k]))
        self.take(bm, slot, m)

    def loft(self, slot, rings, closed=True, cap=False, m=None):
        """Skin between rings of points; closed rings wrap round."""
        bm = bmesh.new()
        vs = [[bm.verts.new(p) for p in r] for r in rings]
        n = len(rings[0])
        for a, b in zip(vs, vs[1:]):
            for k in range(n if closed else n - 1):
                j = (k + 1) % n
                bm.faces.new((a[k], a[j], b[j], b[k]))
        if cap:
            bm.faces.new(vs[0][::-1])
            bm.faces.new(vs[-1])
        self.take(bm, slot, m)

    def sweep(self, slot, pts, prof, up=Vector((0, 0, 1)), cap=True, scale=None):
        """Sweep a closed profile [(a, b)] along points."""
        rings = []
        for k, p in enumerate(pts):
            t = (pts[min(k + 1, len(pts) - 1)] - pts[max(k - 1, 0)]).normalized()
            x = t.cross(up).normalized()
            y = x.cross(t)
            s = scale[k] if scale else 1.0
            rings.append([p + x * a * s + y * b * s for a, b in prof])
        self.loft(slot, rings, True, cap)

    def tube(self, slot, pts, r, n=8, smooth=4):
        pts = curve(pts, smooth) if smooth > 1 else pts
        prof = [(math.cos(-2 * math.pi * k / n) * r, math.sin(-2 * math.pi * k / n) * r) for k in range(n)]
        self.sweep(slot, pts, prof[::-1])

    def label(self, name, m, h, slot="label"):
        """A flat label of height h, centred."""
        x, y, w, hh = LAB["at"][name]
        W, H = LAB["size"]
        a = w / hh * h
        bm = bmesh.new()
        uv = bm.loops.layers.uv.new("UVMap")
        vs = [bm.verts.new((sx * a / 2, sy * h / 2, 0.0012)) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        f = bm.faces.new(vs)
        for lp, (u, v) in zip(f.loops, ((x, y + hh), (x + w, y + hh), (x + w, y), (x, y))):
            lp[uv].uv = (u / W, 1.0 - v / H)
        self.take(bm, slot, m)

    # -------------------------------------------------- fittings
    def screw(self, m, r=0.005):
        self.lathe("metal", m, [(r, 0), (r, r * 0.35), (r * 0.82, r * 0.55), (r * 0.42, r * 0.55), (r * 0.36, r * 0.15), (0, r * 0.15)], 8)

    def rivet(self, m, r=0.004):
        self.lathe("metal", m, [(r, 0), (r * 0.8, r * 0.4), (0, r * 0.62)], 7)

    def knob(self, m, r=0.02, h=0.022, slot="dark", ticks=True):
        self.lathe("metal", m, [(r * 1.18, 0), (r * 1.18, 0.002), (r * 1.08, 0.004), (0, 0.004)], 20)
        self.lathe(slot, m, [(r, 0.004), (r, h * 0.75), (r * 0.9, h * 0.95), (r * 0.8, h), (0, h * 0.94)], 28, 0.06)
        self.box("strip", m @ Matrix.Translation((0, r * 0.55, h * 0.985)), (r * 0.12, r * 0.6, 0.002), 0.0)
        if ticks:
            self.label("ticks", m, r * 3.3)

    def toggle_base(self, m):
        self.lathe("metal", m, [(0.0125, 0), (0.0125, 0.004), (0.011, 0.006), (0.0085, 0.006), (0.0085, 0.010), (0.006, 0.011), (0, 0.011)], 6)

    def toggle_lever(self, m):
        self.lathe("metal", m, [(0.0035, 0), (0.0042, 0.02), (0.0058, 0.034), (0.0056, 0.039), (0.003, 0.0425), (0, 0.043)], 10)

    def toggle(self, m, on=False, tag=None):
        self.toggle_base(m)
        self.toggle_lever(m @ Matrix.Translation((0, 0, 0.008)) @ Matrix.Rotation(-0.42 if on else 0.42, 4, "X"))
        if tag:
            self.label(tag, m @ Matrix.Translation((0, 0.031, 0)), 0.0105)

    def key(self, m, w, h, tag=None, d=0.007):
        self.box("dark", m, (w + 0.007, h + 0.007, 0.004), 0.0015, 1)
        self.box("key", m @ Matrix.Translation((0, 0, d * 0.5)), (w, h, d), 0.003, 2)
        if tag:
            self.label(tag, m @ Matrix.Translation((0, 0, d - 0.0002)), h * 0.5, "ink")

    def plate(self, m, w, h, slot="panel", d=0.006, screws=True):
        self.box(slot, m, (w, h, d), 0.0022, 2)
        if screws:
            for sx in (-1, 1):
                for sy in (-1, 1):
                    self.screw(m @ Matrix.Translation((sx * (w / 2 - 0.012), sy * (h / 2 - 0.012), d / 2)), 0.0045)

    def dial(self, m, r=0.045):
        """A real round gauge: bezel, recessed face, glass. The needle is a moving part."""
        self.lathe("metal", m, [(r * 1.25, -0.004), (r * 1.25, 0.006), (r * 1.18, 0.011), (r * 1.04, 0.011), (r, 0.006), (r, -0.004), (0, -0.004)], 32)
        self.lathe("dark", m, [(r * 0.99, -0.003), (0, -0.003)], 24)
        self.label("dial", m @ Matrix.Translation((0, 0, -0.0025)), r * 1.95)


def curve(pts, k):
    """Catmull-Rom through points, k steps each."""
    out = []
    n = len(pts)
    for i in range(n - 1):
        p0, p1, p2, p3 = pts[max(i - 1, 0)], pts[i], pts[i + 1], pts[min(i + 2, n - 1)]
        for j in range(k):
            t = j / k
            out.append(0.5 * ((2 * p1) + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (3 * p1 - p0 - 3 * p2 + p3) * t ** 3))
    out.append(pts[-1])
    return out


def rrect(w, h, r, n=5, cx=0.0, cy=0.0):
    """Rounded rectangle, counter-clockwise."""
    out = []
    for qx, qy, a0 in ((1, 1, 0), (-1, 1, 90), (-1, -1, 180), (1, -1, 270)):
        for k in range(n + 1):
            a = math.radians(a0 + 90 * k / n)
            out.append((cx + qx * (w / 2 - r) + math.cos(a) * r, cy + qy * (h / 2 - r) + math.sin(a) * r))
    return out


# ---------------------------------------------------------------- the deck
def lip(x):
    """The cowl's edge over the instruments: (up, fwd)."""
    a = abs(x)
    f = 0.985 - 0.40 * x * x
    u = -0.150 - 0.012 * math.cos(min(a / 0.42, 1.0) * math.pi) * (1 if a < 0.42 else 1) - 0.03 * max(0.0, a - 0.6)
    return u, f


# The instrument wall behind the screens: (up, how far behind the cowl's edge).
WALL = [(-0.18, 0.10), (-0.30, 0.055), (-0.46, -0.012), (-0.60, -0.072), (-0.665, -0.098)]


def T(x, y, z=0.0):
    return Matrix.Translation((x, y, z))


def build():
    k = Kit()
    k.part("Deck")
    cols = 57
    xs = [-1.02 + 2.04 * i / (cols - 1) for i in range(cols)]
    # Cowl: leather over a soft roll, a stitched seam, then a satin top running forward.
    lea, top, under = [], [], []
    for x in xs:
        u, f = lip(x)
        lea.append([P(x, u - 0.030, f + 0.085), P(x, u - 0.030, f + 0.02), P(x, u - 0.026, f + 0.004), P(x, u - 0.013, f - 0.006),
                    P(x, u + 0.004, f - 0.002), P(x, u + 0.014, f + 0.012), P(x, u + 0.020, f + 0.035), P(x, u + 0.0235, f + 0.058),
                    P(x, u + 0.0195, f + 0.063), P(x, u + 0.0235, f + 0.068), P(x, u + 0.026, f + 0.10), P(x, u + 0.026, f + 0.150),
                    P(x, u + 0.018, f + 0.156)])
        top.append([P(x, u + 0.018, f + 0.154), P(x, u + 0.019, f + 0.162), P(x, u + 0.017, f + 0.30), P(x, u - 0.02, f + 0.48), P(x, u - 0.10, f + 0.68)])
    k.loft("leather", lea, False)
    k.loft("carbon", top, False)
    # Stitches along both sides of the seam.
    for side in (0.050, 0.076):
        x = -0.98
        while x < 0.98:
            u, f = lip(x)
            u2, f2 = lip(x + 0.011)
            a, b = P(x, u + 0.0225 + (0.0015 if side > 0.06 else 0), f + side), P(x + 0.011, u2 + 0.0225 + (0.0015 if side > 0.06 else 0), f2 + side)
            m = frame((a + b) / 2, Vector((0, -0.2, 1)), (b - a).cross(Vector((0, 0, 1))))
            k.box("trim", m, ((b - a).length, 0.0026, 0.003), 0.0)
            x += 0.0165
    # A thin light under the cowl's edge.
    k.sweep("strip", [P(x, lip(x)[0] - 0.034, lip(x)[1] + 0.012) for x in xs[3:-3]], [(0.004, 0.003), (-0.004, 0.003), (-0.004, -0.003), (0.004, -0.003)])
    # Vent slots on top, behind the leather.
    for sx in (-1, 1):
        for j in range(9):
            x = sx * (0.16 + j * 0.055)
            u, f = lip(x)
            k.box("rubber", Matrix.Translation(P(x, u + 0.0185, f + 0.225)) @ Matrix.Rotation(-sx * 0.25, 4, "Z"), (0.032, 0.09, 0.006), 0.002, 1)
    # Instrument panel behind the screens.
    rows = []
    for x in xs:
        u, f = lip(x)
        rows.append([P(x, uu, f + ff) for uu, ff in [(u - 0.030, WALL[0][1] + 0.02)] + WALL[1:] + [(-0.72, WALL[-1][1] + 0.02), (-0.98, 0.08)]])
    k.loft("dark", rows, False)

    def on_panel(x, u, lift=0.0):
        """Matrix on the instrument panel at x, up = u, facing out of it."""
        _, f = lip(x)
        pts = [(uu, f + ff) for uu, ff in WALL]
        ff = pts[-1][1]
        tan = Vector((0, 0.4, 0.9))
        for (u0, f0), (u1, f1) in zip(pts, pts[1:]):
            if u1 <= u <= u0:
                t = (u0 - u) / (u0 - u1)
                ff = f0 + (f1 - f0) * t
                tan = P(0, u0, f0) - P(0, u1, f1)
        side = Vector((1, -0.8 * x, 0)).normalized()
        nrm = side.cross(tan.normalized())
        if nrm.y > 0:
            nrm = -nrm
        m = frame(P(x, u, ff), nrm)
        return m @ T(0, 0, lift)

    # Filler plates between the screens, with fittings.
    for sx in (-1, 1):
        m = on_panel(sx * 0.452, -0.335, 0.012)
        k.plate(m, 0.075, 0.13)
        k.knob(m @ T(0, 0.022, 0.003), 0.0125, 0.016)
        k.toggle(m @ T(-0.016, -0.036, 0.003), sx > 0, "ON")
        k.toggle(m @ T(0.016, -0.036, 0.003), sx < 0, "AUX")
        m = on_panel(sx * 0.458, -0.50, 0.012)
        k.plate(m, 0.07, 0.15)
        for j, tag in enumerate(("PUMP A", "VENT", "TRIM") if sx < 0 else ("BUS 1", "COOL", "TEST")):
            k.key(m @ T(0, 0.045 - j * 0.042, 0.003), 0.04, 0.022, tag)
    # Low centre strip under the main screen: gauges, knobs, a guarded switch.
    m = frame(P(0, -0.715, 0.765), Vector((0, -0.62, 0.78)))
    k.plate(m, 0.66, 0.13, "panel", 0.012)
    for j, sx in enumerate((-0.235, -0.15, 0.15, 0.235)):
        k.knob(m @ T(sx, 0.014, 0.006), 0.018, 0.024)
        k.label(("BRT", "GRAV", "LIFT", "SLIP")[j], m @ T(sx, -0.034, 0.006), 0.012)
    for sx in (-1, 1):
        k.key(m @ T(sx * 0.295, 0.02, 0.006), 0.036, 0.026, "FN1" if sx < 0 else "FN2")
        k.key(m @ T(sx * 0.295, -0.022, 0.006), 0.036, 0.026, "FN3" if sx < 0 else "FN4")
    k.box("red", m @ T(0.0, 0.012, 0.018) @ Matrix.Rotation(0.3, 4, "X"), (0.05, 0.045, 0.018), 0.005, 2)
    k.label("hazard", m @ T(0, -0.034, 0.006), 0.012)
    k.label("EJECT", m @ T(0.0, 0.0125, 0.0275) @ Matrix.Rotation(0.3, 4, "X"), 0.013)
    for sx in (-1, 1):
        k.toggle(m @ T(sx * 0.072, 0.012, 0.006), sx > 0, "ARM" if sx < 0 else "SAFE")
    # Pedestal running back between the knees, and the floor.
    k.box("dark", Matrix.Translation(P(0, -0.98, 0.52)), (0.30, 0.55, 0.42), 0.02, 3)
    k.box("panel", Matrix.Translation(P(0, -0.765, 0.50)), (0.26, 0.42, 0.012), 0.004, 2)
    mm = frame(P(0, -0.759, 0.50), Vector((0, 0, 1)), Vector((0, 1, 0)))
    for r in range(4):
        for c in range(4):
            q = mm @ T(-0.09 + c * 0.06, 0.15 - r * 0.06, 0.0)
            if (r + c) % 3 == 0:
                k.toggle(q, (r * c) % 2 == 0)
            else:
                k.key(q, 0.042, 0.03, ("NAV", "SYS", "ENG", "WPN", "MAP", "CAM", "COM 1", "COM 2")[(r * 4 + c) % 8])
    k.knob(mm @ T(-0.06, -0.13, 0), 0.026, 0.03)
    k.knob(mm @ T(0.06, -0.13, 0), 0.026, 0.03)
    k.box("rubber", Matrix.Translation(P(0, -1.30, 0.3)), (2.1, 2.0, 0.03), 0.01, 1)
    for j in range(9):
        k.box("metal", Matrix.Translation(P(0, -1.28, -0.4 + j * 0.15)), (2.0, 0.018, 0.012), 0.004, 1)
    for sx in (-1, 1):                          # pedals
        q = frame(P(sx * 0.27, -1.10, 0.93), Vector((0, -0.8, 0.6)))
        k.box("metal", q, (0.15, 0.24, 0.016), 0.006, 2)
        for j in range(5):
            k.box("rubber", q @ T(0, -0.09 + j * 0.045, 0.011), (0.13, 0.02, 0.008), 0.003, 1)
    # Wings: angled panels either side of the outer screens.
    for sx in (-1, 1):
        m = face_eye(P(sx * 0.90, -0.41, 0.56)) @ Matrix.Rotation(0.0, 4, "Z")
        k.box("dark", m @ T(0, 0, -0.035), (0.30, 0.44, 0.06), 0.012, 3)
        k.plate(m @ T(0, 0, -0.002), 0.27, 0.41, "panel", 0.008)
        if sx < 0:
            for j in range(5):
                k.toggle_base(m @ T(-0.095 + j * 0.047, -0.055, 0.003))
                k.label(("THRUST", "SHIELD", "AUX", "GLIDE", "DRIFT")[j], m @ T(-0.095 + j * 0.047, -0.09, 0.003), 0.0085)
            for r in range(2):
                for c in range(3):
                    k.key(m @ T(-0.075 + c * 0.075, -0.125 - r * 0.042, 0.003), 0.056, 0.028, ("PRESS", "TEMP", "LOCK", "LIGHTS", "SEAT", "TEST")[r * 3 + c])
            k.dial(m @ T(-0.062, 0.105, 0.007), 0.044)
            k.dial(m @ T(0.062, 0.105, 0.007), 0.044)
            k.label("CABIN O2", m @ T(-0.062, 0.035, 0.003), 0.011)
            k.label("PRESS", m @ T(0.062, 0.035, 0.003), 0.011)
            k.label("alien2", m @ T(0.0, 0.180, 0.003), 0.014)
        else:
            for r in range(3):
                for c in range(5):
                    q = m @ T(-0.092 + c * 0.046, 0.155 - r * 0.046, 0.003)
                    k.lathe("dark", q, [(0.013, 0), (0.013, 0.005), (0.0105, 0.007), (0.0105, 0.016), (0.009, 0.018), (0, 0.018)], 14)
                    k.label(("BUS 1", "BUS 2", "PUMP A", "PUMP B", "HEAT", "COOL", "NAV", "COM 1", "CORE", "GRAV", "LIFT", "WARP", "VENT", "TRIM", "SEAT")[r * 5 + c], q @ T(0, -0.021, 0), 0.0075)
            k.label("alien7", m @ T(0.0, 0.186, 0.003), 0.013)
            # Throttle quadrant: a slot with a scale beside it.
            k.box("dark", m @ T(-0.03, -0.09, 0.006), (0.075, 0.18, 0.012), 0.004, 2)
            k.box("rubber", m @ T(-0.03, -0.09, 0.011), (0.016, 0.15, 0.006), 0.002, 1)
            for j in range(9):
                k.box("strip" if j == 8 else "metal", m @ T(0.018, -0.155 + j * 0.0165, 0.0045), (0.018 if j % 4 == 0 else 0.010, 0.0022, 0.002), 0)
            k.label("MAX", m @ T(0.052, -0.023, 0.003), 0.011)
            k.label("IDLE", m @ T(0.052, -0.155, 0.003), 0.011)
            k.knob(m @ T(0.085, -0.09, 0.003), 0.02, 0.022)
    # Sills with a padded top, a light line and a grab rail.
    for sx in (-1, 1):
        path = [P(sx * 1.05, -0.165 - 0.02 * t, 1.25 - 1.6 * t) for t in np.linspace(0, 1, 16)]
        pad = [(-0.075, -0.03), (-0.082, -0.012), (-0.07, 0.006), (-0.03, 0.013), (0.03, 0.013), (0.07, 0.006), (0.082, -0.012), (0.075, -0.03)]
        k.sweep("leather", path, pad)
        k.sweep("strip", [p + Vector((-sx * 0.080, 0, -0.032)) for p in path], [(0.004, -0.004), (0.004, 0.004), (-0.004, 0.004), (-0.004, -0.004)])
        wall = [[p + Vector((-sx * 0.070, 0, -0.03)), p + Vector((-sx * 0.076, 0, -0.05)), p + Vector((-sx * 0.05, 0, -0.30)), p + Vector((sx * 0.0, 0, -0.75)), p + Vector((sx * 0.05, 0, -1.14))] for p in path]
        k.loft("panel", wall if sx < 0 else [w[::-1] for w in wall], False)
        for j in range(6):                      # ribs down the wall
            f = 1.1 - j * 0.24
            k.box("dark", Matrix.Translation(P(sx * 0.985, -0.47, f)) @ Matrix.Rotation(-sx * 0.12, 4, "Y"), (0.022, 0.035, 0.46), 0.006, 2)
        k.tube("metal", [P(sx * 0.955, -0.26, 0.42), P(sx * 0.915, -0.265, 0.38), P(sx * 0.91, -0.27, 0.2), P(sx * 0.915, -0.265, 0.02), P(sx * 0.955, -0.26, -0.02)], 0.011, 10, 5)
        # Hoses tucked under the sill.
        for j in range(3):
            k.tube("rubber" if j else "trim", [P(sx * (0.955 - j * 0.004), -0.34 - j * 0.03, 0.95), P(sx * (0.94 - j * 0.004), -0.36 - j * 0.03, 0.55), P(sx * (0.955 - j * 0.004), -0.35 - j * 0.032, -0.2)], 0.009, 7, 6)
    # Window posts: a bevelled spar, a rubber seal, padding inside, rivets.
    for sx in (-1, 1):
        base = [P(sx * 1.00, -0.18, 1.22), P(sx * 0.90, 0.12, 1.07), P(sx * 0.76, 0.42, 0.80), P(sx * 0.55, 0.68, 0.42), P(sx * 0.36, 0.80, 0.0), P(sx * 0.30, 0.82, -0.3)]
        pts = curve(base, 6)
        inward = Vector((-sx, -0.4, 0.2))
        w, d = 0.030, 0.045
        spar = [(-w, -d * 0.7), (-w * 0.7, -d), (w * 0.7, -d), (w, -d * 0.7), (w, d * 0.7), (w * 0.7, d), (-w * 0.7, d), (-w, d * 0.7)]
        k.sweep("panel", pts, spar, inward)
        k.sweep("rubber", pts, [(-w * 1.35, -0.008), (-w * 0.9, -0.012), (-w * 0.9, 0.012), (-w * 1.35, 0.008)], inward)
        k.sweep("rubber", pts, [(w * 0.9, -0.012), (w * 1.35, -0.008), (w * 1.35, 0.008), (w * 0.9, 0.012)], inward)
        k.sweep("leather", pts, [(-w * 0.62, d * 0.92), (w * 0.62, d * 0.92), (w * 0.5, d * 1.22), (-w * 0.5, d * 1.22)], inward)
        for j in range(2, len(pts) - 1):
            t = (pts[j + 1] - pts[j - 1]).normalized()
            x = t.cross(inward).normalized()
            y = x.cross(t)
            for s in (-1, 1):
                k.rivet(frame(pts[j] + x * w * 1.0 * s - y * d * 0.45, x * s), 0.0048)
        # grab handle
        h = [pts[9], pts[10], pts[14], pts[15]]
        off = []
        for p, o in zip(h, (0.04, 0.075, 0.075, 0.04)):
            off.append(p + inward.normalized() * o)
        k.tube("rubber", off, 0.0105, 10, 5)
    # Bow joining the posts overhead, with a small switch panel.
    arc = [P(math.sin(a) * 0.56, 0.655 + math.cos(a) * 0.09, 0.42) for a in np.linspace(-1.35, 1.35, 15)]
    k.sweep("panel", arc, [(-0.03, -0.02), (0.03, -0.02), (0.036, 0.0), (0.03, 0.02), (-0.03, 0.02), (-0.036, 0.0)], Vector((0, 0, 1)))
    m = frame(P(0, 0.70, 0.40), Vector((0, -0.45, -0.9)), Vector((0, 1, 0)))
    k.plate(m, 0.36, 0.13, "panel", 0.02)
    for c in range(6):
        k.toggle(m @ T(-0.125 + c * 0.05, 0.02, 0.01), c % 2 == 0)
        k.key(m @ T(-0.125 + c * 0.05, -0.034, 0.01), 0.034, 0.02)

    # Screen frames.
    for name, (c, sz) in SCREENS.items():
        m = face_eye(P(*c))
        k.part("Pod_" + name, m)
        bezel(k, name, m, *sz)
    static_parts = len(k.parts)

    # Moving parts.
    m = Matrix.Translation(P(0, -0.612, 0.708))
    k.part("Yoke", m)
    yoke(k, m)
    # Worn by the driver (placed on the arms by the game), modelled out of the way.
    for name, make, x in (("Cuff", make_cuff, 3.0), ("Pad", make_pad, 3.4)):
        m = Matrix.Translation(P(x, 0, 0))
        k.part(name, m)
        make(k, m)
    q = face_eye(P(0.90, -0.41, 0.56)) @ T(-0.03, -0.09, 0.0)
    k.part("Throttle", q)
    k.box("metal", q @ T(0, 0, 0.045), (0.010, 0.020, 0.085), 0.003, 2)
    k.box("rubber", q @ T(0, 0, 0.098), (0.066, 0.036, 0.030), 0.012, 4)
    k.box("trim", q @ T(0, 0.0, 0.114), (0.045, 0.008, 0.003), 0.001, 1)
    k.lathe("red", q @ T(-0.034, 0, 0.098) @ Matrix.Rotation(-math.pi / 2, 4, "Y"), [(0.008, 0), (0.008, 0.004), (0.006, 0.006), (0, 0.006)], 12)
    q = face_eye(P(-0.90, -0.41, 0.56))
    m = q @ T(-0.095, -0.055, 0.011)
    k.part("Lever", m)
    k.toggle_lever(m)
    m = q @ T(-0.062, 0.105, 0.0095)
    k.part("Needle", m)
    k.box("red", m @ T(0, 0.012, 0), (0.0026, 0.044, 0.0016), 0.0006, 1)
    k.lathe("dark", m, [(0.006, -0.001), (0.006, 0.002), (0, 0.003)], 12)
    return k, static_parts


def bezel(k, name, m, w, h):
    small = h < 0.1
    big = name == "main"
    rt = 0.012 if small else 0.024            # rims: top, bottom, sides
    rb = 0.012 if small else (0.046 if big else 0.040)
    rs = 0.012 if small else (0.026 if big else 0.024)
    d = 0.010 if small else 0.016

    def ring(s, z, r):
        return [Vector((x, y, z)) for x, y in rrect(w + 2 * rs * s, h + (rt + rb) * s, r, 5, 0, (rt - rb) * s / 2)]

    rings = [ring(-0.02, -0.004, 0.006), ring(0.0, 0.0, 0.007), ring(0.14, d * 0.86, 0.010), ring(0.22, d, 0.011),
             ring(0.88, d, 0.016), ring(0.97, d * 0.82, 0.018), ring(1.0, d * 0.4, 0.019), ring(1.0, -0.075, 0.019)]
    k.loft("dark", rings, True, False, m)
    # a thin machined edge round the glass
    k.loft("metal", [ring(0.10, d * 0.80, 0.009), ring(0.12, d + 0.0012, 0.010), ring(0.17, d + 0.0012, 0.0105), ring(0.19, d * 0.9, 0.011)], True, False, m)
    if small:
        for sx in (-1, 1):
            k.screw(m @ T(sx * (w / 2 + rs * 0.55), 0, d), 0.0036)
        return
    y = -h / 2 - rb * 0.56
    n = 9 if big else 5
    for j in range(n):
        x = (j - (n - 1) / 2) * (w * 0.78 / (n - 1))
        k.key(m @ T(x, y, d), 0.044 if big else 0.036, 0.019, (("NAV", "SYS", "ENG", "CORE", "WARP", "WPN", "COM 1", "AUX", "TEST") if big else (("MAP", "NAV", "SLIP", "LOCK", "FN1") if name == "map" else ("CAM", "COM 2", "DIM", "BRT", "FN2")))[j], 0.006)
    for sx in (-1, 1):
        k.knob(m @ T(sx * (w / 2 - (0.012 if big else 0.004)), y, d), 0.0125 if big else 0.011, 0.018, "dark", False)
        for sy in (h / 2 + rt * 0.55,):
            k.screw(m @ T(sx * (w / 2 + rs * 0.5), sy, d), 0.0045)
    k.label("alien0" if big else ("alien4" if name == "map" else "alien9"), m @ T(0, h / 2 + rt * 0.58, d), 0.0095)


def make_cuff(k, m):
    """The ring that locks the suit's glove end to the sleeve; local z runs up the arm."""
    k.lathe("rubber", m, [(0.0300, -0.010), (0.0355, -0.009), (0.0370, -0.004), (0.0370, 0.000)], 36)
    k.lathe("metal", m, [(0.0370, 0.000), (0.0395, 0.001), (0.0400, 0.003), (0.0400, 0.006), (0.0385, 0.0075)], 36)
    k.lathe("strip", m, [(0.0385, 0.0075), (0.0390, 0.0085), (0.0390, 0.0110), (0.0385, 0.0120)], 36)
    k.lathe("metal", m, [(0.0385, 0.0120), (0.0400, 0.0135), (0.0400, 0.0190), (0.0380, 0.0210), (0.0330, 0.0215)], 36)
    for j in range(6):
        a = math.pi / 3 * j + 0.3
        k.box("dark", m @ Matrix.Rotation(a, 4, "Z") @ T(0.0398, 0, 0.0163), (0.004, 0.011, 0.0035), 0.0012, 2)
    # the lock's lever
    k.box("red", m @ Matrix.Rotation(1.15, 4, "Z") @ T(0.0415, 0, 0.0060), (0.006, 0.018, 0.009), 0.002, 2)


def make_pad(k, m):
    """The wrist computer: local z out of the arm, y towards the hand."""
    k.box("dark", m @ T(0, 0, 0.004), (0.060, 0.094, 0.014), 0.005, 3)
    k.box("metal", m @ T(0, 0.008, 0.0095), (0.053, 0.068, 0.006), 0.0028, 2)
    k.box("dark", m @ T(0, 0.008, 0.0122), (0.0475, 0.0625, 0.0016), 0.0006, 1)
    for j in range(3):
        k.key(m @ T(-0.0175 + 0.0175 * j, -0.036, 0.0105), 0.0145, 0.0115, None, 0.004)
    for sx in (-1, 1):
        for sy in (-0.040, 0.0415):
            k.screw(m @ T(sx * 0.0245, sy, 0.0112), 0.0024)
    k.box("trim", m @ T(0, 0.0445, 0.0112), (0.020, 0.0022, 0.0012), 0.0004, 1)
    for y in (-0.028, 0.030):
        arc = [m @ Vector((math.sin(a) * 0.0475, y, -0.043 + math.cos(a) * 0.0475)) for a in np.linspace(0.55, 2 * math.pi - 0.55, 26)]
        k.sweep("rubber", arc, [(-0.009, -0.0012), (0.009, -0.0012), (0.009, 0.0016), (-0.009, 0.0016)], (m.to_3x3() @ Vector((0, 1, 0))))


def yoke(k, m):
    """A pilot's control wheel: hub, two arms, upright grips with a trigger and thumb pads."""
    k.lathe("dark", m @ Matrix.Rotation(math.pi / 2 - 0.35, 4, "X"), [(0.0, -0.30), (0.032, -0.30), (0.032, -0.05), (0.045, -0.035), (0.045, 0.0), (0, 0.0)], 20)
    hub = m @ Matrix.Rotation(math.pi / 2, 4, "X")
    k.lathe("metal", hub, [(0.058, -0.02), (0.062, 0.0), (0.058, 0.018), (0.05, 0.024), (0.044, 0.024), (0.040, 0.018), (0, 0.018)], 32)
    k.lathe("dark", hub, [(0.040, 0.017), (0.036, 0.021), (0, 0.023)], 28)
    k.label("alien5", hub @ T(0, 0, 0.0235), 0.020)
    k.lathe("strip", hub, [(0.047, 0.0236), (0.047, 0.0252), (0.044, 0.0252), (0.044, 0.0236)], 32)
    for sx in (-1, 1):
        arm = [P(sx * 0.05, 0.0, 0.0), P(sx * 0.14, 0.012, 0.012), P(sx * 0.24, 0.006, 0.016), P(sx * 0.33, 0.012, 0.010), P(sx * 0.365, 0.05, 0.004)]
        base = m.translation
        pts = [base + p for p in curve(arm, 5)]
        prof = [(-0.024, -0.008), (-0.018, -0.014), (0.018, -0.014), (0.024, -0.008), (0.024, 0.008), (0.018, 0.014), (-0.018, 0.014), (-0.024, 0.008)]
        k.sweep("metal", pts, prof, Vector((0, 1, 0)))
        k.sweep("carbon", pts[2:-4], [(-0.017, 0.0145), (0.017, 0.0145), (0.017, 0.0162), (-0.017, 0.0162)], Vector((0, -1, 0)))
        # grip: leather, tilted out a little and towards the pilot at the top
        g = base + P(sx * 0.366, 0.03, 0.004)
        t = P(sx * 0.392, 0.20, -0.016) + base
        ring_n = 14
        rings = []
        for i in range(12):
            s = i / 11
            c = g.lerp(t, s)
            r = 0.0235 + 0.004 * math.sin(s * math.pi * 3.0) * (1 if s < 0.9 else 0) + 0.003 * s
            if i in (0, 11):
                r *= 0.8
            rings.append([c + Vector((math.cos(a) * r, math.sin(a) * r * 1.22, 0)) for a in [2 * math.pi * q / ring_n for q in range(ring_n)]])
        k.loft("leather", rings, True, True)
        # head of the grip: thumb pad, hat switch, trigger ahead
        hd = Matrix.Translation(t + Vector((0, 0.0, 0.012))) @ Matrix.Rotation(0.25, 4, "X")
        k.box("dark", hd, (0.062, 0.066, 0.034), 0.013, 4)
        fr = hd @ T(0, -0.031, 0.004) @ Matrix.Rotation(math.pi / 2, 4, "X")
        k.lathe("red", fr @ T(-sx * 0.013, 0.004, 0), [(0.0085, 0), (0.0085, 0.005), (0.0065, 0.008), (0, 0.0085)], 16)
        k.lathe("dark", fr @ T(sx * 0.012, 0.004, 0), [(0.010, 0), (0.010, 0.003), (0.004, 0.005), (0.004, 0.010), (0.008, 0.013), (0.007, 0.016), (0, 0.0165)], 14)
        k.key(hd @ T(0, 0, 0.0165), 0.030, 0.016, None, 0.004)
        k.box("red", hd @ T(0, 0.036, -0.022) @ Matrix.Rotation(0.3, 4, "X"), (0.017, 0.012, 0.036), 0.005, 3)


# ---------------------------------------------------------------- mesh, light, export
def to_object(bm, name):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    ob = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(ob)
    for s in SLOTS:
        me.materials.append(bpy.data.materials.get(s) or bpy.data.materials.new(s))
    return ob


def box_uv(bm, uv, fix):
    """Texture coordinates by the way each face points (1 unit = 1)."""
    for f in bm.faces:
        if f[fix]:
            continue
        n = f.normal
        a = max(range(3), key=lambda i: abs(n[i]))
        i, j = ((1, 2), (0, 2), (0, 1))[a]
        for lp in f.loops:
            lp[uv].uv = (lp.vert.co[i], lp.vert.co[j])


def select(ob):
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob


def finish(ob):
    """Crisp shading: smooth across bevels, flat on the big faces."""
    select(ob)
    ob.data.use_auto_smooth = True
    ob.data.auto_smooth_angle = math.radians(42)
    md = ob.modifiers.new("wn", "WEIGHTED_NORMAL")
    md.keep_sharp = True
    md.weight = 80
    bpy.ops.object.modifier_apply(modifier="wn")


def light_uv(ob, v0, v1):
    """Unwrap for the baked light into the band v0..v1 of the sheet."""
    select(ob)
    lay = ob.data.uv_layers.new(name="Light")
    ob.data.uv_layers.active = lay
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(62), island_margin=0.0016, area_weight=0.0, correct_aspect=True, scale_to_bounds=False)
    bpy.ops.object.mode_set(mode="OBJECT")
    a = np.empty(len(lay.data) * 2, np.float32)
    lay.data.foreach_get("uv", a)
    a = a.reshape(-1, 2)
    lo, hi = a.min(0), a.max(0)
    a = (a - lo) / (hi - lo)
    a[:, 1] = v0 + a[:, 1] * (v1 - v0)
    a = 0.002 + a * 0.996
    lay.data.foreach_set("uv", a.ravel())


def mat_nodes(img, glow_slots, energy):
    """White matte everywhere, glowing where asked; every slot bakes into img."""
    for s in SLOTS:
        m = bpy.data.materials[s]
        m.use_nodes = True
        nt = m.node_tree
        nt.nodes.clear()
        out = nt.nodes.new("ShaderNodeOutputMaterial")
        if s in glow_slots:
            e = nt.nodes.new("ShaderNodeEmission")
            e.inputs["Strength"].default_value = energy
            nt.links.new(e.outputs[0], out.inputs[0])
        else:
            b = nt.nodes.new("ShaderNodeBsdfDiffuse")
            v = {"dark": 0.12, "rubber": 0.08, "leather": 0.16, "carbon": 0.12, "metal": 0.6}.get(s, 0.4)
            b.inputs["Color"].default_value = (v, v, v, 1)
            nt.links.new(b.outputs[0], out.inputs[0])
        t = nt.nodes.new("ShaderNodeTexImage")
        t.image = img
        nt.nodes.active = t


def bake(objs, what):
    sc = bpy.context.scene
    img = bpy.data.images.new("bake_" + what, SIZE, SIZE, float_buffer=True, alpha=False)
    img.colorspace_settings.name = "Non-Color"
    for o in bpy.data.objects:
        if o.name.startswith("Lit_"):
            o.hide_render = what != "screens"
    if what == "sky":
        mat_nodes(img, [], 0)
        sc.world.light_settings.distance = 0.6
    elif what == "strips":
        mat_nodes(img, ["strip"], 11.0)
    else:
        mat_nodes(img, [], 0)
    for i, (ob, hide) in enumerate(objs):
        for h in hide:
            h.hide_render = True
        select(ob)
        kw = dict(margin=6, use_clear=i == 0)
        if what == "sky":
            bpy.ops.object.bake(type="AO", **kw)
        else:
            bpy.ops.object.bake(type="DIFFUSE", pass_filter={"DIRECT", "INDIRECT"}, **kw)
        for h in hide:
            h.hide_render = False
    a = np.empty(SIZE * SIZE * 4, np.float32)
    img.pixels.foreach_get(a)
    return a.reshape(SIZE, SIZE, 4)[:, :, 0]


def soften(a, n):
    """A small tent blur to calm the grain."""
    for _ in range(n):
        a = (np.roll(a, 1, 0) + 2 * a + np.roll(a, -1, 0)) / 4
        a = (np.roll(a, 1, 1) + 2 * a + np.roll(a, -1, 1)) / 4
    return a


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.world = bpy.data.worlds.new("w")
    sc.world.use_nodes = True
    sc.world.node_tree.nodes["Background"].inputs[1].default_value = 0.0
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = SAMPLES
    sc.cycles.max_bounces = 4
    sc.cycles.use_denoising = False
    k, ns = build()
    bm = k.bm
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
    bm.normal_update()
    box_uv(bm, k.uv, k.fix_l)
    # Two meshes: what stays put, and what moves (it must not leave shadows behind).
    mv = bm.copy()
    pl = mv.faces.layers.int["part"]
    bmesh.ops.delete(mv, geom=[f for f in mv.faces if f[pl] < ns], context="FACES")
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if f[k.part_l] >= ns], context="FACES")
    still = to_object(bm, "Still")
    moving = to_object(mv, "Moving")
    for ob in (still, moving):
        finish(ob)
    tris = sum(len(p.vertices) - 2 for o in (still, moving) for p in o.data.polygons)
    print("TRIS", tris)
    if "--nobake" not in ARGS:
        light_uv(still, 0.0, 0.88)
        light_uv(moving, 0.89, 1.0)
        # Lit panes for the screens' own light.
        for name, (c, sz) in SCREENS.items():
            bpy.ops.mesh.primitive_plane_add(size=1.0)
            o = bpy.context.object
            o.name = "Lit_" + name
            o.matrix_world = face_eye(P(*c)) @ T(0, 0, 0.001) @ Matrix.Diagonal((sz[0], sz[1], 1, 1))
            mm = bpy.data.materials.new("pane")
            mm.use_nodes = True
            nt = mm.node_tree
            nt.nodes.clear()
            e = nt.nodes.new("ShaderNodeEmission")
            e.inputs["Strength"].default_value = 2.2
            nt.links.new(e.outputs[0], nt.nodes.new("ShaderNodeOutputMaterial").inputs[0])
            o.data.materials.append(mm)
        jobs = [(still, [moving]), (moving, [])]
        sky = np.clip(soften(bake(jobs, "sky"), 1), 0, 1)
        strips = np.clip(soften(bake(jobs, "strips"), 2), 0, 1)
        screens = np.clip(soften(bake(jobs, "screens"), 2), 0, 1)
        print("LEVELS sky %.3f strips %.3f/%.3f screens %.3f/%.3f" % (sky.mean(), strips.mean(), strips.max(), screens.mean(), screens.max()))
        rgb = np.sqrt(np.stack([sky, strips, screens, np.ones_like(sky)], 2)).astype(np.float32)
        im = bpy.data.images.new("deck_light", SIZE, SIZE, alpha=False)
        im.colorspace_settings.name = "Non-Color"
        im.pixels.foreach_set(rgb.ravel())
        im.filepath_raw = OUT + "/deck_light.png"
        im.file_format = "PNG"
        im.save()
    if PREVIEW:
        preview(sc, [still, moving], [])
    solid = bpy.data.materials.new("solid")
    for ob in (still, moving):
        me = ob.data
        idx = np.empty(len(me.polygons), np.int32)
        me.polygons.foreach_get("material_index", idx)
        lut = np.array([(SOLID.index(s) if s in SOLID else 15) for s in SLOTS])
        tot = np.empty(len(me.polygons), np.int32)
        me.polygons.foreach_get("loop_total", tot)
        col = np.ones((len(me.loops), 4), np.float32)
        col[:, 0] = np.repeat(lut[idx], tot) / 15.0
        at = me.color_attributes.new(name="Col", type="FLOAT_COLOR", domain="CORNER")
        at.data.foreach_set("color", col.ravel())
        me.color_attributes.active_color = at
        me.color_attributes.render_color_index = 0
        me.materials.append(solid)
        n = len(me.materials) - 1
        me.polygons.foreach_set("material_index", np.where(lut[idx] < 15, n, idx).astype(np.int32))
    # Split into the game's nodes, each at its own origin.
    out = []
    for ob, a, b in ((still, 0, ns), (moving, ns, len(k.parts))):
        for i in range(a, b):
            me = ob.data.copy()
            o = bpy.data.objects.new(k.parts[i], me)
            bpy.context.collection.objects.link(o)
            at = np.empty(len(me.polygons), np.int32)
            me.attributes["part"].data.foreach_get("value", at)
            select(o)
            me.polygons.foreach_set("select", at != i)
            bpy.ops.object.mode_set(mode="EDIT")
            bpy.ops.mesh.select_mode(type="FACE")
            bpy.ops.object.mode_set(mode="OBJECT")
            me.polygons.foreach_set("select", at != i)
            bpy.ops.object.mode_set(mode="EDIT")
            bpy.ops.mesh.delete(type="FACE")
            bpy.ops.object.mode_set(mode="OBJECT")
            org = k.origin[k.parts[i]]
            me.transform(org.inverted())
            o.matrix_world = org
            bpy.ops.object.material_slot_remove_unused()
            for n in ("part", "fixuv"):
                if n in me.attributes:
                    me.attributes.remove(me.attributes[n])
            out.append(o)
    bpy.ops.object.select_all(action="DESELECT")
    for o in out:
        o.select_set(True)
    if "--nobake" not in ARGS:
        for s in SLOTS:
            bpy.data.materials[s].node_tree.nodes.clear()
            bpy.data.materials[s].use_nodes = False
    bpy.ops.export_scene.gltf(filepath=OUT + "/deck.glb", export_format="GLB", use_selection=True, export_apply=False,
                              export_materials="EXPORT", export_yup=True, export_animations=False, export_colors=True, export_tangents=False)


def preview(sc, whole, parts):
    for o in parts:
        o.hide_render = True
    look = {"panel": ((0.16, 0.18, 0.23), 0.45, 0.3), "dark": ((0.022, 0.023, 0.027), 0.42, 0.0), "metal": ((0.5, 0.52, 0.55), 0.3, 1.0),
            "leather": ((0.035, 0.033, 0.036), 0.55, 0.0), "trim": ((0.1, 0.55, 0.7), 0.35, 0.6), "rubber": ((0.02, 0.02, 0.02), 0.75, 0.0),
            "carbon": ((0.03, 0.03, 0.035), 0.3, 0.2), "label": ((0.8, 0.85, 0.9), 0.5, 0.0), "red": ((0.6, 0.03, 0.02), 0.35, 0.0), "ink": ((0.01, 0.02, 0.03), 0.5, 0.0), "glass": ((0.1, 0.1, 0.1), 0.1, 0.0)}
    for s in SLOTS:
        m = bpy.data.materials[s]
        m.use_nodes = True
        nt = m.node_tree
        nt.nodes.clear()
        out = nt.nodes.new("ShaderNodeOutputMaterial")
        if s in ("strip", "key"):
            e = nt.nodes.new("ShaderNodeEmission")
            e.inputs["Color"].default_value = (0.2, 0.8, 1.0, 1)
            e.inputs["Strength"].default_value = 3.0 if s == "strip" else 1.0
            nt.links.new(e.outputs[0], out.inputs[0])
            continue
        b = nt.nodes.new("ShaderNodeBsdfPrincipled")
        c, r, mt = look[s]
        b.inputs["Base Color"].default_value = (*c, 1)
        b.inputs["Roughness"].default_value = r
        b.inputs["Metallic"].default_value = mt
        nt.links.new(b.outputs[0], out.inputs[0])
        if s in ("label", "ink"):
            t = nt.nodes.new("ShaderNodeTexImage")
            t.image = bpy.data.images.load("//" + OUT + "/labels.png") if bpy.data.filepath else bpy.data.images.load(__import__("os").path.abspath(OUT + "/labels.png"))
            uvn = nt.nodes.new("ShaderNodeUVMap")
            uvn.uv_map = "UVMap"
            nt.links.new(uvn.outputs[0], t.inputs[0])
            nt.links.new(t.outputs["Alpha"], b.inputs["Alpha"])
    for o in bpy.data.objects:
        if o.name.startswith("Lit_"):
            o.hide_render = False
            o.data.materials[0].node_tree.nodes["Emission"].inputs[0].default_value = (0.1, 0.35, 0.45, 1)
            o.data.materials[0].node_tree.nodes["Emission"].inputs[1].default_value = 0.25
    sc.world.node_tree.nodes["Background"].inputs[0].default_value = (0.35, 0.4, 0.6, 1)
    sc.world.node_tree.nodes["Background"].inputs[1].default_value = 0.5
    sun = bpy.data.lights.new("sun", "SUN")
    sun.energy = 3.0
    sun.angle = 0.02
    so = bpy.data.objects.new("sun", sun)
    so.rotation_euler = (math.radians(-38), math.radians(28), 0)
    bpy.context.collection.objects.link(so)
    cam = bpy.data.cameras.new("cam")
    co = bpy.data.objects.new("cam", cam)
    bpy.context.collection.objects.link(co)
    co.rotation_euler = (math.pi / 2, 0, 0)
    cam.sensor_fit = "VERTICAL"
    cam.angle = math.radians(88)
    cam.clip_start = 0.01
    sc.camera = co
    sc.render.resolution_x, sc.render.resolution_y = 1280, 720
    sc.cycles.samples = 48
    sc.view_settings.view_transform = "Filmic"
    sc.render.filepath = PREVIEW
    bpy.ops.render.render(write_still=True)


main()
