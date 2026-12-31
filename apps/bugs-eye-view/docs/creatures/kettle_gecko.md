# Motor card: Kettle Gecko (run 4, phase 4 - kitchen)

Built by `tools/builders/bodies/critter_bodies.gd` (`_gecko`) through
`tools/builders/critter_builder.gd`: one skinned mesh, one shared material
(`critter_kettle_gecko`, clearcoat, `glazed_tile` texture on baked box UVs),
4,728 vertices. Its gnat is part of the same mesh. Animated by
`scripts/critters/lizard_critter.gd`. Medium and up; Low has no animals.

## Body plan
| Part | Bone | Moves (degrees) |
|---|---|---|
| Pelvis, spine, chest | `Pelvis` -> `Spine` -> `Chest` | side bend with the gait, push-up lift |
| Neck, head, jaw, tongue | `Neck` -> `Head` -> `Jaw` -> `Tongue` | head holds steady on its target while the body sways; jaw opens; tongue flicks |
| Tail (6 parts) | `T1..T6` | follows the spine wave late; curls up (audit: tip turned 143) at rest |
| Legs x4 | `FL/FR/HL/HR_Up` -> `_Lo` -> `_Ft` -> `_Toe` | two-bone IK, toes peel up as a foot lifts |

## Detail scale
Eyes and toe pads larger than life so they read on a phone. No collision of any kind.

## Gaits (diagonal pairs: front left with hind right)
| Speed | Pattern |
|---|---|
| Stalk (slow) | Diagonal pairs in starts and freezes |
| Walk (3.2 u/s) | Diagonal pairs, spine S-bend |
| Sprint (16 u/s, bolt) | Diagonal pairs, longest stride, rate capped |

As built (audit phase 33): slip 0.3% of body length (limit 5%), steps when it
turns on the spot.

## Motor skills
1. Start / stop with a lean and settle.  2. Turn in place (steps).
3. Wall grip (it lives on the back wall).  4. Stalk: starts and freezes.
5. Crouch and lunge.  6. Tongue flick and catch.  7. Push-ups (display).
- **Signature, the steam curl**: resting, the tail curls up into a wisp like
  kettle steam.

## Senses and reactions
Eyes and head first, then the body turns. Curious: faces you, push-ups.
Scared (a swat on the way, a person or pet near): sprints for the air vent or
the gap behind the fridge, comes back out 4-9 s later.

## Personality: patient, proud, twitchy

## Palette
Kettle teal 0.13, 0.47, 0.5 / shadow 0.06, 0.28, 0.33 / cobalt 0.13, 0.24, 0.56 /
cream grout 0.9, 0.86, 0.74 / copper crest 0.8, 0.45, 0.2 / steam 0.9, 0.93, 0.96;
gold eyes.
