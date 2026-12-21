---
name: flow-music-generation
description: Make Ed's Flow Music album songs one at a time, in order per album, with Ed keeping or disposing each take and only kept songs filed to Desktop/Flow Music Albums. Use when Ed asks to continue, make, generate, file or report on the Christmas albums (or any FLOWSMITH album run), or asks what song is next.
---

# Flow Music generation, one song at a time

FLOWSMITH (`apps/flowsmith`) is where the albums live. This skill is the loop for making them: one song, in order,
then Ed listens and decides, then only the kept songs are filed. First run `npm run board` in `apps/flowsmith`: the
album order, holds and Ed's latest album directions live there (skill agency-comms); the filing steps are in skill
flowsmith-filer. Rules and data:

- Albums, songs, prompts, the reconcile notes and the permission gates: `apps/flowsmith/data/christmas-albums.json`
  (checked by `node tests/validate-data.mjs`). Handoff for Ed and helpers: `apps/flowsmith/CHRISTMAS.md`.
- Ed's progress (made, kept, disposed, filed) lives in his FLOWSMITH (Prompter → Christmas and Review & file), not in
  the repo. Never claim a status you have not read from there or from Ed.

## What a cloud session can and cannot reach

- **Cannot:** Flow Music (needs Ed's Google login; Claude never handles it), Ed's Desktop folder, Ed's browser.
- **Can:** the repo (prompts, data, tests), and writing copy-ready handoffs.
- So: generation happens in Ed's own browser, either by the Resonara Conductor extension (it asks before every song) or
  by Ed pasting the prompt himself. Anything prepared here is labelled **unverified** until FLOWSMITH's Review measured it.

## The loop (per song)

1. **Next song.** Prompter → Christmas → the album → "Next song" shows the prompt (and lyrics for Albums 1-4). Show Ed
   that exact text first. Songs go in order; a song whose prompt is missing blocks the ones after it (paste the pack).
2. **Generate (Ed's click).** "Make this song in Flow Music" sends a job with `confirmEach`: the Conductor shows the prompt
   and waits for Ed's **Generate this one** before it spends anything. Or Ed pastes the prompt into Flow himself and
   presses "I made it in Flow myself".
3. **Download.** The Conductor saves both takes as MP3 into
   `Downloads/Flow Music Albums/<Album>/<NN - Song>/take 1 - <Flow title>.mp3`, `take 2 ...`, with `prompt.txt`,
   `brief.json`, `links.txt` and the album's `manifest.json`. The Christmas lane marks the song made.
4. **Listen (Ed).** Review & file → pick the album folder → each take plays in the page and is measured
   ("✓ plays · 3:31"). Ed presses **Keep** or **Dispose** per take. Disposing every take sends the song back to
   "prompted" so it can be made again (it asks first). Nothing is ever deleted.
5. **File (Ed's click).** "File them on my Desktop" asks Ed to pick the Desktop (or the Flow Music Albums folder) and
   writes only kept songs to `Desktop/Flow Music Albums/<Album>/<NN - Song>/` (the kept takes, prompt.txt, links.txt)
   plus `manifest.json` and `manifest.txt`. Every file is read back; audio is decoded again from the Desktop copy.
   **Verified** means the size matches and it plays. Where the folder picker isn't available (the Claude artifact),
   the zip download is labelled unverified.
6. **Next song**, same album, until all are kept. Then FLOWSMITH asks Ed: *Album N is complete. Start its release
   production now?* That hands over to the `album-release` skill. Song making carries on with the next album.

## Rules

- One song at a time, in album order, album 1 to 5. An album waiting for its pack doesn't hold up the others: on
  2026-12-20 Ed started Album 5 ("Start Album 5 now") while Album 1 waits for its pack. FLOWSMITH's "now" marker goes
  to the first album with a song ready to make (`nextAlbumNo`). Never batch-generate an album without Ed's per-song OK.
- A made song is never regenerated unless Ed disposed it (`doNotRegenerate`). Example: Album 1 track 2 "Lanterns on the
  Treeline": Ed kept both takes (4:02, 3:31) on 2026-12-19; it waits to be filed on the Desktop, not to be made again.
- When Ed decides keep or dispose in chat, record it in `christmas-albums.json` (`known[].decided`: by, date, take
  numbers; see `data/SCHEMA.md`) so FLOWSMITH carries it onto the takes. It is only "filed" once Review & file has
  written and played the files on his Desktop.
- Never silently drop or replace a track. Conflicts with Ed's original packs go in the reconcile notes as questions.
- Prompts: original only; no artist, band or song names; no negative prompts; lyrics in their own block. The validator
  enforces this for every prompt in `christmas-albums.json`.
- No publishing, no purchases or credits, no permissions approved on Ed's behalf. Flow credits are spent only by Ed's
  Generate click. Stop at every gate (the `gates` list) and name it for Ed.
- Never name the extension "Flow" anything; no Google logos.

## Report format (per album lane)

```
Album N, <title> (<genre>): <made>/<total> made · <kept> kept · <filed> filed (verified|unverified)
Next: NN <song> (<what Ed does next>)
Blocked: <gate or missing prompt, if any>
```

End with the questions only Ed can answer (from `reconcile` and `gates`) and say plainly what was not generated,
saved or verified in this session.

## Skill gained (engineering loop)

Each run: seed (the prompt), version (sealed in the tracker), inspect together (Ed's listening notes), refine (Refiner),
then name the skill in Prompter → Skills; it waits in quarantine until Ed approves it.
