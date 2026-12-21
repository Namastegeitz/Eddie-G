#!/usr/bin/env python3
"""Check a cinematic "moment" spec (one power-up's reaction scene) against the
hard rules: timing, flashes, camera, haptics, Reduce motion, facts and
fairness. Plain Python, no dependencies, so it runs anywhere.

    python3 tools/canopy_mind/check_moment.py path/to/moment.json [more.json ...]
    python3 tools/canopy_mind/check_moment.py --all tools/canopy_mind/moments/

Exit code 0 when every file passes, 1 otherwise. Prints one line per problem.

A moment spec (see tools/canopy_mind/moment_format.md for every field):
{
  "id": "otter_patrol",                 # lower_snake_case, unique
  "powerup": "otter_patrol",            # the power-up that triggers it
  "ally": {"name": "Giant otter family", "kind": "otter", "count": 3},
  "chases": ["black_caiman", "caiman"], # hazard ids it sends away (content/hazards/*.json)
  "maps": ["amazon", "yasuni"],         # jungles where ally and hazard both really live
  "pairing_source": "https://...",      # where the real behaviour is documented
  "caption": "Giant otters team up to chase caimans out of their river.",
  "caption_source": "https://...",
  "effect": {"kind": "clear_lanes", "rows": 3, "seconds": 6.0},
  "full": {...beats...}, "mini": {...beats...}, "reduce_motion": {...beats...},
  "cooldown_s": 12, "grace_s": 0.5, "skippable": true, "input_buffered": true
}
Each of full / mini / reduce_motion:
{
  "duration_s": 1.1,
  "time_curve": [[0.0, 1.0], [0.08, 0.05], [0.25, 0.18], [0.9, 0.18], [1.1, 1.0]],  # [t, game speed]
  "freeze_s": 0.0,                      # hit-stop at the strike (0 inside slow motion)
  "camera": {"move": "swing", "swing_deg": 40, "fov_punch_deg": 6, "roll_deg": 0, "shake": "rotation", "letterbox": true},
  "flashes": [{"t": 0.42, "area": 0.15, "luma_change": 0.2, "red": false}],
  "haptics_ms": [18, 12],
  "particles": {"kind": "feathers", "max": 40},
  "sound": ["sting", "ally_call", "whoosh"],
  "beats": [{"t": 0.0, "what": "sting: a short rising whistle"}, ...]
}
"""
from __future__ import annotations

import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]          # apps/CANOPY-CROSSING
HAZARDS = ROOT / "content" / "hazards"
MAPS = ROOT / "content" / "maps"

# ---------------------------------------------------------------- the rules
# Sources and reasoning: docs/reports/Canopy Crossing cinematic power ups.md
LIMITS = {
    "full_max_s": 1.5,          # a full moment, slow motion included
    "mini_max_s": 0.5,
    "reduce_motion_max_s": 1.0,
    "cooldown_min_s": 12.0,     # a full moment at most once every 12 s
    "grace_min_s": 0.3,         # hazards stay harmless this long after the moment
    "min_speed": 0.03,          # never a true stop: the world keeps breathing
    "freeze_max_s": 0.1,        # hit-stop (Celeste 0.05, Vlambeer ~0.02, median library 0.08)
    "freeze_slowmo_floor": 0.25,  # no freeze while the game runs slower than this (Celeste)
    "swing_max_deg": 45.0,
    "fov_punch_max_deg": 8.0,
    "roll_max_deg": 3.0,
    "flashes_per_s": 3,         # WCAG 2.3.1 / Xbox XAG 118: no more than 3 in any 1 s
    "flash_area_large": 0.2,    # share of the screen that counts as a large flash (Xbox ~20%)
    "flashes_per_moment": 1,    # house rule: at most one soft flash per moment
    "haptic_pulse_max_ms": 30,  # Android: crisp taps are 10-20 ms; no long buzzes
    "haptic_pulses_max": 3,
    "particles_max": 64,        # estimate for mid phones and the web player (overdraw)
    "caption_max_chars": 90,
}
GORE = re.compile(r"\b(kill|kills|killed|killing|blood|bloody|dead|death|die|dies|eat|eats|eaten|eating|"
                  r"devour|devours|bite|bites|bitten|maul|mauls|rip|rips|tear|tears|prey on|gore|"
                  r"venom kills|swallow|swallows|crush|crushes|strangle|strangles)\b", re.I)
CAMERA_MOVES = {"none", "cut", "fade", "swing", "push_in", "pull_out", "follow"}
REDUCED_MOVES = {"none", "cut", "fade"}


def _hazard_ids() -> set[str]:
    return {p.stem for p in HAZARDS.glob("*.json")}


