"""A small sculpting kit: shapes as signed distance fields -> a light game mesh
with the fine detail (wrinkles, veins, pores, folds) baked into a texture.

Used by make_hands.py and make_heads.py (run them from game/). Needs numpy,
scipy, scikit-image, fast-simplification and xatlas (pip, dev machine only; the game
just loads the .glb and .png files they write).

Texture layout: R, G = tangent-space normal x, y (OpenGL, +Y up), B = how
open the spot is (ambient light), A = a mask the caller chooses.
Vertex colour: whatever the caller returns (bend weights and the like).
"""
import json
import struct

import numpy as np

F = np.float32


# ---------------------------------------------------------------- shapes (p: N x 3)
def v3(*a):
    return np.array(a, F)


def ln(a):
    return np.sqrt((a * a).sum(-1))


def sphere(p, c, r):
    return ln(p - c) - r


def ellipsoid(p, c, r, rot=None):
    q = p - c
    if rot is not None:
        q = q @ rot
    r = np.asarray(r, F)
    k0 = ln(q / r)
    k1 = ln(q / (r * r))
    return k0 * (k0 - 1.0) / np.maximum(k1, 1e-6)


def cone(p, a, b, ra, rb):
    """A capsule whose thickness goes from ra to rb."""
    ba = b - a
    t = np.clip(((p - a) @ ba) / max(float(ba @ ba), 1e-9), 0, 1)
    return ln(p - a - t[:, None] * ba) - (ra + (rb - ra) * t)


def along(p, a, b):
    ba = b - a
    return ((p - a) @ ba) / max(float(ba @ ba), 1e-9)


def rbox(p, c, half, r, rot=None):
    q = p - c
    if rot is not None:
        q = q @ rot
    q = np.abs(q) - (np.asarray(half, F) - r)
    return ln(np.maximum(q, 0)) + np.minimum(q.max(-1), 0) - r


def su(a, b, k):
    """Smooth union."""
    h = np.maximum(k - np.abs(a - b), 0) / k
    return np.minimum(a, b) - h * h * k * 0.25


def ss(a, b, k):
    """a with b carved out, smoothly."""
    return -su(-a, b, k)


def sat(x):
    return np.clip(x, 0, 1)


def smooth(a, b, x):
    t = sat((x - a) / (b - a))
    return t * t * (3 - 2 * t)


def rot_xyz(x=0, y=0, z=0):
    x, y, z = np.radians([x, y, z])
    cx, sx, cy, sy, cz, sz = np.cos(x), np.sin(x), np.cos(y), np.sin(y), np.cos(z), np.sin(z)
    rx = np.array([[1, 0, 0], [0, cx, -sx], [0, sx, cx]])
    ry = np.array([[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]])
    rz = np.array([[cz, -sz, 0], [sz, cz, 0], [0, 0, 1]])
    return (rz @ ry @ rx).astype(F)


# ---------------------------------------------------------------- noise
_G = np.random.default_rng(5).random((64, 64, 64)).astype(F)


def noise(p, scale):
    """Smooth 3D value noise, 0..1."""
    q = p * scale + 31.7
    i = np.floor(q).astype(np.int32)
    f = (q - i).astype(F)
    f = f * f * (3 - 2 * f)
    i &= 63
    j = (i + 1) & 63
    x, y, z = f[:, 0], f[:, 1], f[:, 2]

    def g(a, b, c):
        return _G[a[:, 0], b[:, 1], c[:, 2]]
    c00 = g(i, i, i) * (1 - x) + g(j, i, i) * x
    c10 = g(i, j, i) * (1 - x) + g(j, j, i) * x
    c01 = g(i, i, j) * (1 - x) + g(j, i, j) * x
    c11 = g(i, j, j) * (1 - x) + g(j, j, j) * x
    return (c00 * (1 - y) + c10 * y) * (1 - z) + (c01 * (1 - y) + c11 * y) * z


def fbm(p, scale, octaves=3):
    s = 0.0
    a = 0.5
    for _ in range(octaves):
        s = s + a * noise(p, scale)
        scale *= 2.03
        a *= 0.5
    return s / (1 - 0.5 ** octaves)


_C = np.random.default_rng(9).random((32, 32, 32, 3)).astype(F)


