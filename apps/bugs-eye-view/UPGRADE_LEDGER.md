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
