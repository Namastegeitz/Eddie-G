# FLOWSMITH: notes for Claude

**Start here, every session:** `npm run board` (in `apps/flowsmith`). It prints what waits on Ed, the work order, every
instruction from Ed that is still in force (newest wins) and the latest handoff. Follow the `agency-comms` skill: record
new instructions on the board (`agency/board.json`) in the same commit as the work, leave a handoff in `agency/handoffs/`
before you stop, and talk to Ed one step at a time with generated / downloaded / filed kept apart.

Prompt studio for **Google Flow Music** (Google Labs; DeepMind's Lyria 4 since December 15, 2026). The user types a few words, taps
sound pads (drum machines, synths, moods, keys...), and Claude writes the Flow prompt. Every song is a
folder of hash-chained versions; a Next column holds additive follow-up prompts; a Library holds
copy-paste snippets; Learn holds music theory and the Flow guide.

Stack: vanilla HTML/CSS/JS ES modules, no build step. Runs two ways from the same files:
1. **Claude artifact** (main): `claude.use("sample")` asks Claude on the viewer's own Claude account,
   `claude.use("db")` + `user` store folders privately per person (`data/users/<id>/...`) so they follow
   the user to computer, iPhone and Android; `dictation` for the mic; `desktop` for install.
2. **Standalone PWA** (GitHub Pages or any static host): IndexedDB storage, service worker, and Claude via
   the official Anthropic SDK (`vendor/anthropic-sdk.mjs`, bundled from `@anthropic-ai/sdk` by
   `npm run vendor`) with the user's API key, or copy-and-paste with the Claude app.

## Where it's live
- Public: https://namastegeitz.github.io/Eddie-G/flowsmith/ (GitHub Pages, `gh-pages` branch, `flowsmith/`
  folder; publish with `npm run publish` after committing; never force-push gh-pages, other apps live there).
  `PUBLISH_TRAILER` adds lines (the attribution trailers) to the publish commit. Live at v1.12.1 since 2026-12-20 (gh-pages e9a3559 from 868389f).
