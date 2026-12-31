# Adding content (no code changes)

Everything the game shows comes from `content/`. Files under
`user://content/` (downloaded packs) are merged on top at launch. After
editing, run `tools/run_tests.sh`: the audit validates every file (unknown
hazards, modules, regions, products or skins are reported) and the bot checks
every Journey stage is still beatable with the free Poison Dart Frog.

## A new animal: `content/animals/<id>.json`

```json
{
  "id": "ocelot", "number": 51, "name": "Ocelot",
  "region": "amazon", "home": "Amazon Basin", "pack": "amazon",
  "rarity": "rare",
  "unlock": {"type": "gold", "price": 300},
  "ability": {"name": "Pounce", "summary": "Sprint dash (2 tiles)",
              "modules": [{"module": "dash", "tiles": 2, "cooldown": 6.0}]},
  "stats": {"hop_time": 0.13, "hitbox": 0.58},
  "look": {"base": "mammal", "head": "cat", "ears": "round", "snout": "cat", "tail": "long",
           "pattern": "rosettes_small", "size": 0.7,
           "colors": {"primary": "#e0b060", "secondary": "#1d1408", "belly": "#f7ead0", "accent": "#d49a2a", "eye": "#c4d65a"}},
  "skins": [],
  "conservation": "Least Concern",
  "fact": "Ocelots are mostly active at night.",
  "sprite": ""
}
```

- **unlock.type**: `free` (starter), `gold`, `diamonds` (with an optional
  `"gold"` price as the other way to pay), or `pack` (comes with its `pack`'s
  map pack / animal pack; `"gold": 1500, "diamonds": 150` sells it alone).
- **pack**: which regional pack bundles it. Packs are store products whose
  grants select animals by field (`{"type": "animals", "where": {"pack": "amazon"}}`),
  so a new animal joins its pack automatically.
- **ability.modules**: any of the modules below, combined freely.
- **look**: drawn procedurally. `base`: mammal, bird, frog, snake, lizard,
  glider. Parts: `head` (round, cat, ape, long, fox, bear, otter, civet,
  elephant, blocky, pointy), `ears` (none, small, round, round_big,
  round_tipped, big, tall, pointed, tufted, huge, elephant), `snout` (short,
  broad, cat, ape, long, fox, bear, otter, trunk, tapir, proboscis, bill,
  beak_long, mandrill, coati), `tail`, `eyes` (big, huge), `pattern` (spots,
  rosettes, stripes, clouds, scales, spines, …), `extras` (beard, brow,
  cheek_pads, crest, casque, wattle, plumes, whiskers, shaggy, long_arms, …).
  Birds also take `beak` and `tail`. Or set `"sprite": "res://…png"` to draw a
  picture instead.

### Ability modules (`scripts/abilities/`)

| Module | Button | Parameters |
|---|---|---|
| hop | no | baseline (uses `stats`) |
| multi_hop | yes | tiles, cooldown, style ("charge") |
| glide | yes | tiles, cooldown, soft_landing (s), style |
| dash | yes | tiles, cooldown, invincible (s), style ("roll") |
| hover | yes | duration, cooldown |
| vine_swing | yes | max_rows, target ("safe" / "non_water"), swings, cooldown |
| climb | yes | duration, cooldown (ground traffic passes underneath) |
| invincible | yes | duration, cooldown, rooted, style ("curl" / "cloak") |
| shield | active/passive | mode, charges, cooldown |
| smash | yes | cooldown (clears a mover or brush ahead) |
| scare | yes | targets ("predators" / "any"), radius, count, duration, push, cooldown |
| swim | no | current, max_streak, idle_limit, water_hop_time |
| anchor | no | knockback (bool), drift (0..1) |
| predator_ward | no | charges, recharge |
| magnet | no | radius |
| forager | no | sees hidden bonus truffles |
| reveal | no | strength (night vision, thins mist) |
| plow | no | walks through brush |

A brand-new mechanic is the only thing that needs code: add
`scripts/abilities/<module>.gd` extending `Ability` and override the hooks
(`has_button`, `_activate`, `absorb`, `immune`, `swim`, `drift`, …).

## A new region: `content/maps/<id>.json`

Copy an existing map and change:

- `id`, `name`, `location`, `lat`, `lon` (pin on the globe), `order`
- `status`: `available` or `coming_soon`
- `access`: `{"type": "free"}` or `{"type": "pack", "product": "map_<id>"}`
  (add the product to `content/store/catalog.json`)
