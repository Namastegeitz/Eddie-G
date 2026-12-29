# Motor card: Fly (run 4, phase 2)

Built by `tools/builders/bodies/fly_body.gd` (`FlyBody.build`, called from
`actor_builder.gd`) with the shared kit in `bug_bodies.gd`: one skinned mesh,
3 surfaces (`bug_skin`, `bug_matte`, `bug_wing`). Animated by
`scripts/bugs/bug_rig.gd` (motor v2, kind "fly"). Medium and up; Low keeps
the run-3 body.

## Body plan (control pivots under `Visual`, one bone each)
| Part | Pivot | Moves (degrees) |
|---|---|---|
| Thorax (grey, four dark stripes, stiff black bristles, halteres) | `Thorax` | pitch -10..+10, roll +-8 |
| Head (huge faceted red-brown eyes, silvery-gold face stripe, feathered antennae) | `Thorax/Head` | pitch -15..+15, yaw +-25 (flies turn their heads) |
| Proboscis (sponge tip) | `Thorax/Head/Proboscis` | folded under the head; swings down 0..37 to dab |
| Abdomen (checkered, shimmers silver) | `Thorax/Belly/Plate1..4` | telescopes with the breath |
| Wings (clear, veined) | `WingL/R` (the gameplay nodes) | fold back over the body; beat in flight |
| Wing blur (see-through fans) | `Thorax/BlurL/R` | shown only while the wings beat, never with reduced motion |
| Legs x6 (bristly, pale sticky pads) | `LegL1..R3` -> `Knee` -> `Ankle` | two-bone knee, rolling tarsus |

## Detail scale
Eyes +10% (they already fill the head), face stripe +20%, thorax bristles
+20%, foot pads +20%. Collision sphere unchanged.

## Gaits
| Speed | Pattern | Duty |
|---|---|---|
| Creep | Wave, back to front | 0.83 |
| Walk | Alternating tripod, quick and jerky | 0.6 |
| Flight | Legs dangle and sway under the body, wings a blur | - |

## Motor skills
1. Start / stop: sudden, with a little overshoot.
2. Turn in place: each hip's own travel steps the legs.
3. Cling (walls, ceilings): the sticky pads splay wide.
4. Startle: it crouches and the wings lift, ready to go.
5. Take-off: the legs kick down hard as the wings start.
6. Land: the legs reach out together, the body bobs.
7. Feed: the proboscis swings down and dabs the floor.
- **Signature, the hand-rub**: standing still, it rubs its front feet
  together in front of its face, wipes them over its big eyes, then draws
  its hind legs back over its wings (slow rubs with reduced motion).
- **Surprise habit, the taste dab**: now and then it tilts its head down and
  dabs the floor with its sponge-tipped proboscis, tasting where it stands.

## Senses
The head turns first (on its thin neck), then the whole body swings round.

## Personality: twitchy, fastidious, bold
Very quick springs, short still spells, constant grooming.

## Palette (vertex colours)
| Role | Colour |
|---|---|
| Base | grey 0.32, 0.31, 0.29 |
| Shadow (stripes, bristles) | 0.06, 0.06, 0.06 |
| Accent (abdomen checks) | 0.62, 0.56, 0.42 |
| Hidden flash (silvery-gold face stripe) | 0.86, 0.74, 0.42 |
| Eye | red-brown 0.5, 0.1, 0.06, faceted |
