# Motor card: Ladybug (run 4, phase 2)

Built by `tools/builders/bodies/ladybug_body.gd` (`LadybugBody.build`, called
from `actor_builder.gd`) with the shared kit in `bug_bodies.gd`: one skinned
mesh, 3 surfaces (`bug_skin`, `bug_gloss`, `bug_wing`). Animated by
`scripts/bugs/bug_rig.gd` (motor v2, kind "lady"). Medium and up; Low keeps
the run-3 body.

## Body plan (control pivots under `Visual`, one bone each)
| Part | Pivot | Moves (degrees) |
|---|---|---|
| Pronotum (black, cream front corners and notch) | `Thorax` | pitch -8..+8, roll +-6 |
| Head (small, black, two cream spots, hatchet palps) | `Thorax/Head` | pitch -12..+20, draws back under the pronotum when shelled |
| Antennae (short, three-bead club) | `AntennaL/R` -> `Tip` -> `Tip2` | joints +-40 on springs, fold flat when shelled |
| Wing cases (glossy red domes, seven spots) | `ShellL/R` (the gameplay nodes) | front hinge: tail lifts 0..36, rolls out 0..40, swings wide 0..34 |
| Hind wings (smoky amber, dark veins) | `Thorax/HindWingL/R` | folded under the cases; unfold and beat 0..60 in flight |
| Wing blur (see-through fans) | `Thorax/BlurL/R` | shown only while the wings beat, never with reduced motion |
| Underside (black, faint plate rings) | `Thorax` | - |
| Legs x6 (black, short, pale tarsal pads) | `LegL1..R3` -> `Knee` -> `Ankle` | as the cockroach; tuck flat under the dome |

## Detail scale
Eyes +15%, head spots +20%, antenna club +20%, palps +20%, spots on the cases
+10% (they read as seven at phone size). Collision sphere unchanged.

## Gaits
| Speed | Pattern | Duty |
|---|---|---|
| Creep | Wave, back to front | 0.83 |
| Walk | Alternating tripod, quick short steps under the dome | 0.6 |
| Sprint (it has none) | - | - |

## Motor skills
1. Start / stop: the dome rocks forward, then settles back.
2. Turn in place: each hip's own travel steps the legs.
3. Climb: legs splay, the dome hugs the surface.
4. Startle: head and antennae draw in, the body drops.
5. Land: the cases snap shut, the dome bobs once.
6. Groom: a front leg draws an antenna through.
7. Squeeze: the dome lowers, legs out wide.
- **Signature, Shell up** (held): legs fold flat under the dome, the head
  draws back under the pronotum, the antennae lie flat; nothing sticks out.
  And the **flutter**: the cases lift tail-first from the front hinge, roll
  out and swing wide; the amber hind wings unfold and beat under a faint blur.
- **Surprise habit, the wing tidy**: after landing, and now and then while
  standing still, the cases crack open twice and the hind-wing tips peek out
  and are tucked back in, the head nodding with it.

## Senses
The short antennae tap first; the head turns a little, the dome not at all.

## Personality: plucky, tidy, round
Quick short steps, a bob on every stop, fussy little resettles.

## Palette (vertex colours)
| Role | Colour |
|---|---|
| Base (wing cases) | red 0.8, 0.09, 0.04 |
| Shadow (case rims, underside of the cases) | 0.5, 0.04, 0.02 |
| Accent (head spots, pronotum corners) | cream 0.93, 0.9, 0.8 |
| Hidden flash (hind wings, shown only in flight) | amber 0.78, 0.62, 0.42 |
| Eye | black 0.03, 0.02, 0.02, pale rim |
