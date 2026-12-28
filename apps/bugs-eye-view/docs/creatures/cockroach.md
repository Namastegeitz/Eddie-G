# Motor card: Cockroach (run 4, phase 1)

Built from `tools/builders/bug_bodies.gd` (`BugBodies.cockroach`, called from
`actor_builder.gd`) with `tools/builders/creature_mesh.gd` (one skinned mesh,
2 surfaces: `roach_skin`, `roach_shell`), animated by `scripts/bugs/bug_rig.gd`
(motor v2 layer). Flag `BugRig.motor_v2`, Medium and up; Low keeps the run-3
body and rig. Motor settings the rig reads sit on the skeleton's `motor` meta.

## Body plan (control pivots under `Visual`, one bone each)
| Part | Pivot | Moves (degrees) |
|---|---|---|
| Thorax (body root for bob, lean, flinch, squeeze) | `Thorax` | pitch -15..+12, roll +-10, drop 0..0.45 units |
| Shield (pronotum, pale rim, two dark spots) | `Thorax/Pronotum` | pitch +-5 (flexes with the head) |
| Head (tucked under the shield, mouth down) | `Thorax/Head` | pitch -25..+20, yaw +-15 |
| Mouth palps (5 segments, 2 joints) | `Thorax/Head/PalpL`, `PalpR` (+ `/Tip`) | swing +-30, tip +-35 |
| Antennae (filiform, longer than the body) | `AntennaL/R` -> `Tip` -> `Tip2` | base yaw +-60, pitch -30..+50; each joint +-40 on springs |
| Wing covers (tegmina) | `Thorax/WingCoverL/R` | lift 0..25, part 0..8 |
| Abdomen | `Thorax/Belly` -> `Plate1..5` | pitch +-12, plates telescope 0..0.035 each (pale skin shows) |
| Cerci | `Thorax/Belly/Plate5/CercusL/R` | +-25 on springs |
| Legs x6 | `LegL1..R3` (hip) -> `Knee` -> `Ankle` | hip yaw +-50 around rest, lift -30..+60; knee 30..150 interior; tarsus roll -40..+30 |

## Detail scale (over life size, to read on a phone)
Eyes +15%, antenna base +15%, tibial spines +20%, claws +20%, palps +15%, shield
spots +10%. The collision sphere (r 0.35) is unchanged.

## Gaits (driven by distance, feet planted in the world)
| Speed | Pattern | Stride | Rate | Duty (share of cycle a foot is down) |
|---|---|---|---|---|
| Creep (< 3 u/s, sneaking, squeezing) | Wave, one leg at a time, back to front: L3 L2 L1 R3 R2 R1 | 0.35-0.65 | 1-4 Hz | 0.83 |
| Walk (9 u/s) | Alternating tripod: L1 R2 L3 / R1 L2 R3 | 1.33 | 6.7 Hz | 0.6 |
| Run (15 u/s) | Tripod, body raised, nose up 8 deg | 1.9 | 8 Hz (cap; 6 at 30 fps) | 0.5 |
| Top speed (scatter, dash 20 u/s) | Rear-leg sprint: front legs lift clear, middle and hind legs drive | 2.5 | 8 Hz | 0.45 |

Stride grows first (0.3 + 0.115 x speed), then the rate, capped at 8 per second
(6 below 40 fps); the stride never outgrows what the legs can reach, so past
that the steps come faster. Each foot lands ahead of its rest spot by half its
stance sweep, along its own hip's travel (so turning steps too), and the stance
slides along the leg's reachable chord: front feet work behind their rest spot,
back feet ahead of it. Feet that are far from rest when the bug stops take a
settling step each.

As built (audit phase 29, kitchen floor): walking slip 0.0% of body length,
running 0.0-1.8% (limit 5%); turning on the spot takes 6 steps per quarter turn.

## Motor skills
1. **Start**: body dips and leans forward for 80 ms while it is already moving (input never waits).
2. **Stop**: nose pitches forward then back (spring overshoot); feet re-step to rest.
3. **Turn in place**: hips swing with the turn, so legs step even when the body stays put.
4. **Wall grip**: legs splay 15% wider, tarsi pressed flat, body 0.05 closer to the surface.
5. **Startle flinch**: crouch, antennae whip back, legs pull in for 90 ms, overshoot, settle (hit, knockdown, a light flicking on, a strike landing near).
6. **Land**: legs reach down before touchdown; body drops with the impact speed, squashes and springs back.
7. **Dodge skid**: legs scramble at the rate cap during the dash, then the feet brace ahead and slide briefly while the body tips back.
8. **Groom**: a front leg lifts the antenna and draws it down through the mouthparts, palps working.
9. **Feed / taste**: head dips and palps tap fast while sensing.
10. **Play dead**: on its back, legs curled, a slow twitch now and then.
- **Signature, the Squeeze**: flattens (plates spread and drop), legs splay out flat
  and ripple in a wave from back to front, antennae swept back, so it slides into a gap.
- **Surprise habit, the rear-leg sprint**: at top speed it rears up and runs on its
  middle and hind legs, front legs held up (real cockroaches do this).

## Senses
Antennae move first (they swing toward a crumb, a noise or a threat), then the head
turns, then the body. Palps twitch while it thinks.

## Personality: wary, quick, opportunistic
Short anticipation (60-80 ms), stiff springs (fast settles), restless antennae (a
new look every 0.4-1.6 s, random), and a freeze of 0.1 s before it bolts.

## Palette (baked into vertex colours, one material per surface)
| Role | Colour |
|---|---|
| Base (shell, legs) | chestnut 0.42, 0.24, 0.10 |
| Shadow (joints, underside, plate edges) | umber 0.17, 0.09, 0.04 |
| Accent (shield rim, leg spines' tips) | amber 0.80, 0.62, 0.38 |
| Hidden flash (skin between plates, shows on stretch) | cream 0.88, 0.76, 0.56 |
| Eye | black-plum 0.06, 0.04, 0.05 with a crisp highlight (faceted) |