def cells(p, scale):
    """Distance to the nearest and second nearest scattered point (in cells)."""
    q = p * scale + 13.3
    i = np.floor(q).astype(np.int32)
    d1 = np.full(len(p), 9.0, F)
    d2 = np.full(len(p), 9.0, F)
    for x in (-1, 0, 1):
        for y in (-1, 0, 1):
            for z in (-1, 0, 1):
                c = i + np.array([x, y, z], np.int32)
                m = c & 31
                d = ln(c + _C[m[:, 0], m[:, 1], m[:, 2]] - q)
                d2 = np.where(d < d1, d1, np.minimum(d2, d))
                d1 = np.minimum(d1, d)
    return d1, d2


# ---------------------------------------------------------------- mesh
def surface(f, lo, hi, step):
    """Marching cubes over the box, skipping empty space. Returns verts, faces."""
    from skimage.measure import marching_cubes
    lo, hi = np.asarray(lo, F), np.asarray(hi, F)
    n = np.ceil((hi - lo) / step).astype(int) + 1
    ax = [lo[i] + np.arange(n[i], dtype=F) * step for i in range(3)]
    # A coarse pass finds where the surface is.
    c = 6
    cx = [a[::c] for a in ax]
    g = np.stack(np.meshgrid(*cx, indexing="ij"), -1).reshape(-1, 3)
    cd = f(g).reshape([len(a) for a in cx])
    vol = np.kron(cd, np.ones((c, c, c), F))[:n[0], :n[1], :n[2]].astype(F)
    near = np.abs(vol) < step * c * 1.9
    idx = np.argwhere(near)
    pts = lo + idx.astype(F) * step
    out = np.empty(len(pts), F)
    for s in range(0, len(pts), 400000):
        out[s:s + 400000] = f(pts[s:s + 400000])
    vol[near] = out
    v, fc, _, _ = marching_cubes(vol, 0.0, spacing=(step,) * 3)
    return (v + lo).astype(F), fc.astype(np.int64)


def grad(f, p, e):
    g = np.empty_like(p)
    for i in range(3):
        d = np.zeros(3, F)
        d[i] = e
        g[:, i] = f(p + d) - f(p - d)
    return g / np.maximum(ln(g), 1e-9)[:, None]


def simplify(v, f, tris):
    import fast_simplification
    v2, f2 = v, f
    for agg in (4, 7, 9):       # flat facets need a firmer push
        if len(f2) > tris * 1.1:
            v2, f2 = fast_simplification.simplify(v2, f2, target_reduction=max(0.0, 1 - tris / len(f2)), agg=agg)
    return v2.astype(F), f2.astype(np.int64)


def biggest(v, f):
    """Drop floating crumbs."""
    from scipy.sparse import coo_matrix
    from scipy.sparse.csgraph import connected_components
    e = np.concatenate([f[:, :2], f[:, 1:]])
    n, lab = connected_components(coo_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), shape=(len(v),) * 2), directed=False)
    if n == 1:
        return v, f
    k = np.bincount(lab[f[:, 0]]).argmax()
    keep = lab == k
    m = np.cumsum(keep) - 1
    return v[keep], m[f[keep[f[:, 0]]]]


def unwrap(v, f, n, px):
    import xatlas
    at = xatlas.Atlas()
    at.add_mesh(v, f.astype(np.uint32), n)
    co = xatlas.ChartOptions()
    co.max_cost = 6.0
    po = xatlas.PackOptions()
    po.padding = 6
    po.resolution = px
    po.create_image = False
    at.generate(co, po)
    vm, fc, uv = at[0]
    return vm.astype(np.int64), fc.astype(np.int64), uv.astype(F)


def tangents(v, f, uv, n):
    e1, e2 = v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]]
    u1, u2 = uv[f[:, 1]] - uv[f[:, 0]], uv[f[:, 2]] - uv[f[:, 0]]
    det = u1[:, 0] * u2[:, 1] - u2[:, 0] * u1[:, 1]
    r = np.where(np.abs(det) < 1e-12, 0, 1 / np.where(np.abs(det) < 1e-12, 1, det))[:, None]
    t = (e1 * u2[:, 1:] - e2 * u1[:, 1:]) * r
    b = (e2 * u1[:, :1] - e1 * u2[:, :1]) * r
    T, B = np.zeros_like(v), np.zeros_like(v)
    for k in range(3):
        np.add.at(T, f[:, k], t)
        np.add.at(B, f[:, k], b)
    T -= n * (T * n).sum(-1)[:, None]
    T /= np.maximum(ln(T), 1e-9)[:, None]
    s = np.where((np.cross(n, T) * B).sum(-1) < 0, -1.0, 1.0)
    return np.concatenate([T, s[:, None]], -1).astype(F)


