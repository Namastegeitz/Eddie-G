#!/usr/bin/env python3
"""Keep the walking rigs in content/walk.json in step with the models.

The Meshy animals are single static meshes with no skeleton, so the game
moves their legs in a vertex shader (scripts/view/walk_3d.gd). Each rig in
content/walk.json "rigs" names the model's hips, feet, belly line and leg
thickness; those are set by hand from this tool's pictures. The tool fills
in the parts that come from the mesh (its front and side axes and what turns
mesh units into shares of its length) and a fingerprint of the model file,
so a remade model shows up as a rig to check again.

    python3 tools/walk_rigs.py            # refresh frames and fingerprints
    python3 tools/walk_rigs.py --plots D  # also draw each rig to D/<model>.png
    python3 tools/walk_rigs.py --check    # exit 1 if a model changed since its rig

A rig may carry its own "yaw" for a model built turned (the orangutan):
its front is then that way, and the game turns the model by the
difference from the usual yaw, so the body faces the way it walks.
Coordinates in a rig are shares of the model's length: f runs from the back
(0) to the nose (1) along the way the animal faces, y up from its lowest
point, s sideways from its middle (left positive). "norm" holds what turns
mesh units into these: [front axis min, lowest y, side middle, length].
In the pictures, each leg's vertices take its colour: grey ones stay still.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import struct
import sys
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parent.parent
WALK = ROOT / "content" / "walk.json"
MODELS = ROOT / "content" / "models.json"
GLB_DIR = ROOT / "assets" / "models"



def load_positions(path: Path) -> np.ndarray:
    b = path.read_bytes()
    if b[:4] != b"glTF":
        raise SystemExit(f"{path}: not a GLB file")
    jlen = struct.unpack("<I", b[12:16])[0]
    j = json.loads(b[20:20 + jlen])
    off = 20 + jlen
    blen = struct.unpack("<I", b[off:off + 4])[0]
    binc = b[off + 8:off + 8 + blen]
    out = []
    for m in j["meshes"]:
        for p in m["primitives"]:
            acc = j["accessors"][p["attributes"]["POSITION"]]
            bv = j["bufferViews"][acc["bufferView"]]
            stride = bv.get("byteStride", 12)
            start = bv.get("byteOffset", 0) + acc.get("byteOffset", 0)
            out.append(np.ndarray((acc["count"], 3), dtype="<f4", buffer=binc, offset=start,
                                  strides=(stride, 4)).copy())
    for n in j.get("nodes", []):
        if any(k in n for k in ("rotation", "scale", "translation", "matrix")):
            raise SystemExit(f"{path}: mesh node has its own transform; the rig tool expects none")
    return np.concatenate(out)


def axes(yaw_deg: float) -> tuple[np.ndarray, np.ndarray]:
    """The mesh-space direction the model faces once the game turns it by
    `yaw` (so that it faces +X), and the matching left-hand side."""
    y = np.radians(yaw_deg)
    fwd = np.array([np.cos(y), 0.0, np.sin(y)])
    side = np.array([-fwd[2], 0.0, fwd[0]])
    return fwd, side


def frame(mid: str, yaw: float) -> dict:
    """The model's own frame: which mesh axis is its front and side, and
    what turns mesh units into shares of its length."""
    p = load_positions(GLB_DIR / f"{mid}.glb")
    fwd, side = axes(yaw)
    F, Y, S = p @ fwd, p[:, 1], p @ side
    length = float(F.max() - F.min())
    smid = float((S.max() + S.min()) * 0.5)
    return {"norm": [round(float(F.min()), 5), round(float(Y.min()), 5), round(smid, 5), round(length, 5)],
            "fwd": [round(float(v), 5) for v in fwd], "side": [round(float(v), 5) for v in side],
            "height": round(float((Y.max() - Y.min()) / length), 4)}


def model_hash(mid: str) -> str:
    return hashlib.sha256((GLB_DIR / f"{mid}.glb").read_bytes()).hexdigest()[:16]


def leg_weights(rig: dict, f: np.ndarray, y: np.ndarray, s: np.ndarray) -> tuple[np.ndarray, np.ndarray]:
    """Which leg each vertex follows and how fully (the same rule as the
    shader in scripts/view/walk_3d.gd): -1 and 0 for the still ones."""
    legs = rig["legs"]
    best = np.full(len(f), -1)
    bd = np.full(len(f), 1e9)
    bt = np.zeros(len(f))
    top = rig["hip"]
    for i, lg in enumerate(legs):
        h = np.array(lg["hip"])
        ft = np.array(lg["foot"])
        r0 = lg["radius"]
        r1 = lg.get("foot_radius", r0)
        if rig["type"] == "legs":
            t = np.clip((top - y) / max(top, 1e-4), 0.0, 1.0)
            cf, cs = h[0] + (ft[0] - h[0]) * t, h[1] + (ft[1] - h[1]) * t
            r = r0 + (r1 - r0) * t * t
        else:
            # a sprawling leg leaves the body at its "top" height (the rig's
            # hip unless the leg says), arches up by the rig's "arch" and comes
            # down to its foot on the ground; t runs along it, seen from above
            lt = lg.get("top", top)
            seg = ft - h
            t = np.clip(((f - h[0]) * seg[0] + (s - h[1]) * seg[1]) / max(float(seg @ seg), 1e-6), 0.0, 1.0)
            cf, cs = h[0] + seg[0] * t, h[1] + seg[1] * t
            cy = lt * (1.0 - t) + rig.get("arch", 0.0) * 4.0 * t * (1.0 - t)
            r = r0 + (r1 - r0) * t
        if rig["type"] == "legs":
            d = np.hypot(f - cf, s - cs) / r
        else:
            d = np.sqrt((f - cf) ** 2 + (s - cs) ** 2 + (y - cy) ** 2) / r
        take = d < bd
        best[take], bd[take], bt[take] = i, d[take], t[take]
    if rig["type"] == "legs":
        # near the hips only what is well inside the leg moves (so the belly
        # stays put); near the feet the whole foot does
        lo, hi = 0.6 + 0.4 * bt, 1.0 + 0.8 * bt
    else:
        lo, hi = 1.0, 1.8
    w = 1.0 - np.clip((bd - lo) / (hi - lo), 0.0, 1.0)
    w = w * w * (3 - 2 * w)
    if rig["type"] == "legs":
        u = np.clip((top - y) / max(top - rig["belly"], 1e-4), 0.0, 1.0)
        w = w * u * u * (3 - 2 * u)
    else:
        u = np.clip((bt - 0.08) / 0.27, 0.0, 1.0)
        w = w * u * u * (3 - 2 * u)
    best[w <= 0.0] = -1
    return best, w


def plot(mid: str, rig: dict, out: Path) -> None:
    from PIL import Image, ImageDraw
    p = load_positions(GLB_DIR / f"{mid}.glb")
    fwd, side = np.array(rig["fwd"]), np.array(rig["side"])
    F0, Y0, S0, L = rig["norm"]
    f, y, s = (p @ fwd - F0) / L, (p[:, 1] - Y0) / L, (p @ side - S0) / L
    best, w = leg_weights(rig, f, y, s)
    W = 380
    cols = [(220, 40, 40), (40, 120, 220), (40, 170, 60), (200, 140, 20), (150, 60, 200), (20, 170, 170), (230, 90, 160), (90, 90, 90)]
    im = Image.new("RGB", (W * 2, W), "white")
    d = ImageDraw.Draw(im)
    sc = W - 40
    for k in range(len(f)):
        i = best[k]
        if i < 0:
            col = (185, 185, 185)
        else:
            c = cols[i % len(cols)]
            a = 0.35 + 0.65 * w[k]
            col = tuple(int(255 - (255 - v) * a) for v in c)
        d.point((20 + f[k] * sc, W - 20 - y[k] * sc), col)
        d.point((W + 20 + f[k] * sc, W / 2 - s[k] * sc), col)
    for i, lg in enumerate(rig["legs"]):
        c = cols[i % len(cols)]
        (hf, hs), (ff, fs) = lg["hip"], lg["foot"]
        d.line([(W + 20 + hf * sc, W / 2 - hs * sc), (W + 20 + ff * sc, W / 2 - fs * sc)], fill=c, width=2)
        d.text((W + 22 + ff * sc, W / 2 - fs * sc), lg["id"], fill=(0, 0, 0))
        hy = rig["hip"] if rig["type"] == "legs" else 0.0
        d.line([(20 + hf * sc, W - 20 - hy * sc), (20 + ff * sc, W - 20)], fill=c, width=1)
    d.line([(0, W - 20 - rig["hip"] * sc), (W, W - 20 - rig["hip"] * sc)], fill=(0, 0, 0))
    if "belly" in rig:
        d.line([(0, W - 20 - rig["belly"] * sc), (W, W - 20 - rig["belly"] * sc)], fill=(150, 150, 150))
    d.text((5, 5), f"{mid} ({rig['type']}): side | top", fill=(0, 0, 0))
    im.save(out)


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    ap.add_argument("--plots", help="folder for one picture per rig")
    ap.add_argument("--check", action="store_true", help="only check the rigs match the models")
    ap.add_argument("--only", help="comma-separated model ids")
    args = ap.parse_args(argv)
    walk = json.loads(WALK.read_text())
    models = json.loads(MODELS.read_text())
    default_yaw = float(models.get("yaw", 90.0))
    rigs = walk.get("rigs", {})
    wanted = args.only.split(",") if args.only else [k for k in rigs if not k.startswith("_")]
    bad = []
    for mid in wanted:
        rig = rigs.get(mid)
        if rig is None or not (GLB_DIR / f"{mid}.glb").exists():
            bad.append(mid)
            continue
        h = model_hash(mid)
        if args.check:
            if rig.get("model_sha") != h:
                bad.append(mid)
            continue
        yaw = default_yaw
        for sect in ("painters", "hazards"):
            for d in models.get(sect, {}).values():
                if d.get("model") == mid and "yaw" in d:
                    yaw = float(d["yaw"])
        # a model built turned (its body not along the usual axis) carries
        # its own "yaw" in the rig; the game turns that model to match
        yaw = float(rig.get("yaw", yaw))
        if rig.get("model_sha") not in (None, h):
            print(f"{mid}: the model changed; check its hips and feet in the picture")
        rig.update(frame(mid, yaw))
        rig["model_sha"] = h
        print(f"{mid}: {rig['type']}, {len(rig['legs'])} legs")
        if args.plots:
            Path(args.plots).mkdir(parents=True, exist_ok=True)
            plot(mid, rig, Path(args.plots) / f"{mid}.png")
    if args.check:
        if bad:
            print("rigs missing or older than their model: " + ", ".join(bad) + " (check, then run tools/walk_rigs.py)")
            return 1
        print("walk rigs match their models")
        return 0
    if bad:
        print("no rig or no model for: " + ", ".join(bad))
        return 1
    WALK.write_text(json.dumps(walk, indent=2) + "\n")
    print(f"wrote {WALK.relative_to(ROOT)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
