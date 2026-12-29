---
name: critter-motion
description: Use when building, animating, recolouring or upgrading any bug, animal or creature in a game: anatomy, gaits, motor skills, cinematic motion, colour, and original animals for each map.
---

# Critter motion

Make every creature look alive, move with weight, and belong to its map.
Written for Godot 4 (Compatibility renderer, phones and web included). The
motion and colour rules work in any engine.

## 1. Write a motor card before any code
One card per creature, saved with the project's docs:
- Body plan: segments, joints, and what each joint can do (degrees).
- Detail scale: push eyes, joints, claws, antennae and markings 10-20% over
  life size so they read on a phone. Never change the collision shape.
- Gait at each speed: creep, walk, run. Footfall order, stride length, stride
  rate, share of the cycle each foot is down.
- Motor skills (at least 6): start, stop, turn in place, climb or perch,
  startle, land, groom, feed, plus one signature move nobody else has.
- Senses: what moves first when it notices something (eye, ear, antenna).
- Personality: three words, and how they change the timing.
- Palette: base, shadow, accent, hidden flash colour, eye.

## 2. Motion rules
1. Feet stick. Drive the gait by distance travelled, not by time. Store each
   foot's world position at touchdown, keep it there through stance, and solve
   the leg with two-bone IK. Slip under 5% of body length at walk.
2. Longer stride first, faster legs second. Cap leg cycles at about 8 per
   second (6 at 30 fps), or legs strobe.
3. Turning moves legs. Use each hip's own speed, including spin, so a creature
   steps when it turns in place.
4. Weight. Anticipate 60-120 ms, act, overshoot, settle. The body drops on
   landing and leans into turns. Player input is never delayed: anticipation
   on player characters is overlaid while the move is already happening.
5. Overlap. Head leads, body follows, tail and antennae arrive last. Use
   springs, not sine waves in step with each other.
6. Break the loop. Randomise idle timing and length. No two creatures of a
   kind share a phase. Small moves often, big moves rarely.
7. Blend everything. No state change snaps. Any move can be interrupted.

### Gaits
| Body | Pattern |
|---|---|
| Six legs | Tripod at speed, one-leg-at-a-time wave when creeping |
| Eight legs | Two alternating sets of four, front pair probes ahead |
| Many legs | Wave travels along the body, each pair slightly after the last |
| Cat, dog, mouse | Walk: four separate beats. Trot: diagonal pairs. Run: bound with the spine flexing |
| Gecko, newt | Diagonal pairs, spine bends side to side, toes peel up |
| Toad | Crouch, launch, legs trail, front feet land first, body sinks |
| Small bird | Two-foot hops, head snaps between fixed looks, tail flick |
| Fish | S-wave grows toward the tail, fins trim, never fully still |
| Bat | Folded-wing crawl, hang, wings open root to tip |
| Snail | Foot ripples, body stretches then the shell catches up |

## 3. Colour that moves
- Five-tone palette per creature. Darker joints, lighter thin skin between
  plates that shows only when the body stretches.
- Shells: edge shimmer that shifts with view angle, so walking makes it slide.
- Wings, ears and fins: backlight, veins, slightly brighter at the edge.
- Eyes: dark core, bright rim, one crisp highlight. Always the sharpest part.
- Tie colour to action: throat flush, wing flash on takeoff, glow on breath.
- Vary saturation and value together. Raising saturation everywhere looks like
  plastic.
- Keep pickup and warning colours for pickups and warnings.
- Nothing flashes faster than 3 times a second.

## 4. Original animals for each map
- Start from a real animal's movement, then add one thing taken from the map:
  a material, an object, a light source. If you can swap it into another map
  and it still fits, redesign it.
- One body plan can serve several maps, but each map's animal needs its own
  name, silhouette change, palette, marking and habit.
- Invent it. Never copy a character from a film, game or brand.
- Every animal needs a home spot, a routine, a reaction to the player and a
  reaction to danger.

## 5. Cinematic detail
- Stage it: clear silhouette, light behind or across, space in front of it.
- First-sight moments last under 3 seconds, play once, end on any input, and
  never start while the player is in danger.
- Never change global game speed from creature code.
- Reduced motion turns off camera moves, shake and fast flutter. Poses stay.

## 6. Godot traps
- Draw count: one skinned mesh per creature, not one mesh per part. Count
  surfaces too: each material is another draw. Share one material and put
  colour in vertex colours.
- Triplanar textures swim on skinned meshes, because they sample the bent
  position. Bake box-projected UVs from the rest pose.
- Skinned meshes vanish at screen edges unless custom_aabb covers the widest
  pose.
- Compatibility renderer has rim, clearcoat, anisotropy and backlight. It has
  no motion vectors (no motion blur), depth-of-field, decals or subsurface
  scattering. Fake wing blur with a see-through swept-wing card.
- A static generated model over an animated body freezes it. Generated models
  need a rig first.
- Cost: full pose near the camera, half rate further out, nothing when off
  screen. Raycast feet for the player's creature only.
- Compatibility renderer: don't compress skinned meshes
  (ARRAY_FLAG_COMPRESS_ATTRIBUTES), or the parts fly apart once posed. The
  rest pose still looks fine, so always test a moving frame.
- Skin binds go in bone order, Root first: a vertex picks its bind by index.
- Keep each step within the leg's reach by sliding it along the leg's own
  range. Don't pull feet in under the body, or the knees fold up like a
  spider's.
- Measure foot slip against the pose the legs were solved for, not the body
  after it has moved on.

## 7. Proof before calling it done
- Contact sheet: 8 frames of each gait plus the signature move, side view.
- Foot slip measured in a test, not judged by eye.
- Before and after close-ups in the game's own lighting.
- Silhouette test: filled black at phone size, still recognisable.
- No floating or detached parts from front, side, back and top.
- Frame time, draw count and download size, before and after.

## 8. Working with Eddie
- Ask one short question when an add-on would clearly help.
- Ask before spending Higgsfield or Meshy credits.
- Never publish or submit without his yes.
