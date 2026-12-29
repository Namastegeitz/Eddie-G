# Motor card: Cricket (run 4, phase 2)

Built by `tools/builders/bodies/cricket_body.gd` (`CricketBody.build`, called
from `actor_builder.gd`) with the shared kit in `bug_bodies.gd`: one skinned
mesh, 2 surfaces (`bug_skin`, `bug_shell`). Animated by
`scripts/bugs/bug_rig.gd` (motor v2, kind "cricket"). Medium and up; Low
keeps the run-3 body.

## Body plan (control pivots under `Visual`, one bone each)
| Part | Pivot | Moves (degrees) |
|---|---|---|
| Pronotum (a saddle: flat top, lobes down the sides, two pale marks) | `Thorax` | pitch -10..+12, roll +-8 |
| Head (big, round, glossy, a tawny band, three ocelli) | `Thorax/Head` | pitch -12..+12, yaw +-12 |
| Palps (long, pale, hanging) | `Thorax/Head/PalpL/R` -> `Tip` | tap the floor while it stands |
| Antennae (longer than the body, finely ringed) | `AntennaL/R` -> `Tip` -> `Tip2` | spread 1.15x, swept back +-115 in the habit |
| Wing covers (flat top, sides folded down, file and harp veins, golden base) | `Thorax/WingCoverL/R` (right on top) | lift 0..24 to sing |
| Abdomen (five plates, finely haired, pale skin between) | `Thorax/Belly/Plate1..5` | telescope with the breath |
| Cerci (long, hairy) | `Belly/CercusL/R` | trail the turns |
| Legs: front and middle slender (ears on the front knees); drumstick hind legs with spined shins | `LegL1..R3` -> `Knee` -> `Ankle` | hind femur folds 0..150 in the coil |

## Detail scale
Eyes +10%, ocelli +20%, front-knee ears +20%, hind-shin spines +20%, file
ridges +15%. Collision sphere unchanged.

## Gaits
| Speed | Pattern | Duty |
|---|---|---|
| Creep | Wave, back to front, the hind legs dragging long | 0.83 |
| Walk | Alternating tripod; the hind legs take long, slow strides | 0.62 |
| Sprint | Tripod at the cap (8 cycles a second), longer strides | 0.55 |

## Motor skills
1. Start / stop: the hind legs push off, the body pitches nose-down at a stop.
2. Turn in place: each hip's own travel steps the legs.
3. Climb: hind legs brace wide, front legs reach.
4. Startle: it crouches, antennae swing back, ready to leap.
5. Land: front legs take it first, the body sinks, the hind legs fold back in.
6. Groom: a front leg draws an antenna through.
7. Feed: palps tap and the head dips.
- **Signature, coil and kick** (Leap): while the jump charges, the hind
  femora fold up against the body, the body sinks and tips nose-up and the
  antennae swing back; on release the hind legs kick straight out behind
  and the front legs reach forward, then all six fold for the landing.
- **Chirp** (primary): the wing covers lift and shiver (no shiver with
  reduced motion), the body rising a touch on each phrase.
- **Surprise habit, the antenna sweep**: standing still, it draws one long
  antenna back along its body to its tail, then the other, the head turning
  with each.

## Senses
Antennae first (they are always moving), then the front-knee ears: the
front legs lift and turn toward a sound before the head does.

## Personality: wary, springy, vain
Quick springs, sudden stillness, long fussy grooming.

## Palette (vertex colours)
| Role | Colour |
|---|---|
| Base | 0.14, 0.095, 0.065 |
| Shadow (joints, wing-cover folds) | 0.05, 0.035, 0.025 |
| Accent (head band, hind-femur stripes, pronotum marks) | tawny 0.6, 0.4, 0.18 |
| Hidden flash (golden wing-cover base, shown when it sings) | 0.92, 0.76, 0.42 |
| Eye | 0.08, 0.05, 0.03, pale rim |
