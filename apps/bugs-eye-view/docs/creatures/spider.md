# Motor card: Spider (run 4, phase 2)

Built by `tools/builders/bodies/spider_body.gd` (`SpiderBody.build`, called
from `actor_builder.gd`) with the shared kit in `bug_bodies.gd`: one skinned
mesh, 2 surfaces (`bug_skin`, `bug_shell`). Animated by
`scripts/bugs/bug_rig.gd` (motor v2, kind "spider"). Medium and up; Low keeps
the run-3 body.

## Body plan (control pivots under `Visual`, one bone each)
| Part | Pivot | Moves (degrees) |
|---|---|---|
| Carapace (raised eye mound, radial grooves, pale centre band) | `Thorax` | pitch -10..+10, roll +-8 |
| Eye mound and eight eyes (front pair big, crisp highlight) | `Thorax/Head` | pitch -10..+15, yaw +-10 |
| Chelicerae (metallic blue-green) with fangs | `Thorax/Head/JawL/R` | fangs unfold 0..60 |
| Palps (a stalk and a hairy club) | `PalpL/R` (the gameplay nodes) -> `Tip` | tap, drum, raise to listen |
| Abdomen (leaf pattern, chevrons, pale heart mark, spinnerets) | `Thorax/Belly` | trails turns +-10, pulses with the breath |
| Legs x8 (long, banded at every joint, hairy, long spines, scopula pads) | `LegL1..R4` -> `Knee` -> `Ankle` | two-bone knee, rolling tarsus |

## Detail scale
Front eyes +20%, eye highlights +20%, joint bands +15%, leg spines +20%,
chelicerae sheen +10%. Collision sphere unchanged.

## Gaits
| Speed | Pattern | Duty |
|---|---|---|
| Creep | Wave, back to front, each pair after the last | 0.85 |
| Walk | Two alternating sets of four (L1 R2 L3 R4 / R1 L2 R3 L4), front pair probing ahead | 0.6 |
| Sprint | The same sets at the cap (8 cycles a second), long strides | 0.5 |

## Motor skills
1. Start / stop: the body stays level while the long legs take up the load.
2. Turn in place: each hip's own travel steps the legs, pair after pair.
3. Wall and ceiling: legs splay wide, the body hugs the surface.
4. Startle: it drops low, front legs raised.
5. Land (after a zip): legs fold in mid-air, then reach out together.
6. Groom: a leg is drawn through the chelicerae.
7. Feed: the fangs unfold, the palps work.
- **Signature, the ripple listen** (Sense): with Sense on, standing on a
  surface, it splays and sinks, lifts its front pair and holds them
  hovering, feeling for vibrations; the palps rise.
- **Zip**: legs tucked tight while it rides its line.
- **Surprise habit, the palp drum**: now and then, standing still, it drums
  the floor with its palps in quick alternating taps (a slow beat with
  reduced motion), like a suitor knocking.

## Senses
The front legs move first (raised and turned toward a vibration), then the
palps; the eyes never move, the body turns instead.

## Personality: patient, precise, sudden
Long still spells, slow deliberate steps, then fast decisive moves.

## Palette (vertex colours)
| Role | Colour |
|---|---|
| Base | 0.34, 0.25, 0.17 |
| Shadow (grooves, joint bands) | 0.1, 0.07, 0.05 |
| Accent (centre band, chevrons, heart mark) | 0.84, 0.74, 0.56 |
| Hidden flash (metallic chelicerae) | blue-green 0.2, 0.46, 0.43 |
| Eye | glossy black, crisp white highlight |
