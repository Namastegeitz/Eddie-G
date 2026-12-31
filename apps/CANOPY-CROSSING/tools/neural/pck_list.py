#!/usr/bin/env python3
"""Neural-rendering pilot, gate 1 (read-only): what is inside an exported
Godot 4 game data pack (.pck), by source folder and file type, with the
texture format of every .ctex. Reads the pack only.

    python3 -I tools/neural/pck_list.py PACK.pck [--json OUT.json] [--md OUT.md]

The web artifact ships the pack in three parts; join them first:
    cat build/web_artifact/index-gamedata{0,1,2}.wasm > /some/scratch/index.pck

PCK layout (Godot 4.7, pack format 4, read from the file itself): "GDPC",
u32 format, u32 major/minor/patch, u32 flags (2 = offsets relative to
file_base), u64 file_base, u64 directory offset, reserved; at the directory:
u32 count, then per file u32 path length (padded to 4), path, u64 offset,
u64 size, 16-byte md5, u32 flags.
"""
import json
import re
import struct
import sys
from collections import defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent.parent
DATA_FORMAT = {0: "raw image (VRAM / uncompressed)", 1: "PNG (lossless)", 2: "WebP", 3: "Basis Universal"}
IMAGE_FORMAT = {0: "L8", 1: "LA8", 2: "R8", 3: "RG8", 4: "RGB8", 5: "RGBA8", 6: "RGBA4444", 7: "RGB565",
                17: "DXT1", 18: "DXT3", 19: "DXT5", 20: "RGTC_R", 21: "RGTC_RG", 22: "BPTC_RGBA",
                25: "ETC", 30: "ETC2_RGB8", 31: "ETC2_RGBA8", 32: "ETC2_RGB8A1", 33: "ETC2_RA_AS_RG",
                34: "DXT5_RA_AS_RG", 35: "ASTC_4x4", 37: "ASTC_8x8"}
BASIS_TEX = {0: "ETC1S", 1: "UASTC 4x4", 2: "UASTC HDR 4x4"}


def parse(b: bytes):
    if b[:4] != b"GDPC":
        raise SystemExit("not a Godot pack")
    fmt, major, minor, patch, flags = struct.unpack_from("<5I", b, 4)
    file_base, dir_off = struct.unpack_from("<QQ", b, 24)
    if fmt < 3:
        raise SystemExit(f"pack format {fmt}: this reader knows format 3/4 (directory at the end)")
    n = struct.unpack_from("<I", b, dir_off)[0]
    o = dir_off + 4
    files = []
    for _ in range(n):
        ln = struct.unpack_from("<I", b, o)[0]
        o += 4
        path = b[o:o + ln].rstrip(b"\0").decode()
        o += ln
        off, size = struct.unpack_from("<QQ", b, o)
        o += 16 + 16
        fl = struct.unpack_from("<I", b, o)[0]
        o += 4
        if flags & 2:
            off += file_base
        files.append({"path": path, "offset": off, "size": size, "flags": fl})
    head = {"format": fmt, "engine": f"{major}.{minor}.{patch}", "flags": flags, "file_base": file_base,
            "dir_offset": dir_off, "dir_bytes": o - dir_off, "files": n, "pack_bytes": len(b)}
    return head, files


