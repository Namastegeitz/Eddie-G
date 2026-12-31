# Motor card: Lampmoth (run 4, phase 4 - living room)

`critter_bodies.gd` (`_lampmoth`): one skinned mesh, one material
(`critter_lampmoth`, backlight on, both sides drawn), 3,973 vertices. Animated by
`scripts/critters/moth_critter.gd`.

## Body plan
| Part | Bone | Moves |
|---|---|---|
| Thorax (furry), head, comb antennae | `Thorax` -> `Head`, `AntL/AntR` | head +-35 toward what it watches; antennae on springs |
| Abdomen (banded) | `Abd1` -> `Abd2` | trails the wingbeat on a spring |
| Forewings (pleated fans) | `WFL/WFR` -> `WFL2/WFR2` | beat 9 Hz (3.5 with reduced motion), fold back flat at rest, fan open slowly |
| Hindwings | `WHL/WHR` | beat a quarter-cycle behind |

## Detail scale
Antennae combs +25%, pleats deeper than life so the lampshade reads.

## Flight
A loop round the shade: in front of it low, back over its top (it never flies
through the shade or the wall; audit: 0.8 u clear). Banks into turns.

## Motor skills
1. Take off.  2. Loop and bank.  3. Land on the shade.  4. Fold flat.
5. Slow fan.  6. Hover near you.  7. Dive into the shade to hide.
- **Signature, the slow fan**: resting on the shade, it opens its pleated wings
  and folds them back like the shade's own pleats.

## Senses and reactions
Antennae, then head. Rests more while the reading lamp is off. Curious: hovers
near you if the way is clear. Scared: dives up inside the shade and stays out
of sight 4-9 s.

## Personality: dreamy, drawn, fussy

## Palette
Parchment 0.93, 0.85, 0.66 / cream 0.92, 0.82, 0.62 / burgundy trim 0.46, 0.15,
0.11 / gold edge 0.88, 0.66, 0.26 / bulb glow 1.0, 0.86, 0.45 / fuzz 0.5, 0.34, 0.2.
