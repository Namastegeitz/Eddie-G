# Real cockpit: phase plan

Eddie, 28 Dec 2026, with a picture of the Aurora's cockpit in a race: "create more realistic detail with an
alien driver, create better detail and more fine quality displays in the cockpit. find out each step
along the way to complete it ... create phases and after each completed phase, continue the next."

Method: the `phase-builder` skill (`/.claude/skills/phase-builder/SKILL.md`). Branch: `feature/real-cockpit`
(on top of `feature/stiff-controls-rising-words`). Nothing goes live without Eddie's go.
Everything is made in code and Blender: no paid credits.

Second message, same day: "mirror the quality of detail and realism to Unreal engines. or something of that
caliber". That is the bar for every phase. The web and phone version can't run Unreal-style live lighting, so:
light worked out by a path tracer (Blender Cycles) and baked in, sun shadows from the window posts worked out in
the shader, physically based surfaces, modelled edges and screws, sculpted hands and head.

## What holds the old view back
- The shared console is one stretched, blurry picture; side walls and window posts are plain flat boxes.
- The main screen is only about 215 of 1,280 pixels wide, so its small labels come out about 5 pixels tall.
- The hands are white blobs, and they cover the comms screen and the pilot's name.
- The pilot on the screen is a cartoon behind heavy stripes, not a believable alien at the controls.

## Setting
Settings > Graphics "Cockpit detail" (`cockpit_detail`): **Realistic** (new) or **Classic** (the cockpit as it
was). "Cockpit instruments: Classic" still brings back the oldest one.

## Phases
| # | Phase | Done when | State |
| --- | --- | --- | --- |
| 0 | Skill, plan, before pictures and speed | Saved in the repo | |
| 1 | New flight deck: modelled dash, leather, metal, glass posts, switches, knobs | Before/after picture; all craft themes keep their look | |
| 2 | Fine displays: bigger, sharper, redrawn instruments, clear of the hands | Smallest label at least 9 px tall at 1280x720; nothing covered | |
| 3 | The alien driver's hands and arms: sculpted fingers, skin, suit | Hands read as an alien's at a glance; fingers move | |
| 4 | The alien driver's face: sculpted, living skin, wet eyes, moving mouth | All 16 pilots shown, each still recognisable; every mood works | |
| 5 | Life: hands work the controls, light passes over the cabin, shake, start-up | Seen in a clip; Reduce motion respected | |
| 6 | Full checks, speed, docs, hand over | All tests pass; at most 10 % slower on Low | |

## Ideas list (not started)