def raster(v, f, uv, n, tan, px):
    """Every texel's place on the mesh: position, normal, tangent, bitangent."""
    P = np.zeros((px, px, 3), F)
    N, T = np.zeros_like(P), np.zeros_like(P)
    S = np.zeros((px, px), F)
    M = np.zeros((px, px), bool)
    c = uv * px - 0.5
    for tri in f:
        a, b, d = c[tri]
        x0, y0 = np.floor(np.minimum(np.minimum(a, b), d)).astype(int) - 1
        x1, y1 = np.ceil(np.maximum(np.maximum(a, b), d)).astype(int) + 1
        x0, y0, x1, y1 = max(x0, 0), max(y0, 0), min(x1, px - 1), min(y1, px - 1)
        gx, gy = np.meshgrid(np.arange(x0, x1 + 1), np.arange(y0, y1 + 1))
        den = (b[1] - d[1]) * (a[0] - d[0]) + (d[0] - b[0]) * (a[1] - d[1])
        if abs(den) < 1e-12:
            continue
        w0 = ((b[1] - d[1]) * (gx - d[0]) + (d[0] - b[0]) * (gy - d[1])) / den
        w1 = ((d[1] - a[1]) * (gx - d[0]) + (a[0] - d[0]) * (gy - d[1])) / den
        w2 = 1 - w0 - w1
        ok = (w0 > -0.02) & (w1 > -0.02) & (w2 > -0.02)
        if not ok.any():
            continue
        yy, xx = gy[ok], gx[ok]
        w = np.stack([w0[ok], w1[ok], w2[ok]], -1).astype(F)
        P[yy, xx] = w @ v[tri]
        N[yy, xx] = w @ n[tri]
        T[yy, xx] = w @ tan[tri, :3]
        S[yy, xx] = tan[tri[0], 3]
        M[yy, xx] = True
    return P, N, T, S, M


def openness(f, p, n, reach):
    """How much sky a spot sees, from the distance field."""
    o = np.zeros(len(p), F)
    w = 1.0
    tot = 0.0
    for k in range(1, 6):
        d = reach * k / 5.0
        o += w * sat(f(p + n * d) / d)
        tot += w
        w *= 0.75
    return o / tot


def spread(img, mask, times=10):
    """Grow the painted area so texture filtering never sees the gaps."""
    img, mask = img.copy(), mask.copy()
    for _ in range(times):
        acc, cnt = np.zeros_like(img), np.zeros(mask.shape, F)
        for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
            m = np.roll(mask, (dy, dx), (0, 1))
            acc += np.roll(img, (dy, dx), (0, 1)) * m[..., None]
            cnt += m
        new = ~mask & (cnt > 0)
        img[new] = acc[new] / cnt[new][:, None]
        mask |= new
    return img


