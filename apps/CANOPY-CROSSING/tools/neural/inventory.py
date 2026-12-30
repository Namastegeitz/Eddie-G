#!/usr/bin/env python3
"""Neural-rendering pilot, gate 1 (read-only): inventory of the project's
assets by type, with sizes, pixel sizes, import settings, model geometry and
audio durations. Reads files only; writes nothing in the project.

    python3 tools/neural/inventory.py [--json OUT.json] [--md OUT.md]

Skips folders that are not game content: build/, BUILDS/, .godot/,
upgrade-shots/, tests/visual/, docs/, store-kit/, LAUNCH/, tools/neural/ (these
helpers) and android/ (the Gradle build template Godot generates, a copy of
the exported game). Run it in a clean checkout (git archive) to inventory a
commit without work in progress.
"Exported" = not under a folder the export presets leave out (tools/*,
tests/*, docs/*, ...) or that carries a .gdignore.
Needs Pillow for pixel sizes.
"""
import json
import re
import struct
import sys
import wave
from collections import defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent.parent
SKIP = {"build", "BUILDS", ".godot", "upgrade-shots", "docs", "store-kit", "LAUNCH", "android"}
SKIP_PATHS = {"tests/visual", "tools/neural"}  # tools/neural: this audit's own helpers
NOT_EXPORTED = ("tools/", "tests/", "docs/", "build/", "BUILDS/", "LAUNCH/")

TYPES = {
    "texture": {".png", ".jpg", ".jpeg", ".webp", ".svg"},
    "model": {".glb", ".gltf"},
    "audio": {".ogg", ".wav", ".mp3"},
    "font": {".ttf", ".otf", ".woff", ".woff2", ".fnt"},
    "shader": {".gdshader", ".gdshaderinc", ".shader"},
    "scene": {".tscn", ".scn"},
    "resource": {".tres", ".res"},
    "script": {".gd"},
    "json": {".json"},
}
MODE = {0: "lossless", 1: "lossy", 2: "VRAM compressed", 3: "VRAM uncompressed", 4: "Basis Universal"}


def kind(p: Path) -> str:
    ext = p.suffix.lower()
    for k, exts in TYPES.items():
        if ext in exts:
            return k
    return "other"


def walk():
    gdignored = set()
    for g in ROOT.rglob(".gdignore"):
        rel = g.parent.relative_to(ROOT).as_posix()
        if rel.split("/")[0] not in SKIP:
            gdignored.add(rel + "/")
    out = []
    for p in sorted(ROOT.rglob("*")):
        if not p.is_file():
            continue
        rel = p.relative_to(ROOT).as_posix()
        top = rel.split("/")[0]
        if top in SKIP or any(rel.startswith(s + "/") for s in SKIP_PATHS):
            continue
        exported = not rel.startswith(NOT_EXPORTED) and not any(rel.startswith(g) for g in gdignored)
        out.append((rel, p, exported))
    return out, sorted(gdignored)


def read_import(p: Path) -> dict:
    imp = p.with_name(p.name + ".import")
    if not imp.exists():
        return {}
    d = {}
    for line in imp.read_text(errors="replace").splitlines():
        m = re.match(r"^([A-Za-z0-9_/]+)=(.*)$", line)
        if m:
            d[m.group(1)] = m.group(2).strip().strip('"')
    meta = imp.read_text(errors="replace")
    d["_vram_texture"] = '"vram_texture": true' in meta
    m = re.search(r'"imported_formats":\s*\[([^\]]*)\]', meta)
    d["_imported_formats"] = re.findall(r'"([^"]+)"', m.group(1)) if m else []
    return d


def image_size(p: Path):
    if p.suffix.lower() == ".svg":
        t = p.read_text(errors="replace")
        w = re.search(r'\bwidth="([\d.]+)', t)
        h = re.search(r'\bheight="([\d.]+)', t)
        return (int(float(w.group(1))), int(float(h.group(1)))) if w and h else (0, 0)
    try:
        from PIL import Image
        with Image.open(p) as im:
            return im.size
    except Exception:
        return (0, 0)


