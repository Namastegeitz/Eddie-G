# Motor card: Tasselfish (run 4, phase 4 - living room aquarium)

`critter_bodies.gd` (`_tasselfish`): three fish in one skinned mesh, one
material (`critter_tasselfish`, clearcoat, backlight, both sides), 7,227
vertices. Animated by `scripts/critters/fish_critter.gd`. On Medium and up
they take the place of the aquarium's sphere fish (`Decor/Fish`, `Fish2`,
`Fish3` are hidden and tagged `replaced_by`); Low keeps the spheres.

## Body plan (per fish, F0..F2)
| Part | Bone | Moves |
|---|---|---|
| Body (deep, brocade lattice) | `F{i}` (root, swims freely) -> `_T1` -> `_T2` | S-wave growing toward the tail |
| Tail tassel (knot, cord band, 18-thread fringe) | `_Tail` | fringe on springs, flares on turns |
| Chest tassels | `_PL/_PR` | scull and trim |
| Back cord tassel | `_D` | sways on a spring |

## Swimming
Loose school inside the water (audit: never outside it), each fish with its own
phase, slerped turns, never fully still. Body wave 0.22 rad at mid-body, 0.44
at the tail.

## Motor skills
1. Cruise.  2. Turn (fringe flares).  3. Hover and scull.  4. School.
5. Crowd the front glass.  6. Dart and huddle in the back corner.
- **Signature, the tassel flare**: in a turn the fringe fans out and settles.

## Senses and reactions
Curious: all three crowd the front glass toward you. Scared (the cat close, a
swat near the tank): dart to a back corner, huddle 4-9 s.

## Personality: curious, social, showy

## Palette (three fish)
Burgundy 0.78, 0.12, 0.2 with gold 1.0, 0.8, 0.3 / teal 0.1, 0.7, 0.72 with
warm cream 1.0, 0.86, 0.56 / mustard 1.0, 0.76, 0.16 with rust 0.9, 0.3, 0.12;
gold-rimmed eyes.