- `flag` (pennant colours + 3-letter code), `palette` (lane, water, canopy
  and UI colours), `atmosphere` (`mist`, `light_shafts`, `rain`, `fog_color`)
- `terrain` (optional): how the high-definition ground looks, each 0 to 1:
  `wet` (puddles, darker soil, murky water), `moss` (mossy stones, clover),
  `dry` (cracked, paler soil, straw in the grass), `dapple` (canopy light
  and shade on the floor). Left out, they come from `atmosphere` (rain and
  steam make it wet, mist mossy, dust dry) and the `wetlands` generator
  (see `Terrain.style` in `scripts/view/terrain.gd`).
- `music`: `file` (the classic song) plus synth settings (`tempo`, `root`,
  `scale`, `lead`, `drums`, `drone`), `calm_file` (the calm song, played by
  default) and `hz`: the tone the calm song is tuned to, `528` or `963`
  (the shipped regions alternate along the globe: Amazon 528, Congo 963,
  ...). The calm song uses the same `scale`, `lead` and `drums`, played slow
  and soft, with every note a pure ratio of `hz`. Run
  `python3 tools/gen_audio.py --calm` (then `--check`) for calm songs and
  `python3 tools/gen_audio.py --maps` for classic ones, or point
  `file` at a recorded track.
- `facts` (shown on the intro card), `intro_hazards`, `native_animals`
- `generator`: `classic`, `highlands` or `wetlands` (or your own file)
- `hazards`: slot name → weighted hazard ids. Slots the generators use:
  `ground_movers`, `platforms`, `tidal_platforms`, `bridges`, `ridges`,
  `water_predators`, `safe_specials`, `tiles`, `ground_effects`,
  `safe_effects`, `swoopers`, `events`. An entry may say `"from_level": 5`:
  it first appears in level 5 (and in Endless once the run is as hard as
  level 5). The first five regions use this to bring hazards in one or two
  at a time; the world map lists what's "New here" on each level.
- `falls`: hazard slot for waterfall ledges (`waterfall_ledge`): a band of
  one row where a river pours over the rock except for a few dry stones
  (the generators add it when the map fills the slot; `from_level` works
  here too). `mossy_boulders` goes in `tiles` (blocks the way, like brush).
- `trail_critters`: harmless wildlife drawn on the banks in both views,
  e.g. `[{"kind": "frog", "color": "#2a5aff"}]`. Kinds: `frog`, `crab`
  (pale colours get a hermit-crab shell), `butterfly`, `bird`, `lizard`,
  `beetle`.
- `tier` (optional): `easy`, `medium`, `hard` or `expert`. Without it the
  region's `order` on the globe decides (see `content/difficulty.json`
  below).
- `difficulty`: `rows_to_max` (Endless: rows until full difficulty),
  `move_timer` (seconds, 0 = off). `speed`, `density`, `band` (lanes per
  band, easy → hard), `safe_chance` and `special_chance` come from the
  tier; set them here only to override it.
