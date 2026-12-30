# Upgrade ledger (append only)

Each run of the Universal Upgrade & Release Build Prompt adds a section. The
next run reads this first and skips everything marked done.

## 2026-11-27/28 - run 1
- **Engine:** Godot 4.7.2 stable, Compatibility renderer (kept; 4.8 is beta 5 - revisit when stable).
- **Rollback point:** commit 8ea014e (local tag `pre-upgrade-2026-11-27`).
- **Done (upgrades):**
  - U1 atomic saves with a .bak backup and recovery from a broken or half-written save
  - U2 migration of desktop saves from Godot's old `app_userdata/Bug's-Eye View` folder
  - U3 load test with a save from the first build (`tests/fixtures/save_v1_2026-11-01.json`)
  - U4 pause on focus loss (setting, default on)
  - U5 shader warm-up under the loading fade (`GameManager.shader_warmup_enabled`)
  - U6 Ultra quality (MSAA 8x, 16x aniso, SSAO), frame cap 30/60/120/none, render scale 50-125%
  - U7 reduced motion (screen shake and menu spin off)
  - U8 text size 100-200%
  - U9 benchmark (`tools/bench/`) + 5% perf gate (`tools/bench/check_perf.py`, baseline `tests/bench_baseline.json`)
  - U10 screenshot regression at 3 sizes + 200% text (`tools/visual/`, baselines `tests/visual/`)
  - U11 GitHub Actions: `.github/workflows/bugs-eye-view-tests.yml` (every push touching the game), `bugs-eye-view-release.yml` (on demand / tag)
  - U12 `tools/release/bump_version.py` (version + build number everywhere), `CHANGELOG.md`
  - U13 `BUG'S-EYE VIEW/store-kit/` (credits, What's New, shot list, accessibility answers, signing, release plan)
  - Godot credit in Settings > Privacy & about
- **Done (add-ons, approved by Eddie 27 Nov):** Sentry Godot SDK 2.5.1 (installed by the release workflow when `SENTRY_DSN` is set); Firebase Crashlytics 21.1.0 NDK for Android (`addons/bugs_crashlytics`, when `FIREBASE_ANDROID_CONFIG` / `config/google-services.json` exists). Both opt-in in game.
- **Declined / later (Eddie 28 Nov):** GdUnit4 (not now), in-app review plugin (after launch), fastlane (once store accounts exist), Azure Artifact Signing (no, stay free).
- **Deferred:** translation string tables; screen-reader names (wait for Godot 4.8 mobile AccessKit); assist/difficulty mode; auto text size for phones; Crashlytics on iOS (needs the Firebase iOS SDK in the Xcode build on a Mac runner).
- **Sources checked 27 Nov 2026:** github.com/godotengine/godot releases and godot-docs (renderers, pipeline compilations, AccessKit); developer.apple.com news (age rating 16 Nov 2026, iOS 27 SDK April 2027, accessibility labels); developer.android.com (vitals, target SDK, 16 KB pages, foldables, developer verification, in-app review); github.com/getsentry/sentry-godot + sentry-docs; dl.google.com Maven (firebase-crashlytics 21.1.0); partner.steamgames.com (snippet); learn.microsoft.com (snippet).