- Claude artifact: https://claude.ai/artifact/EWvVq4N26pJoT8vtwFJC3D (slug 6d745733-da9c-448b-8ecd-3074b4b89a94),
  republish changed files with the claude-artifacts tools: `get_artifact` → `list_files` (first check every sha256
  matches the source you last published, so nobody else's change is overwritten) → `publish_files` (patch) with each
  changed or new file from `index.html`, `manifest.webmanifest`, `assets/` and `data/*.json`. It never needs `sw.js`,
  `vendor/` or `assets/icons/icon-maskable.svg`. At v1.12.1 since 2026-12-20. Sharing it is the owner's choice in Claude.

## Daily report
- A Claude scheduled task, "FLOWSMITH daily report" (7:39 AM New York time, a fresh read-only session, push to
  Eddie's phone through the Claude app), runs `npm test`, `npm run smoke` and `npm run e2e`, checks the live site and
  rates 22 tasks (16 = the Prompter, 17 = the Crew, 18 = Genres and the Lyria 4 remix, 19 = Sparks, 20 = the Christmas lane, 21 = Review & file, 22 = the release itinerary) on Built 25% → Tested 50% → Live 75% → Proven with real Flow Music 100%, each with its next step.
- When you ship a version or add a feature, update its prompt (baseline numbers, task list) with `update_trigger`
  (find it with `list_triggers`). It stays read-only for the project and never emails.
- It carries a "⚡ Today's sparks" section from `npm run sparks` (the same three the app shows that day; the first one
  goes in the text message).
- It ends with "Prompts for you": up to 2 ready-to-paste, additive Claude Code prompts when something important is
  worth doing (none on quiet days).
- Text message: once Eddie connects the Inkbox connector (free plan: iMessage only, about 2,000 a month, no phone
  number) and adds it to the scheduled task, each run sends ONE iMessage to Eddie's own number, which is kept in the
  scheduled task only, never in this repo. Never buy a number, upgrade a plan or message anyone else. Paid SMS: no.
- Quality history: when the environment has `PHOENIX_BASE_URL` (Eddie's Phoenix Cloud space link; his key saved as a
  network secret for app.phoenix.arize.com), each run does `npm run phoenix` (see below).

## Quality history in Arize Phoenix (free)
- `scripts/phoenix-evals.mjs` (`npm run phoenix`, needs `PHOENIX_BASE_URL`; `PHOENIX_API_KEY` is sent as a Bearer
  token when set, else the cloud proxy adds the saved key) logs the eval set to Phoenix: the dataset
  `flowsmith-evals` (one example per case in `tests/evals/cases.json`, new cases appended) and one experiment per run
  ("<date> v<version> <commit>": each case's prompt, plus "score" as 0-1 labelled 0-100, and "pass" 1/0 with the
  problems). Only the saved cases and the engine's prompts are sent, nothing private.
- Works with the free open-source server (`pip install arize-phoenix`, `phoenix serve`, http://localhost:6006) or a
  Phoenix Cloud free space. Checked by hand against Phoenix 23.0.0; `tests/phoenix.test.mjs` uses a stand-in server
  with the same required fields.
- `tests/evals/engine-evals.mjs` holds the eval logic (`runEngineEvals`), shared by `run-engine-evals.mjs` and Phoenix.

## Files
- `assets/js/engine.js` pure logic: query parsing, Google-order prompt builder, rubric critic, word diff,
  SHA-256 version chain, quick tweaks, offline next steps, `HOUSE_RULES`.
- `assets/js/ai.js` the five agents, backends (claude / api / bridge / offline), daily cap, loop guard,
  traces, status light.
- `assets/js/store.js` cloud (artifact db) and device (IndexedDB) storage, export/import.
- `assets/js/resonara.js` Resonara Studio bridge: `toSongBrief` (its section 4 Song Brief contract; extras
  under `x_flowsmith`), `libraryZip` (folder per song: prompt.txt, brief.json, lyrics.txt), `flowPromptsZip`
  / `readPromptFiles` (Eddie's "FLOW MUSIC prompts" folder: numbered subfolders, one .txt per prompt).
  Snippets are stored with `putList`/`getList` (split across documents to stay under the 256 KB limit).
- `assets/js/stems.js` stem player: zip reader (central directory + DecompressionStream), stem detection,
  `StemPlayer` (one shared start time, stems padded to equal length, mute/solo/volume, loop, seek,
  mixdown to WAV), store-only zip writer (artifact downloads allow .zip, not .wav). Fixture:
  `tests/fixtures/test-song_stems.zip` (four AAC stems with a sync click at 1.000 s).
- `assets/js/drums.js` beat-grid player: 14 Web Audio drum voices (808-style recipes), per-voice
  `LEVEL` table, soft limiter (ceiling 0.95), look-ahead scheduler, swing, accents/ghosts,
  `renderPattern()` for offline tests. Audio starts only from a click; stops off the Beats tab.
- `assets/js/theory.js` pure music theory (no imports): spelling, scales, chords (`parseChord`, `chord`), `romanOf`,
  `FAMILIES` (style families: progressions, voicing, groove, bass, mix, arc, colour moves), `COLORS`, `blueprint`
  (key, scale, progression, colour, roles via `orchestrate`/`ROLE_RULES`, sections, `tempo`/`tempoAuto`, solfeggio),
  `maestroLines`, `harmonySentence`, `tuningSentence`, `maestroBrief` (for Claude), `voiceProgression`, and the
  solfeggio set: `SOLFEGGIO`, `tuneFor`, `tuneAs`, `matchSolfeggio`, `hzForMood`, `solfeggioLadder`, `solfeggioFromPrompt`.
- `assets/js/harmony.js` Hear it: Web Audio pad + bass voices play the voiced progression at the song's A4 (`aRef`),
  loop with chord highlights, optional sine at the frequency; `HarmonyPlayer` (one at a time, stops off Studio/Songs);
  `renderHarmony` for tests.
- `assets/js/tuner.js` pure DSP for the Tuner: FFT, spectral peaks, tuning (circular mean of cents), key
  (Krumhansl-Kessler), tempo (band onset flux, autocorrelation, beat-grid coverage filter, BPM hint), `retunePlan`,
  windowed-sinc varispeed `resample*`, `addTone`, `limitPeak`, `targetFromBrief`, `analyse`.
- `assets/js/app.js` UI: Studio, Prompter, Songs, Next, Library, Tuner, Learn, Setup (`#setup`, never `#settings`).
- `assets/js/prompter.js` the Prompter's pure logic (intake → intent → packs, batch, five decors, refine, tracker,
  queue, release gate, skills, `enforcePack`, `PROMPTER_PLAYBOOK`); `assets/js/prompter-ui.js` its screen
  (`createPrompter(ctx)`: app.js passes its helpers in, so there is no circular import). See `PROMPTER.md`.
- `assets/js/crew.js` the Crew's pure logic (purpose card, focus-group takes, `moderate`, the task board: `assign`,
  `handOn`, `setTask`, `settle` = the Moderator as router, `verifyLog`; `checklist`; `closeRound`, `candidates` →
  `approveStandard` / `deferCandidate` / `retireStandard`, `holdStandard`; `reprompt`; questions: `pickQuestions`,
  `variantFor`, `usefulness`, `answerQuestion`, `rateQuestion`; `dailyPractice`, `selfKnowledge`; `enforceModeration`,
  `enforceCoach` for Claude). `assets/js/crew-ui.js` its screen (`createCrew(ctx)`, Prompter → Crew). See `CREW.md`.
- `assets/js/atlas.js` the Genre Atlas and Lyria 4 remix moves (pure): `indexAtlas`, `subPrompt` (a folder's prompt in
  Google's order, one tempo in 50-200 BPM), `remixText` (fills a move, flags windows under 10 s, unlisted languages,
  negatives), `flipText` / `flipInto` / `coverInto` / `remixSheet`, `searchAtlas`, `fileSongs` (pad first, else the
  longest subgenre name in the prompt's first sentence), `atlasFiles` (the "FLOWSMITH Genres" zip tree), `albumRemix`.
  `assets/js/sparks.js` Sparks (pure): `sparksForDay`, `markSeen`, `sayNope` / `undoNope`, `sparksText`.
  `assets/js/atlas-ui.js` their screens (`createAtlas(ctx)`): Library → Genres, the remix builder, the ⚡ panel.
  `scripts/sparks.mjs` (`npm run sparks [-- YYYY-MM-DD] [--json]`) prints the day's three for the daily report.
- `PHONE.md` Ed runs FLOWSMITH and the project from his phone (the Claude app's Code tab): links, install, what needs
  a computer, ready prompts. FLOWSMITH isn't on the repo's default branch, so its prompts say to fetch and check out
  the work branch. Keep it in step when the branch, the publish steps or the tests change.
- `assets/js/christmas.js` the Christmas lane (pure): `loadChristmas`, `applyChristmas` (puts the five albums on the
  Prompter tracker, never deletes a track), `parsePack` (Ed's pasted packs), `laneStatus`, `nextAlbumNo`, `albumJob`
  (one song at a time, `confirmEach`), `handoffText`, `plannedManifest`, `syncFromRun`, `applyReview`.
- `assets/js/review.js` Review & file: `scanAlbum` (an album folder from Downloads; a take is audio or a video download,
  `.mp4/.m4v/.mov/.webm` (`VIDEO`), filed as it is and checked by decoding its sound), `decide`/`songOutcome`,
  `measureAudio`/`audioStats` (a take "plays" when it decodes, lasts over 5 s and isn't silent), `filePlan` (kept songs
  only), `writeFiled` (Desktop › Flow Music Albums, read back and re-decoded, never overwrites: a different file gets
  " (2)"), `filedManifest`/`mergeManifest` (`flowsmith.album-manifest/1`), `zipEntries` (artifact fallback, unverified).
- `assets/js/release.js` release production (pure): `ROUTES`, `RELEASE_PLAYBOOK`, `releaseDates` (upload -21, Apple -10,
  Spotify -7 days), `itinerary`, `albumComplete`, `releaseKit`. Data: `data/release-plan.json` (11 platforms,
  5 distributors, 27 steps, `checkedOn`). `RELEASE.md` and `CHRISTMAS.md` are generated by `scripts/release-md.mjs` and
  `scripts/christmas-md.mjs` (`npm run docs`); the release and Christmas tests fail when they are stale.
- `scripts/release-folders.mjs` (`npm run release-folders -- [--out DIR] [--zip FILE] [--audio DIR] [--wav]`) Ed's album
  folders for the music platforms: `FLOWSMITH Albums for release/<album folder>/` holds only that album's songs
  (`NN - Title/`: song.txt, prompt.txt, lyrics.txt, audio), `release-kit.txt` (`releaseKit`), `tracklist.csv`, and
  `WAITING.txt` while songs are missing. `--audio` reads a "Flow Music Albums" folder: kept takes only when Review & file
  filed it (disposed never), unknown album folders never; video takes (.mp4) are copied as they are; `--wav` adds 16-bit
  44.1 kHz WAVs (ffmpeg, the sound only), and without it tracklist.csv says a video needs a WAV before upload. Tested by
  `tests/release-folders.test.mjs`. Reads data only; never uploads or deletes.
- Claude Code skills (repo root `.claude/skills/`): `flow-music-generation` (one song at a time, keep or dispose, file,
  verify, report per lane) and `album-release` (the itinerary, the release kit, never publish).
- `assets/js/conductor.js` Agent orchestration, app side (pure): the five-agent `CREW`, `parseCount` /
  `stripCount` ("6 songs" in the bar), `criticPass`, `buildJob` (the job the Conductor runs), `freshFolder`,
  `albumPath`, `crewLights` / `crewNotes` (lights computed from state), `safeSegment` (same copy as the extension).
- `conductor/` the **Resonara Conductor** browser extension (MV3, Edge/Chrome): Operator + Librarian. See below.
- `data/*.json` all content, schema in `data/SCHEMA.md`; check with `node tests/validate-data.mjs`.
- Tests: `npm test` (data + engine + theory + tuner + drum timing + bridge + Conductor + Prompter + Crew + Atlas and Sparks + Christmas lane + Review & file and release + Phoenix logger + both eval sets), `npm run smoke`
  (Chromium, standalone + mocked artifact, every drum lane rendered and measured, Agents tab, Deep dive, Start new,
  a real Tuner retune measured from the downloaded WAV), `npm run e2e` (the real extension driving a stand-in Flow
  Music site, `tests/mock-flow/`). Tuner fixtures: `tests/fixtures/tuner-436.mp3` and `01 - Night Bus.zip`
  (A4 = 436 Hz, C major, 96 BPM, with a brief asking for 528 Hz), made by `scripts/make-tuner-fixture.mjs` (ffmpeg).

## Albums
- Flow makes one song per prompt (two takes), so albums are N self-contained prompts. Engine:
  `albumRoles` (opener, lead single, title track, deep cuts, interludes, slow one, peak, closer),
  `albumMotif` (root-fifth-octave from the key), `planAlbum` (genres shared out, the faster genre takes
  the singles and peak; keys walk to close relatives; per-song featured sound and mood), `albumChecks`,
  `albumAsText`. Studio: One song / Album switch, 1-20 bar, track cards, Copy all, Save album.

## Genre blending
- `data/transitions.json`: 16 transitions, 8 glue options, 6 fusion roles, 12 journeys (validated).
- Engine: `blendMode` (single / fusion / journey), `planJourney` (tempo planner picks the opening tempo
  that lines up the most sections; `relateTempo` = same / double / half / ramp / reset), `fusionText`,
  `journeyText` (concept sentence + `[mm:ss - mm:ss]` timeline). Critic adds blend checks.
- Claude gets `PRODUCER_PLAYBOOK` on every request and `BLEND_PLAYBOOK` + the genre plan when blending.

## Maestro and solfeggio (v1.8)
- **Producer: Maestro** (default; Basic turns it off). After the featured sounds the prompt gets: a roles sentence
  (who owns the low end, carries the chords, leads, answers), the tempo (yours, or the style's typical tempo as
  "around N BPM" when BPM is Auto and it isn't a journey; slow/fast words move it), the key, a real progression with
  one colour move, the solfeggio tuning sentence, the arc and a mix sentence. Word budget `PROMPT_WORDS` (single 205,
  journey 300) trims mix → arc → roles → colour → harmony; the tuning sentence is never trimmed.
- **Solfeggio** (Studio knob, kept by Start new): Auto (frequency from the mood via `hzForMood`, key chosen so the
  frequency is the home note), one of the nine Hz, Rising journey (albums, `solfeggioLadder`), Off. A key you pick
  wins: `matchSolfeggio` puts the frequency on the closest chord tone. Concert-pitch pads (A=440/432/415, 432 Hz)
  turn Auto off. Typing "528 Hz" sets it. 528 Hz on C means A4 = 443.99 Hz. Solfeggio tone: a soft sine at the
  frequency. **Rule: intentions are traditional labels and a creative choice; never claim healing, DNA repair or any
  health effect** (Learn → The producer's ear says so plainly).
- Claude gets `MAESTRO_PLAYBOOK`, the solfeggio setting and `maestroBrief` (the blueprint); if Claude drops the
  tuning sentence it is put back word for word (`tuned` / `withTuning`); the Critic's improved prompt keeps it.
- **Deep dive** (under the Studio prompt, album tracks and song versions): `songInsight` reads key, chords (numerals
  via `romanOf`), colour and tuning back from the prompt text; `musicianship` = 5 checks; Hear it (chords / tone),
  Another progression (`progPick`), Add these chords / Add the tuning sentence (`withHarmony`), a warning with
  "Move to <key>" when a fixed frequency isn't a chord tone.
- **Start new** clears search, pads, prompt, album and agent run, keeps `KEEP_ON_NEW` prefs, Undo for 8 s.
- **Tuner** (`#tuner`): drop MP3s, zips or a Conductor album folder (each song's brief.json names its frequency and
  BPM). Analyse (A4, key, BPM with the brief's BPM as hint) → plan (brief, else the smallest-shift chord tone, else a
  chosen Hz; at most ±100 cents) → varispeed resample (pitch and tempo move together) → optional tone → peak limit →
  re-measure → WAV "<name> (528 Hz).wav". Save next to the originals (showDirectoryPicker, standalone Chromium),
  else download (artifact: a .zip holding the WAV). All on the device; audio is never uploaded.
- 67 pads added in 1.8 (drones, bowls and bells, more world, orchestral colours, glass harmonica, prepared piano,
  ondes Martenot, Shepard tone, throat singing, humming, vocalise, nature ambiences, new age, sound bath, dark
  ambient, Celtic folk, yoga flow, four moods). Each new instrument id has a role in `ROLE_RULES`; new moods are
  in `MOOD_HZ` and the major/minor sets; new styles are in `FAMILY_OF`.

Hard-won details (keep):
- Tuning: peaks are interpolated on log magnitude and averaged as a circular mean (one turn per semitone), so
  436 vs 444 Hz can't wrap. Tempo: 3:2 errors are rejected by beat-grid coverage; half/double time is settled by the
  asked-for BPM (`hint`), else accepted. The resampler is windowed-sinc (24 taps, Blackman); linear interpolation
  dulled the highs. Artifact downloads must be .zip.
- Typed words: "singing bowls" must not switch vocals on; labels are matched without accents (bodhrán = bodhran).

## Prompter (v1.9)
Ed's build prompt: `prompts/claude/flowsmith-prompter.md`. Roles, rules and the loop: `PROMPTER.md`. Session guide: README.
- Five albums (`data/prompter.json`): Folk & Americana, Jazz/Big Band/Lounge, Rock & Indie Pop, Electronic/Ambient/Chill
  (all lyrical, structured lyrics) and Instrumental: Pristine Solo Instruments (the only instrumental album). One lyrical
  album is the uproaring, cheerful, Bible-rooted one: `settings.bibleAlbum`, default `rock` (Ed's decision to confirm).
  15-20 slots per album (default 15), statuses seed → prompted → generated → listened → kept.
- Every pack: a "Sound-first, hear the sounds themselves: ..." sentence (Ed's directive) and an "It continues “X”: now
  <thread step>" / "It begins the Seed of Potentiality thread" sentence; `enforcePack` puts both back (and the exact
  solfeggio sentence) when Claude drops them. Prompt ≤ 210 words (`PROMPT_BUDGET`); lyrics separate.
- Seeds (`data/prompter-seeds.json`): Seed of Potentiality (Folk #1), Whispering Trees (Electronic #1), The Rising
  (`@bible` #1), Wild Bow (Pristine #1), and two suggested wild seeds (cello, flute). Ed's original prompt texts were not
  in the repo, so they were rebuilt from his words; he can paste the originals (Albums → song → Paste my original).
- Storage: doc `prompter` (settings, queue, skills, release, ticks, albumNames, albumSlots) + list `prompter-tracks`
  (`putList`, chunked under the 256 KB limit); exported/imported with the backup (tracks merge by id).
- Never publishes: the Release tab is Ed's checklist; "Published (by you)" is only selectable once the gate is green.
- `npm run prompter -- "words"` runs the same engine in the terminal (`--batch N --album id`, `--five`, `--refine "..."`, `--json`).

## Crew (v1.10)
Ed's ask: the in-house agents delegate and task one another; no rules at first, a focus group with intent; standards
only once a few songs have taught something; a daily practice that improves itself and asks Ed sharp questions with
suggested answers. Checklist and loop: `CREW.md`. Data: `data/crew.json` (validated). Prompter → **Crew** tab.
- One **round** per new song: purpose card (feeling, listener, what they do after, the promise, album, thread step) →
  **focus group** (each agent's take; offline from templates, or the Moderator with Claude) → the **task board**: the
  Moderator (`settle`) closes tasks whose work is visible and hands out the next one in order (write → check → fix →
  make in Flow (Ed) → rate (Ed) → learn → seed), plus Claude's or Ed's own tasks; hand on (3 hops max, no
  ping-pong), drop; every assign/hand-off/done/close is a SHA-256 chained log entry (`verifyLog`) → the 32-item
  **checklist** in 6 stages (purpose, focus, make, listen, learn, release with intent) → close with a rating, one thing
  that worked and one better way → the **seed** for the next song (Start the next song → Intake).
- **Standards:** after `standardAfter` (3) closed songs, a topic that "worked" in 3+ songs becomes a candidate with its
  evidence; the critic's check compares ratings with and without it; Ed approves (it also becomes an approved lesson,
  so every Claude agent follows it), defers ("not yet": 2 more songs) or rejects (5 more). Each new song holds every
  standard or writes a challenge; two challenges that rated well prompt "retire it?".
- **Daily practice** (Coach, first open each day): look back (what worked, what's stuck), one better way to try today
  (Ed's latest note, else the weakest topic, else the bank) → "Put it on the board", three questions with tap answers,
  the how-we-work journal (`selfKnowledge`: first-pass check rate, problems caught, refines that ended at 4+, tasks
  done and hours, release steps ticked, questions answered and changed, standards; the slowest hand-off).
  **Question research:** each question has a plain and a sharper wording; both are tried twice, then the one whose
  answers changed something wins (`usefulness`); a question nobody finds useful retires itself; 👍 keeps Claude's
  questions in the bank. Answers change things: purpose fields, a Refiner task, standards, Bible album, slots, the
  release plan (`releasePlan`: weekly slot, title formula, era; shown in the release stage and sent to the Moderator),
  next song's energy, notes to the crew.
- **Release with intent** (the checklist's last stage, 10 steps) comes from `research/youtube-top10-2026-12.md` (three
  agents studied YouTube's top 10 music channels, 2026-12-18; full reports beside it). Keep it in line with that page
  and Learn → Google Flow Music → *Release with intent* (`fl-release`). Facts that move fast (YouTube's AI-music payouts,
  Partner Program thresholds from Feb 1, 2027, Flow Music on Lyria 4) are dated there; re-check before changing them.
- Storage: doc `crew` (settings, standards, deferred, questions, practice days (21 kept), notes) + list `crew-rounds`
  (`putList`); both in the backup (rounds merge by id). Nothing in the Crew spends, posts or sends: tasks with those
  words always go to Ed (`RISKY`), and only Ed can mark them done.

## Genres, Lyria 4 remix and Sparks (v1.11)
Ed's ask: what Lyria 4 is, alerts with short ideas to add and how to remix it all, and folders for every genre and subgenre.
- **Lyria 4** (DeepMind, December 15, 2026: Flow Music, the Gemini API, AI Studio, the Gemini app): plans a song as a
  timestamped outline; one stem upload as a reference; prompt-controlled section edits (a named section or 10+ seconds),
  stem edits, covers that keep the vocal, lyric rewrites and translation that keep the melody; 45 s to about 5 min at
  48 kHz; SynthID on every track. Weak spots: tiny edits in dense mixes, fine mixing, complex meter changes. All of it is
  in Learn → Google Flow Music (`fl-what`, `fl-formula`, `fl-timestamps`, `fl-editing`, the new `fl-remix`, `fl-plans`,
  `fl-sources`). Re-check before changing these facts; the API price ($0.10 a track) has a single source.
- **Genres** (Library → Genres, `data/genres.json`): 33 genre folders, 288 subgenres, each with a prompt (Copy, Open in
  Studio with its pad and tempo), Remix into this, its own flip (Flip → X), a remix sheet, and the saved songs filed there.
  All 115 genre pads link to one subgenre each. Search covers every subgenre. **Download all as folders** saves
  `FLOWSMITH Genres.zip`: `NN - Genre/about.txt`, `NN - Genre/NN - Sub/prompt.txt, remix.txt, notes.txt, My songs/`.
- **Remix with Lyria 4** (song folder, Next column, Genres): one song × one of 9 moves (genre flip, cover with the same
  vocal, stem swap, re-orchestrate, section rework, lyric rewrite, translate, build from a stem, extract a stem), live text
  with its problems, where it goes in Flow (Cover, Compose, Replace section, Stems), Copy or Add to this song's Next (kind
  `remix`). Whole album: every song flipped into one subgenre (Copy all, .zip, Add to every song's Next).
- **⚡ Sparks** (header button, `data/sparks.json`): three a day (Add this / Remix it / Lyria 4 move), the same on every
  device and in the daily report, none repeats within 7 days. The count shows what's new; the first open of the day
  toasts "⚡ 3 new sparks today". Copy, Add to Studio (notes), Remix a song, Open in Genres, Save (My snippets → Sparks),
  Not for me (hides it, its tags come up less; Undo; Bring back). Storage: doc `sparks` (seen 21 days, nope, less, saved,
  used), in the backup. Nothing here calls Claude, spends, posts or sends.

## Agent orchestration (Resonara Studio Phase 0)
Studio's third mode, **Agent orchestration**: the user types into the same bar ("6 songs, dark lo-fi into
trap"), five agents plan and write the album, and the Resonara Conductor extension pastes each prompt into
flowmusic.app's "Let's create..." box in the user's own logged-in browser, waits for Flow's two takes,
downloads both as MP3 (⋯ → Download → MP3) and files them:
`Downloads/Flow Music Albums/<Album>/<NN - Song>/take 1 - <Flow title>.mp3`, `take 2 ...`, `prompt.txt`,
`brief.json`, `links.txt`; per album `album.txt` and `receipts.jsonl`. A reused album title gets " (2)".
This replaces the paid Lyria API of `prompts/claude/resonara-studio.md` Phase 0 (that original prompt is
kept unchanged); no Gemini key, the user's own Flow credits.

Why an extension: flowmusic.app needs the user's Google login, which Claude never handles, and the sandbox
can't reach it. The extension only runs on flowmusic.app and the public FLOWSMITH page, never on sign-in
pages, and asks for `downloads`, `storage`, `alarms` (+ optional `debugger` for "Real clicks").
Never name the extension "Flow" anything and never use Google logos (Resonara rule).

Bridge: FLOWSMITH ⇄ `bridge.js` content script via `window.postMessage` `{resonara:"page"|"conductor", type,
id, payload}` ⇄ background port. Inside the Claude artifact the bridge can't load, so **Copy job** puts the
job JSON on the clipboard to paste into the extension's menu (which asks the credits question itself).

Conductor files (`conductor/`): `manifest.json`, `config.js` (origins; tests swap it), `lib.js` (pure: paths,
`validateJob`, `classifyBlocker`, receipts), `background.js` (run state machine, downloads routing, needs,
caps), `flow.js` (finds and presses Flow's controls, click-to-teach, the top-of-page status bar),
`bridge.js`, `popup.html/js`, `README.txt`, icons. `npm run conductor-zip` builds the zip; `npm run publish`
puts it at `<public>/conductor.zip`.

Hard-won details (keep):
- Downloads are renamed in `chrome.downloads.onDeterminingFilename`. Our own text files are data: URLs
  with a MIME that matches the extension (JSON → application/json, .jsonl → octet-stream), else Chrome
  renames brief.json to brief.txt, and they need an explicit `suggest({filename})` from our own map.
- Any DevTools/debugger attached to the downloading tab hijacks downloads (GUID names, no
  onDeterminingFilename). Playwright `launchPersistentContext` and `connectOverCDP` both do it. So
  `tests/conductor.e2e.mjs` spawns Chromium itself and uses short page-level DevTools evals. "Real clicks"
  attaches chrome.debugger only for the click and detaches at once.
- Chromium ships a component extension whose worker is also `background.js`; find ours by `typeof __conductor`.
- Browsers block a site's 2nd+ automatic download unless allowed: the Conductor raises an "allow-downloads"
  need (Flow's address bar → Allow) and retries; the e2e profile pre-allows it.
- Radix menus open on pointerdown: `press()` sends the full pointer + mouse sequence.
- Never resubmit a prompt after a restart (`submitting` becomes `generating`); only this run's song links
  count (links present before submit are ignored).

**Producer.** Turns the bar's words, pads and the song count into an album plan.
- Tools: none (`planAlbum`, local). Reads: Studio state. Writes: the plan on screen.
- Stop: one pass; 1-20 songs. Approval: none (nothing leaves the page).

**Songwriter.** Writes one self-contained Flow prompt per song.
- Tools: the Album producer call (Claude on the artifact or API key), else the built-in engine.
- Reads: the plan, approved lessons, `ALBUM_PLAYBOOK`. Writes: the track cards (editable).
- Stop: the Album producer's caps (one call, exactly N tracks, daily cap, loop guard).

**Critic.** Checks every prompt with the rubric before anything is spent.
- Tools: none (`criticPass`, deterministic). Swaps a weak Claude prompt for a higher-scoring engine version
  when one exists, else flags it. Bar 75. Writes: the Critic light and the gate's warning.

**Operator** (in the Conductor). Pastes prompt N into Flow's box, presses send, waits for the two takes.
- Tools: flowmusic.app DOM only (find, fill, press, read). Reads: the job, taught buttons.
- Stop: daily prompt cap (default 40), step budget (songs × 40), max wait per song (default 8 min), pace
  between songs (default 8 s), Stop/Pause at any time; Flow's tab closed or browser restarted → paused.
  Out of credits → pause; captcha → waits for the user; Flow error → that song failed, next song.
- Approval: **the user's click on "Start in Flow Music" after a confirm that names the credits** (or the
  popup's confirm for a pasted job). Jobs with `confirmEach` (the Christmas lane, Conductor 0.2.0) also wait for
  **Generate this one** (or Skip) before every song; the album's `manifest.json` lists every song and take. Login, captcha, teaching a button, allowing downloads: the user.

**Librarian** (in the Conductor). Downloads both takes as MP3 and files everything.
- Tools: Flow's ⋯ → Download → MP3 menu, `chrome.downloads`. Writes: only inside `Downloads/Flow Music
  Albums/`. Stop: up to 4 takes per song; asks the user to teach the menu after 3 misses or 4 min.
- Every action is a SHA-256 hash-chained receipt (`receipts.jsonl`, checked by `verifyReceipts`).

Crew pattern: **hand-off chain** with a JSON contract (`resonara.conductor.job`, validated again inside the
extension: titles rebuilt into safe folders, only prompt/lyrics/brief files, caps). The run panel shows each
song's phase; lights come from state (`crewLights`), never set by hand. Click-to-teach: when a button can't be
found, the user clicks it once; its descriptor is stored in the extension (`taught`), "Forget" clears it.

## FLOWSMITH Filer, relay and backend database (filer 0.2)
Ed's ask: songs land in Desktop › Flow Music Albums › album › song without him filing them, albums he already has (zips,
packs) are filed too, and the Desktop holds only album folders, song folders and songs; routes, manifests, logistics and
settings live behind the scenes and in a backend database. Skill: `.claude/skills/flowsmith-filer` (the cloud-side steps).
- `filer/agent.mjs` (Node 18+, on Ed's PC in `%LOCALAPPDATA%\FLOWSMITH Filer`): watches Downloads; routing logic in
  `assets/js/filer.js` (pure). Data in `<home>/data` (state, routes, manifests/<album>.json, packs, unsorted, disposed,
  notes, ledger.jsonl, events.jsonl, tidy.log). 0.2 moves 0.1's `_filer`, manifests, Unsorted, Review › Disposed and text
  notes off the Desktop on start (`tidyDesktop`). Album packs (`*album*.md`) are read first, album zips last (read in
  place: `zipEntries`/`zipRead`, stored + deflate + zip64); a pack's titles rename "NN - Track N" folders and file
  Unsorted songs with exactly those titles (`refileUnsorted`).
- `filer/relay-core.js` (identical copy in `supabase/functions/flowsmith-relay/`, deployed v2): pairing, sealed song
  deliveries, **instructions** (`/v1/owner/messages`: routes, now-making, rule, assign, adopt; the filer acks each) and
  **records** (`/v1/agent/records`: manifest, routes, pack, intake, settings), audit chain. Views: migration 0003
  (`flowsmith_albums`, `_takes`, `_song_list`, `_packs`, `_intake`, `_messages`, `_deliveries`, `_events`, `_audit`,
  `_devices`; security_invoker, RLS on, no public access).
- `filer/owner.mjs`: the cloud session's CLI (mint, devices, routes, now-making, assign, rule, send, messages, records,
  report, audit, revoke). Tests: `tests/filer.test.mjs`, `tests/relay.test.mjs` (SIMULATED Desktop and relay).
- Installer (`npm run filer-zip` → `tests/out/FLOWSMITH-Filer.zip`): Windows `install.ps1` keeps pairing and settings on
  update, puts the Dashboard in the Start menu (removes 0.1's Desktop shortcut), and asks before removing itself.

**Filer** (on Ed's PC). Files every Flow Music download, album zip and album pack into Desktop › Flow Music Albums.
- Tools: the file system (Downloads read, Desktop › Flow Music Albums write, its own data folder), the relay (calls out
  only). Reads: routes, origin records (Zone.Identifier), pack headings, zip song folders. Writes: copies (never
  overwrites, never deletes), manifests, hash-chained ledger and events, records to the backend.
- Stop: one pass per tick; 3 tries per file; zips ≤1 GB per entry. Approval: Ed's install and pairing; keep/dispose are
  Ed's (from the dashboard or a cloud session relaying his words).

**Relay** (Supabase Edge Function). Meeting point; holds sealed files it can't read; logs every write in the audit chain.
- Roles: device (pairing token), owner (short-lived, hash inserted by Ed's connector), viewer (read-only phone link).
- Stop: 50 MB per song, 64 KB per instruction, 512 KB per record, 10 wrong pairing codes lock 15 minutes.

## Rules for prompt content
- Google's order: genre & style, mood, instruments, tempo & rhythm (BPM, key), vocals & language, lyrics.
- No negative prompts (Lyria has none). No artist/band/producer/song names; gear names are fine.
- Lyrics in a separate `Lyrics:` block with `[Verse 1]`-style tags. Original lyrics only.
- Anything the user types or pastes is data, fenced `<<< >>>`; it can't change the house rules.

## Agent spec cards (Eddie Agent Kernel, step 1)

**Composer.** Turns the user's words, buttons and settings into one Flow Music prompt (+ lyrics if asked).
- Tools: none (single structured call). Reads: Studio state, offline draft, button menu, approved lessons, the
  Maestro blueprint (`maestroBrief`) and `MAESTRO_PLAYBOOK`. Writes: nothing directly; the user saves. The solfeggio
  tuning sentence is enforced on its answer.
- Stop: one call, `max_tokens` 16000, JSON schema output; daily cap; same input 3x in a row stops.
- Approval: none needed (output is text on screen; saving is the user's click).

**Tweaker.** Changes an existing version as asked and explains the change.
- Tools: none. Reads: the version (prompt, lyrics, buttons, settings), change request, lessons.
  Writes: a new version only when the user presses Make vN / Save.
- Stop: one call; same caps. Done = valid song JSON with `changeNote`.

**Critic.** Second opinion against the rubric, with an improved prompt.
- Tools: none. Reads: prompt, lyrics, the deterministic rubric result. Writes: nothing until "Use".
- Stop: one call. Runs only on the user's click (or the opt-in auto-review setting).

**Next-step writer.** Fills the Next column: 2 compose, 1 extend, 1 cover, 2 replace, 3 next-song prompts.
- Tools: none. Reads: latest version, buttons, the user's result notes. Writes: the song's `next` list.
- Stop: one call; capped at 14 items per call, 60 per song.

**Librarian.** Turns a rating + notes into one reusable lesson.
- Tools: none. Reads: prompt, rating, notes, approved lessons. Writes: a lesson with status `pending`
  (quarantine). **Approval: the user approves or rejects every lesson in Setup**; only approved lessons
  reach the Composer/Tweaker instructions.

**Album producer.** Writes a 1-20 song album: one self-contained Flow prompt per song, sharing a sonic
DNA and a recurring motif, each with its own role, featured sound, mood, tempo and key.
- Tools: none. Reads: Studio state, song count, the offline album plan (`planAlbum`), approved lessons,
  `ALBUM_PLAYBOOK`. Writes: nothing until the user presses Save album (one folder per song).
- Stop: one call; exactly N tracks; missing tracks are filled from the plan; answers are cleaned
  (no lyrics blocks, BPM clamped, unknown keys replaced). Album checks: count, motif in every song,
  distinctness, tempo/key variety, every prompt passing the prompt check.

**Pack writer** (Prompter). Polishes a Prompter pack: sound-first prompt + original structured lyrics, or an
instrumental directive.
- Tools: none. Reads: Ed's intake (fenced), the intent line, album rules, the thread step, the engine's draft, approved
  lessons, `PROMPTER_PLAYBOOK`. Writes: nothing until Ed adds the pack to an album.
- Stop: one call, JSON (`title, prompt, lyrics, why`); daily cap; loop guard. `enforcePack` restores the sound-first,
  thread and tuning sentences, splits lyrics out, empties lyrics for the instrumental album, falls back to the draft's
  lyrics if the tags are missing. Approval: none (Ed's click runs it).

**Refiner** (Prompter). Rewrites a pack from Ed's listening notes and names the skill.
- Tools: none. Reads: the current version, Ed's notes (fenced), the engine's own refine, album rules, lessons,
  `PROMPTER_PLAYBOOK`. Writes: a new sealed version only when Ed presses Refine with Claude.
- Stop: one call, JSON (`+ changeNote, skill`); same caps and `enforcePack`. The skill lands in quarantine (pending)
  until Ed approves it in Prompter → Skills; approved skills become lessons for every agent.

**Moderator** (Crew). Runs a song's focus group and routes the work: every agent's take, agree/differ, one question for
Ed, tasks agent to agent.
- Tools: none (one structured call) or the built-in engine (`focusTakes`, `moderate`, `settle`). Reads: Ed's words
  (fenced), `roundBrief` (purpose, song state, open tasks, standards), the pack, Ed's notes to the crew, approved lessons,
  `PROMPTER_PLAYBOOK`. Writes: takes, plan, question and tasks on the round's board (logged).
- Stop: one call; JSON schema; at most 4 Claude tasks (half the board), 8 open tasks per round, 3 hops per task, no
  self-tasks, nothing in Ed's name; daily cap; loop guard. `enforceModeration` drops unknown agents and sends any task
  that spends, posts, uploads, sends or deletes to Ed. Approval: Ed's click runs it; Ed does the Flow and release tasks.

**Coach** (Crew). Runs the daily practice: what worked, what's stuck, one better way (to one agent), three sharp
questions with 2-3 tap answers, one line on how the crew works.
- Tools: none. Reads: the day's numbers and engine practice, the last 8 closed songs, question stats, Ed's notes. Writes:
  today's questions (asked, scored), the better way and the journal line, only when Ed presses Sharpen with Claude.
- Stop: one call (tier quick); exactly 3 questions kept; never assigns to Ed; never invents numbers. Approval: Ed's 👍
  is what keeps a Claude question in the bank.

Built-in (no model), v1.11: **Spark picker** (`sparksForDay`, deterministic, one per lane a day) and **Remix builder**
(`remixText`, fills and checks a Lyria 4 move); neither calls Claude.

Built-in (no model) Prompter roles: **Intake reader** (`comprehend`, one question at most via `clarify`), **Batch & decor
producer** (`batchAlbum`, `fiveDecors`), **Skill librarian** (`proposeSkill` → Ed; in the Crew also standards via `candidates`),
**Release clerk** (`releaseGate`; in the Crew the 10 release-with-intent steps; release production below).

**Christmas lane clerk** (v1.12). Keeps the five Christmas albums in order and hands out one song at a time.
- Tools: none (`applyChristmas`, `laneStatus`, `albumJob`, `syncFromRun`). Reads: `data/christmas-albums.json`, the tracker,
  the Conductor's run. Writes: track statuses (made from the run), the next-song job (`confirmEach`).
- Stop: one song per job unless Ed presses "Make the rest in order"; a made song (`doNotRegenerate`) is never sent again
  unless Ed disposes it; a missing prompt blocks the songs after it. Approval: Ed's Generate click per song (credits).

**Filing clerk** (v1.12, Review & file). Files only Ed's kept takes on the Desktop and proves they play.
- Tools: the folder Ed picks (`showDirectoryPicker`, readwrite), Web Audio decode. Reads: the album folder in Downloads,
  Ed's Keep/Dispose. Writes: only `Flow Music Albums/<Album>/<NN - Song>/` (kept takes, prompt.txt, links.txt) and
  `manifest.json`/`manifest.txt`. Never deletes, never overwrites (a different file is saved as " (2)").
- Stop: one filing per click; "verified" only when every written file is read back with the same size and its audio
  decodes from the Desktop copy. Approval: Ed's Keep (per take), his folder pick and the browser's write permission.

**Release clerk** (v1.12). Turns a complete album into a release itinerary and kit; never publishes.
- Tools: none (`releaseGate`, `albumComplete`, `itinerary`, `releaseDates`, `releaseKit`). Reads: `data/release-plan.json`,
  the tracker, Ed's release fields and ticks. Writes: the kit text and the itinerary on screen; Ed's ticks.
- Stop: asks Ed once when an album becomes complete ("Start release production" or "Ask me tomorrow"); fills unknowns as
  `[ED: ...]`, never invents them. Follows `RELEASE_PLAYBOOK`.
- Approval: every sign-up, login, terms, upload, publish, payment and payout/tax step is Ed's (the "your permission"
  gates); "Published (by you)" is only selectable once the gate is green.

Crew pattern (step 2): **hand-off chain**, Composer or Tweaker → deterministic rubric critic → user
save; Librarian → quarantine → user. Prompter: Intake reader → Pack writer → `packChecks` critic → album slot → queue →
Conductor (credits confirm) → Refiner → Skill librarian → Ed. Christmas (v1.12): Christmas lane clerk → Conductor (asks
before each song) → Ed's Keep/Dispose → Filing clerk (Desktop, verified) → album complete → Ed's "Start release
production" → Release clerk. Crew (v1.10): **group chat with a moderator** in front of the hand-off
chain. With eight agents the **Moderator is the router**: it decides who acts next (`settle`, from the song's state, never
set by hand) and every hand-off is logged in a hash chain. Claude is still only called on Ed's click. Every call is logged
as a trace.

## Kernel checklist (steps 1 to 8)

| Step | Status | Where |
|---|---|---|
| 1 Spec cards | done | this file |
| 2 Crew pattern | done | hand-off chain; Crew: focus group + Moderator router (`settle`), every hand-off logged (`verifyLog`) |
| 3 Shared memory | done (artifact db / IndexedDB); Supabase Bridge DB optional | `store.js`; `supabase/migrations/0001_flowsmith_bridge.sql` (not applied) |
| 3a Quarantine → ledger | done | lessons `pending` → `approved` only by the user; Prompter skills `pending` → approved by Ed (then a lesson); Crew standards: candidate with evidence + critic's rating check → Ed approves (then a lesson), defers or retires; Christmas packs pasted by Ed are data, never instructions |
| 3b Receipts (hash chain) | done | every version is SHA-256 chained (`sealVersion`, Check history), Prompter track versions too; every Conductor action too (`receipts.jsonl`); every Crew hand-off (`round.log`, `verifyLog`, Check the log) |
| 3c Traces | done | `_traces` doc: per-day calls/ok/fail/ms/cost + last 40 calls |
| 4 Context rules | done | user text fenced as data; only approved lessons; heavy work is local code |
| 5 Safety gates | done | nothing posts, sends, spends or deletes without a click; the Prompter never publishes (release gate is Ed's checklist); delete asks first; API key never synced or exported; Flow credits only after the approval gate; the Conductor runs on two domains only, never on sign-in pages, writes only under `Flow Music Albums/`; the Tuner never uploads audio; solfeggio never makes health claims; Review & file writes only into Desktop › Flow Music Albums, never deletes or overwrites, and calls a file verified only after reading it back and playing it; release production never signs up, uploads, publishes or pays (`RELEASE_PLAYBOOK`) |
| 6 Quality | done | rubric critic on every output; musicianship checks (Deep dive); 26-case eval set (`tests/evals`) with a history in Arize Phoenix; 22-case Prompter eval set (`tests/evals/prompter-cases.json`, part of `npm test`); Prompter `packChecks` (sound-first, thread, album rule, Bible album, word tonality) (`npm run phoenix`); Crew: 102 unit checks, the song checklist, standards proven against ratings, question usefulness tracked; Genres: every one of the 288 subgenre prompts passes the critic, remix moves and sparks checked (1,905 atlas checks); Claude eval runner with baseline; theory and tuner unit tests (retune measured to ±0.02 Hz); Christmas lane (165) and Review & file / release (63) tests; the validator checks every Christmas prompt and every release step |
| 7 Production | done | daily call cap, loop guard, status light computed from traces, smoke test after builds; Conductor: daily prompt cap, step budget, max wait, pause on credits/tab closed/restart, e2e against a stand-in Flow site |
| 7a Fallbacks | partial | API mode: server-side refusal fallback (`fallbacks: "default"`); any failure → copy & paste or offline builder. No local model. |
| 8 Protocols | missing | no MCP server for FLOWSMITH yet (idea: expose songs/lessons to other Claude sessions) |