def _map_hazards() -> dict[str, set[str]]:
    out: dict[str, set[str]] = {}
    for p in MAPS.glob("*.json"):
        text = p.read_text(encoding="utf-8")
        out[p.stem] = set(re.findall(r'"hazard"\s*:\s*"([a-z_]+)"', text)) | set(re.findall(r'"([a-z_]+)"', text))
    return out


def _check_part(name: str, part: dict, problems: list[str], reduced: bool) -> None:
    d = float(part.get("duration_s", -1))
    cap = LIMITS["reduce_motion_max_s"] if reduced else LIMITS[f"{name}_max_s"]
    if d <= 0:
        problems.append(f"{name}: duration_s missing")
    elif d > cap:
        problems.append(f"{name}: lasts {d:.2f} s, more than {cap} s")
    curve = part.get("time_curve", [[0.0, 1.0], [d, 1.0]])
    if not isinstance(curve, list) or len(curve) < 2:
        problems.append(f"{name}: time_curve needs at least two [t, speed] points")
        curve = [[0.0, 1.0], [max(d, 0.0), 1.0]]
    last_t = -1.0
    for pt in curve:
        t, s = float(pt[0]), float(pt[1])
        if t < last_t:
            problems.append(f"{name}: time_curve times must rise")
        last_t = t
        if s < LIMITS["min_speed"] or s > 1.0:
            problems.append(f"{name}: game speed {s} at {t} s is outside {LIMITS['min_speed']}..1")
    if abs(float(curve[-1][1]) - 1.0) > 1e-6:
        problems.append(f"{name}: the time curve must end back at full speed (1.0)")
    if reduced and any(float(pt[1]) < 0.999 for pt in curve):
        problems.append(f"{name}: Reduce motion keeps the game at full speed (a caption, no slow motion)")
    fz = float(part.get("freeze_s", 0.0))
    if fz > LIMITS["freeze_max_s"]:
        problems.append(f"{name}: freeze {fz} s is longer than {LIMITS['freeze_max_s']} s")
    if fz > 0 and min(float(pt[1]) for pt in curve) < LIMITS["freeze_slowmo_floor"]:
        problems.append(f"{name}: no hit-stop freeze inside slow motion (speed below {LIMITS['freeze_slowmo_floor']})")
    cam = part.get("camera", {})
    move = str(cam.get("move", "none"))
    if move not in CAMERA_MOVES:
        problems.append(f"{name}: camera move '{move}' is not one of {sorted(CAMERA_MOVES)}")
    if reduced and move not in REDUCED_MOVES:
        problems.append(f"{name}: Reduce motion allows only a cut, a fade or no camera move (not '{move}')")
    if float(cam.get("swing_deg", 0)) > LIMITS["swing_max_deg"]:
        problems.append(f"{name}: camera swing over {LIMITS['swing_max_deg']} degrees")
    if float(cam.get("fov_punch_deg", 0)) > LIMITS["fov_punch_max_deg"]:
        problems.append(f"{name}: field-of-view punch over {LIMITS['fov_punch_max_deg']} degrees")
    if abs(float(cam.get("roll_deg", 0))) > LIMITS["roll_max_deg"]:
        problems.append(f"{name}: camera roll over {LIMITS['roll_max_deg']} degrees")
    if cam.get("shake") not in (None, "none", "rotation"):
        problems.append(f"{name}: 3D shake must be rotation-only ('rotation') or none")
    if reduced and (cam.get("shake") == "rotation" or float(cam.get("fov_punch_deg", 0)) > 0 or float(cam.get("roll_deg", 0)) != 0):
        problems.append(f"{name}: Reduce motion has no shake, field-of-view punch or roll")
    flashes = part.get("flashes", [])
    if len(flashes) > LIMITS["flashes_per_moment"]:
        problems.append(f"{name}: {len(flashes)} flashes; at most {LIMITS['flashes_per_moment']} soft flash per moment")
    times = sorted(float(f.get("t", 0)) for f in flashes)
    for i in range(len(times)):
        if sum(1 for u in times if times[i] <= u < times[i] + 1.0) > LIMITS["flashes_per_s"]:
            problems.append(f"{name}: more than {LIMITS['flashes_per_s']} flashes within one second")
            break
    for f in flashes:
        if f.get("red"):
            problems.append(f"{name}: no saturated red flashes")
        if float(f.get("area", 1.0)) >= LIMITS["flash_area_large"] and float(f.get("luma_change", 1.0)) >= 0.1:
            problems.append(f"{name}: a flash over {int(LIMITS['flash_area_large'] * 100)}% of the screen must change brightness by less than 10%")
    if reduced and flashes:
        problems.append(f"{name}: Reduce motion has no flashes")
    hap = part.get("haptics_ms", [])
    if len(hap) > LIMITS["haptic_pulses_max"]:
        problems.append(f"{name}: {len(hap)} haptic pulses; at most {LIMITS['haptic_pulses_max']}")
    for ms in hap:
        if int(ms) > LIMITS["haptic_pulse_max_ms"]:
            problems.append(f"{name}: haptic pulse {ms} ms; keep taps at {LIMITS['haptic_pulse_max_ms']} ms or less")
    pmax = int(part.get("particles", {}).get("max", 0))
    if pmax > LIMITS["particles_max"]:
        problems.append(f"{name}: {pmax} particles; at most {LIMITS['particles_max']}")
    if not part.get("beats"):
        problems.append(f"{name}: list its beats (what happens when), so it can be built and reviewed")
    for b in part.get("beats", []):
        if float(b.get("t", 0)) > d + 1e-6:
            problems.append(f"{name}: beat at {b.get('t')} s is after the end ({d} s)")
    if not part.get("sound") and not reduced:
        problems.append(f"{name}: give it sound cues (every haptic or visual beat also needs a sound)")


