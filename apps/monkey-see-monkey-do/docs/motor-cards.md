# Motor cards: Robo-Monkey, Ghost and Ninja

Written 31 Dec 2026, when these three skins got their own signature moves and
grooves (`js/species.js`, `js/signatures.js`). Every skin shares the monkey's
rig, so the body plan is the same for all three; what changes is how they use
it. The animal skins' moves came first and have no cards.

**Shared body plan.** Hips (root: whole-body turns, height, slide), torso, head,
shoulders, elbows, hands (relax, open, fist, point), hips, knees, feet, ears,
tail. Joints follow their targets on springs (`JOINT_SPRING`, `js/monkey.js`),
so every move gets follow-through without extra keys. The hips and the head can
turn right round (the springs take the short way back).

**Rules every signature move keeps** (checked by `tests/unit.mjs`): starts and
ends at rest; no joint faster than 35 rad/s at its own length or 42 rad/s when
squeezed into 1.7 s after a round (only the cheetah may go faster); with Reduce motion, no whole-body flip or
spin and no head spun right round. Checked by eye and by measurement on the real
model: nothing sinks into the floor, nothing leaves the camera view. Hands never
show a single raised finger from the back (it can read as rude at phone size).

## Robo-Monkey: Reboot (2.4 s)

- **Personality:** exact, literal, a bit glitchy. Moves snap to a pose and hold
  (the springs add a servo's small overshoot), never drift.
- **Groove:** head and chest turn in small exact steps on the half beat, like
  clockwork.
- **Signature:** a glitchy twitch (anticipation), power down (chest slumps,
  head drops, arms hang, eyes shut, falling hum), a beat of nothing, then it
  boots back up one part at a time: chest, head, left arm, right arm, each
  clicking into the robot pose (two blips and antenna sparks). Then the head
  spins a full turn, the thing only a robot can do, and a "ding".
- **Reduce motion:** the head looks left and right instead of spinning.

## Ghost: Vanish and Boo (2.4 s)

- **Personality:** floaty, playful, a little cheeky. Nothing touches the floor
  hard; everything trails.
- **Groove:** hovers just off the floor with the toes pointing down, a slow
  ripple up the body (hips, then chest, then head).
- **Signature:** floats up, legs dangling and trailing the body's sway, spooky
  arms out in front; drifts one way and back; fades nearly out of sight (the
  body to 15%, the eyes and mouth stay, so a faint face hangs in the air);
  slips up close while you can hardly see it; pops back in right in front of
  you with its arms up: "Boo!" (a wobbly "oooo" and a small camera kick). Then
  a giggle and it floats back down.
- **Fade:** new pose channel `fade`, applied only to see-through skins
  (`applyFade` in `js/monkey.js`), so no shader is rebuilt mid-move. Nothing
  flashes: one fade out, one quick fade in.
- **Reduce motion:** the same, without the camera kick.

## Ninja: Shadow Flip (2.4 s)

- **Personality:** silent, swift, precise. Fast in, perfectly still at the end
  of each action; it lands without a sound.
- **Groove:** a low ready stance, eyes moving slowly round the room.
- **Signature:** fist-in-palm salute low in a crouch (anticipation), a puff of
  smoke, a jump into a side flip in the picture plane with the knees hugged in
  (high enough that the big head clears the floor upside down), a silent
  landing low and wide in another puff of smoke, the right hand rising and
  slicing down like a blade (whoosh), then a bow with the same salute.
- **Reduce motion:** a tuck jump instead of the flip.

## Palette and look

Unchanged: the skins' own colours (`js/skins.js`). The robot's sparks are its
eye blue (#4fd8ff), the ghost's are pale blue-white, the ninja's smoke is grey.
