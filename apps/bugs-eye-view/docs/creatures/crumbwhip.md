# Motor card: Crumbwhip (run 4, phase 4 - kitchen)

`critter_bodies.gd` (`_crumbwhip`): one skinned mesh, one material
(`critter_crumbwhip`, metallic foil), 2,092 vertices, normals jittered so each
plate flashes. Animated by `scripts/critters/wave_critter.gd`.

## Body plan
| Part | Bone | Moves |
|---|---|---|
| Body (6 plates, carrot-shaped, flat) | `S0..S5` (chain) | each plate sits on the head's path, plus a small travelling wave |
| Antennae x2 | `AL1/AL2`, `AR1/AR2` | springs, sweep and point at what it watches |
| Whip tails x3 | `TL1-3`, `TM1-3`, `TR1-3` | springs on turn rate; snap when it stops dead |
| Legs x6 | in the body mesh | short, splayed (blur at speed) |

## Detail scale
Eyes +20%, antennae and tails thicker than life so they read. No collision.

## Gait (many-legged pour)
The head leads; every plate follows the same path (sampled every 0.035 u, so
the body keeps its length at any speed: audit 1.10-1.13 u, 0.03 off the line).
Dashes of 4-14 u at up to 9 u/s (18 when bolting), stops dead, pauses 0.6-2.4 s.

## Motor skills
1. Start fast.  2. Stop dead (tails whip).  3. Turn on the path.
4. Feel the air with the antennae.  5. Hug the gap's back edge.
6. Flatten into the dark (hide).
- **Signature, the pour**: dash, stop, tails snap, pour on.

## Senses and reactions
Antennae first. Curious: comes to the lip of the toe-kick and reaches toward
you, darts back if you come within 3 u. Scared: races to the end of the gap
and flattens out of sight.

## Personality: skittish, quick, nosy

## Palette
Foil silver 0.8, 0.82, 0.86 / seam shadow 0.42, 0.44, 0.5 / pale belly / dark
eye beads.
