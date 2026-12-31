# **CANOPY CROSSING: REMOTE SWITCHES AND UPDATE PROMPTS**

Change how the released game behaves without a store update, using a small
file on the project's GitHub Pages site (no extra service, free).

- **The file:** `content/remote_config.json`. The game ships with it, and the
  beta workflow (*Actions > Canopy Crossing beta (web + Android)*) publishes
  it to `https://namastegeitz.github.io/Eddie-G/canopy-crossing/config.json`
  (project setting `canopy/remote_config/url`). GitHub Pages must be switched
  on once: repository *Settings > Pages > Source: GitHub Actions*.
- **When the game reads it:** at start-up, in the background (6 s time-out, two
  retries). Play never waits for it. The last good copy is kept on the device
  for offline starts. Until a copy arrives, the shipped values apply. The web
  version keeps the shipped values (its pages can't reach other sites).

## Switches (`flags`, all `true` in the shipped file)

| Switch | Turned off |
|---|---|
| `first_person` | No eye button (no 3D views at all); the canopy roof is lifted so those rows play from above |
| `chase_view` | The eye button skips the view from behind (bird's-eye and first person only) |
| `lively_chase` | Your animal in the view from behind goes back to the plainer look and moves: no outline or rim of light, a smaller shadow, no landing bounce, waddle, glances or dust, and the camera goes back to its higher, farther place and holds steady |
| `silly_faces` | Animals never pull faces |
| `hd_terrain` | The earlier, plainer ground, water and foliage (lighter on old phones) |
| `level_growth` | Every level looks like level 1: no extra flowers, plants, creatures or warmer light as the levels rise (lighter on old phones) |
| `review_prompt` | Never asks for a store rating |
| `crash_reports` | No crash reports are sent, whatever the player's setting |
| `between_run_ads` | No ads between runs (reward videos the player chooses stay) |
| `new_home` | The classic home screen (big animal, three play buttons) instead of the friendly one with the Play card and the bottom bar |
| `real_earth` | The World globe goes back to the LED-dot globe (free flight and the dive still show the real Earth) |
| `free_flight` | No "Fly to the planet" card on Home and no "Fly there" on World |
| `jump_in` | No dive from space before a level, and no "Jump-in dive" setting: levels start straight away |
| `promo_codes` | No promo code bar on Home, and codes are refused (Google Play and App Store builds never show it anyway: their prices stay) |
| `animal_steps` | Animals crossing the lanes go back to the older bounce and swinging legs (the 3D models keep their plain materials, and the bird's-eye legs follow the clock instead of the distance walked) |
| `monarch_butterflies` | Each jungle's own butterflies come back (blue morphos, swallowtails and the rest) at their old size, and the trail's butterflies go back to two flat wings |
| `open_home` | A new player starts in the training run again instead of on Home |
| `training_first` | Off as shipped. On: a new player's first Play runs the one-minute training first (the Play card says so); off, they go straight into the level and get the welcome gift on their first run |
| `free_look` | No free look in the 3D views: a held drag is a swipe again, and the Settings switch "Look around" is hidden |
| `dive_replaces_intro` | A jungle's facts card shows again at the start of its first run, right after its dive story (it is always in Pause > About) |
| `live_home` | Home is the 2026-12 friendly layout again instead of the live jungle (a layout picked in Settings stays) |
| `start_from_behind` | Runs start in the view you last played in again (and the jump-in dive lands in first person); the "Start every run" setting is hidden |
| `bottom_bar_everywhere` | Only Home has the bottom bar; World, Animals, Store, Pass and Settings have just their Back button |
| `home_layout_picker` | The "Home layout (preview)" choice is hidden from Settings (anyone who picked a layout keeps it) |
| `player_accounts` | No "Who's playing?" (at start, on Home or in Settings): the game plays as whichever player was last chosen, with that player's save |
| `trading_post` | No Trading Post: Berries and Amber stay in the pouch until it's back (nothing is lost), and the results card has no Trade now |
| `diamond_exchange` | No Diamonds-for-Gold trades on the Gold page (Diamonds still buy looks, revives and power-ups) |
| `early_unlocks` | Levels and jungles can't be opened early with Gold or Diamonds (anything already opened stays open) |
| `more_collectibles` | No figs, passion fruit, mangoes or cacao pods on the trail: the older pickups only (same hazards and layouts either way) |
| `free_diamonds` | No 10 Diamonds for finishing a jungle |
| `endless_challenge` | Endless goes back to the plain "BEST n": no best runs list, no "to go" count or milestones, no best-runs line on the results card (runs are still recorded) |
| `croc_swim` | Crocodiles and caimans go back to the old dive (a quick drop and pop-up) and stiff lunge: no slow sink and slow rise, no swimming tail and paddling legs, no wake |
| `animal_legs` | Fewer legs move: your own animal's legs and arms stop stepping on each hop (the old tuck of the feet comes back), the animals without a model lose their stepping legs, the tiger stops galloping as it charges, and snakes and tigers strike with the older smooth lunge |
| `angled_view` | No angled trail view: the eye button steps through bird's-eye, behind and first person again |
| `fresh_shortcut` | The desktop shortcut (the web page opened with `#fresh`, or `--new-game`) opens the player's own saved game instead of a brand-new one |

A switch only turns an existing feature off or back on. Never use it to
reveal something new: App Review guideline 2.5.19 forbids hidden or dormant
features. Mention the switches in the App Review notes.

## Update prompts

- `latest_build`: if the player's build is older, the home screen shows
  **Update available** once (Update / Later).
- `min_build`: if the player's build is older, the home screen shows
  **Update needed**, and play waits until they update (only when a store link
  for their platform is set; otherwise it's the gentle version).
- `update_message`: optional text for either card.
- `store_urls`: `android` (Google Play, filled in), `ios` (fill in once the
  App Store page exists: `https://apps.apple.com/app/id<number>`), `default`.

The build number is the commit count of the release build (see
`.github/workflows/canopy-crossing-release.yml`); Settings shows nothing new,
but crash reports and Play Console show it.

## Example: switch first person off after a bad crash report

1. Edit `content/remote_config.json`: `"first_person": false`.
2. Commit, push, run the beta workflow.
3. Players get it on their next launch. Fix the bug, release the fix, set the
   switch back to `true`, and set `latest_build` to the fixed build.