def glb_info(p: Path) -> dict:
    b = p.read_bytes()
    magic, ver, length = struct.unpack_from("<III", b, 0)
    if magic != 0x46546C67:
        return {"error": "not a GLB"}
    off = 12
    js, bin_ = None, b""
    while off < len(b):
        clen, ctype = struct.unpack_from("<II", b, off)
        chunk = b[off + 8: off + 8 + clen]
        if ctype == 0x4E4F534A:
            js = json.loads(chunk)
        elif ctype == 0x004E4942:
            bin_ = chunk
        off += 8 + clen
    acc = js.get("accessors", [])
    bvs = js.get("bufferViews", [])
    verts = tris = 0
    prims = 0
    for m in js.get("meshes", []):
        for pr in m.get("primitives", []):
            prims += 1
            n = acc[pr["attributes"]["POSITION"]]["count"] if "POSITION" in pr.get("attributes", {}) else 0
            verts += n
            idx = acc[pr["indices"]]["count"] if "indices" in pr else n
            if pr.get("mode", 4) == 4:
                tris += idx // 3
    imgs = []
    for im in js.get("images", []):
        if "bufferView" in im:
            bv = bvs[im["bufferView"]]
            data = bin_[bv.get("byteOffset", 0): bv.get("byteOffset", 0) + bv["byteLength"]]
            size = (0, 0)
            try:
                import io
                from PIL import Image
                with Image.open(io.BytesIO(data)) as pim:
                    size = pim.size
            except Exception:
                pass
            imgs.append({"mime": im.get("mimeType", "?"), "bytes": bv["byteLength"], "size": size})
        else:
            imgs.append({"mime": im.get("mimeType", "uri"), "bytes": 0, "size": (0, 0), "uri": im.get("uri")})
    return {
        "bytes": len(b), "bin_bytes": len(bin_), "meshes": len(js.get("meshes", [])), "primitives": prims,
        "vertices": verts, "triangles": tris, "materials": len(js.get("materials", [])),
        "skins": len(js.get("skins", [])), "animations": len(js.get("animations", [])),
        "nodes": len(js.get("nodes", [])), "images": imgs,
        "extensions": js.get("extensionsUsed", []), "generator": js.get("asset", {}).get("generator", ""),
    }


def ogg_info(p: Path) -> dict:
    b = p.read_bytes()
    rate = 0
    i = b.find(b"\x01vorbis")
    if i >= 0:
        ch = b[i + 11]
        rate = struct.unpack_from("<I", b, i + 12)[0]
    else:
        ch = 0
    last = b.rfind(b"OggS")
    gran = struct.unpack_from("<q", b, last + 6)[0] if last >= 0 else 0
    return {"rate": rate, "channels": ch, "seconds": gran / rate if rate else 0.0}


def wav_info(p: Path) -> dict:
    try:
        with wave.open(str(p)) as w:
            return {"rate": w.getframerate(), "channels": w.getnchannels(), "seconds": w.getnframes() / w.getframerate()}
    except Exception:
        return {"rate": 0, "channels": 0, "seconds": 0.0}


def mb(n):
    return f"{n / 1e6:.2f}"


