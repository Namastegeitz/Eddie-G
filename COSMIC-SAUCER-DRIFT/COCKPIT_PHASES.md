# Real cockpit: phase plan

Eddie, 28 Dec 2026, with a picture of the Aurora's cockpit in a race: "create more realistic detail with an
alien driver, create better detail and more fine quality displays in the cockpit. find out each step
along the way to complete it ... create phases and after each completed phase, continue the next."

Method: the `phase-builder` skill (`/.claude/skills/phase-builder/SKILL.md`). Branch: `feature/real-cockpit`
(on top of `feature/stiff-controls-rising-words`). Merged and live 29 Dec 2026 on Eddie's word.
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
| 0 | Skill, plan, before pictures and speed | Saved in the repo | Done |
| 1 | New flight deck: modelled dash, leather, metal, glass posts, switches, knobs | Before/after picture; all craft themes keep their look | Done: 51,786 triangles in a handful of draw calls, light baked by Cycles, sun shadows from the posts; all five themes |
| 2 | Fine displays: bigger, sharper, redrawn instruments, clear of the hands | Smallest label at least 9 px tall at 1280x720; nothing covered | Done: main screen 1.8x wider, new gap strip (racers ahead and behind), labels 9 px and up, nothing covered |
| 3 | The alien driver's hands and arms: sculpted fingers, skin, suit | Hands read as an alien's at a glance; fingers move | Done: sculpted hands in every pilot's own skin, arms hinged at the elbows, wrist computer with the driver's heartbeat |
| 4 | The alien driver's face: sculpted, living skin, wet eyes, moving mouth | All 16 pilots shown, each still recognisable; every mood works | Done: 16 sculpted heads, 8 moods, blinking wet eyes, a jaw with real teeth that moves with the radio |
| 5 | Life: hands work the controls, light passes over the cabin, shake, start-up | Seen in a clip; Reduce motion respected | Done: fingers press what you press, screens switch on, shake with speed and hits, red light on warnings |
| 6 | Full checks, speed, docs, hand over | All tests pass; at most 10 % slower on Low | Done: see Results |

## Results (28 Dec 2026)
| Check | Result |
| --- | --- |
| Rule tests | 2,935 passed, 0 failed (full run); 73 cockpit checks re-run after the last fix |
| AI races | all 14 tracks, 3 versions each: 0 failures |
| Pinball | 998 of 1,000 games won |
| Menus against the approved pictures | VISUAL OK |
| Web build, phone taps | WEB TAP PASSED, 0 page errors (test build; the live build was tested again) |
| Money | none: made with code and Blender |

Speed, realistic against Classic, cockpit view, drawn by the processor (slower than any real phone's graphics chip, and
it redraws the screens nearly every frame, so real gaps should be smaller):
| Graphics | Classic | Realistic | Slower |
| --- | --- | --- | --- |
| Low (phone browsers) | 32.8 ms | 36.0 ms | 9.5 % |
| Medium | 62.5 ms | 76 ms | 21 % |
| High | 250 ms | 279 ms | 12 % |

**Over the limit, for Eddie to decide:** the web download grows from 19.4 to 25.3 MB packed (+30 %; 16 pilots
3.2 MB, deck and hands 2.7 MB). The growth was 7 MB before trimming. Eddie said yes on 29 Dec 2026.

## Ideas list (not started), best first
1. **The realistic pilots everywhere:** the same sculpted heads in the Pilots screen, on the podium and in rivals'
   canopies (a lighter version). Today they show on the cockpit's camera only; the rest keeps the cartoon pilots.
2. **A true high-end PC version:** Godot's Forward+ renderer for the Windows/Mac/Linux builds only (live global
   light, real reflections, soft shadows). The web and phones can't run it. Changes the PC builds' renderer: ask first.
3. **Look around the cabin:** drag, right stick or phone tilt turns your head; the deck already goes round the sides.
4. **Touch the cockpit:** tap the real map to zoom, the radio to mute, the switches to turn lights on.
5. **Cabin sounds:** switches clicking, screens powering on, the driver's breathing on a hit (made in code, free).
6. **Damage you can see:** cracked glass and sparks when the hull is low, repaired in the Hangar.
7. **Pilot voices:** short alien grunts and cheers matched to the mouth.
8. **Legs and pedals** for the upright phone view, where there's room below the deck.
