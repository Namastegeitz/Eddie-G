# Endless Challenge and the personal leaderboard

Since 2026-12-31 Endless is a challenge: **how far can you go?** Each player
has a personal leaderboard of their own best Endless runs. There is **no
online or worldwide leaderboard yet**; the data is shaped so one can be
added later without changing the save format.

## What players see

- **During a run** (`GameScreen._challenge_hud`): the jungle's best and how
  far to go ("BEST 120 · 34 TO GO"), "HOW FAR CAN YOU GO?" before a first
  run, then "NEW BEST!" with a toast and a sound once you pass it. Toasts at
  25, 50, 75 and 100 rows, then every 50. Bot runs (the benchmark) and the
  switch off show the plain "BEST n".
- **Results card** (`ResultsCard._challenge`): "New personal best in Amazon
  Basin! (was 77 rows)", "Your first Endless run in ...", or "Your #3 best
  run ... (19 to beat it)", and **My best runs**.
- **World > Endless** (`WorldMap._challenge`): the challenge, the jungle's top
  3, **My best runs** and "Beat 120 rows" (or "Start the challenge").
- **Home**: the Endless tile says "How far can you go?" (layouts with
  subtitles).
- **My best runs** (`scripts/ui/best_runs_card.gd`, `BestRunsCard`): the
  player's top 10 in this jungle or across all jungles: place, distance,
  points, jungle, animal, date, and "with 1 revive / power-ups" when help was
  used. The run just finished is marked. With several players the title is
  "Mia's best runs".

## Data

Kept in each player's own save (`Save.data.scores`), so every player on the
device has their own board (see `docs/ACCOUNTS.md`):

```json
"scores": {
  "endless": [
    {
      "id": "p1-1798675200-482913",   // unique run id (player, time, random)
      "board": "endless",             // the board family
      "map": "amazon",                // the jungle
      "rows": 152,                    // distance: what the board ranks by
      "score": 1820,                  // points: first tie-break
      "animal": "jaguar",
      "seed": 482913,                 // the run's level seed (replays, checks)
      "time": 95.3,                   // seconds
      "revives": 0,                   // help used: revives...
      "items": ["extra_life"],        // ...and power-ups from the bag
      "at": 1798675200,               // when (unix time); second tie-break, earlier first
      "version": "1.0.0",             // game version
      "player": "p1",                 // local player id (never the name)
      "synced": false,                // sent to a worldwide board yet (always false now)
      "format": 1
    }
  ]
}
```

- Ranked by distance, then points, then the earlier run
  (`Leaderboard._before`).
- Kept: each jungle's top 10 plus the 25 best overall (`_prune`), so the
  save stays small (at most 25 + 10 per jungle).
- `Progress.record_run()` adds every finished Endless run
  (`Leaderboard.record`, returned as `out.board`: `place`, `place_all`,
  `count`, `jungle_best`, `overall_best`, `previous_best`, `entry`). Journey,
  daily, training and bot runs are not added.
- Saves from before the board: each jungle's Endless best (`best_rows`,
  `best_score`) becomes its first row, marked `"earlier": true` (no date,
  shown as "earlier"), once (`Leaderboard.backfill`, from `Save._migrate`).
  `progress.<map>.best_rows` is still kept as before.

## Adding a worldwide leaderboard later (not built)

1. A backend: `class_name OnlineBoard extends LeaderboardBackend`, overriding
   `kind()`, `online()`, `submit(entry)` (queue the run, upload, then set
   `synced` on the saved entry) and `fetch_top(board, count, done)`. Set
   `Leaderboard.backend` to it at start. `Leaderboard.record()` already calls
   `backend.submit()` for every run.
2. Boards: `endless` (all jungles) and `endless:<map>`, ranked the same way.
3. A server table, for example (Supabase/Postgres):
   `scores(id text primary key, board text, map text, rows int, score int,
   animal text, seed int, time real, revives int, items text[], at timestamptz,
   version text, account uuid, display_name text, created_at timestamptz)`,
   with an index on `(board, rows desc, score desc, at)`.
4. Before it ships, Eddie decides:
   - **Names and children.** The audience includes children. A public name
     needs a parent's consent or a name picked from a safe list (no free
     text), plus COPPA/GDPR-K review, a privacy policy update and Google
     Play's Data safety form.
   - **Fairness.** Runs record revives and power-ups, so a worldwide board can
     show helped runs separately or leave them out (Diamonds can buy
     revives).
   - **Cheating.** The seed and version let the server check that a distance
     is possible (replay or plausibility limits).
   - **Online accounts.** Uploading needs a player identity beyond the local
     `p1`/`p2` (`docs/ACCOUNTS.md`, "Adding a server later").
5. Uploading old runs: entries with `synced: false` can be offered once
   (earlier rows without a date or seed should stay local).

## Remote switch

`endless_challenge` off: the plain "BEST n" during runs, the old Endless page
on World, no best-runs line or button on the results card, "No finish line"
on Home. Runs are still recorded, so nothing is lost when it comes back on.

## Tests

`godot --headless --path . res://tests/phase_audit.tscn -- --only=challenge`
(36 checks): ranking and ties, places, what is kept, the saved shape and
unique ids, help recorded, the local backend and the submit hook (a stand-in
board), persistence, old bests carried over once, one board per player with
no names stored, the run display (best to beat, new best, milestones, switch
off), the results card, the best-runs card on a 720-wide screen, and World's
Endless page.
