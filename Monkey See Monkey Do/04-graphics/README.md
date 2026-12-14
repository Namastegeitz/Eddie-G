# 04 · Graphics

Upload these in *Grow users > Store presence > Main store listing* (same
page as the text). All of them are rendered from the real game.

| What | File | Google's rule | Status |
|---|---|---|---|
| App icon | [app-icon-512x512.png](app-icon-512x512.png) | 512 x 512 PNG, up to 1 MB | 512 x 512, 31 KB |
| Feature graphic | [feature-graphic-1024x500.png](feature-graphic-1024x500.png) | 1024 x 500 JPEG or PNG without transparency; **required** | 1024 x 500, no transparency |
| Phone screenshots | [phone/](phone/) (6) | 2 to 8; each side 320-3,840 px. For games to be picked for Google Play's recommendations: at least three 9:16 portrait shots of at least 1080 x 1920 | 6 at **1080 x 1920** (9:16) |
| 7-inch tablet screenshots | [tablet-7-inch/](tablet-7-inch/) (6) | Up to 8; 16:9 or 9:16; each side 1,080-7,680 px; at least 4 recommended | 6 at **1920 x 1080** (16:9) |
| 10-inch tablet screenshots | [tablet-10-inch/](tablet-10-inch/) (6) | Same as 7-inch | 6 at **2560 x 1440** (16:9) |
| Preview video | none yet (optional) | A YouTube link (public or unlisted, ads turned off); Google says it's highly recommended for games | Claude can make a 30-second gameplay video if you'd like one |

Phones play upright; tablets turn either way, so the tablet shots show the
wide layout (buttons on both sides, bigger monkey). Upload the screenshots in
file order: Google shows the first three most.

## Screenshot captions (alt text)

Google asks for a short description of each screenshot for people using
screen readers (up to 140 characters; don't start with "Image of"). The same
captions fit the phone and tablet sets.

| File | Caption |
|---|---|
| 01-title | Title screen: the monkey in a party hat in a jungle clearing, with Play, Endless, Your Move! and Free Dance buttons. |
| 02-watch | Watch round on the beach at sunset: a tiger-striped monkey in a pirate hat shows a dance move to copy. |
| 03-your-turn | Your turn on the moon: a galaxy monkey in a space helmet waits for you to copy the dance with six colourful move buttons. |
| 04-your-move | Your Move! mini game: the dance is three moves long and it's your turn to add any move of your own. |
| 05-moon | Watch round on the moon: the monkey in a space helmet, holding maracas, shows the next move of its dance. |
| 06-disco | Temple disco: a gold monkey in sunglasses and a bow tie dances under coloured spotlights. |

## Rules these follow

- Real gameplay only, no device frames, no store badges, no "best" or "#1"
  claims, no prices or "download now" text.
- No transparency in screenshots or the feature graphic.
- To redo them (for example after changing the game):
  `node scripts/make_store_art.cjs android` and `... tablet` in
  `apps/monkey-see-monkey-do`, then `node scripts/make_play_folder.mjs`.
