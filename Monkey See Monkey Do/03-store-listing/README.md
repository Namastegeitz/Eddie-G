# 03 · Store listing and store settings

## Main store listing

Play Console: *Grow users > Store presence > Main store listing*. Default
language: **English (United States)**.

| Field | Limit | Paste from |
|---|---|---|
| App name | 30 characters | [1-app-name.txt](1-app-name.txt) |
| Short description | 80 characters | [2-short-description.txt](2-short-description.txt) |
| Full description | 4,000 characters | [3-full-description.txt](3-full-description.txt) |
| Release notes ("What's new", added with each release) | 500 characters | [4-release-notes.txt](4-release-notes.txt) |

[character-counts.txt](character-counts.txt) shows each one fits.

The wording follows Google's listing rules: no "best", "#1", "free", "new" or
"sale" claims, no "download now"-style calls to action, no emojis or star
symbols, nothing promised that the game doesn't do. Every claim is true of
this version (40 levels, four maps, 100 skins, 88 pieces of gear, no ads, no
data collected, a grown-up question before purchases).

Then the graphics: see [04-graphics](../04-graphics/README.md).

## Store settings

Play Console: *Grow users > Store presence > Store settings*.

| Setting | Choose |
|---|---|
| App or game | **Game** |
| Category | **Music** (it's a rhythm game; *Casual* is the other good fit) |
| Tags (up to 5, from Google's list) | Pick the closest to: Rhythm, Music, Casual, Kids/Family, Offline |
| Email address | **Required and shown publicly.** Your usual address, as you chose: copy it from `5-contact-details.txt`. The support and terms pages show the same one (`supportEmail` in `apps/monkey-see-monkey-do/release/config.json`; change it there if you ever switch to a game-only address) |
| Phone number | Optional (leave empty unless you want players to call) |
| Website | `https://namastegeitz.github.io/Eddie-G/monkey-see-monkey-do/` |
| External marketing | Leave on (lets Google show the game in its ads and partners' sites; no cost) |

## Links you'll be asked for

| What | Link |
|---|---|
| Privacy policy | `https://namastegeitz.github.io/Eddie-G/monkey-see-monkey-do/privacy.html` |
| Support page | `https://namastegeitz.github.io/Eddie-G/monkey-see-monkey-do/support.html` |
| Terms of use (for the trader declaration) | `https://namastegeitz.github.io/Eddie-G/monkey-see-monkey-do/terms.html` |

## Pricing and countries

- *Monetize with Play > App pricing*: **Free**. (A free app can't later be
  changed to paid; the Shop stays optional.)
- Countries are chosen per release (*Test and release > Production >
  Countries/regions*): all countries, unless you want a shorter list.