def ctex(b: bytes, off: int, size: int) -> dict:
    """CompressedTexture2D header as Godot 4.7 writes it (read from the files):
    "GST2", u32 version, u32 width, u32 height, u32 flags, i32 mipmap limit,
    3 x u32 reserved, then u32 data format, u16 width, u16 height, u32 mipmap
    count, u32 Image.Format, then the data (WebP/PNG: u32 size + data per mip
    level; Basis: u32 size, u32 Godot channel flags, then a KTX2 file)."""
    d = b[off: off + size]
    if d[:4] != b"GST2":
        return {"error": "no GST2"}
    ver, w, h, flags = struct.unpack_from("<4I", d, 4)
    data_fmt = struct.unpack_from("<I", d, 36)[0]
    w2, h2 = struct.unpack_from("<HH", d, 40)
    mips, img_fmt = struct.unpack_from("<II", d, 44)
    r = {"w": w, "h": h, "stored_w": w2, "stored_h": h2, "mip_levels": mips + 1, "data": DATA_FORMAT.get(data_fmt, str(data_fmt)),
         "image_format": IMAGE_FORMAT.get(img_fmt, str(img_fmt)), "flag_has_mipmaps": bool(flags & (1 << 23)),
         "flag_detect_3d": bool(flags & (1 << 24))}
    if data_fmt == 2:
        r["webp"] = "lossless (VP8L)" if d[52 + 4 + 12: 52 + 4 + 16] == b"VP8L" else "lossy (VP8)"
    if data_fmt == 3:
        k = d.find(b"\xabKTX 20\xbb", 52, 80)
        if k >= 0:
            levels, scheme = struct.unpack_from("<II", d, k + 12 + 28)
            r["basis"] = {0: "KTX2 UASTC (no supercompression)", 1: "KTX2 ETC1S (BasisLZ)", 2: "KTX2 UASTC + Zstd"}.get(scheme, f"KTX2 scheme {scheme}")
            r["ktx2_levels"] = levels
    bpp = {"L8": 1, "LA8": 2, "R8": 1, "RG8": 2, "RGB8": 3, "RGBA8": 4}.get(r["image_format"], 4)
    # arithmetic, not a measurement: bytes if decoded to its own format with all mip levels (x4/3)
    r["decoded_bytes"] = int(w2 * h2 * bpp * (4 / 3 if mips else 1))
    return r


def source_map() -> dict:
    """imported file (".godot/imported/x.ctex") -> source file, from the project's .import files."""
    m = {}
    for imp in ROOT.rglob("*.import"):
        rel = imp.relative_to(ROOT).as_posix()
        if rel.split("/")[0] in {"android", ".godot", "build", "BUILDS"}:
            continue
        t = imp.read_text(errors="replace")
        src = re.search(r'^source_file="res://([^"]+)"', t, flags=re.M)
        for dest in re.findall(r'res://(\.godot/imported/[^"]+)', t):
            if src:
                m[dest] = src.group(1)
    return m


def kind(path: str) -> str:
    ext = path.rsplit(".", 1)[-1] if "." in path else ""
    return {
        "ctex": "texture (.ctex)", "scn": "scene/mesh (.scn)", "res": "resource (.res)", "mesh": "mesh (.mesh)",
        "oggvorbisstr": "audio (.oggvorbisstr)", "sample": "audio (.sample)", "mp3str": "audio (.mp3str)",
        "fontdata": "font (.fontdata)", "gdc": "script (.gdc)", "gd": "script (.gd)", "tscn": "scene text (.tscn)",
        "tres": "resource text (.tres)", "json": "JSON", "gdshader": "shader", "remap": ".remap/.import stubs",
        "import": ".remap/.import stubs", "uid": ".remap/.import stubs", "cfg": "config", "godot": "config",
        "md": "text", "txt": "text", "bin": "binary (other)",
    }.get(ext, "other (." + ext + ")")


def mb(n):
    return f"{n / 1e6:.2f}"


