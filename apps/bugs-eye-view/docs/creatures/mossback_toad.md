# Motor card: Mossback Toad (run 4, phase 4 - backyard)

`critter_bodies.gd` (`_toad`): one skinned mesh, one material
(`critter_mossback_toad`), 4,742 vertices, its midge in the same mesh.
Animated by `scripts/critters/toad_critter.gd`.

## Body plan
| Part | Bone | Moves |
|---|---|---|
| Body, chest | `Body` -> `Chest` | sit pitch, crouch, sink on landing, flatten to hide |
| Head, jaw, throat | `Head`, `Jaw`, `Throat` | head yaw +-20; jaw 0..16; throat pulse (faster when wary) |
| Tongue | `Tongue` -> `TongueTip` | stretches to the midge (audit: 1.0 u reach) |
| Eyes (gold, "h" pupil) | `EyeL/EyeR` | blink; pulled down to swallow |
| Back garden: moss, clover, toadstool, bud, grass | `Sp1..Sp4` | spring after every hop |
| Legs x4 (orange inner thighs, webbed feet) | `FL/FR/HL/HR` -> `Up/Lo/Ft` | two-bone IK, feet flat |

## Gait (toad hop)
Crouch, launch off straightened hind legs (the orange thigh flashes), legs
trail, front feet land first, body sinks, hind feet tuck under. Turns are small
shuffling hops, so the feet step. Audit: slip 0.0% while sitting, front feet
first, 12 steps for a half turn.

## Motor skills
1. Sit and breathe (throat).  2. Hop.  3. Shuffle-turn.  4. Land and sink.
5. Tongue flick.  6. Swallow (eyes down).  7. Flatten into the soil.
- **Signature, flick and swallow**: the tongue snaps out to the midge, the
  catch, the eyes pulled down to swallow.

## Senses and reactions
Eyes, then a shuffle to face. Curious: turns to face you, hops nearer if you
are far, away if you come within 4 u. Scared: two or three quick hops, then
flattens out of sight.

## Personality: stolid, patient, greedy

## Palette
Moss 0.3, 0.44, 0.17 / shadow 0.17, 0.27, 0.1 / lichen 0.66, 0.7, 0.42 / olive
0.44, 0.38, 0.22 / cream belly 0.88, 0.82, 0.62 / hidden flash orange 0.92, 0.46,
0.12; gold eyes.
