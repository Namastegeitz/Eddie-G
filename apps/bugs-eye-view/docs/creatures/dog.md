# Motor card: Dog (run 4, phase 3)

Built by `tools/builders/bodies/pet_body.gd` (`PetBody.build(v, "dog", 1.4)`,
called from `actor_builder.gd`) with the shared `creature_mesh.gd`: one skinned
mesh, 3 surfaces (`pet_fur`, `pet_skin`, `pet_eye`), 4,651 vertices, 37 bones. Fur on
UVs baked from the rest pose: wrapped round the body, neck, muzzle, legs and
tail, boxed on the skull.
Animated by `scripts/threats/pet_rig.gd` (`Pet.motor_v2`). Medium and up; Low
keeps the run-3 body (20 meshes). The run-3 pivots stay, posed by the same AI
code, and the rig reads them as intent.

## Body plan (bones)
| Part | Bones | Moves (degrees) |
|---|---|---|
| Spine (lumbar) | `Spine` | flexes and extends +-18 at the bound (0.64 rad end to end), roll and pitch on springs |
| Chest and shoulder blades | `Chest`, `ScapL/R` | blades ride up as each front leg takes the weight (0.03-0.11 units at the trot) |
| Front legs | `F?_Upper/_Lower/_Meta/_Paw` | two-bone IK to the wrist, elbow back, paw spreads on load |
| Hips and hind legs | `Hips`, `H?_Upper/_Lower/_Meta/_Paw` | two-bone IK, stifle forward, hock back |
| Neck, head | `Neck`, `Head` | the neck takes 42% of each head turn |
| Jaw (jowls), tongue | `Jaw`, `Tongue` | bark and growl open it in pulses; pants with the tongue out after running |
| Ears (long, floppy, two bones each) | `EarL/R` -> `EarL2/R2` | pendulum springs driven by gravity and the head's own swing |
| Lids | `LidL/R` | blink |
| Tail (5 joints) | `Tail1..Tail5` | springs root to tip; wags from the AI |

## Detail scale
Not pushed past life size: from a bug's height the dog fills the screen. Toes,
jowls, the collar and its tag are modelled so they read up close. Hitbox
(capsule r 3.36, h 14) unchanged.

## Gaits (driven by distance travelled; footfall FL, FR, HL, HR)
| Speed | Pattern | Duty |
|---|---|---|
| Walk (patrol 5 u/s) | Four separate beats | 0.7 |
| Trot (search 7 u/s) | Diagonal pairs | 0.5 |
| Bound (chase 11.5 u/s) | Hind pair then front pair, spine flexing | 0.36 |

As built (audit phase 32, living room floor): walk and trot slip 0.000, bound
0.018 (0.1% of body length, limit 5%); walk paws lift at least 0.24 cycles
apart, never more than 2 off the floor; trot diagonals 98%; bound pairs land
together (69%, 66%), spine flex 0.64 rad; 7 steps turning on the spot.

## Motor skills
1. Start / stop: lean and settle on springs.
2. Turn in place: each hip's own travel steps the legs round.
3. Perch jump and landing: legs tuck, reach down, the body drops with the impact.
4. Startle flinch (stunned): crouch, ears back.
5. Habits from the AI's idle acts, paws planted: sit, lie (sphinx), scratch (a
   hind paw at the neck, fast), stretch (play bow), drink (tongue lapping), dig
   (front paws paddling).
6. Sleep: lying low, slow breaths, lids shut.
7. Fetch and play from the run-3 AI, with the new gaits under it.
- **Signature, the shake:** the roll travels from the head to the chest to the
  hips (the hips 2 frames behind the head in the test) at 34 rad/s (17 with
  reduced motion), the skin rolls with it and the ears flap behind (0.20 rad),
  then the tail.

## Senses
The head turns first (the neck takes 42% of it), the body follows, the long
ears swing in last.

## Personality: eager, loyal, a bit clumsy
Medium springs with some bounce; ears and jowls always a beat late.

## Palette (vertex colours)
| Role | Colour |
|---|---|
| Base | tan 0.72, 0.46, 0.22 |
| Shadow (saddle) | black 0.10, 0.085, 0.075, deep tan 0.58, 0.35, 0.15 at the edges |
| Accent (chest, legs, muzzle, blaze, tail tip) | white 0.95, 0.93, 0.88 |
| Collar and tag | red 0.66, 0.10, 0.09; gold 0.88, 0.70, 0.28 |
| Eye | brown 0.36, 0.20, 0.07, dark pupil, one highlight |