def main() -> int:
    args = sys.argv[1:]
    b = Path(args[0]).read_bytes()
    head, files = parse(b)
    src = source_map()
    for f in files:
        f["kind"] = kind(f["path"])
        s = src.get(f["path"])
        if s is None and f["path"].startswith(".godot/imported/"):
            s = "?/" + re.sub(r"-[0-9a-f]{32}\..*$", "", f["path"].split("/")[-1])
        f["source"] = s or f["path"]
        f["folder"] = str(Path(f["source"]).parent)
        if f["path"].endswith(".ctex"):
            f["ctex"] = ctex(b, f["offset"], f["size"])
    total = sum(f["size"] for f in files)
    md = []
    md.append(f"Pack: format {head['format']}, engine {head['engine']}, {head['files']} files, "
              f"{mb(head['pack_bytes'])} MB on disk ({mb(total)} MB of file data, directory {head['dir_bytes'] / 1e3:.0f} KB, "
              f"padding/header {mb(head['pack_bytes'] - total - head['dir_bytes'])} MB).\n")
    md.append("### Game data by file type\n")
    md.append("| Type | Files | MB | Share |")
    md.append("|---|---:|---:|---:|")
    by = defaultdict(lambda: [0, 0])
    for f in files:
        by[f["kind"]][0] += 1
        by[f["kind"]][1] += f["size"]
    for k, (n, s) in sorted(by.items(), key=lambda kv: -kv[1][1]):
        md.append(f"| {k} | {n} | {mb(s)} | {100 * s / total:.1f}% |")
    if "--deflate" in args:
        # how much each kind still shrinks with general-purpose compression
        # (zlib level 6, file by file): a hint of what is already compressed
        import zlib
        md.append("\n### How much each kind still compresses (zlib level 6, per file)\n")
        md.append("| Kind | Files | MB | MB after zlib-6 | Left |")
        md.append("|---|---:|---:|---:|---:|")
        by = defaultdict(lambda: [0, 0, 0])
        for f in files:
            c = f.get("ctex")
            k = ("texture Basis" if c and "basis" in c else "texture WebP") if c else f["kind"]
            by[k][0] += 1
            by[k][1] += f["size"]
            by[k][2] += len(zlib.compress(b[f["offset"]: f["offset"] + f["size"]], 6))
        for k, (n, s, z) in sorted(by.items(), key=lambda kv: -kv[1][1])[:8]:
            md.append(f"| {k} | {n} | {mb(s)} | {mb(z)} | {100 * z / max(1, s):.0f}% |")
    md.append("\n### Game data by source folder\n")
    md.append("| Source folder | Files | MB | Share |")
    md.append("|---|---:|---:|---:|")
    by = defaultdict(lambda: [0, 0])
    for f in files:
        by[f["folder"]][0] += 1
        by[f["folder"]][1] += f["size"]
    for k, (n, s) in sorted(by.items(), key=lambda kv: -kv[1][1])[:25]:
        md.append(f"| `{k}` | {n} | {mb(s)} | {100 * s / total:.1f}% |")
    md.append("\n### Textures in the pack (.ctex) by stored format\n")
    md.append("| Stored as | Basis container | Files | MB in pack | Decoded MB if uncompressed (arithmetic) | Stored pixel sizes |")
    md.append("|---|---|---:|---:|---:|---|")
    by = defaultdict(lambda: [0, 0, defaultdict(int), 0])
    for f in files:
        c = f.get("ctex")
        if c:
            k = (c.get("data", "?") + (" " + c["webp"] if "webp" in c else "") + ", " + c["image_format"], c.get("basis", "-"))
            by[k][0] += 1
            by[k][1] += f["size"]
            by[k][2][f"{c.get('stored_w')}x{c.get('stored_h')}"] += 1
            by[k][3] += c.get("decoded_bytes", 0)
    for (k, bk), (n, s, sz, dec) in sorted(by.items(), key=lambda kv: -kv[1][1]):
        md.append(f"| {k} | {bk} | {n} | {mb(s)} | {mb(dec)} | " + ", ".join(f"{a}: {c}" for a, c in sorted(sz.items(), key=lambda kv: -kv[1])) + " |")
    md.append("\n### 30 biggest entries\n")
    md.append("| # | Entry | Source | KB | Texture (stored px, data, mips) |")
    md.append("|---:|---|---|---:|---|")
    for i, f in enumerate(sorted(files, key=lambda f: -f["size"])[:30], 1):
        c = f.get("ctex")
        t = f"{c['stored_w']}x{c['stored_h']}, {c.get('basis') or c['data'] + ' ' + c.get('webp', '')}, {c['image_format']}, {c['mip_levels']} levels" if c and "data" in c else ""
        md.append(f"| {i} | `{f['path'].split('/')[-1][:70]}` | `{f['source']}` | {f['size'] / 1e3:.0f} | {t} |")
    text = "\n".join(md) + "\n"
    if "--md" in args:
        Path(args[args.index("--md") + 1]).write_text(text)
    else:
        print(text)
    if "--json" in args:
        Path(args[args.index("--json") + 1]).write_text(json.dumps({"header": head, "files": files}, indent=1))
    return 0


if __name__ == "__main__":
    sys.exit(main())
