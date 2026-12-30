# Motor card: Puppy (run 4, phase 3)

Built by `tools/builders/bodies/pet_body.gd` (`PetBody.build(v, "puppy", 0.8)`,
called from `actor_builder.gd`) with the shared `creature_mesh.gd`: one skinned
mesh, 3 surfaces (`pet_fur`, `pet_skin`, `pet_eye`), 4,453 vertices, 37 bones. Fur on
UVs baked from the rest pose: wrapped round the body, neck, muzzle, legs and
tail, boxed on the skull.
Animated by `scripts/threats/pet_rig.gd` (`Pet.motor_v2`). Medium and up; Low
keeps the run-3 body (21 meshes). The run-3 pivots stay, posed by the same AI
code, and the rig reads them as intent.

## Body plan (bones)
As the dog, with puppy proportions: a big head, a short back (rear half 80% of
the dog's), legs set further in, a short tail.

| Part | Bones | Moves (degrees) |
|---|---|---|
| Spine | `Spine` | flexes and extends +-18 at the bound (0.64 rad end to end) |
| Chest and shoulder blades | `Chest`, `ScapL/R` | blades ride up 0.02-0.06 units at the trot |
| Legs | `F?_*`, `H?_*` | two-bone IK, paws spread on load |
| Neck, head | `Neck`, `Head` | the neck takes 42% of each head turn |
| Jaw, tongue | `Jaw`, `Tongue` | yips and yelps, panting |
| Ears (floppy, two bones each) | `EarL/R` -> `EarL2/R2` | loose pendulum springs |
| Tail (5 joints) | `Tail1..Tail5` | springs, wags |

## Detail scale
Eyes 28% bigger than the dog's for its body size, big paws. Hitbox (capsule
r 1.92, h 8) unchanged.

## Gaits (driven by distance travelled)
| Speed | Pattern | Duty |
|---|---|---|
| Walk (patrol 5.5 u/s) | Four separate beats | 0.7 |
| Trot (search 7.5 u/s) | Diagonal pairs | 0.5 |
| Bound (chase 10.5 u/s) | Hind pair then front pair, spine flexing | 0.36 |

As built (audit phase 32, kitchen floor): walk, trot and bound slip 0.000
(limit 5% of body length); walk paws lift at least 0.24 cycles apart, never
more than 2 off the floor; trot diagonals 97%; bound pairs land together
(69%, 73%); 10 steps turning on the spot.

## Motor skills
1. Start / stop: loose springs, so it lurches into a run and wobbles to a stop.
2. Turn in place: steps round, then swings past the new heading.
3. Perch jump and landing: lands heavy, the chest dips.
4. Startle flinch (stunned): crouch, ears flat.
5. Habits, paws planted: sit, lie, scratch, stretch (play bow), drink, dig.
6. Sleep: flat out, slow breaths.
7. Trips over its own feet (below).
- **Signature, overshoot and trip:** the body's yaw follows the heading on a
  loose spring (2.2 Hz, damping 0.28), so it swings past every turn and back
  (-0.19 / +0.20 rad in the test). Every 8-16 s at a run, one front paw lands
  across the other; the chest dips (-0.32 units in the test), the paw holds a
  moment, then it scrambles on.

## Senses
The head turns first, and the body follows almost at once and swings past.

## Personality: bouncy, clumsy, keen
Underdamped springs everywhere; ears and tail keep moving after it stops.

## Palette (vertex colours)
| Role | Colour |
|---|---|
| Base | cream-white 0.96, 0.93, 0.87 |
| Shadow (ears, eye patch) | brown 0.55, 0.34, 0.16 |
| Accent (small saddle) | black 0.12, 0.10, 0.09 |
| Hidden flash (belly) | pink 0.97, 0.80, 0.76 |
| Eye | brown 0.36, 0.20, 0.07, dark pupil, one highlight |
