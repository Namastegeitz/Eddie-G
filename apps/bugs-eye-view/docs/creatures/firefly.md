# Motor card: Firefly (run 4, phase 2)

Built by `tools/builders/bodies/firefly_body.gd` (`FireflyBody.build`,
called from `actor_builder.gd`) with the shared kit in `bug_bodies.gd`: one
skinned mesh, 4 surfaces (`bug_skin`, `bug_matte`, `bug_wing`, `bug_glow`
for the lantern). Animated by `scripts/bugs/bug_rig.gd` (motor v2, kind
"firefly"). Medium and up; Low keeps the run-3 body.

## Body plan (control pivots under `Visual`, one bone each)
| Part | Pivot | Moves (degrees) |
|---|---|---|
| Pronotum hood (rose-orange, a dark centre spot, a clear front window) | `Thorax` | pitch -10..+10, roll +-8 |
| Head (small, dark, big eyes; tucked under the hood) | `Thorax/Head` | pitch -12..+15, yaw +-10 |
| Antennae (saw-toothed) | `AntennaL/R` -> `Tip` -> `Tip2` | joints +-40 on springs |
| Wing cases (soft, dark, a pale yellow rim) | `Thorax/WingCoverL/R` | held up and out 0..31 in flight |
| Hind wings (smoky) | `WingL/R` (the gameplay nodes) | folded away under the cases (scaled down) until it flies |
| Wing blur | `Thorax/BlurL/R` | shown only while the wings beat, never with reduced motion |
| Abdomen: three dark plates, then the two-plate lantern | `Thorax/Belly/Plate1..5` | the belly dips 0..17 to flash |
| Legs x6 (slender, dark, pale knees) | `LegL1..R3` -> `Knee` -> `Ankle` | two-bone knee, rolling tarsus |

## Detail scale
Eyes +15%, antenna teeth +20%, wing-case rim +15%, lantern +10%. Collision
sphere unchanged.

## Gaits
| Speed | Pattern | Duty |
|---|---|---|
| Creep | Wave, back to front | 0.83 |
| Walk | Alternating tripod, unhurried | 0.62 |
| Flight | Wing cases up and out, legs dangling, the lantern breathing | - |

## Motor skills
1. Start / stop: gentle, a small settle.
2. Turn in place: each hip's own travel steps the legs.
3. Climb: legs splay, the hood dips.
4. Startle: the hood tips down, antennae back.
5. Take-off: the cases swing up, the hind wings unfold, the legs kick down.
6. Land: the hind wings fold away under the cases, the cases close.
7. Groom: a front leg draws an antenna through.
- **Signature, the lantern flare** (Flash): the abdomen dips and the
  lantern flares, the cases lifting a little so it shows (the glow itself
  never pulses faster than 3 times a second).
- **Surprise habit, the lantern polish**: standing still, it draws its hind
  legs back and forth over the lantern, the abdomen tipped down to meet them.

## Senses
The saw-toothed antennae first; the hood tips toward what it notices.

## Personality: gentle, dreamy, shy
Soft springs, long still spells, slow antenna sweeps.

## Palette (vertex colours)
| Role | Colour |
|---|---|
| Base | 0.13, 0.1, 0.08 |
| Shadow | 0.04, 0.03, 0.03 |
| Accent (hood, wing-case rim) | rose-orange 0.93, 0.47, 0.28; rim 0.88, 0.8, 0.46 |
| Hidden flash (the lantern) | 0.92, 0.95, 0.62, glowing |
| Eye | 0.05, 0.04, 0.04, pale rim |
