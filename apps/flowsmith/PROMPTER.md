# The FLOWSMITH Prompter: roles, skills and the engineering loop

The Prompter (FLOWSMITH 1.9, Christmas lane, Review & file and release production in 1.12, `#prompter`) turns Ed's raw intake into Flow-Music-ready packs at speed.
Build prompt: `../../prompts/claude/flowsmith-prompter.md`. How Ed runs a session: `README.md` →
*The Prompter: a session at speed*. Agent spec cards: `CLAUDE.md` → *Prompter*.

## The pipeline

```
intake (typed or dictated)
  → Intake reader      comprehend(): album, words/instrumental, images, feeling, energy, sacred/secular,
                       instruments, BPM, key, title, fragments; one question at most (clarify)
  → one-line intent    intentParts(): every part tappable; correct() applies a one-tap fix
  → Pack writer        makeSpec() → renderPack(): prompt in Google's order + lyrics (writeLyrics)
                       [Polish with Claude: the "packer" agent, then enforcePack() puts the rules back]
  → critic             packChecks(): Google's rubric + sound-first, thread, album rule, Bible album, tonality
  → album slot         placeTrack() + addVersion() (SHA-256 chained) + enqueue()
  → queue              queueText() / queueAlbum() → the Resonara Conductor's job (C.buildJob)
  → listen → refine    readFeedback() → refine() → v2, with changeNote, feedback and the skill learned
                       [Refine with Claude: the "refiner" agent, same enforcePack()]
  → skills             proposeSkill() (pending) → Ed approves → an approved lesson every agent follows
  → release            releaseGate(): every track Kept + every terms item ticked; Ed publishes by hand
```

The Christmas albums (1.12) run the same tracker, one song at a time:

```
Christmas lane       applyChristmas(): five albums, in order; Album 5's pack; Ed's pasted packs (parsePack)
  → next song        laneStatus().next → albumJob(…, { only: "next" }) with confirmEach
  → Conductor        shows the prompt, waits for "Generate this one", downloads both takes, writes manifest.json
  → syncFromRun()    the song is "generated" and never sent again unless Ed disposes it
  → Review & file    scanAlbum() → measureAudio() (plays?) → Ed's Keep / Dispose (applyReview)
                     → filePlan() → writeFiled(): Desktop › Flow Music Albums, read back + replayed = verified
                     → filedManifest() / mergeManifest()
  → album complete   albumComplete() → FLOWSMITH asks Ed: "Start release production?"
  → release          itinerary() + releaseDates() + releaseKit(); RELEASE_PLAYBOOK; Ed does every upload
```

Plain-words handoff: `CHRISTMAS.md`. Release itinerary and checklist: `RELEASE.md`. Skills for Claude Code:
`.claude/skills/flow-music-generation` and `.claude/skills/album-release` (repo root).

Pure logic: `assets/js/prompter.js`. Screen: `assets/js/prompter-ui.js`. Content: `data/prompter.json`
(schema in `data/SCHEMA.md`). Seeds: `data/prompter-seeds.json`. Storage: the `prompter` document (settings,
queue, skills, release, ticks, album names) and the `prompter-tracks` list (tracks with their versions), on the
artifact's db or IndexedDB, included in Setup → backup.

## The crew (reusable roles)

| Role | Job | Runs as | Approval |
|---|---|---|---|
| Intake reader | Reads raw words into a structured intent; asks one question at most, only when the answer changes the pack | built-in, instant | none (Ed corrects with one tap) |
| Pack writer | A sound-first prompt + original lyrics with structure, or an instrumental directive with a timeline | built-in; Claude (`packer`) on Ed's click | Ed adds it to an album |
| Batch & decor producer | One intake → an album's free slots along the thread (roles, energies, key walk), or five genre decors | built-in, instant | Ed presses Add all |
| Refiner | Listening notes → the next version, with what changed and the skill gained | built-in; Claude (`refiner`) on Ed's click | Ed presses Make vN |
| Skill librarian | Holds each new skill in quarantine; approved skills become lessons for every agent | built-in | **Ed approves or rejects** |
| Christmas lane clerk | Hands out the Christmas songs one at a time in album order; never resends a made song | built-in | **Ed presses Generate this one** (credits) |
| Filing clerk | Files only kept takes on the Desktop, reads each back and plays it, writes the manifest | built-in | **Ed keeps each take and picks the folder** |
| Release clerk | Keeps the release gate shut until every track is Kept and every term ticked; asks to start release production when an album is complete; writes the itinerary and the release kit | built-in | **Ed uploads and publishes, by hand** |

