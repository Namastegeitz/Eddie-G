# Eddie-G

Workspace for a set of new apps, plus the prompts used to build them.

## Layout

```
apps/            one folder per app (e.g. apps/<app-name>/)
prompts/
  claude/        prompts for Claude / Claude Code
  codex/         prompts for Codex
STATUS.md        running log of what's done and what's next
```

## Apps

| App | What it is | Status |
|---|---|---|
| [**FLOWSMITH**](apps/flowsmith/) | Prompt studio for Google Flow Music (Google Labs, Lyria 3.5) with albums of 1–20 songs, Resonara Studio export, genre blending and genre-switching journeys: type a few words, tap 609 sound pads (TR-808, TR-505, Juno, Rhodes, moods, keys, grooves, vocals, mix) and Claude writes the Flow prompt in Google's order. Every song is its own folder of versions (tweak, add, subtract, compare, rate); a Next column writes additive follow-up prompts; Library of copy-paste snippets, 30 playable beat grids (synthesized drums), a stem player for Flow's stem downloads, 46 recipes, tunings, Flow edit moves; 86 lessons (theory, synths, drums, mixing, Flow guide). Five Claude agents per the Agent Kernel, plus Agent orchestration: five agents plan an album and the Resonara Conductor browser extension pastes each prompt into flowmusic.app and saves both MP3 takes per song into Downloads/Flow Music Albums (Resonara Studio Phase 0). Claude artifact (your Claude account, synced folders) + standalone PWA (API key or copy & paste). | Built (v1.7.0); data validator, 163 engine checks, 198 drum checks, 174 Conductor checks, 26 evals, 125-step browser smoke test and a 49-check extension end-to-end test pass. Live: https://namastegeitz.github.io/Eddie-G/flowsmith/ ([Claude version](https://claude.ai/artifact/EWvVq4N26pJoT8vtwFJC3D)). Build prompt: `prompts/claude/flowsmith.md`. |
| [**MONKEY SEE, MONKEY DO**](apps/monkey-see-monkey-do/) | Rhythm-memory game: a detailed 3D cartoon monkey (fingers, blinking eyes, springy tail) dances a routine on four rich stages, you copy it. 40 levels in 4 worlds (a new map every level after 3, a Moon world, take-turns duets in levels 2-3), Endless, Free Dance, 100 skins (50 premium, unlocked by play goals or golden bananas), 88 pieces of gear in 8 slots, saved outfits, an optional in-app Shop ($0.99-$9.99 packs, bundles, skin sets; grown-up check and monthly limit), How it works screen built from the rules. Web/PWA (three.js) plus iOS and Android apps (Capacitor). | Built; 507 unit checks, 34-step play-through and 12 phone checks pass. Launch kit: `release/` (per-store folders, 72-step checklist, store art). Real store purchases need the products set up in App Store Connect / Play Console. APK/IPA need the Android SDK or a Mac/cloud build ([phones guide](apps/monkey-see-monkey-do/mobile/README.md)). |
| [Off-Grid Survival Kit](apps/off-grid-survival-kit/) | Offline installable field app (vanilla HTML/CSS/JS PWA): GPS map with saved tiles, waypoints, tracks, MGRS, sun/moon, triangulation, QR/SOS; survival guides; device tools; printable emergency PDF. | Live at https://namastegeitz.github.io/Eddie-G/ ; offline acceptance test passes (30 checks); WCAG 2.1 AA checks pass; tested on emulated iPhones, iPads and Android tablets. Zip in `apps/off-grid-survival-kit/dist/`. |
| [**CANOPY CROSSING**](apps/CANOPY-CROSSING/) | Jungle arcade crosser (Godot 4.7, portrait): 50 real animals with signature abilities, 220 maps (22 real rainforests x 10 levels, opening as you play) on a spinning globe, bird's-eye and first-person views, Journey/Endless/Daily modes, Berries + Amber economy, data-driven store, Expedition Pass, tutorial. Everything is content files. Android, iOS, Windows, macOS, Linux, Web. | All 8 phases built, graphics and feel upgrade, 80 themed first-person scenes, digital globe, skill levels, smoother runs; 376-check phase audit passes; the bot beats all 220 levels with the free starter. Sandbox billing/ads; procedural art; [playable web build](https://claude.ai/artifact/NHzAQ2w4jCjWjLkoxLSdB3); store launch: per-platform `BUILDS/`, 90-step `LAUNCH/` checklist, [live checklist + bug log](https://claude.ai/artifact/W8GbYN7jifz6X6fRE4QSNR). |
| [**COSMIC SAUCER DRIFT**](COSMIC-SAUCER-DRIFT/) | Arcade UFO kart racer (Godot 4.7, landscape) for Google Play, set on real worlds: 14 planet/moon tracks in 4 real star systems (Solar System, TRAPPIST-1, Alpha Centauri, exoplanet extremes) + a Grand Prix, each with real fact cards, real suns in the sky and per-world gravity; reverse/mirror versions (42 layouts). 14 alien spacecraft incl. 4 premium craft with perks, all earnable with Race Credits; 8 power-ups (rockets, lasers, comet, EMP, nitro, shield, mine, tractor) in 5 position lineups; drifting, energy core, cups, time trial, boss races, daily challenge, 2P split-screen. v3: HD procedural craft and pilots with animated faces and moods, detailed worlds, shadows, effects, Low-Ultra graphics tiers. Free, no ads or purchases yet; ads and real-money store layers built in and switched off. | v3 built; 667-check smoke test and AI race sim on all 42 layouts pass. [Debug APK](COSMIC-SAUCER-DRIFT/builds/android-apk-debug/cosmicsaucerdrift-debug.apk), [playable web build](https://claude.ai/artifact/Wjris6Pjst5K54bF6z8MUY), store kit in `docs/`. |
| [Bug's-Eye View](apps/bugs-eye-view/) | Action-stealth survival game (Godot 4.7) as a tiny bug in a giant house. Android, iOS, Windows, macOS, Linux, Web. | All 6 phases built and tested; placeholder art. |
| [Behemoth's Mountain Lion](apps/behemoths-mountain-lion/) | Windows desktop app (Python + PySide6) that fuses two songs into one, with a typed vocal-direction layer. Free and local. | Step 1 of 8 done: Desktop workspace, library index, A–Z filing, live search bars. |

## Working across devices

Work happens on the `claude/nifty-lamport-bfm2ub` branch and is pushed after
each step, so the latest state is always on GitHub whether you pick up from
desktop or phone. `STATUS.md` records where things left off.