def main() -> int:
    args = sys.argv[1:]
    files, gdignored = walk()
    by_type = defaultdict(lambda: [0, 0, 0, 0])  # files, bytes, exported files, exported bytes
    tex, models, audio = [], [], []
    for rel, p, exp in files:
        if rel.endswith((".import", ".uid")):
            k = "import/uid sidecar"
        else:
            k = kind(p)
        n = p.stat().st_size
        t = by_type[k]
        t[0] += 1
        t[1] += n
        if exp:
            t[2] += 1
            t[3] += n
        if k == "texture":
            imp = read_import(p)
            w, h = image_size(p)
            tex.append({
                "path": rel, "bytes": n, "w": w, "h": h, "exported": exp, "ext": p.suffix.lower(),
                "importer": imp.get("importer", "(none)"),
                "mode": int(imp["compress/mode"]) if "compress/mode" in imp else None,
                "mipmaps": imp.get("mipmaps/generate"), "size_limit": imp.get("process/size_limit"),
                "lossy_quality": imp.get("compress/lossy_quality"), "rdo": imp.get("compress/rdo_quality_loss"),
                "detect_3d": imp.get("detect_3d/compress_to"), "vram": imp.get("_vram_texture"),
                "formats": imp.get("_imported_formats"),
            })
        elif k == "model":
            info = glb_info(p) if p.suffix.lower() == ".glb" else {"bytes": n}
            imp = read_import(p)
            info.update({"path": rel, "exported": exp, "import": {k2: v for k2, v in imp.items() if k2.startswith(("meshes/", "gltf/", "nodes/root", "_subresources", "animation/import"))}})
            models.append(info)
        elif k == "audio":
            ext = p.suffix.lower()
            info = ogg_info(p) if ext == ".ogg" else wav_info(p) if ext == ".wav" else {"seconds": 0}
            imp = read_import(p)
            info.update({"path": rel, "bytes": n, "ext": ext, "exported": exp, "importer": imp.get("importer"), "loop": imp.get("loop") or imp.get("edit/loop_mode")})
            audio.append(info)

    md = []
    md.append("### Files by type (source tree)\n")
    md.append("| Type | Files | MB | Files exported | MB exported |")
    md.append("|---|---:|---:|---:|---:|")
    for k in list(TYPES) + ["other", "import/uid sidecar"]:
        if k in by_type:
            t = by_type[k]
            md.append(f"| {k} | {t[0]} | {mb(t[1])} | {t[2]} | {mb(t[3])} |")
    tot = [sum(v[i] for v in by_type.values()) for i in range(4)]
    md.append(f"| **all** | {tot[0]} | {mb(tot[1])} | {tot[2]} | {mb(tot[3])} |")
    md.append("\nFolders left out of the export by a `.gdignore`: " + ", ".join(f"`{g}`" for g in gdignored) + "\n")

    # textures
    exp_tex = [t for t in tex if t["exported"]]
    md.append("### Textures by folder and format (exported source images)\n")
    md.append("| Folder | Format | Files | MB | Pixels (sum, Mpx) |")
    md.append("|---|---|---:|---:|---:|")
    grp = defaultdict(lambda: [0, 0, 0])
    for t in exp_tex:
        g = grp[(str(Path(t["path"]).parent), t["ext"])]
        g[0] += 1
        g[1] += t["bytes"]
        g[2] += t["w"] * t["h"]
    for (d, e), g in sorted(grp.items(), key=lambda kv: -kv[1][1]):
        md.append(f"| `{d}` | {e} | {g[0]} | {mb(g[1])} | {g[2] / 1e6:.2f} |")
    md.append("\n### Texture import mode (exported textures)\n")
    md.append("| compress/mode | Textures | Source MB | Mipmaps on | Size limit set | detect_3d/compress_to=1 (not yet flagged) |")
    md.append("|---|---:|---:|---:|---:|---:|")
    modes = defaultdict(list)
    for t in exp_tex:
        modes[t["mode"]].append(t)
    for m, ts in sorted(modes.items(), key=lambda kv: (kv[0] is None, kv[0] or 0)):
        name = f"{m} ({MODE.get(m, '?')})" if m is not None else "no .import"
        md.append(f"| {name} | {len(ts)} | {mb(sum(t['bytes'] for t in ts))} | {sum(1 for t in ts if t['mipmaps'] == 'true')} | "
                  f"{sum(1 for t in ts if t['size_limit'] not in (None, '0'))} | {sum(1 for t in ts if t['detect_3d'] == '1')} |")
    lim = defaultdict(int)
    for t in exp_tex:
        lim[t["size_limit"]] += 1
    md.append("\nprocess/size_limit values: " + ", ".join(f"{k}: {v}" for k, v in sorted(lim.items(), key=lambda kv: str(kv[0]))) + "\n")
    md.append("### 30 largest exported textures (source files)\n")
    md.append("detect_3d = the importer's `detect_3d/compress_to` (1: still waiting to be detected in 3D; the editor "
              "switches the mode and sets it to 0 when it sees the texture used in 3D).\n")
    md.append("| # | File | KB | Pixels | Import mode | Mipmaps | Size limit | detect_3d | VRAM formats |")
    md.append("|---:|---|---:|---|---|---|---|---|---|")
    for i, t in enumerate(sorted(exp_tex, key=lambda t: -t["bytes"])[:30], 1):
        m = f"{t['mode']} {MODE.get(t['mode'], '')}" if t["mode"] is not None else "-"
        md.append(f"| {i} | `{t['path']}` | {t['bytes'] / 1e3:.0f} | {t['w']}x{t['h']} | {m} | {t['mipmaps'] or '-'} | {t['size_limit'] or '-'} | {t['detect_3d'] or '-'} | {','.join(t['formats'] or []) or '-'} |")
    rest = [t for t in tex if not t["exported"]]
    grp2 = defaultdict(lambda: [0, 0])
    for t in rest:
        g = grp2[str(Path(t["path"]).parent)]
        g[0] += 1
        g[1] += t["bytes"]
    md.append("\nNot exported (tool and page files): " + ", ".join(f"`{d}` {g[0]} files {mb(g[1])} MB" for d, g in sorted(grp2.items(), key=lambda kv: -kv[1][1])) + "\n")

    # models
    md.append("\n### 3D models (.glb)\n")
    exp_m = [m for m in models if m["exported"]]
    tv = sum(m.get("vertices", 0) for m in exp_m)
    tt = sum(m.get("triangles", 0) for m in exp_m)
    ti = sum(len(m.get("images", [])) for m in exp_m)
    tib = sum(i["bytes"] for m in exp_m for i in m.get("images", []))
    md.append(f"Exported: {len(exp_m)} files, {mb(sum(m['bytes'] for m in exp_m))} MB; {tv:,} vertices, {tt:,} triangles; "
              f"{ti} embedded images, {mb(tib)} MB of them. Not exported (tools/meshy/raw etc.): {len(models) - len(exp_m)} files, "
              f"{mb(sum(m['bytes'] for m in models if not m['exported']))} MB.\n")
    ext = defaultdict(int)
    gen = defaultdict(int)
    mimes = defaultdict(lambda: [0, 0])
    sizes = defaultdict(int)
    for m in exp_m:
        for e in m.get("extensions", []):
            ext[e] += 1
        gen[m.get("generator", "")] += 1
        for im in m.get("images", []):
            mimes[im["mime"]][0] += 1
            mimes[im["mime"]][1] += im["bytes"]
            sizes["%dx%d" % tuple(im["size"])] += 1
    md.append("glTF extensions used: " + (", ".join(f"{k} ({v})" for k, v in ext.items()) or "none") + "  ")
    md.append("Generators: " + ", ".join(f"{k or '?'} ({v})" for k, v in gen.items()) + "  ")
    md.append("Embedded image formats: " + ", ".join(f"{k}: {v[0]} images, {mb(v[1])} MB" for k, v in mimes.items()) + "  ")
    md.append("Embedded image pixel sizes: " + ", ".join(f"{k}: {v}" for k, v in sorted(sizes.items(), key=lambda kv: -kv[1])) + "\n")
    settings = defaultdict(lambda: defaultdict(int))
    for m in exp_m:
        for k, v in m["import"].items():
            settings[k][v] += 1
    md.append("Model import settings across the exported .glb files (value: count):\n")
    for k in sorted(settings):
        if k.startswith(("meshes/", "gltf/", "_subresources", "animation/import")):
            md.append(f"- `{k}`: " + ", ".join(f"{v}: {c}" for v, c in settings[k].items()))
    md.append("\n| Model | KB | Meshes | Prims | Vertices | Triangles | Images (format, px, KB) | Skins | Anims |")
    md.append("|---|---:|---:|---:|---:|---:|---|---:|---:|")
    for m in sorted(models, key=lambda m: -m["bytes"]):
        ims = "; ".join(f"{i['mime'].split('/')[-1]} {i['size'][0]}x{i['size'][1]} {i['bytes'] / 1e3:.0f}" for i in m.get("images", []))
        name = Path(m["path"]).name + ("" if m["exported"] else " (not exported)")
        md.append(f"| `{name}` | {m['bytes'] / 1e3:.0f} | {m.get('meshes', 0)} | {m.get('primitives', 0)} | {m.get('vertices', 0):,} | {m.get('triangles', 0):,} | {ims} | {m.get('skins', 0)} | {m.get('animations', 0)} |")

    # audio
    md.append("\n### Audio\n")
    md.append("| Folder | Format | Importer | Files | MB | Minutes | Sample rates | Channels |")
    md.append("|---|---|---|---:|---:|---:|---|---|")
    ag = defaultdict(list)
    for a in audio:
        ag[(str(Path(a["path"]).parent), a["ext"], a["importer"])].append(a)
    for (d, e, imp), al in sorted(ag.items()):
        rates = sorted({a.get("rate", 0) for a in al})
        chans = sorted({a.get("channels", 0) for a in al})
        md.append(f"| `{d}` | {e} | {imp} | {len(al)} | {mb(sum(a['bytes'] for a in al))} | {sum(a['seconds'] for a in al) / 60:.1f} | {', '.join(map(str, rates))} | {', '.join(map(str, chans))} |")
    tot_s = sum(a["seconds"] for a in audio if a["exported"])
    md.append(f"\nExported audio: {sum(1 for a in audio if a['exported'])} files, {mb(sum(a['bytes'] for a in audio if a['exported']))} MB, {tot_s / 60:.1f} minutes "
              f"(average {8 * sum(a['bytes'] for a in audio if a['exported']) / max(1, tot_s) / 1000:.0f} kbit/s).\n")

    text = "\n".join(md) + "\n"
    if "--md" in args:
        Path(args[args.index("--md") + 1]).write_text(text)
    else:
        print(text)
    if "--json" in args:
        Path(args[args.index("--json") + 1]).write_text(json.dumps({
            "by_type": {k: dict(zip(["files", "bytes", "exported_files", "exported_bytes"], v)) for k, v in by_type.items()},
            "textures": tex, "models": models, "audio": audio}, indent=1, default=str))
    return 0


if __name__ == "__main__":
    sys.exit(main())