Hand-off chain, the user is the router: each button maps to one role, every Claude call is traced like the rest
of FLOWSMITH (daily cap, loop guard, status light). Nothing posts, spends, uploads or signs up.

## Rules every pack follows

1. **Sound-first** (Ed's directive: *hear just the sounds being played, not just the playing of the sounds*). Every
   prompt has a sentence that starts "Sound-first, hear the sounds themselves:" naming how the instruments
   physically sound (breath, bow hair and rosin, reed buzz, hammer felt, fingertips on strings, wood and body
   resonance, the room), close-miked and pristine. Claude may improve it; if it drops it, it is put back.
2. **Continuity.** Every prompt says what it continues: "It continues “<previous song>”: now <the next step of
   the thread>" (8 steps, from *the bird carries the seed* to *the birds sing in the light and carry new seed*).
   The first song says "It begins the Seed of Potentiality thread". Only this project's tracks count.
3. **The five albums.** Four carry original lyrics with `[Verse 1] [Pre-Chorus] [Chorus] [Verse 2] [Pre-Chorus]
   [Chorus] [Bridge] [Final Chorus] [Outro]`; Pristine Solo Instruments is the only instrumental album (one
   instrument alone, "Instrumental:" stated plainly, a `[mm:ss]` timeline, no lyrics). One lyrical album (Rock &
   Indie Pop by default) is uproaring, cheerful and Bible-rooted, in original words.
4. **Original and clean.** No artist, band or song names; no negative words (Flow has no negative prompts); lyrics
   from the Prompter's own banks or Claude's own words; scripture paraphrased, a few public-domain words at most.
5. **Word tonality.** Short lines, open vowels on held notes, sonorant endings (l, m, n, ng, r), checked by
   `tonality()` (55%+ open endings, 11 words a line at most).
6. **Copy-ready.** Prompt and lyrics are separate blocks (60-210 words of prompt); the queue puts lyrics after
   the prompt in the same box, the way Flow reads them.

## The engineering loop: seed → version → inspect → refine → name the skill

- **Seed**: a slot with words and no prompt (status Seed). *Write the pack* makes v1.
- **Version**: every pack is a sealed version (`sealVersion`, SHA-256 chained to the one before); *Check history*
  proves the chain. Pasting Ed's original makes a version too, kept word for word.
- **Inspect together**: the checks list, *Compare with vN-1* (word diff), *Open in Studio* for the Deep dive.
- **Refine**: quick notes (13 moves in `prompter.json` → `refine`: more wild, more pristine, lift the chorus,
  slower, faster, more breath, bigger, darker, brighter, fewer words, no words, add words, shorter intro), any
  instrument name to add it, or free words (kept as a note). New lyric lines go to Claude.
- **Name the skill**: each move carries the skill it teaches; the version stores it, the Skills tab lets Ed
  rename it and approve it into the ledger.

## Skills the Prompter already knows (from the refine moves)

- Wildness lives in the playing technique (ricochet bowing, overblown notes, fierce strums), not only in volume.
- Pristine comes from fewer parts, closer microphones and longer tails.
- A chorus lifts when the arrangement widens and the final chorus rises a whole step.
- Drop or raise the tempo about 12% to change the feel without losing the groove.
- Audible inhales and a close microphone make a voice or wind instrument intimate.
- Uproar comes from more voices (gang vocals, choir), open drums and a higher final chorus.
- The relative minor darkens a song while keeping its notes; the relative major brightens it.
- Fewer lyric lines give the singer room to hold open vowels.
- An instrumental says "instrumental" plainly and gives the melody to one named instrument.
- A lyrical version needs the structure tags so Flow sings the sections in order.
- A cold open puts the hook in the first ten seconds.

## Adding to it

- New images or lyrics: add to `images` in `data/prompter.json` (3+ verse couplets, 2+ four-line hooks, 2+ bridge
  couplets, 4 instrumental titles), then `node tests/validate-data.mjs` and `npm test`.
- New refine move: add to `refine` with its words, effect fields, `note` and `skill`.
- New eval case: when a real session shows a miss, add the intake and what it should have understood to
  `tests/evals/prompter-cases.json`; `npm test` runs them all.
- Ed's original prompts: paste them in the app (Albums → song → *Paste my original*), or add `prompt` and `lyrics`
  to the seed in `data/prompter-seeds.json` so a fresh install starts with them.
