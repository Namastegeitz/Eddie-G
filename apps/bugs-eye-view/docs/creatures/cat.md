# Motor card: Cat (run 4, phase 3)

Built by `tools/builders/bodies/pet_body.gd` (`PetBody.build(v, "cat", 1.0)`,
called from `actor_builder.gd`) with the shared `creature_mesh.gd`: one skinned
mesh, 3 surfaces (`pet_fur`, `pet_skin`, `pet_eye`), 4,553 vertices, 37 bones. Fur on
UVs baked from the rest pose: wrapped round the body, neck, muzzle, legs and
tail, boxed on the skull.
Animated by `scripts/threats/pet_rig.gd` (`Pet.motor_v2`). Medium and up; Low
keeps the run-3 body (22 meshes). The run-3 pivots stay, posed by the same AI
code, and the rig reads them as intent.

## Body plan (bones)
| Part | Bones | Moves (degrees) |
|---|---|---|
| Spine (lumbar) | `Spine` | flexes and extends +-18 at the bound (0.64 rad end to end), roll and pitch on springs |
| Chest and shoulder blades | `Chest`, `ScapL/R` | blades ride up 0.02-0.34 units under the fur as each front leg loads or the cat crouches; swing +-15 with the leg |
| Front legs (shoulder, elbow, wrist, paw) | `F?_Upper/_Lower/_Meta/_Paw` | two-bone IK to the wrist, elbow points back, pastern flexes, paw spreads 14% wider on load |
| Hips and hind legs (hip, stifle, hock, paw) | `Hips`, `H?_Upper/_Lower/_Meta/_Paw` | two-bone IK, stifle forward, hock back |
| Neck, head | `Neck`, `Head` | the neck takes 42% of each head turn; the head levels itself while stalking |
| Jaw, tongue | `Jaw`, `Tongue` | opens in pulses with each meow and hiss, yawns on waking (1.7 s), laps while drinking |
| Ears (broad, short, brow tufts) | `EarL/R` | the run-3 ear turn on springs (overshoot, settle), pinned back when hit |
| Lids, whiskers | `LidL/R`, `WhiskerL/R` | blink; whiskers on springs, trailing every turn of the head |
| Tail (5 joints) | `Tail1..Tail5` | springs from root (9 Hz) to tip (4.4 Hz), the tip flicks while it stalks |

## Detail scale
Not pushed past life size: from a bug's height the pets fill the screen.
Whiskers, ear tufts and toe pads are modelled so they read up close. Hitbox
(capsule r 2.4, h 10) unchanged.

## Gaits (driven by distance travelled; footfall FL, FR, HL, HR)
| Speed | Pattern | Duty |
|---|---|---|
| Stalk / walk (patrol 5 u/s) | Four separate beats, lateral sequence (0.25, 0.75, 0, 0.5) | 0.78 stalking, 0.7 walking |
| Trot (search 8 u/s) | Diagonal pairs | 0.5 |
| Bound (chase 12.5 u/s) | Hind pair then front pair, spine flexing and extending | 0.36 |

Gaits blend by speed (trot from 50-62% of chase speed, bound from 78-90%).
Stride grows first, rate second.

As built (audit phase 32, living room floor): walk slip 0.005 (0.0% of body
length, limit 5%), trot and bound 0.000; walk paws lift at least a quarter cycle
apart with never more than 2 off the floor; trot diagonals share 96% of their
swing; bound pairs land together (71%, 64%), spine flex 0.64 rad; 8 steps
turning on the spot. The gaits hold at the 30% hazard speed-up late in a
level (tested).

## Motor skills
1. Start / stop: lean and settle on springs; the head leads, the body follows.
2. Turn in place: each hip's own travel steps the legs round.
3. Perch jump: crouch, legs tuck in the air, reach down and absorb the landing.
4. Startle flinch (stunned): crouch, ears back, then shake it off.
5. Habits from the AI's idle acts, all with the paws planted on the floor: sit
   (rump down, chest up), lie (sphinx), groom (a front paw to the face, the head
   licking), stretch (front low, rump high), drink (head down, tongue lapping),
   dig.
6. Sleep: lying low, breathing slow, lids shut.
7. Paws spread on contact and gather in the air.
- **Signature, the stalk and pounce wiggle:** stalking low on a 0.78 duty walk,
  the head holds level (pitch varies under 0.02 rad in the test) while the body
  moves under it and the tail tip flicks. In the pounce wind-up the rump
  wiggles side to side at 4.5 Hz (2.2 Hz with reduced motion) as the hind paws
  tread, then the leap. The wind-up time, the ring and the squash are the
  run-3 ones (the rig only poses; tested with it on and off).

## Senses
The head turns first (the neck takes 42% of it), the body follows, and the
ears, whiskers and tail arrive last on their springs. Stalking, the head locks
level on what it watches.

## Personality: patient, precise, smug
Slow, well-damped springs. Few moves, each one finished. Holds still longer
than the dogs.

## Palette (vertex colours)
| Role | Colour |
|---|---|
| Base | orange 0.94, 0.58, 0.22 |
| Shadow / stripes (bands along the body, "M" on the brow, ringed tail, dark tip) | 0.55, 0.24, 0.06 |
| Accent (belly, muzzle, chin, toes) | cream 0.98, 0.88, 0.72 |
| Hidden flash (inner ears, nose, toe pads) | pink 0.86, 0.48, 0.50 |
| Eye | green 0.62, 0.74, 0.20 with a slit pupil, a darker rim and one highlight |
