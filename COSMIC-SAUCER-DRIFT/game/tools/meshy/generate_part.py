#!/usr/bin/env python3
"""One Meshy part (e.g. the glide wing), in two paid steps so the shape can be
checked before paying for textures:

  # 1. preview: untextured mesh (about 20 credits), saved to <out>_preview.glb
  MESHY_API_KEY=... python3 tools/meshy/generate_part.py preview --name wing \\
      --prompt "..." --out assets/parts/wing/meshy/wing.glb --polycount 3000 --yes
  # 2. refine: PBR textures for that preview (about 10 credits), saved to <out>
  MESHY_API_KEY=... python3 tools/meshy/generate_part.py refine --name wing \\
      --out assets/parts/wing/meshy/wing.glb --yes

Without --yes it only prints what it would do and what it costs. It never
spends past --max-credits (default 30) or below --keep credits (default 900).
Task ids go to assets/parts/meshy_manifest.json (results can be fetched again
for free while Meshy keeps them). Standard library only; reuses generate.py.
"""
import argparse
import json
import os
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from generate import COST_PREVIEW, COST_REFINE, PROJECT, Meshy, download  # noqa: E402

MANIFEST = os.path.join(PROJECT, "assets", "parts", "meshy_manifest.json")


def load_manifest():
    try:
        with open(MANIFEST) as f:
            return json.load(f)
    except (OSError, ValueError):
        return {}


def save_manifest(m):
    os.makedirs(os.path.dirname(MANIFEST), exist_ok=True)
    with open(MANIFEST, "w") as f:
        json.dump(m, f, indent=2)


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("step", choices=["preview", "refine"])
    ap.add_argument("--name", required=True)
    ap.add_argument("--prompt", default="")
    ap.add_argument("--texture-prompt", default="", help="refine: optional texture description")
    ap.add_argument("--out", required=True, help="GLB path inside the project, e.g. assets/parts/wing/wing.glb")
    ap.add_argument("--polycount", type=int, default=3000)
    ap.add_argument("--ai-model", default="latest")
    ap.add_argument("--symmetry", default="off")
    ap.add_argument("--yes", action="store_true")
    ap.add_argument("--max-credits", type=int, default=30)
    ap.add_argument("--keep", type=int, default=900)
    a = ap.parse_args(argv)
    out = os.path.join(PROJECT, a.out)
    manifest = load_manifest()
    entry = manifest.get(a.name, {})
    cost = COST_PREVIEW if a.step == "preview" else COST_REFINE
    if a.step == "preview":
        if not a.prompt:
            ap.error("preview needs --prompt")
        body = {"mode": "preview", "prompt": a.prompt[:600], "art_style": "realistic", "ai_model": a.ai_model,
                "should_remesh": True, "topology": "triangle", "target_polycount": a.polycount,
                "symmetry_mode": a.symmetry}
    else:
        if not entry.get("preview_task"):
            ap.error("no preview for %s in the manifest: run the preview step first" % a.name)
        body = {"mode": "refine", "preview_task_id": entry["preview_task"], "enable_pbr": True}
        if a.texture_prompt:
            body["texture_prompt"] = a.texture_prompt[:600]
    print("%s %s: about %d credits" % (a.step, a.name, cost))
    print("  POST /openapi/v2/text-to-3d " + json.dumps(body))
    if cost > a.max_credits:
        print("  refused: over --max-credits %d" % a.max_credits)
        return 2
    if not a.yes:
        print("  (plan only: add --yes to spend the credits)")
        return 0
    key = os.environ.get("MESHY_API_KEY", "")
    if not key:
        print("MESHY_API_KEY is not set")
        return 2
    api = Meshy(key, os.environ.get("MESHY_API_BASE", "https://api.meshy.ai"))
    start = api.balance()
    if start - cost < a.keep:
        print("  refused: balance %d, reserve %d" % (start, a.keep))
        return 2
    tid = api.create(body)
    task = api.wait(tid)
    url = task.get("model_urls", {}).get("glb", "")
    if not url:
        print("  FAILED: no GLB in the result")
        return 1
    dest = out.replace(".glb", "_preview.glb") if a.step == "preview" else out
    download(url, dest)
    now = time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime())
    if a.step == "preview":
        entry = {"slot": a.out, "prompt": a.prompt, "target_polycount": a.polycount, "ai_model": a.ai_model,
                 "preview_task": tid, "generated": now}
    else:
        entry.update({"final_task": tid, "textured": True, "refined": now})
    manifest[a.name] = entry
    save_manifest(manifest)
    end = api.balance()
    print("  saved %s (%d KB). Balance %d -> %d." % (os.path.relpath(dest, PROJECT), os.path.getsize(dest) // 1024, start, end))
    return 0


if __name__ == "__main__":
    sys.exit(main())
