# Canopy Crossing: neural-rendering pilot, gate 0 - free look (the view fix)

Gate 0 of the neural-rendering skill: fix what stops Eddie testing before anything else. Written 2026-12-31.

## What Eddie asked for

Free look: drag to pitch the camera from -85 to +85 degrees without breaking tap-to-hop, then return to the view from
behind. Looking down shows the animal from the waist down with its feet; looking up shows the canopy and sky. Portrait and
landscape, with acceptance pictures.

## The control

Swipes are moves in this game (a drag over 36 px hops that way, up and down included), so a plain drag cannot also look.
Free look uses **hold, then drag**:

| Input | What it does |
|---|---|
| Quick tap | Hops forward (unchanged) |
| Quick swipe | Hops that way (unchanged) |
| Finger held still for 0.32 s, then dragged up or down | Looks up or down; a full-screen drag turns the view 180 degrees; a short buzz on phones when the look starts |
| Held but never dragged (under 0.7 s) | Still hops forward, like a slow tap |
| Let go after a look | Eases back to the usual view in about half a second (at once with Reduce motion); no hop |
| Mouse wheel, right-button drag, Page Up/Down | Look on a computer (the wheel and keys ease back by themselves after 1.4 s) |
| Gamepad right stick, up/down | Looks while held |

Free look works in the view from behind and in first person while a run is going; not in bird's-eye, the pause menu, the
finish card or autoplay. Settings > "Look around" (on by default) and the remote switch `free_look` turn it off; a held
drag is then a swipe again. A one-time tip a few hops into the first 3D run explains it.

## The camera

- **From behind**: the whole camera swings around the animal, so it keeps its place on screen. Looking down, the camera
  rises until it is over the animal and you see it standing on its feet. Looking up, the camera lowers until it is 0.35
  above the ground (`LOOK_FLOOR`), and from there only the gaze lifts, into the canopy and sky.
- **First person**: looking down moves the eye up and back over the body, and the animal is shown (it is hidden in first
  person otherwise), so you see your own legs and feet. Looking up hides it again.

Looks only: `RunSim` never reads the camera, so the 220 Journey levels play the same (level sweep: 220 levels, 0 failed).

## Pictures (real renderer, OpenGL; 540x960 portrait and 960x540 landscape)

`upgrade-shots/2026-12-31-free-look/free_look_portrait.jpg` and `free_look_landscape.jpg`: the view from behind and first
person, in the open and under a canopy, at -85, -45, the usual angle, +45 and +85 degrees. Made with
`tools/look_sheet.tscn` (frames) and `tools/look_sheet.py` (the labelled sheet).

## Tests

- Phase audit `--only=look`, 44 checks in portrait (720x1280) and landscape (1280x720): taps and swipes hop, hold and
  drag tilts without hopping, +85 and -85 limits, the camera above the ground looking up, the animal's feet on screen
  looking down (from behind and in first person), letting go returns to the usual pitch, slow tap hops, the mouse wheel
  looks and eases back, no look in bird's-eye, both switches, a press the run never saw lifted, the one-time tip.
- Web smoke test (phone browser, real touch events): hold and drag up 300 px tilts the camera up without hopping; letting
  go eases back.
- The full suite and the performance gate (draw calls, objects and primitives within 5% of the baseline) run before the
  commit.

## Link to test

The private preview (owner-only): https://claude.ai/artifact/TBpvDd1QHsjG9myhrkB7Qc