## 2026-12-08/15 - run 2 - visuals
- **Engine:** Godot 4.7.2 stable, Compatibility renderer (kept). Every effect is tiered with `GameManager.quality_at_least()`; Low looks and runs as before.
- **Rollback point:** commit 8ea014e (pre-upgrade) or revert the run-2 commits one by one.
- **Done:**
  - V1 home screen diorama (`scripts/ui/home_diorama.gd`): a bug-scale set with the bug you played last, window light, amber-glass buttons, generated wordmark; audit phase 23.
  - V2 room light (`scripts/world/room_atmosphere.gd`, flag `RoomAtmosphere.enabled`): sky-dome ambient and reflections indoors, a real sky outdoors, filmic tone, sunbeams with drifting dust through every window (Medium+), sunlit floor pools with shadows (High+), ambient occlusion from High (was Ultra). Beams fade with the house clock; dust holds still under reduced motion.
  - V3 surfaces (`tools/generate_textures.py`, `tools/builders/res_builder.gd` MICRO table): stronger base texture contrast and close-up micro detail maps (wood grain, glaze, grit, carpet loops, grass blades) on 15 floor/wall/counter materials, triplanar on UV2, High+ only.
  - V4 the bug's own eyes (`shaders/bug_lens.gdshader`, `scripts/camera/fp_antennae.gd`, `shaders/viewmodel.gdshader`, flag `FollowCamera.realism_lens`): per-species lens from `BugStats.lens_*` (fly facets, spider and cockroach night sight, colour fringe, barrel) with sensing glow, stink-cloud haze and firefly glow; each species' antennae drawn for the camera (beaded, elbowed, hair, bristle, feather, club, banded) framing the view, sweeping in while sensing; Medium+ only (Low keeps the PNG overlays). Reduced motion now also stops the first-person bob and the lens grain/pulse.
  - V5 household props (helper branch, merged): 13 things to push, knock over and roll (salt and pepper shakers, soda cans, an egg that cracks and leaves a puddle, marbles, a soup-can pyramid, a toy car, a block tower, a hardback book, an apple, clay pots that shatter, pinecones, a garden gnome) and three chain reactions, one per room; they start asleep (no cost until touched); audit phase 24 (14 checks).
  - Tone fix after review: filmic white 2.0, exposure 1.0 (1.2 on Low, which has no sunbeams), sun boost 1.15, indoor sky fill 0.55, saturation 1.14; room sunbeams use their own `shaders/sunbeam.gdshader` (front faces, fade end-on and up close) so looking along a beam no longer fogs the view; the home screen keeps `light_shaft.gdshader`.
  - Tests: audit phase 25 (17 checks); `tools/visual/visual_shots.gd` gained room, wide, sunbeam and per-bug first-person shots (`--shots=fp_all,fp_sense`).
  - Web package: `tools/web_artifact/package.py` splits the game data into parts under 19 MiB (artifact per-file cap 20 MiB).
- **Deferred (brief items not done, by choice):** decal cards, reflection probes per room, giant-scale detail on furniture, HUD restyle, per-tier GPU benchmark, hero GLB bugs (none supplied).

## 2026-12-19 - run 3 - muddy bugs, trash lobs, more props
- **Asked for:** more things to push in every room; bugs that look more real and rough, as if they'd crawled through wet dirt and mud; people who toss trash at you when they see you from a distance - a floaty lob that hangs then drops - and sigh.
- **Rollback:** revert the run-3 commits, or switch off `GameManager.bug_mud_enabled` / `Human.trash_lob_enabled`.
- **Done:**
  - R1 mud (`tools/generate_textures.py` mud/mud_light, `res_builder.gd` MUD table, `GameManager.apply_quality`): a mud map with colour and coverage in alpha laid over every bug shell as a detail map in mix mode (wet dark centres, dry light rims, grit specks, a thin grime film); shells rougher with less rim gloss while muddy; mud flecks on the first-person antennae (vertex alpha in `viewmodel.gdshader`). Medium and up; Low unchanged. Audit phase 28 (8 checks).
  - R2 trash lob (`scripts/threats/human.gd`, `scripts/hazards/thrown_object.gd`): seeing you 34+ away (suspicious or alert), a person aims for 0.9 s and tosses trash to hand (apple core, banana peel, crushed can, chip bag, paper) underhand: up, a ~0.6 s float at the top, then a drop onto where you're heading (lead up to 10). The ring warns. They sigh after it lands (`voice_sigh`, generated; shoulders and head). Not at a spared ladybug, a flying fly, a bug on a wall or under a table. Cooldown ~6.5 s each. Audit phase 27 (13 checks); phase 20 runs with lobs off.
  - R3 props (helper branch, merged): 15 new kinds, 35 bodies - kitchen lemon, wooden spoon, wine cork, matches, tape; living room bowling set, coaster stack, dice, crayons, rubber duck (squeak); backyard golf ball, pebble cairn, sand bucket, shuttlecock, forked twig - with a chain reaction per room. All start asleep, one mesh each with a draw distance (meshes: kitchen 180, living room 183, backyard 164 of 185). `PhysicsProp.swings` (default off). Audit phase 26 (24 checks).
  - Tests: `tools/run_tests.sh` keeps logs, the test pack and user:// in a per-run temp folder, so two checkouts can test at once. Visual shots `bugs_close` (`--no-mud` for before) and `trash_lob`.
