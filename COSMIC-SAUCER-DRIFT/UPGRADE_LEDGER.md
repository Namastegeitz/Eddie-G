# Upgrade ledger: Cosmic Saucer Drift

One entry per run of Eddie's *Universal Upgrade + Release Build Prompt*. Newest first.
Details and evidence for each run are in `UPGRADE_REPORT.md` (latest) and the commits.

## Run 1 · 27–28 Nov 2026 · branch `upgrade/2026-11-27`
**Start point:** `8ea014e` (branch `rollback/pre-upgrade-2026-11-27`).

**Done (all additive, defaults keep the old behaviour, old saves load):**
| # | Change | Test |
|---|---|---|
| U1 | Credits & licences screen; upstream DejaVu licence; Meshy CC BY credit; `store-kit/credits.md` | smoke: Godot licence, FreeType, Bitstream, CC BY on screen |
| U2 | Colour-blind filter (deutan/protan/tritan) | smoke: on, mode, off; screenshot |
| U3 | Reduce motion (shake, dip, boost zoom, speed lines) | smoke: no shake or dip when on |
| U4 | Interface size 100/115/130 % | smoke + screenshots at 3 sizes |
| U5 | Frame cap 60/120; iOS ProMotion key (iPhone "Off" stays 60) | smoke: Engine.max_fps per choice |
| U7 | `tools/perf_check.py` + `tests/perf_baseline.json` | checked against baseline and after runs |
| U8 | `tools/visual_check.sh` + 15 baseline images | passes; catches a wrong screen (34 %) |
| U9 | 2027 store rules in the Apple and Play kits | review |
| U10 | `store-kit/`, `CHANGELOG.md`, `tools/bump_version.py`, release/rollback/signing plan | dry run |
| Add-on | Sentry + Firebase Crashlytics (opt-in, store builds only) | consent smoke tests; installer tested offline |
| Add-on | In-App Review prompt (store builds only) | rule smoke tests |
| Add-on | GitHub Actions workflow | written and valid; GitHub started no runner (account billing/minutes) |
| Fix | Two machine-speed-dependent tests (Lighthouse beat, safe area) | 3/3 and items group pass |

**Not done (why):** U6 clean exit. The last object alive at exit is a music playback held by
the dummy audio driver; two fixes didn't change it, so it stays a test-only artefact.

**Add-on decisions:** Sentry Yes (changed from No), Firebase Crashlytics Yes, CI Yes, In-App Review
Yes, Azure Artifact Signing No.

**Metrics (cloud computer, software GPU; solo runs):**
| | Before | After |
|---|---|---|
| Medium: frame time / 1 % low | 70.5 ms / 10.6 fps | 67.7 ms / 10.1 fps |
| High: frame time / 1 % low | 261.3 ms / 3.0 fps | 242.9 ms / 3.2 fps |
| Memory (static / video, Medium) | 103.2 / 57.4 MB | 103.4 / 57.5 MB |
| Smoke checks | 1,141 | 1,180 (0 failed); AI race on every track passes |
| Build sizes | APK 61.6 · Win 42.3 · Linux 33.1 · macOS 64.6 · iOS 100.1 MB | same |

**Waiting on Eddie:** free Sentry + Firebase accounts; GitHub Actions billing check; Meshy plan
check; making the privacy policy page public; store accounts, upload key, Team ID (from the launch checklist).

**29 Nov:** on Eddie's go, republished the privacy policy page (crash-report section) and the
web game page (new Settings); phone-browser tap test passed.

**Next run should start with:** translation-ready strings, key remapping, real-phone performance pass.

## 28 Dec 2026: realistic cockpit and alien driver (merged and live 29 Dec 2026)
Eddie: "create more realistic detail with an alien driver ... more fine quality displays in the cockpit" and "mirror the
quality of detail and realism to Unreal engines". Seven phases (0 to 6), all done; results, speed, size and
the ideas list are in `COCKPIT_PHASES.md`. New setting "Cockpit detail" (Realistic default, Classic as before).
**Went live on Eddie's word, 29 Dec 2026:** "yes, merge everything and put it live on all three pages", with the arcade,
stiffer controls and rising words, knowing the web download is 5.9 MB bigger.

## 29 Dec 2026: merged and live (build 19ac807)
Arcade, stiffer controls, rising words and the realistic cockpit merged into `upgrade/2026-11-27` and put on both
private game pages and the public copy. Checks on the merged code: 2,935 rule tests passed, 0 failed; pinball 998 of
1,000; WEB TAP PASSED on the private and the public package; AI races 41 of 42 clean.
**The one that failed is an older, rare snag:** on `saturn_rings` v2 a computer racer sometimes gets rescued two or three
times at the short cut (track points 905 to 943) and counts as stuck. 5 of 96 races on this build, 5 of 96 on the
build that was live before, so the merge didn't cause it; everyone still finishes. To fix: the short cut's entry for AI.

## 29 Dec 2026: the shortcut snag fixed (branch `claude/cool-edison-mepnd2`, not merged, not live)
Follow-up to the entry above. Traces of the seconds before each rescue showed two things: rivals hit the hairpin at
the end of the shortcut at 47 m/s and were turned round by its inside wall, and the repeat rescues hit racers who were
driving perfectly well (the stuck timer kept its reference from before the first rescue). Fix in `ai_driver.gd` (short
cut speed plan, aim, place-keeping, turning on the spot) and `racer.gd` `respawn()` (timer starts over). The track, the
players' handling and `tests/sim.gd` are unchanged.
| | Before | After |
|---|---|---|
| `saturn_rings` v2, normal races: stuck | 5 of 96 | 0 of 128 (no stuck rescue, no slow 5-second window) |
| Same, every racer sent down the shortcut: turned round per 100 passes | 13.5 (89 passes) | 0 (253 passes) |
| Average / worst time through the shortcut in those races | 6.9 / 12.4 s | 6.6 / 9.1 s |
| All 42 layouts, every racer down the shortcut (one race each): stuck rescues / falls | 6 / 55 | 0 / 31 |
| Mean finish time in those 42 races | 39.9 s | 39.4 s |

Checks: 2,946 rule tests passed, 0 failed (11 new, group `shortcut`; 4 of them fail on the old code), AI races 42 of 42
clean, pinball 998 of 1,000. **Waiting on Eddie:** merging it and putting it live on the game pages.