- `stages`: the scene's 10 levels, each `{name}`. The tier fills in each
  level's `rows`, `difficulty: [from, to]`, `canopy: {zones, rows: [min,
  max]}` and `stars` (the 1-5 challenge rating on the world map); set any
  of them on a level to override. `canopy` places that many dense-canopy
  zones (each `rows` long) through the level: the lanes under them play as
  usual, but the bird's-eye view sees only leaves, so the player switches
  to first person to cross them. Levels use 1 zone (levels 1-3), 2 (4-6)
  and 3 (7-10).
- `fpv_scenes`: what each canopy zone looks like in first person (3 or
  more; the shipped regions have 4). Zones in one level get different
  scenes, and each level starts further along the list, so all of a region's
  scenes come round. Each scene:
  ```json
  {"id": "kapok_cathedral", "name": "Kapok Cathedral",
   "line": "Kapok trees rise 60 m above the forest floor on great buttress roots.",
   "props": {"giant_tree": 1.2, "fern": 1, "bromeliad": 0.8, "liana": 0.7},
   "landmark": "giant_ceiba", "fauna": ["scarlet_macaw", "morpho"],
   "particles": ["motes"], "shafts": 0.8, "colors": {"light": "#ffe9a8"}}
  ```
  `name` and `line` show on the title card as you enter ("Canopy 1 of 3")
  and on the bird's-eye sign. `props` weights the plants along both sides
  (`liana` is the chance of a vine over the path per row): `giant_tree`,
  `strangler_fig`, `banyan`, `palm`, `walking_palm`, `fan_palm`, `ravenala`,
  `tree_fern`, `bamboo`, `mangrove`, `pneumatophores`, `araucaria`,
  `elfin_tree`, `nipa`, `bromeliad`, `heliconia`, `pitcher_plant`,
  `rafflesia`, `orchid`, `fern`, `moss_rock`, `mushroom`, `giant_lily`,
  `karst`. The main prop also picks what hangs over the path (bamboo arches,
  fig roots, mossy limbs, fronds, mangrove roots, cave rock); set
  `"overhead"` to choose (`bamboo_arch`, `aerial_roots`, `branches`,
  `moss_branches`, `fronds`, `palm_fronds`, `mangrove`, `rock`).
  `landmark` (on the zone's middle row): `ruin_temple`, `stela`, `waterfall`,
  `canopy_walkway`, `hanging_bridge`, `cave_arch`, `clay_cliff`, `cenote`,
  `giant_ceiba`, `karst_tower`. `fauna`: `scarlet_macaw`, `macaw`, `parrot`,
  `hornbill`, `egret`, `bird_of_paradise`, `hummingbird`, `toucan`, `morpho`,
  `swallowtail`, `birdwing`, `glasswing`, `owl_butterfly`, `bats`.
  `particles`: `fireflies`, `rain`, `leaves`, `motes`, `mist`, `spray`.
  `shafts` (0-1): light beams and how bright it is under the leaves.
  `colors` may set `leaf`, `bark`, `flower`, `light`, `fog`.
  Check a new scene's look with `tools/fpv_check.tscn` (see RUN.md).
- `endless.creep`: how fast the jungle closes in (rows/s, easy → hard)
- optional `dlc`: `{"url": "https://…/pack.zip"}` to download the pack's
  files on unlock (zip paths like `content/maps/x.json`, unpacked into `user://`)

## Detailed models: `content/models.json`

Which detailed (Meshy) model each thing uses (`assets/models/<model>.glb`,
made with `tools/meshy/`). A missing model just leaves the built shape.