- **Notes:** the ant can't set off the lemon or golf-ball chains; the pepper shaker stays standing; the cockroach turns the spoon only ~0.44 rad. Perf on a busy machine varied +-10% run to run.

## 2026-12-28 - run 4 - living creatures (in progress)
- **Asked for:** every bug and animal alive up close (detailed joints, real motor skills, weight), colour that reacts to movement, an original animal for every map. Phases 0-6; stop after phase 1 (the cockroach) and after the 6 room animals for Eddie's review.
- **Crew:** the game-app-studio agents are not installed (only `canopy-moment-maker`), so Claude leads alone.
- **Rollback:** revert the run-4 commits, or `BugRig.motor_v2 = false` (Low quality also keeps today's bodies and motion).
- **Done:**
  - Phase 0: skill `.claude/skills/critter-motion/SKILL.md` (repo root); CLAUDE.md rule "Creature work: use the critter-motion skill."
  - Phase 1 (the cockroach), approved by Eddie 29 Dec:
    - Motor card `docs/creatures/cockroach.md`.
    - One skinned body (`tools/builders/creature_mesh.gd`, `bug_bodies.gd`): 42 bones copy the Node3D pivots (still the control rig; every name other code reads kept), 6,161 vertices, 2 surfaces (`roach_skin`, `roach_shell` - white materials, colour in vertex colours, UVs baked from the rest pose, mud on UV2). Layered abdomen plates with pale skin between, faceted eyes, two-joint palps, three-joint antennae, spined femur and tibia with apical spurs, 5-bead tarsus, two claws and a pad. Hidden on Low and with the flag off.
    - Motor v2 in `scripts/bugs/bug_rig.gd`: feet planted in the world, gait driven by distance (tripod walk and run, wave creep), stride bounded by leg reach, two-bone knee solve with a rolling tarsus, settling steps, emergency steps, one ground ray at touchdown for the player's bug; springs for bob, lean, nose pitch, start/stop, landing squash, dodge skid, startle flinch (hits, knockouts, strikes landing near, the scatter), wall grip; antennae on 3-joint springs with random looks and inertia; palps, plates, abdomen, cerci and wing covers on springs; idles (groom, look, taste, leg shift, push-up); play-dead and knockdown poses; airborne legs reach for the landing; rear-leg sprint above 12.5 u/s; signature move the Squeeze (body drops flat, legs splay and ripple in a wave, antennae swept back).
    - Audit phase 29 (14 checks): one skinned body, a bone per pivot, names intact, no floating parts, hitbox r 0.35 unchanged, baked-UV mud materials, feet on the floor, slip walking 0.0% / running 0-1.8% of body length (limit 5%), legs step when turning on the spot, Low and flag-off show today's body.
    - Benchmark `--creatures=off`; `check_perf.py` gates with the flags off, then measures them on (budget +0.4 ms of logic per room).
    - Visual shots `gait`, `signature`, `creature_close` (old body vs new).
  - **Numbers (28 Dec):** cockroach 22 meshes / 22 surfaces -> 1 mesh / 2 surfaces; visible meshes kitchen 180 -> 160, living room 183 -> 162, backyard 164 -> 143 (limit 185); kitchen draw calls 230 -> 202 (rendered, 1280x720); logic flags off 3.445 ms total (+4.6% vs the Nov baseline, within 5%), flags on +0.16 ms kitchen, +0.17 living room, +0.02 backyard; cockroach scene +430 KB binary (+166 KB compressed).
  - Phase 2 (the other seven bugs), waiting for Eddie's OK (steps 2a-2f):
    - Shared kit in `tools/builders/bug_bodies.gd` (pivots that rename a clashing run-3 mesh, shaped plates `slab`, `plated_abdomen` with a surface per plate, eyes, bristles in the pivot's own space, swept see-through `wing_blur` cards) and six shared white materials `bug_skin`, `bug_shell`, `bug_matte`, `bug_gloss`, `bug_wing`, `bug_glow` (colour in vertex colours, mud on baked UV2; matte now takes the lighter mud). One body script per bug in `tools/builders/bodies/`, called from `actor_builder.gd`.
    - Motor cards `docs/creatures/{ant,stink_bug,ladybug,cricket,spider,fly,firefly}.md`. Signatures: ant recruit drum (Decoys), stink stance (Stink), ladybug Shell up + flutter (cases lift, hind wings beat), cricket coil and kick (Leap), spider ripple listen (Sense), fly hand-rub, firefly lantern flare (Flash). Surprise habits: trail check, tremor talk, wing tidy, antenna sweep, palp drum, taste dab, lantern polish.
    - `scripts/bugs/bug_rig.gd` generalised from the cockroach: motor config as metadata on each body (kind, ride parts, wings, fold, hide, glow surface, habit), per-leg `foot_home` / `tarsus_el` overrides (cricket's hind legs), eight-leg sets for the spider, wing cases, hind wings and blur, palps without a head, proboscis, belly dip. The `move_used` signal fires each bug's signature.
    - Feet: a foot's home is always on the floor, and one standing foot is re-checked every 0.05 s with one ray (player only), so a foot steps down when what it stood on is gone.
    - First person: v2 antennae are mirrored outward in third person; first person keeps the old inward framing. The spider's front pair reaches further out (`fp_front_out`) so its legs show in front of its eyes.
    - Audit phase 30 (92 checks, 13 per bug): one skinned body, a bone per pivot, names intact, no floating parts, hitbox unchanged, baked-UV mud, Medium draws the new body, feet on the floor (raycast under each foot), slip walking 0.0% of body length for every bug (limit 5%), legs step when turning on the spot, the signature plays, Low and flag-off keep today's body; prints meshes and surfaces per bug. Phase 9's fly-legs check now measures the foot, so it holds for both rigs; phase 17 samples first-person framing over half a second.
    - Benchmark `--bug=ID`.
  - **Numbers (30 Dec):** meshes / surfaces per bug, Low -> Medium: ant 19/19 -> 1/2, stink bug 19/19 -> 1/2, ladybug 22/22 -> 1/3, cricket 22/22 -> 1/2, spider 26/26 -> 1/2, fly 20/20 -> 1/3, firefly 25/25 -> 1/4 (so with any bug on Medium the rooms stay at kitchen 160, living room 162, backyard 143 visible meshes; limit 185). Kitchen draw calls (rendered, 1280x720, Medium, `benchmark.gd --bug=ID --no-warmup`), flags off -> on: cockroach 273 -> 233, ant 271 -> 237, stink bug 271 -> 237, ladybug 282 -> 241, cricket 277 -> 237, spider 286 -> 236, fly 270 -> 239, firefly 282 -> 243 (measured differently from phase 1's 230 -> 202, so compare within a row). Logic: this machine ran about 25% slow on 30 Dec (the step-2a commit, 3.214 ms on 28 Dec, measured 4.00-4.25 ms); side by side, HEAD and step 2a matched within noise (medians 4.13 vs 4.04 ms, flags off); creatures on +0.19 backyard, +0.26 kitchen, +0.33 living room (budget +0.4). `check_perf.py` gate FAILS on this machine today (flags off 3.64, 4.81, 4.03 ms in three runs vs the 3.295 ms baseline; static memory 108 MB vs 101, the same for step 2a); not changed: the baseline waits for Eddie. Web pack since before run 4: 23.36 -> 27.92 MB raw (+4.56 MB of the 6 MB budget), 13.03 -> 14.57 MB gzipped (+1.54 MB).
- **Learned (proposed skill edits):** in the Compatibility renderer, skinned meshes must not be committed with `ARRAY_FLAG_COMPRESS_ATTRIBUTES` (parts fly apart once posed; the rest pose still looks right); skin bind i must be bone i (Root first); keep a stance inside reach by sliding it along the leg's chord, never by pulling feet in (knees fold up like a spider's); measure foot slip against the transform the legs were solved for.
