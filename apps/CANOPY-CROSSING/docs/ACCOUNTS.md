# Players (local accounts)

Since 2026-12-31 several people can play Canopy Crossing on one device, each
with their own saved game. These are **local profiles**: no server, no
sign-in, no email or password. The game never had an online account backend,
so this is built on the existing save system, with one seam where a server
can be added later.

## What a player has

Each player's save file holds everything that is theirs:

- levels and stars, jungles opened, best runs, stats, daily streaks
- Gold, Diamonds, Berries and Amber
- animals, skill levels, looks (skins, trails), power-ups in the bag
- the Expedition Pass and its rewards, daily rewards, flags (tips seen, the
  jungle stories, `seen_economy_news`...)
- personal settings: left-handed, colour help, reduce motion, move timer,
  mini map, silly faces, first-person and start view, haptics, music style,
  jump-in dive

Device settings carry over when you switch (`Accounts.DEVICE_SETTINGS`):
graphics, frame cap, 3D resolution, show FPS, crash reports, personalised
ads, music and sound volume, auto-pause.

## How it is stored

| File (in `user://`) | What |
|---|---|
| `players.json` | The player list: `{version, active, next, ask_on_start, players: [{id, name, created, last_played, summary}], device_products, backend}` |
| `canopy_save.json` | Player 1's game: the same file the game always used, so an existing save never moves and an older build still finds it |
| `canopy_save_p2.json`, `canopy_save_p3.json`... | Each further player's game |
| `*.bak.json` | The backup each save keeps (one per player) |
| `canopy_save.v1.json` | A copy of a save from before Gold and Diamonds, made once when it converts |
| `*.removed-<time>.json` | A removed player's save, set aside (never deleted) |

File names have no folders, so the web build (IndexedDB) needs nothing new.
`summary` (animal, levels, Gold, Diamonds, animals owned) is refreshed after
every save, for the "Who's playing?" rows, so the list never has to open the
other saves.

## Code

- `scripts/platform/account_backend.gd` (`AccountBackend`): where files live.
  `read_index()`, `write_index()` (atomic: write a temp file, then rename),
  `save_path(id)`, `found_ids()` (rebuilds a lost list from the save files),
  `remove(id)` (renames to `.removed-<time>`), and the two server hooks
  `pull(id)` and `push(id, text)`, empty in the local backend.
- `autoload/accounts.gd` (`Accounts`, loaded before `Save`): the list,
  `create()`, `rename()`, `remove()`, `switch_to()`, `clean_name()`,
  `ask_on_start()`, the device purchase list.
- `autoload/save.gd`: `Save.path` comes from `Accounts.save_path()` at start;
  each write tells `Accounts.note_save()` and `backend.push()`.
- `Accounts.switch_to(id)`: keep the device settings, write the current game,
  `backend.pull(id)`, point `Save.path` at the player's file, load it (a new
  player gets a fresh game), put the device settings back, share the device's
  packs (below), write the list, emit `switched`.
- UI: `scripts/ui/players_card.gd` (`PlayersCard`, "Who's playing?": a row
  per player with their animal, name, levels, Gold and Diamonds; tap to
  switch; "+ Add a player"; the name is typed in a field, or on the web in
  the page's own text box like the promo code), the player chip on Home's
  top bar (`TopBar._player_chip`), Settings > Players (switch, rename, remove
  with a confirm, "Ask who's playing when the game opens"), and the start-up
  picker in `main.gd` (two or more players, not with `--no-nudges` or the
  developer launch switches).

## Names

`Accounts.clean_name()`: control characters dropped, spaces squashed, at most
16 letters. An empty name becomes the first free "Player N", with a note. A
name already taken (any case) gets the next number: "Maya" becomes "Maya 2",
"Player 1" becomes "Player 2". The note is shown on the welcome card. Up to 6
players. Analytics events (`player_added`, `player_switched`,
`player_removed`) carry only the number of players, never a name. Names are
in the privacy policy ("Player names stay on the device").

## Migration (existing players)

Nothing moves. On the first launch with accounts, `players.json` doesn't
exist, so `Accounts._recover()` makes one player per save file it finds:
normally just `canopy_save.json`, which becomes **Player 1** (rename it in
Settings). The packs that save bought (`owned_products`) are recorded as the
device's purchases. If `players.json` is ever lost or broken, the same
recovery rebuilds it from the save files. The save itself then converts to
Gold and Diamonds once (see `docs/ECONOMY.md`), keeping a `.v1.json` copy.

## Purchases and players

- Jungle packs, animal packs, bundles and Remove Ads bought with money belong
  to the device: `Store.grant_product()` records them
  (`Accounts.add_device_product`) and `Store.share_device_products()` gives
  them to every player, at start and on each switch. Only the unlocks are
  shared: currency, power-ups and the pass in a bundle are not.
- Diamonds (and anything else consumable) and the season pass stay with the
  player who bought them, so nothing paid for is handed out twice.
- Restore purchases restores to the player who is playing (and records the
  packs for the device).

## Adding a server later

Write a backend with the same methods (for example `SupabaseBackend extends
AccountBackend`): `read_index`/`write_index` for the list, `pull(id)` to
download a player's save before it loads, `push(id, text)` to upload after
each write, and `kind()`. Set `Accounts.backend` to it before the first
`load_index()`. Nothing else in the game changes. A real online account needs
sign-in, consent for children (COPPA, GDPR-K) and an update to the privacy
policy and Google Play's Data safety form, so it waits for Eddie's yes.

## Remote switch

`player_accounts` off: no "Who's playing?" anywhere; the game plays as the
last chosen player with their own save (saves stay separate).

## Tests

`godot --headless --path . res://tests/phase_audit.tscn -- --only=accounts`
(43 checks): an old save becomes Player 1 with nothing lost; name rules; two
and three players with different Gold, Diamonds, levels and settings;
switching back and forth; a full restart from disk; Diamonds stay with the
buyer while a jungle pack opens for everyone; removing sets the file aside;
6 players at most; the last player stays; the start-up picker, Home's chip,
Settings and adding a player through the card on a 720-wide screen. The test
uses its own files (`test_players.json`, `test_save*.json`), never a real
save.