- `painters` (by a hazard's `art.painter`) and `hazards` (by hazard id,
  wins): `model`, `length` (share of the hazard's length), `tint` (multiplies
  the model's colours for a related species), `yaw` (turn to face +X),
  `bob` (stride bounce), `sink` (how deep it floats), `align: "long"` (turn
  the longest side along +X), `stretch` + `thick` (logs of any length),
  `hop` (a kangaroo's bound height, instead of a stride), `fur` (`top`,
  `belly`, `dark`: a coat for a model that came without a texture).
  Vehicles from Meshy lie along X, so they take `yaw: 180` to face the way
  they drive.
- `tiles`: `boulders` (mossy-boulder tiles in first person).
- `scenery`: first-person props by kind (`giant_tree`, `palm`, `fern`...)
  and landmarks as `lm_<kind>`, each with a `height` in tiles.
- `open_trees`, `open_plants`: what grows beside the open rows (a jungle uses
  the trees its own scenes have).
- `animals`: animal id → model shown on the home and animal screens.
- `faces`: where a model's head is, for the silly-face glances: `[share of
  the way to its nose, share of its height]` (default `[0.9, 0.78]`).

A jungle file can set `"silly_faces": false` to keep its animals serious
(they pull faces in every jungle by default, never in the tutorial).

## Difficulty: `content/difficulty.json`

Four tiers. Each region gets one by its order on the globe (`by_order`:
regions 1-2 Easy, 3-5 Medium, 6-10 Hard, 11 on Expert) unless its file sets
`tier`. A tier gives its regions' 10 levels, from level 1 to level 10:

- `rows`: level length (Easy 25 → 60, Expert 60 → 130)
- `lives`: lives per Journey run (Easy 5, the rest 3)
- `difficulty`: the generator's 0-1 difficulty at the start and end of
  level 1, and of level 10 (in between, levels step up evenly)
- `canopy_rows`, `stars` (challenge rating shown per level)
- `params`: the region's `speed`, `density`, `band`, `safe_chance`,
  `special_chance` (each easy → hard over a level)
- `name`, `color`, `blurb`: the tier chip on the world map

`zones` is the canopy zone count per level. Change a tier here and every
region in it follows. Run the level sweep afterwards (every level must stay
beatable with the free starter; see RUN.md).

## A new hazard: `content/hazards/<id>.json`

`kind` picks the behaviour; everything else is data:

| kind | lane | key fields |
|---|---|---|
| mover | ground | length, speed, gap, group, spacing, motion ("pendulum": amplitude, period, count) |
| platform | water | length, speed, gap, group, dive {chance, period, warn, under}, motion ("tidal", "pendulum", "static"), holes, fast_water |
| surfacer | water | period, warn, up, span (crocs) |
| striker | safe | period, warn, strike, span, hidden (snakes, ambushers) |
| swooper | safe | period, warn, swoop, rows (raptors sweep a column) |
| faller | safe | period, warn, impact (branches, fruit) |
| quicksand / gap / brush | safe | tiles: sink time / fall / blocks movement |
| tide / fire / mudslide | lane effect | period, warn, flood / burn |
| gust / downpour | map event | period, warn, duration, boost |

`art.painter` picks a drawing (truck, jeep, tractor, cart, scooter, herd,
ants, soldier_ant, roll_log, elephant, runner, kangaroo, giraffe, vine, boulder, lizard, log, lilypad,
caiman_back, branch, boat, bridge, stones, croc, snake, tiger, raptor,
branch_fall, fruit_fall, quicksand, gully, roots, bush, fire, tide, mud) and
`art.colors` recolours it (`soldier_ant` also takes `cheese` and `rind`);
or set `"sprite"`. In first person, logs, rolling logs, caimans, crocodile
jaws and soldier ants use detailed models (`scripts/view/models_3d.gd`)
coloured from the same `art.colors`; check them with
`tools/model_sheet.tscn` (see RUN.md). `predator: true` makes
camouflage, stealth, toxins and intimidation apply. `cause_text` is what the
results card says.

## Game rules: `content/rules.json`

- `water_restarts_run` (default `true`): falling into the water (open water,
  a platform that dives, slipping off, a flooding tide) starts the run over
  from the beginning of the same stage. No life is used and there's no
  revive offer; Berries and Amber picked up so far are kept and the run is recorded.
  Other hazards (traffic, predators, quicksand, gullies, being carried
  off-screen) still cost a life. Set it to `false` for the old behaviour.
- `restart_delay`: seconds of splash before the restart (default 1.2).
- `endless_canopy`: canopy zones in Endless and the Daily Challenge:
  `{"first": 18, "every": [26, 40], "rows": [5, 9]}`.
- `levels_per_scene`: 10 (documentation; each map's `stages` list is what counts).
- `open_next_jungle` (default `true`): clearing a jungle's last level opens
  the next one on the globe for free. `false`: jungles open only by map pack.

## Skill levels: `content/skills.json`

Every animal's signature ability levels up from 1 to `max_level` (5) with
Gold (`cost`: Gold to reach each level). Runs use the animal's level.
`rules` says how each ability-module parameter changes per level; a module
parameter with no rule never changes. Rule fields:

- `mul`: fraction added per level after the first (`-0.08` = 8% shorter a
  level), with an optional `min` factor so it never goes below that.
- `add_at`: `{"4": 1}` adds 1 from level 4 on (whole-number parameters stay
  whole). `add_per`: added every level after the first, up to `max`.
- `skip_above`: leave the parameter alone when it's already above this
  (e.g. charges of 99 mean "unlimited").
- `label` and `unit`: what the animal screen shows ("Cooldown 2.8 s -> 2.6 s").

An animal whose ability has nothing to scale gets `"hop_scale": 1.0` on its
first module, which the `hop_scale` rule shortens a little each level
(quicker hops).

## Store, live ops, seasons, onboarding

- `content/store/catalog.json`: real-money `products` (type, price_usd,
  store ids, `legacy_ids`, `grants`), Gold/Diamond `consumables`, `cosmetics`,
  `trading` (Berries/Amber for Gold), `exchange` (Diamonds for Gold),
  `early_unlock`, `run_gold`, `sandbox_prices` (see `docs/ECONOMY.md`).
  Grant types: flag, gold, diamonds, berries, amber, animal, animals (by
  filter), map, maps, pass_premium, item, cosmetic.
- `content/store/live_ops.json`: daily deal pool, weekend multiplier, animal
  of the week rules, seasons (dates, featured region, pass file).
- `content/store/daily_rewards.json`: the 7-day cycle.
- `content/season/<pass>.json`: 30 tiers, XP rules, free/premium rewards.
- `content/onboarding.json`: tutorial lanes and steps, store prompt texts
  and cooldowns, nudges.