def build(f, detail, box, step, tris, px, mask=None, colour=None, world=None, reach=0.03, eps=0.0006):
    """The whole pipeline. f: distance field; detail(p): height of the fine
    relief; mask(p), colour(p, n): extra data; world: field with neighbours,
    for the ambient light. Returns a dict for write_glb and the texture."""
    from PIL import Image
    world = world or f
    v, fc = biggest(*surface(f, *box, step))
    hi = len(fc)
    v, fc = simplify(v, fc, tris)
    v = v - grad(f, v, eps) * f(v)[:, None]
    n = grad(f, v, eps * 2)
    vm, fc, uv = unwrap(v, fc, n, px)
    v, n = v[vm], n[vm]
    tan = tangents(v, fc, uv, n)
    P, N, T, S, M = raster(v, fc, uv, n, tan, px)
    p, nn, tt, s = P[M], N[M], T[M], S[M]
    nn /= np.maximum(ln(nn), 1e-9)[:, None]
    tt -= nn * (tt * nn).sum(-1)[:, None]
    tt /= np.maximum(ln(tt), 1e-9)[:, None]
    bb = np.cross(nn, tt) * s[:, None]
    q = p
    for _ in range(3):
        q = q - nn * np.clip(f(q), -0.01, 0.01)[:, None]
    g = grad(lambda a: f(a) - detail(a), q, eps)
    img = np.zeros((px, px, 4), F)
    img[..., :2] = 0.5
    img[..., 2] = 1.0
    x, y, z = (g * tt).sum(-1), (g * bb).sum(-1), np.maximum((g * nn).sum(-1), 0.05)
    k = 1 / np.sqrt(x * x + y * y + z * z)
    ao = openness(world, q + g * 0.001, g, reach)
    img[M] = np.stack([0.5 + 0.5 * x * k, 0.5 + 0.5 * y * k, ao, mask(q) if mask else np.ones(len(q), F)], -1)
    img = spread(img, M)
    # Lossy packing throws the colour away where alpha is 0, so it never is
    # (the shaders undo this with (a - 0.2) / 0.8).
    img[..., 3] = 0.2 + 0.8 * sat(img[..., 3])
    tex = Image.fromarray((sat(img) * 255 + 0.5).astype(np.uint8), "RGBA")
    print(f"  {hi} -> {len(fc)} triangles, {len(v)} vertices, texture filled {M.mean():.0%}")
    return {"v": v, "f": fc, "n": n, "uv": uv, "t": tan, "c": colour(v, n) if colour else None}, tex


# ---------------------------------------------------------------- glb
def write_glb(path, meshes):
    """meshes: name -> dict from build(). One material-less primitive each."""
    blob = b""
    views, acc, ms, nodes = [], [], [], []

    def add(a, kind, comp, target):
        nonlocal blob
        a = np.ascontiguousarray(a)
        blob += b"\0" * (-len(blob) % 4)
        views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": a.nbytes, "target": target})
        blob += a.tobytes()
        d = {"bufferView": len(views) - 1, "componentType": comp, "count": len(a), "type": kind}
        if kind == "VEC3" and comp == 5126:
            d["min"], d["max"] = a.min(0).tolist(), a.max(0).tolist()
        acc.append(d)
        return len(acc) - 1
    for name, m in meshes.items():
        a, b, c = (m["v"][m["f"][:, i]] for i in range(3))
        out = ((np.cross(b - a, c - a) * m["n"][m["f"][:, 0]]).sum(-1) > 0).mean()
        assert out > 0.9, f"{name}: faces are inside out ({out:.0%} face the right way)"
        at = {"POSITION": add(m["v"].astype("<f4"), "VEC3", 5126, 34962), "NORMAL": add(m["n"].astype("<f4"), "VEC3", 5126, 34962),
              "TANGENT": add(m["t"].astype("<f4"), "VEC4", 5126, 34962), "TEXCOORD_0": add(m["uv"].astype("<f4"), "VEC2", 5126, 34962)}
        if m["c"] is not None:
            at["COLOR_0"] = add(m["c"].astype("<f4"), "VEC4", 5126, 34962)
        ix = add(m["f"].astype("<u4").ravel(), "SCALAR", 5125, 34963)
        ms.append({"name": name, "primitives": [{"attributes": at, "indices": ix}]})
        nodes.append({"name": name, "mesh": len(ms) - 1})
    j = {"asset": {"version": "2.0", "generator": "csd sculpt"}, "scene": 0, "scenes": [{"nodes": list(range(len(nodes)))}],
         "nodes": nodes, "meshes": ms, "accessors": acc, "bufferViews": views, "buffers": [{"byteLength": len(blob)}]}
    js = json.dumps(j, separators=(",", ":")).encode()
    js += b" " * (-len(js) % 4)
    blob += b"\0" * (-len(blob) % 4)
    with open(path, "wb") as o:
        o.write(struct.pack("<4sII", b"glTF", 2, 12 + 8 + len(js) + 8 + len(blob)))
        o.write(struct.pack("<I4s", len(js), b"JSON") + js + struct.pack("<I4s", len(blob), b"BIN\0") + blob)
