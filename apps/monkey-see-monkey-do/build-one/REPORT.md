# Build One: final report

Monkey See, Monkey Do 1.1.0 with Build One's two settings. 31 December 2026.
Times are from a software renderer with no graphics card: good for before and after, not for
predicting a real phone or PC. The build that was measured before is source `0f855f5`.

## What changed

Two new settings in Settings > Display, **both off**, so the game is the same as before until
someone turns them on. Both are ordinary (conventional) techniques. Nothing neural was added.

| Setting | What it does | Measured effect when on |
|---|---|---|
| Soften first | With Auto graphics on a slow device, tries High at 85% and then 70% sharpness before dropping to Medium. | High at 70% takes 140 ms a frame against 238 at full High, and stays closer to the full picture than Medium does (34.1 dB against 30.4). Medium is still faster, at 114 ms, so this keeps the picture nicer rather than making the game faster than today. |
| Lighter monkey | About 27% fewer monkey triangles on Low and Medium. | 5% less frame time on average over four maps (two runs: 5.3% and 5.4%; single maps 1 to 10%). 41 to 45 dB against today's picture: very hard to see. |

## Before and after, both settings off

Old and new builds run in turn on a quiet machine, three times each.

| Measure | Before | After |
|---|---|---|
| Page open to playable (ms) | 3014 / 2964 / 3010 | 2848 / 2713 / 2955 |
| Frame draw time, 8 map and quality pairs (ms) | 562 / 533 / 566 | 557 / 558 / 586 |
| Playing level 1 on Low, average frame (ms) | 70.8 / 71.4 / 72.8 | 70.3 / 73 / 75.2 |
| Worst first look at a prepared map (ms) | 122 / 123 / 129 | 118 / 124 / 120 |
| JavaScript memory after a level (MB) | 21.5 / 21.3 / 21.2 | 20.3 / 19.9 / 20.5 |
| Web build (bytes) | 1,279,679 | 1,284,077 |
| Windows installer (bytes) | 103,194,467 | 103,195,988 |

The draw times are the same within normal variation: an earlier set of three pairs, taken just before the
review fixes, averaged 571 ms for both builds. Over all six pairs it is 562 ms before and 569 after.

The reviewer also compared pixels, triangles, draw calls, geometries, textures and programs in 12
combinations of settings: identical.

## Lanes

| Lane | Status | Why |
|---|---|---|
| Adaptive quality (conventional) | **Built**, off by default | see above |
| Lighter monkey mesh (conventional) | **Built**, off by default | see above |
| Neural upscaler | Cut | no better than ordinary scaling at a price worth paying; cost more time than it saved |
| Neural textures, neural audio | Cut | the game has no texture or sound files |
| Gaussian splats, virtualized geometry | Cut, not prototyped | would add size, or solve a problem the game doesn't have |
| Streaming, procedural generation | Kept as they were | maps are already prepared ahead; everything is already made in code |
| Number packing | Not now | about 2.8 MB of graphics memory at most (worked out, not built) |
| Installer trim | Partly done | 106 to 98 MB; 6.4 MB more possible after a real Windows test |

## Budgets

| Budget | Limit | Actual | |
|---|---|---|---|
| Web build (bytes) | 1,350,000 | 1,284,077 | ok |
| Installer (bytes) | 104,857,600 | 103,195,988 | ok |
| Textures in memory, all maps (bytes) | 16,777,216 | 15,304,077 | ok |
| Geometry in memory, all maps (bytes) | 7,864,320 | 7,368,396 | ok |
| JavaScript memory, all maps (MB) | 30 | 26.8 | ok |
| Page open to playable (ms) | 3,400 | 2,713 | ok |
| Frame draw time, all pairs (ms) | 578 | 557 | ok |
| Worst first look at a prepared map (ms) | 146 | 118 | ok |
| Neural model (bytes) | 0 | 0 | ok |
| Requests outside the game | 0 | 0 | ok |

Times are the fastest of three runs. Checked by `build-one/check-budgets.js`.

## Fallbacks tested (`tests/build_one.js`)

- Lighter monkey turned off: every pixel is the same as before it was turned on.
- Building the lighter monkey fails: the full monkey stays, the reason is logged, the game goes on.
- Soften first turned off: High, Medium, Low exactly as before (5,000 pretend devices, plus 2,000
  runs of slow play).
- Softening doesn't help: Auto moves on to Medium.
- Sharpness changed while Auto measures: it measures again.

## Tests on the finished build

| Test | Result |
|---|---|
| Rules, saves, Auto steps (`tests/unit.mjs`) | 911 of 911 |
| Full play-through (`tests/acceptance.js`) | 43 of 43 |
| Screen sizes (`tests/devices.js`) | 15 of 15 |
| Build One (`tests/build_one.js`), source and finished build | 14 of 14 |
| Smoke (`tests/smoke.js`) | passed |
| PC edition in Electron 45 on Linux (`tests/desktop.js`) | 6 of 6 |
| Installer in Wine: clean install, uninstall, upgrade over the earlier 1.1.0 | passed |
| Independent review | 2 faults found, both fixed; the reviewer's own scripts now pass |

## Not verified

- Any real phone, tablet, graphics card or Windows PC.
- The Android and iPhone apps: not rebuilt.

## Open for Ed

Gate 2 in `DECISIONS.md`: whether to turn the settings on by default.

## Rebuild it

```
cd apps/monkey-see-monkey-do
python3 scripts/build_sw.py && node scripts/build_web.mjs && node scripts/build_single.mjs
cd release/05-desktop && npm install && npm run prepare-app
xvfb-run -a npx electron-builder --win nsis --x64 --publish never '-c.nsis.artifactName=Monkey-See-Monkey-Do-Setup-1.1.0-build-one.${ext}'
```

Wine setup for that last line: `release/05-desktop/README.md`. Measurements: `build-one/README.md`,
plus `node build-one/after.js` for the lighter monkey.
