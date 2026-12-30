#!/usr/bin/env python3
"""Neural-rendering pilot, gate 1: turns the output of tools/neural/bench_mem.tscn
(the benchmark JSON plus its --neural-out JSON) into the report's tables,
next to tests/perf_baseline.json. Reads only.

    python3 tools/neural/frame_tables.py BENCH.json NEURAL.json [--inventory INV.json] [--pck PCK.json]
"""
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent.parent


def main() -> int:
    bench = json.loads(Path(sys.argv[1]).read_text())
    neural = json.loads(Path(sys.argv[2]).read_text())
    base = json.loads((ROOT / "tests" / "perf_baseline.json").read_text())
    views = [v for v in ("bird", "chase", "fpv") if v in bench]
    print(f"Setup: graphics {bench.get('graphics')}, window {bench.get('window')}, {bench.get('map')} stage {bench.get('stage')}, "
          f"engine {bench.get('engine')}, adapter {neural.get('adapter')} ({neural.get('api')}); startup {bench.get('startup_ms')} ms; "
          f"rows reached {bench.get('rows_reached')}; mem_static_mb (peak) {bench.get('mem_static_mb')}; vmem_mb (end) {bench.get('vmem_mb')}.\n")
    print("Driver texture-format features: " + ", ".join(f"{k} {'yes' if v else 'no'}" for k, v in neural.get("features", {}).items()) + "\n")
    print("| Per view | " + " | ".join(views) + " |")
    print("|---|" + "---:|" * len(views))
    rows = [
        ("Draw calls (avg)", "draw_calls"), ("Draw calls (worst frame)", "draw_calls_max"), ("Objects drawn", "objects"),
        ("Primitives", "primitives"),
    ]
    for label, k in rows:
        print(f"| {label} | " + " | ".join(f"{bench[v][k]:,}" if isinstance(bench[v][k], int) else f"{bench[v][k]:,.1f}" for v in views) + " |")
    for label, k in rows:
        print(f"| {label}: perf_baseline.json | " + " | ".join(f"{base[v][k]:,}" if isinstance(base[v][k], int) else f"{base[v][k]:,.1f}" for v in views) + " |")
    rows2 = [
        ("Frame time avg, ms (wall)", "avg_ms"), ("1% low, fps", "low1_fps"), ("Worst frame, ms", "worst_ms"),
        ("Game code per frame, ms (TIME_PROCESS)", "cpu_ms"), ("Physics per frame, ms", "physics_ms"),
        ("Render CPU per frame, ms (all viewports)", "render_cpu_ms"), ("Render GPU per frame, ms (driver timer)", "render_gpu_ms"),
        ("Frame setup CPU, ms", "frame_setup_cpu_ms"),
        ("Texture memory, MB (end of view)", "texture_mem_mb"), ("Texture memory, MB (most seen)", "texture_mem_max_mb"),
        ("Buffer memory, MB (end)", "buffer_mem_mb"), ("Video memory, MB (end)", "video_mem_mb"), ("Video memory, MB (most seen)", "video_mem_max_mb"),
        ("CPU static memory, MB", "static_mem_mb"), ("Objects alive", "object_count"), ("Resources alive", "resource_count"),
        ("Nodes", "node_count"), ("Viewports measured", "viewports"), ("Frames sampled", "sampled_frames"),
    ]
    for label, k in rows2:
        if all(k in bench[v] for v in views):
            print(f"| {label} | " + " | ".join(f"{bench[v][k]:,}" for v in views) + " |")
    print("\nGPU-side format of sample textures on this driver (read back with Texture2D.get_image()):\n")
    print("| Texture | Size | Format on the GPU | Mipmaps | Bytes on the GPU |")
    print("|---|---|---|---|---:|")
    for t in neural.get("textures", []):
        print(f"| `{t['path'].replace('res://', '')}` | {t['w']}x{t['h']} | {t.get('gpu_format', '?')} | {t.get('mipmaps')} | {t.get('gpu_bytes', 0):,} |")
    ms = neural.get("meshes", [])
    print("\nModels as the renderer holds them (RenderingServer.mesh_get_surface):\n")
    tv = sum(m["vertices"] for m in ms)
    tt = sum(m["triangles"] for m in ms)
    vb = sum(m["vertex_bytes"] + m["attribute_bytes"] for m in ms)
    ib = sum(m["index_bytes"] for m in ms)
    lb = sum(m["lod_index_bytes"] for m in ms)
    nl = [len(m["lods"]) for m in ms]
    print(f"{len(ms)} models, {tv:,} vertices, {tt:,} triangles at full detail; vertex+attribute buffers {vb / 1e6:.2f} MB, "
          f"indices {ib / 1e6:.2f} MB, LOD indices {lb / 1e6:.2f} MB; attribute compression on in "
          f"{sum(1 for m in ms if m['compressed'])} of {len(ms)}; shadow meshes in {sum(1 for m in ms if m['shadow_mesh'])}; "
          f"LOD levels per model: min {min(nl) if nl else 0}, max {max(nl) if nl else 0}.\n")
    # optional: the source .glb (tools/neural/inventory.py --json) and the
    # shipped .scn (tools/neural/pck_list.py --json) next to each model
    args = sys.argv[3:]
    glb, scn, tex = {}, {}, {}
    if "--inventory" in args:
        for m in json.loads(Path(args[args.index("--inventory") + 1]).read_text())["models"]:
            glb[Path(m["path"]).name] = m
    if "--pck" in args:
        for f in json.loads(Path(args[args.index("--pck") + 1]).read_text())["files"]:
            name = Path(f["source"]).name
            if f["path"].endswith(".scn"):
                scn[name] = f["size"]
            elif f["path"].endswith(".ctex") and name.split("_")[0] in ("animal", "fauna", "scene"):
                stem = name.rsplit("_", 1)[0] + ".glb"
                tex[stem] = tex.get(stem, 0) + f["size"]
    print("| Model | GLB KB | Shipped .scn KB | Shipped textures KB | Vertices | Triangles | LOD triangle counts | Attr. compressed | Vertex+attr KB | Index KB | LOD index KB | Colour / ORM / normal px (shipped) |")
    print("|---|---:|---:|---:|---:|---:|---|---|---:|---:|---:|---|")
    for m in sorted(ms, key=lambda m: -m["triangles"]):
        g = glb.get(m["model"], {})
        px = sorted({x.split(" ")[0].rsplit(".", 1)[0].rsplit("_", 1)[-1] + ":" + x.split(" ")[1] for x in m["textures"]})
        print(f"| `{m['model']}` | {g.get('bytes', 0) / 1e3:.0f} | {scn.get(m['model'], 0) / 1e3:.0f} | {tex.get(m['model'], 0) / 1e3:.0f} | "
              f"{m['vertices']:,} | {m['triangles']:,} | {', '.join(f'{x:,}' for x in m['lods']) or '-'} | {'yes' if m['compressed'] else 'no'} | "
              f"{(m['vertex_bytes'] + m['attribute_bytes']) / 1e3:.0f} | {m['index_bytes'] / 1e3:.0f} | {m['lod_index_bytes'] / 1e3:.0f} | {', '.join(px) or '-'} |")
    return 0


if __name__ == "__main__":
    sys.exit(main())
