# Motor card: Stink bug (run 4, phase 2)

Built by `tools/builders/bodies/stink_bug_body.gd` (`StinkBugBody.build`,
called from `actor_builder.gd`) with the shared kit in `bug_bodies.gd`: one
skinned mesh, 2 surfaces (`bug_skin`, `bug_matte`). Animated by
`scripts/bugs/bug_rig.gd` (motor v2, kind "stink"). Medium and up; Low keeps
the run-3 body.

## Body plan (control pivots under `Visual`, one bone each)
| Part | Pivot | Moves (degrees) |
|---|---|---|
| Pronotum (wide, pointed shoulders, pale front band) | `Thorax` | pitch -10..+10, roll +-8 |
| Head (small, pointed, pale centre lobe, beak folded under) | `Thorax/Head` | pitch -15..+12, yaw +-10 |
| Antennae (five segments, cream bands on the last two) | `AntennaL/R` -> `Tip` -> `Tip2` | spread 1.2x, joints +-40 on springs |
| Hemelytra (leathery halves, dark veined membrane tips) | `Thorax/WingCoverL/R` | lift 0..13 when it hops |
| Scutellum (the big triangle, two pale spots) | `Thorax/Belly` | trails turns +-9 |
| Abdomen (five plates, banded cream-and-dark edges) | `Belly/Plate1..5` | telescope with the breath, drum in the tremor |
| Legs x6 (banded femora, three-part tarsi) | `LegL1..R3` -> `Knee` -> `Ankle` | as the cockroach |

## Detail scale
Eyes +15%, ocelli +20%, antenna bands +20%, shoulder points +15%. Collision
sphere unchanged.

## Gaits
| Speed | Pattern | Duty |
|---|---|---|
| Creep | Wave, back to front | 0.83 |
| Walk | Alternating tripod, slow and deliberate | 0.62 |
| Sprint (it has none) | - | - |

## Motor skills
1. Start / stop: a heavy lean and a slow settle (it is broad and flat).
2. Turn in place: each hip's own travel steps the legs.
3. Wall grip: legs splay, the shield hugs the wall.
4. Startle flinch: crouch, antennae back, legs in.
5. Land (after a hop): wing halves settle with a wobble.
6. Groom: a front leg draws an antenna through.
7. Squeeze: shield drops flat, legs out wide.
- **Signature, the stink stance** (on Stink): a quick crouch, then up on
  straight legs with the rear tipped up toward the threat; the body shudders
  for a moment as the cloud goes off (no shudder with reduced motion) and the
  antennae flick back; it settles after 1.7 s.
- **Surprise habit, tremor talk**: now and then, standing still, it braces,
  lowers its antennae and drums a vibration message into the floor with its
  abdomen (a slow pulse with reduced motion).

## Senses
Antennae sweep first, then the whole shield turns: no neck to speak of.

## Personality: stubborn, unhurried, unbothered
Slow springs (heavy settle), long still spells, antennae that wave rather than
flick.

## Palette (vertex colours)
| Role | Colour |
|---|---|
| Base (marbled) | 0.43, 0.36, 0.27 |
| Shadow (marbling, membrane, joints) | 0.17, 0.13, 0.09 |
| Accent (bands, scutellum spots, edge squares) | cream 0.86, 0.8, 0.64 |
| Hidden flash (coppery-teal pits that catch the light) | 0.33, 0.5, 0.47 |
| Eye | red-brown 0.3, 0.07, 0.05; ocelli red |
