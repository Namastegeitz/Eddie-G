# Web (browser): ✅ Built

## What's here
- `AlienSudoku.html`: the whole game in one file (2.9 MB, with the living cosmos and the game-made backdrops). Double-click to play offline in any browser; this is also what the claude.ai artifact and the shareable githack link serve.
- `music-lab/`: the Music Lab page and its MP3 samples (the theme songs, Cadet Mixtape included).

Shareable link for version 1.2.0 (pinned to its commit): https://rawcdn.githack.com/Namastegeitz/Eddie-G/4910aa93116cd52e073d410774a4138e64e6011d/ALIEN-SUDOKU/builds/web/AlienSudoku.html

Public website (always the latest release): https://namastegeitz.github.io/Eddie-G/alien-sudoku/ and the installable game at https://namastegeitz.github.io/Eddie-G/alien-sudoku/play/. To update it: `npm run build && node tools/build-site.mjs`, then copy `builds/site/` to the `alien-sudoku/` folder of the `gh-pages` branch (other folders there belong to other projects).

## How to build it
```bash
cd ALIEN-SUDOKU/game
node tools/package-artifact.mjs /tmp/out && cp /tmp/out/AlienSudoku.html ../builds/web/AlienSudoku.html
npm run build        # the installable web app (PWA) in game/dist/, for a public website
```

## What the store needs
- Public website (GitHub Pages, Netlify): host `game/dist/` with the privacy policy, support page and `app-ads.txt` at the site root (checklist: **Publish a site: privacy, support, press and play**).
- Web game portals (CrazyGames, Poki) need their own ads SDK: see `store-launch/pc-and-web-stores.md`.

Live status: the **Launch checklist** in [`../../README.md`](../../README.md) and the Launch Control page.
