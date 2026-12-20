#!/usr/bin/env python3
"""After Godot first imports the models, switch their extracted textures
(assets/models/*.webp) to Basis Universal: small in the download and kept
GPU-compressed on the phone (lossless or uncompressed textures would make
the web build huge and use a lot of memory). Then re-import:

    godot --headless --path . --import
    python3 tools/meshy/godot_textures.py
    godot --headless --path . --import
"""
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent.parent
def setting(text: str, key: str, value: str) -> str:
    if re.search(rf"^{re.escape(key)}=", text, flags=re.M):
        return re.sub(rf"^{re.escape(key)}=.*$", f"{key}={value}", text, flags=re.M)
    return text.replace("[params]\n", f"[params]\n\n{key}={value}\n", 1)


changed = 0
for imp in sorted((ROOT / "assets" / "models").glob("*.webp.import")):
    text = imp.read_text()
    new = setting(text, "compress/mode", "4")                 # Basis Universal
    new = setting(new, "compress/rdo_quality_loss", "2.0")    # much smaller, barely visible
    # only the starter animals' colour maps (shown big on the home screen)
    # keep 1024 px; creatures and scenery (seen in the jungle, at a distance)
    # use 512 px colour maps
    small = not (imp.name.startswith("animal_") and imp.name.split(".")[0].endswith("_0"))
    limit = "512" if small else "0"
    # Meshy's roughness / metal maps (_1) and normal maps (_2) are nearly one
    # flat colour (2026-12-20 size cut): tiny
    # copies look the same and save about 6 MB of the web download
    stem = imp.name.split(".")[0]
    if stem.endswith("_1"):
        limit = "128"
    elif stem.endswith("_2"):
        limit = "64"
    new = setting(new, "process/size_limit", limit)
    if new != text:
        imp.write_text(new)
        changed += 1
print(f"{changed} model texture(s) set to Basis Universal")
sys.exit(0)
