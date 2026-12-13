# Eddie G on Google Play: developer icon and header (December 13, 2026)

The owner's pick, replacing the gold-and-velvet set in `../final/`.

| File | What it is | Where it goes |
|---|---|---|
| `developer-icon-512.png` | A blue-white neutron star with electrons on three orbits (green, gold, pink). 512 × 512, 32-bit PNG. | Play developer profile → Developer icon |
| `developer-header-4096x2304.png` | A phoenix of fire flying out through space, a nebula and spiral galaxies behind it. 4096 × 2304, 24-bit PNG, no alpha. Lossless, the sharpest. | Play developer profile → Header image |
| `developer-header-4096x2304.jpg` | The same header as a high-quality JPG (smaller file). | Use if Play refuses the PNG |
| `developer-header-4096x2304-1mb.jpg` | The same header under 1 MB. | Use if Play asks for a smaller file |
| `icon-preview.png`, `header-preview.jpg` | How the icon looks in Play's circle and at small sizes; a small header to check on a phone. | Not uploaded |

Google's spec (Play Console Help, "Create or update your developer page"): icon 512 × 512, 32-bit PNG; header
4096 × 2304, JPG or 24-bit PNG, no alpha. The header has no text and the bird sits in the middle, because
Google crops the header differently on phones and computers.

Drawn, not photographed: the sky comes from the game's own Deep Field engine, and the star, orbits and
phoenix are drawn with Canvas 2D. Remake them with:
```bash
cd ALIEN-SUDOKU/game
PW_CHROMIUM=/opt/pw-browsers/chromium node tools/dev-neutron.mjs    # icon
PW_CHROMIUM=/opt/pw-browsers/chromium node tools/dev-phoenix.mjs    # header
```

Where to put them: Play Console → Manage account → Account details → Play developer profile. Google opens it
once at least one app is published on Google Play.
