# Motor card: Ant (run 4, phase 2)

Built by `tools/builders/bodies/ant_body.gd` (`AntBody.build`, called from
`actor_builder.gd`) with the shared kit in `bug_bodies.gd` and
`creature_mesh.gd`: one skinned mesh, 2 surfaces (`bug_skin`, `bug_shell`),
5,425 vertices. Animated by `scripts/bugs/bug_rig.gd` (motor v2, kind "ant").
Medium and up; Low keeps the run-3 body.

## Body plan (control pivots under `Visual`, one bone each)
| Part | Pivot | Moves (degrees) |
|---|---|---|
| Mesosoma (pronotum hump, mesonotum, propodeum with two small spines) | `Thorax` | pitch -15..+12, roll +-10 |
| Head (heart-shaped, flat face, clypeus) | `Thorax/Head` | pitch -25..+20, yaw +-15 |
| Mandibles (curved, three teeth each) | `Thorax/Head/JawL`, `JawR` | open 0..25, chew while sensing |
| Antennae (elbowed: long scape, beaded funiculus, three-bead club) | `AntennaL/R` -> `Tip` (elbow) -> `Tip2` | scape lifted 37 deg, spread 1.4x; joints +-40 on springs |
| Petiole (one upright scale) | `Thorax/Belly` | trails turns +-9, pitch +-5 |
| Gaster (four glossy plates over pale skin, golden hairs, acidopore) | `Thorax/Belly/Gaster` -> `Plate1..4` | curl 0..40 (tip down), plates telescope with the breath |
| Legs x6 (slender, comb spur, five-part tarsus) | `LegL1..R3` -> `Knee` -> `Ankle` | as the cockroach |

## Detail scale
Eyes +15%, mandibles +20%, antenna club +20%, hairs +20%. Collision sphere
(r 0.35) unchanged.

## Gaits
| Speed | Pattern | Duty |
|---|---|---|
| Creep (< 3 u/s) | Wave, back to front, left then right | 0.83 |
| Walk (5.5 u/s) | Alternating tripod | 0.62-0.6 |
| Sprint (9 u/s) | Tripod, stride capped by reach, rate up to 8 Hz | 0.55 |

As built (audit phase 30, kitchen floor): walking slip 0.0% of body length
(limit 5%), 6 steps per quarter turn on the spot.

## Motor skills
1. Start / stop: lean and settle on springs (shared with every bug).
2. Turn in place: each hip's own travel steps the legs.
3. Wall grip: legs splay, tarsi flat, body closer to the wall.
4. Startle flinch: crouch, antennae whip back, legs pull in.
5. Land: legs reach down, body drops with the impact.
6. Groom: a front leg draws an antenna through the comb and mouthparts.
7. Feed: mandibles open and chew while sensing or tasting.
- **Signature, the recruit drum** (on Decoys): the gaster curls down until its
  tip touches the floor (laying a scent trail), the head drops and the antennae
  drum the floor left-right at 5 Hz (1.5 Hz with reduced motion), then the
  gaster springs back up.
- **Surprise habit, the trail check**: idle "taste" taps both antenna tips on
  the floor in turn, checking the trail it walked.

## Senses
Antenna clubs move first, then the head, then the gaster swings with the turn.

## Personality: busy, dutiful, curious
Quick springs, frequent short looks (antennae re-aim every 0.4-1.6 s), jaws that
never quite stop working.

## Palette (vertex colours)
| Role | Colour |
|---|---|
| Base (head, mesosoma, legs) | rust 0.46, 0.15, 0.06 |
| Shadow (sutures, joints, underside) | 0.16, 0.05, 0.025 |
| Gaster | mahogany 0.25, 0.075, 0.04 with amber plate edges |
| Hidden flash (skin between gaster plates) | 0.88, 0.66, 0.42 |
| Eye | 0.04, 0.03, 0.03, faceted, paler rim |
