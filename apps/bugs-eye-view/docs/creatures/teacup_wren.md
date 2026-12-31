# Motor card: Teacup Wren (run 4, phase 4 - backyard bird bath)

`critter_bodies.gd` (`_wren`): one skinned mesh, one material
(`critter_teacup_wren`, clearcoat, `crackle` glaze texture, both sides drawn for
the wing and tail fans), 3,102 vertices. Animated by
`scripts/critters/bird_critter.gd`.

## Body plan
| Part | Bone | Moves |
|---|---|---|
| Body | `Body` | hop arc, bath dips, shake |
| Neck, head, beak | `Neck` -> `Head` -> `BeakLo` | head snaps between fixed looks; tilt to look with one eye; preen reach |
| Tail (cocked fan) | `Tail` -> `Tail2` | cocked up 45, flicks up after landings and looks |
| Wings (folded fans) | `WL/WR` -> `WL2/WR2` | folded on the back; open root first, then tips; flutter in the bath |
| Legs x2 (3 toes forward, 1 back) | `L/R` -> `Up/Lo/Ft` | two-bone IK, joint bends backward |

## Gait (small bird)
Two-footed hops round the rim (both feet up together, both down: audit),
short flights. Feet still while perched (slip 0.000).

## Motor skills
1. Hop (two feet).  2. Head snaps (8-10 per 5 s).  3. Tail flick.
4. Fly and land.  5. Bathe: dips and flutters.  6. Shake.  7. Preen.
- **Signature, the bath**: hops into the water, dips and flutters (5 Hz with
  reduced motion), hops out, shakes and preens.

## Senses and reactions
Head first, in snaps. Curious: turns side-on and tilts its head to look with
one eye. Scared: flies to the fence top, waits there, flies back to the rim.

## Personality: perky, vain, jumpy

## Palette
Glaze white 0.94, 0.95, 0.97 / cobalt 0.12, 0.24, 0.62 / wash blue 0.55, 0.65,
0.86 / gilt edge 0.82, 0.64, 0.3 / legs 0.6, 0.48, 0.44; black eyes.