def check(spec: dict, path: str = "") -> list[str]:
    problems: list[str] = []
    for k in ["id", "powerup", "ally", "chases", "maps", "caption", "effect", "full", "mini", "reduce_motion"]:
        if k not in spec:
            problems.append(f"missing '{k}'")
    if problems:
        return problems
    if not re.fullmatch(r"[a-z][a-z0-9_]*", str(spec["id"])):
        problems.append("id must be lower_snake_case")
    known = _hazard_ids()
    for h in spec["chases"]:
        if h not in known:
            problems.append(f"chases '{h}', which is not a hazard in content/hazards/")
    mh = _map_hazards()
    for m in spec["maps"]:
        if m not in mh:
            problems.append(f"map '{m}' is not in content/maps/")
        elif not any(h in mh[m] for h in spec["chases"]):
            problems.append(f"none of {spec['chases']} appears in {m}: the ally must meet its hazard where both live")
    for key in ["pairing_source", "caption_source"]:
        if not str(spec.get(key, "")).startswith("https://"):
            problems.append(f"'{key}' must be an https:// link to where the fact is documented")
    cap = str(spec["caption"])
    if len(cap) > LIMITS["caption_max_chars"]:
        problems.append(f"caption is {len(cap)} characters; keep it under {LIMITS['caption_max_chars']}")
    if GORE.search(cap) or GORE.search(json.dumps(spec.get("full", {}))):
        problems.append("no gore: the ally chases, scares or startles; nothing is hurt, bitten or eaten on screen")
    if float(spec.get("cooldown_s", 0)) < LIMITS["cooldown_min_s"]:
        problems.append(f"cooldown_s must be at least {LIMITS['cooldown_min_s']} (the mini version plays inside it)")
    if float(spec.get("grace_s", 0)) < LIMITS["grace_min_s"]:
        problems.append(f"grace_s must be at least {LIMITS['grace_min_s']}: the camera change never costs a life")
    if not spec.get("skippable", False):
        problems.append("a tap must skip it (skippable: true)")
    if not spec.get("input_buffered", False):
        problems.append("a hop pressed during it must be remembered (input_buffered: true)")
    ident = spec.get("identity", {})
    if not ident.get("shape") or not ident.get("icon"):
        problems.append("identity needs a shape and an icon, not colour alone (colourblind players)")
    for part in ["full", "mini", "reduce_motion"]:
        _check_part(part, spec[part], problems, reduced=(part == "reduce_motion"))
    return list(dict.fromkeys(problems))     # each problem once, in order


def main(argv: list[str]) -> int:
    files: list[Path] = []
    args = argv[1:]
    if args[:1] == ["--all"]:
        for d in args[1:]:
            files += sorted(Path(d).glob("*.json"))
    else:
        files = [Path(a) for a in args]
    if not files:
        print(__doc__)
        return 1
    bad = 0
    for f in files:
        try:
            spec = json.loads(f.read_text(encoding="utf-8"))
        except (OSError, json.JSONDecodeError) as e:
            print(f"{f}: cannot read ({e})")
            bad += 1
            continue
        probs = check(spec, str(f))
        if probs:
            bad += 1
            for p in probs:
                print(f"{f.name}: {p}")
        else:
            print(f"{f.name}: OK")
    print(f"MOMENTS {'OK' if bad == 0 else 'FAILED'}: {len(files) - bad} of {len(files)} pass")
    return 0 if bad == 0 else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv))
