# FLOWSMITH

A prompt studio for **Google Flow Music**. Type a few words, tap pads (TR-808, TR-505, Rhodes,
Juno pad, moods, keys, grooves...), and Claude writes the Flow Music prompt in the order Google's
Lyria guide recommends. Every song gets its own folder of versions you can tune, add to, subtract
from and compare; a Next column writes the follow-up prompts; the Library holds copy-paste
snippets; Learn teaches the music theory and Flow Music itself.

Not made by or affiliated with Google.

**Share this link:** https://namastegeitz.github.io/Eddie-G/flowsmith/ (public, no sign-up; works on
phones and computers, installs with Add to Home Screen). The **Share** button in the app shows the link
and a QR code.

**Claude version:** https://claude.ai/artifact/EWvVq4N26pJoT8vtwFJC3D (private until you share it from
Claude's Share option; each person gets their own private folders and uses their own Claude plan;
anyone who can view but not save keeps their songs in their browser).

**On your phone:** [PHONE.md](PHONE.md) has both links, the install steps, what still needs a computer, and ready
prompts for running the project from the Claude app (Code tab).

## Ways to use it

| Where | How Claude is reached | Where songs are saved |
|---|---|---|
| **Claude artifact** (computer browser, Claude desktop app, Claude iPhone/Android app) | Your own Claude account (Claude asks you to allow it the first time) | Your Claude account, so the same folders appear on every device |
| **Standalone app** (open `index.html` from any static host, then Add to Home Screen) | Your Anthropic API key, or copy & paste with the Claude app | This device (back up / restore in Setup to move songs) |
| **Offline** | The built-in engine builds prompts from your buttons | This device |

## The tabs

- **Studio**: search bar + mic, BPM / key / length / vocals / language, 670+ sound pads in 18 groups
  (now with tanpura and shruti-box drones, singing and crystal bowls, gongs, temple bells, sarangi, guqin,
  nyckelharpa, cimbalom, cor anglais, string harmonics, glass harmonica, throat singing, forest, ocean and
  thunderstorm ambiences, sound bath, new age, Celtic folk and more), Write it (Claude) or Build (instant).
  **＋ Start new** clears the search, pads and prompt for a fresh song (your settings stay; Undo for 8 s).
  Score card checks the prompt against Google's guidance, plus five musicianship checks.
- **Prompter** (new in 1.9, its own tab): say or type a raw intake ("bird, seeds, whispering trees") and get a
  Flow-Music-ready pack in one press: a sound-first prompt, original lyrics with verse, pre-chorus, chorus and
  bridge (or an instrumental directive with a timeline), album placement and the thread it continues. One song,
  a whole album at once, or five genre decors of one seed; a five-album tracker; a queue; a release checklist.
  See **The Prompter: a session at speed** below.
  New in 1.12: **Christmas** (Ed's five Christmas albums as lanes, one song at a time in album order, the next
  song's prompt ready to copy or send to the Conductor, which asks before every song), **Review & file** (pick
  an album folder from Downloads, play each take, Keep or Dispose; kept songs are filed on the Desktop in
  `Flow Music Albums/<Album>/<NN - Song>/` with a manifest, every file read back and played to verify it), and
  release production: when an album is complete FLOWSMITH asks you to start it, and **Release** shows the
  itinerary and checklist (routes, deadlines, links, a copy-ready release kit). See `CHRISTMAS.md` and `RELEASE.md`.
- **Crew** (new in 1.10, Prompter → Crew): the in-house agents run each new song like a focus group: a purpose
  card (who it's for, the one feeling, what they do when it ends, the promise), every agent's take, a task board
  where the agents hand each other the work, a 32-item song checklist, then listen, rate, learn and seed the next
  song. No rules at first; after 3 songs the crew proposes standards from what kept working, and you approve them.
  Each day: a look back, one better way to try, three questions for you with tap answers. See **The Crew** below.
- **Genres** (new in 1.11, Library → Genres): a folder for every genre and subgenre, 33 genres and 288 subgenres
  (boom bap to bossa nova, amapiano to Appalachian folk, baroque to drift phonk). Each folder has a ready Flow prompt
  in Google's order (Copy it, or Open in Studio with its pad and tempo), Remix into this, its own flip (Flip → jazz rap),
  a Lyria 4 remix sheet, and your saved songs that belong there. Search finds any subgenre by mood, instrument or
  country. **Download all as folders** saves the whole tree as `FLOWSMITH Genres.zip` (prompt.txt, remix.txt and
  notes.txt per subgenre, plus a My songs folder with yours).
- **Remix with Lyria 4** (new in 1.11, in every song folder and Next column): Flow Music now runs Google DeepMind's
  Lyria 4 (since December 15, 2026), which can flip a song's genre while keeping the melody and voice, cover it with
  the same vocal take, swap or re-orchestrate instruments, rework one section (a whole section or 10+ seconds), rewrite
  or translate lyrics on the same melody, build a song around one uploaded stem, and lift stems out. Pick the song and
  the move, fill in a field or two, and copy the line (it says where in Flow it goes) or add it to the song's Next
  column. **Whole album**: every song flipped into one subgenre, a brand new record. Learn → Google Flow Music →
  *Remixing with Lyria 4* explains each move and where the model still struggles.
- **⚡ Sparks** (new in 1.11, the ⚡ button at the top): three short ideas a day, one thing to add, one way to remix,
  one Lyria 4 move, each with a paste-ready line. The number on ⚡ shows what's new, the first visit of the day says so,
  and the daily report brings the same three to your phone. Copy, Add to Studio, Remix a song, Open in Genres, Save
  (My snippets → Sparks), or Not for me (it hides that one and makes ones like it rarer). None repeats within a week.
- **Maestro producer** (on by default; Basic turns it off): every prompt is written like a session musician
  would brief a band: who owns the low end, who carries the chords and who leads, the style's typical tempo when
  BPM is on Auto, a key, a real chord progression with one colour move (a borrowed chord, a Picardy third, a
  pedal point...), the arc of the song and where everything sits in the mix, inside Flow's word budget.
- **Solfeggio** (every song): each song is tuned to one of the nine solfeggio frequencies (174, 285, 396, 417,
  528, 639, 741, 852, 963 Hz). Auto picks the frequency that fits the mood and a key whose home note rings at
  it (528 Hz on C means A4 = 444 Hz), and writes the tuning into the prompt. Pick a frequency yourself, type
  "528 Hz" in the bar, give an album a Rising journey up the scale, add a soft sine tone at the frequency,
  or turn it off. The frequencies' meanings are traditional intentions, offered as a creative choice, not a
  health claim.
- **Deep dive** (under every prompt, album track and song version): the key and scale, each chord with its
  numeral and job, the colour move, who plays what, groove and form with timings, the mix and the tuning.
  **Hear it** plays the progression (voiced smoothly, at the song's tuning) or the frequency; **Another
  progression** swaps the chords; prompts Claude wrote can get the chords and tuning sentence added.
- **Tuner** (new tab): Flow treats the tuning in a prompt as a wish, so drop the MP3s it made (or a zip, or a
  whole Conductor album folder). The Tuner measures each song's real tuning, key and tempo, then retunes it so
  the frequency lands exactly on the home note, fifth or third (like nudging a tape's speed, at most a
  semitone), checks the result, and saves "song (528 Hz).wav" (next to the originals where the browser allows
  it). Before/After preview; a soft tone can be added. It all happens on your device.
- **Albums (1–20 songs)**: switch the Studio to Album, set how many songs with the bar, describe the
  sound once, and get one copy-paste Flow prompt per song (Flow makes one song per prompt). The songs
  share a sound and a recurring motif, and each has its own role (opener, lead single, slow one, peak,
  closer...), featured instrument, mood, tempo and key. Copy all, copy one, open one in the Studio, or
  save the album as a folder per song.
- **Agent orchestration** (Studio's third switch, next to Album): type what you want in the bar
  ("6 songs, dark lo-fi into trap") and five agents take over. The **Producer** plans the album, the
  **Songwriter** writes a prompt per song (Claude, or the built-in engine), the **Critic** checks each one,
  then, after you press Start and say yes to using your Flow Music credits, the **Operator** pastes each
  prompt into Flow Music's "Let's create..." box one at a time, and the **Librarian** downloads both songs
  Flow makes (⋯ → Download → MP3) and files them:
  `Downloads/Flow Music Albums/<album>/01 - <song>/take 1 ... .mp3, take 2 ... .mp3, prompt.txt, brief.json, links.txt`.
  The Operator and Librarian live in a small browser extension, the **Resonara Conductor**, because they
  work in your own logged-in Flow Music window (you log in yourself; it never sees your password).
  Setup → "Agent orchestration" has the download and five install steps:
  1. Download the Conductor zip and Extract All.
  2. Edge: `edge://extensions` (Chrome: `chrome://extensions`), turn on Developer mode.
  3. Load unpacked → pick the extracted `resonara-conductor` folder.
  4. Browser download settings: turn off "Ask me what to do with each download".
  5. Open the public link → Studio → Agent orchestration. When Flow Music asks, log in; when the browser
     asks about multiple downloads from flowmusic.app, press Allow.
  It shows a status bar on the Flow page (Pause / Stop), pauses when credits run out, waits for you on
  a captcha, and if it can't find a button it asks you to click it once and remembers it. Inside the Claude
  version, press **Copy job** and paste it into the Conductor's menu (puzzle icon → Resonara Conductor).
  Automating your own account may go against Flow Music's terms; keep runs small and personal.
- **Works with Resonara Studio** (`prompts/claude/resonara-studio.md`): any song exports as Resonara's
  Song Brief JSON (Songs → Folder tools), albums and the whole library export in its folder layout
  (prompt.txt + brief.json per song), and your "FLOW MUSIC prompts" folder (numbered subfolders, one .txt
  per prompt) imports into Library → My snippets and exports back out (Setup). Import only reads files.
- **Mix genres**: pick two or more genres and the Studio's Genres panel appears. *Blend them* makes a
  fusion (the first genre leads; give the others a job: drums, chords, bass, vocals or texture).
  *Take turns* makes a journey: a timed section per genre with tempos that line up (same, half or double
  time), a transition at each boundary (riser, beat switch, half-time pivot, tape stop...) and glue that
  stays the same (key, hook, chords, singer). Typing "lo-fi into trap" or "trap meets bossa nova" sets it
  up for you. Library → Genre journeys has 12 ready-made routes; Transitions lists every device.
- **Stem player** (Library → Stem player, or Play stems in a song folder): drop the stems .zip from Flow
  as it is (no need to extract) or the separate files; all stems play locked together with Mute, Solo
  and volume per stem, quick mixes (Instrumental, A cappella, Drums + bass, No drums) and a WAV export of
  the mix. Its help panel explains why downloaded stems often don't play right (looking inside the zip,
  one-at-a-time media players, apps that can't read .m4a).
- **Songs**: one folder per song; versions v1, v2, v3...; quick tweaks; "what should change?";
  compare two versions; rate what Flow made; history check (each version is fingerprinted).
- **Next**: additive prompts per song: Compose / Extend / Cover / Replace moves for Flow, Lyria 4 remixes, and the
  next songs in the series ("Start this song" makes a linked folder).
- **Library**: snippets per instrument, drum machine, tuning, beat, a folder per genre and subgenre, genre recipes,
  Flow edit moves, your own snippets. The 30 beat grids **play**: Play/Stop, a tempo slider, a moving playhead, and tap
  a drum's name to mute it. Drums are synthesized in the browser (no samples), so they work offline
  and inside Claude.
- **Learn**: theory, the producer's ear (solfeggio honestly, chord colour, voice leading and registers,
  arrangement, tuning references, how a Maestro prompt is built, how the Tuner works, drones and world
  instruments), instruments, synths, drums, mixing, songwriting, genres, glossary, Flow guide.
- **Setup**: Claude connection, daily limit, lessons to approve, usage + status light, backup.

## The Prompter: a session at speed

The Prompter is for one thing: Ed says what he hears in his head, and a paste-ready Flow Music pack comes back
before the feeling fades. Five albums share one thread, the **Seed of Potentiality** (bird, seed, light):

| Album | Words | Notes |
|---|---|---|
| Folk & Americana | lyrics | acoustic guitar always plays; birdsong when birds are in the words |
| Jazz, Big Band & Lounge | lyrics | from a smoky trio ballad to a roaring big band |
| Rock & Indie Pop | lyrics | **the uproaring, cheerful, Bible-rooted album** (my default; change it in Albums → Prompter settings) |
| Electronic, Ambient & Chill | lyrics | pads, field recordings, soft pulse |
| Instrumental: Pristine Solo Instruments | none | the only instrumental album: one instrument alone, a [mm:ss] timeline |

**A session, start to finish (about a minute a song):**

1. **Intake.** Open **Prompter**, tap 🎙 (or type) and say it the way it comes: *"violin, wild, no words"*.
   Press Enter.
2. **Check the one line.** Under the bar: *Heard: Instrumental · violin · wildness · Uproaring 5/5 · secular*.
   Wrong? Tap that part once (album, words or instrumental, feeling, energy, sacred) and the pack rewrites.
   If the Prompter needs to know something it asks **one** question with buttons; one tap answers it.
3. **The pack.** Prompt and lyrics are separate blocks: **Copy prompt** goes into Flow's "Let's create..." box,
   **Copy lyrics** goes under it (or **Copy both**). Every prompt names the sounds themselves
   ("Sound-first, hear the sounds themselves: rosin grain on the bow hair...") and what it continues
   ("It continues “Seed of Potentiality”: now the seed falls into the dark ground").
   **Another take** gives a different pack from the same words; **Polish with Claude** has Claude rewrite it
   under the same rules; **Open in Studio** opens it with its pads for hands-on tweaking.
4. **Add to the album.** One press puts it in the album's next free slot (or the slot you tapped in Albums),
   saves it as sealed v1 and adds it to the **Queue**.
5. **Faster:** switch to **Album batch** (one intake → every free slot of an album, each song continuing the
   one before, keys walking, energy following the album's arc → **Add all**) or **Five decors** (the same seed
   as folk, jazz, rock, electronic and a solo instrumental).
6. **Generate.** **Queue** → **Copy prompt** / **Copy lyrics** song by song into Flow Music, or **Copy everything**,
   or hand the whole queue to the Resonara Conductor (**Send to the Conductor** on the public link; **Copy
   Conductor job** inside Claude). The checklist under the queue covers credits, login and downloads; the
   Conductor asks before it uses any credits. Press **Made in Flow ✓** as each one is done.
7. **Listen and refine.** **Albums** → tap the song → set **Listened**, then say what you heard: tap
   *More wild*, *More pristine*, *Lift the chorus*, *Slower*, *Fewer words*... or type it, and press
   **Make v2**. New words (*"rewrite the bridge about my grandmother's garden"*) need **Refine with Claude**.
   Each version is sealed with what changed, what you heard and the **skill gained**; **Compare** shows the
   word-level changes; **Check history** proves nothing was altered. A refined song goes back on the queue.
8. **Keep.** Mark the keepers **Kept**. **Skills**: name each skill your way and approve it (Claude's agents
   follow approved skills from then on) or reject it.
9. **Give it away.** **Release** shows each album's gate: every track Kept and every terms item ticked
   (Flow Music terms, YouTube and TikTok AI labels, licence, original lyrics, no names, scripture, no health
   claims). FLOWSMITH never publishes, uploads, pays or signs up for anything: when the gate is green you
   publish by hand.

From a terminal the same engine works without the app:

```
npm run prompter -- "bird, seeds, whispering trees"
npm run prompter -- "violin, wild, no words" --refine "more pristine, slower"
npm run prompter -- "uproaring cheerful, rising of Christ" --five
npm run prompter -- "bird, seeds, whispering trees" --batch 16 --album folk
```

How it works, the crew and the skills: `PROMPTER.md`.

## The Crew: every song with a purpose

**Prompter → Crew.** One round per new song; the full checklist and rules are in `CREW.md`.

1. **New song.** Type a few raw words and press **New song** (or **Run it past the crew** under any pack). The purpose
   card fills itself; add who it's for, what they do when it ends, and the promise.
2. **Focus group.** Every agent gives a take; the Moderator writes what the crew agrees on and where it differs, and
   asks you one question. **Run the round with Claude** has Claude moderate it from the real pack.
3. **Task board.** The Moderator hands out the work in order: Pack writer writes v1 → Critic checks it → Refiner fixes
   it → **you** make it in Flow and listen on two speakers → **you** rate it → Skill librarian logs the lesson → the
   Intake reader seeds the next song. **Do it** runs each task; **Hand on** passes it along (3 hops at most). Anything
   that spends credits, posts or sends is always yours. Every hand-off is logged in a hash chain (**Check the log**).
4. **Close the round.** Stars, one line on why, one thing that worked, one better way. **Start the next song with
   this** sends the seed to Intake.
   The checklist's last stage, **release with intent**, comes from a study of YouTube's 10 biggest music channels
   (`research/youtube-top10-2026-12.md`): a teaser, the full song in your weekly slot, a hook Short that sends people to
   it, a version ladder (lyric video, instrumental, genre and language flips), one title formula and the AI rules.
5. **Standards.** After 3 closed songs, a topic that kept working is shown with its evidence (ratings with it and
   without it). **Make it a standard** and every agent follows it; **Not yet** waits 2 more songs. A song can
   challenge a standard; one that keeps losing can be retired.
6. **Today's practice** (top of the Crew tab, once a day): looking back, one better way to try today (**Put it on
   the board**), three questions with tap answers, and the crew's journal of how it works. **Sharpen with Claude**
   lets the Coach write sharper questions; 👍 keeps a good one.

## Christmas albums and release production (1.12)

The five Christmas albums (Ed's direction, 2026-12-17: *make all the songs one by one, in order per album*):

1. **Prompter → Christmas.** Five lanes, Album 1 to 5. Each lane shows the next song: its prompt (and lyrics), the
   checks, **Make this song in Flow Music** (the Conductor shows the prompt and waits for **Generate this one**
   before it uses any credits), **Copy Conductor job**, or **I made it in Flow myself**. Albums 1-4 need their
   packs pasted (**Paste Album N's pack**): they live in Ed's original thread. Album 5 is ready (15 creatures,
   smallest to largest). Album 1, track 2 is made and kept (Ed kept both takes on 2026-12-19); **File the kept takes** files it.
2. **Prompter → Review & file.** Pick the album folder in `Downloads/Flow Music Albums`. Every take plays in the
   page and is measured (✓ plays · 3:31). **Keep** or **Dispose** each take. **File them on my Desktop** writes
   only the kept songs into `Desktop/Flow Music Albums/<Album>/<NN - Song>/` plus `manifest.json` and
   `manifest.txt`, reads every file back and plays it again from the Desktop: that is the only "verified".
   Nothing is deleted. Inside the Claude artifact (no folder access) you get a zip, labelled unverified.
3. **Album complete.** When every song of an album is kept, FLOWSMITH asks: *Album N is complete. Start its
   release production now?* **Start release production** opens **Release** for that album; song making
   carries on with the next album.
4. **Prompter → Release.** The itinerary and checklist: once-only steps (Flow terms, artist name, route,
   licence, accounts, timing), then per album: track order, WAV, listen, cover, the release kit, the date,
   uploads, pitches, release day and after. Each step says who does it, links what it needs, and shows its
   deadline from the release date. **Copy release kit** has everything the upload forms ask.

The plain-words versions, with every link: `CHRISTMAS.md` (the handoff and every prompt in order) and
`RELEASE.md` (how to get the albums on Spotify, Apple Music and iTunes, Amazon, YouTube and YouTube Music,
SoundCloud, Deezer and the Internet Archive, which doors are closed to AI music, and the timing). Both are
generated from `data/` (`npm run docs`). FLOWSMITH and Claude never sign up, upload, publish or pay.

## Develop

```
npm install          # SDK + esbuild (only needed to rebuild vendor/ or run the Claude evals)
npm test             # data validator + engine, theory and tuner tests + bridge + Conductor + Prompter + Crew + Genres and Sparks + Phoenix logger + both eval sets (free)
npm run sparks       # today's three sparks, as the daily report shows them (-- 2026-12-25 for another day, --json)
npm run prompter -- "words"   # the Prompter in the terminal (--batch N, --five, --refine "notes", --album id, --json)
npm run docs         # rewrite RELEASE.md and CHRISTMAS.md from data/ (npm test fails when they are stale)
npm run release-folders -- --zip albums.zip   # one folder per album, only its own songs, release kit + track list (--audio "Flow Music Albums" --wav adds the kept takes as WAV)
npm run smoke        # Chromium: standalone + mocked Claude artifact, Deep dive, a real Tuner retune, the Prompter loop, a Crew round, Genres + remix + Sparks, Christmas → Review & file → release, phone widths
npm run e2e          # the Conductor extension driving a stand-in Flow Music site (tests/mock-flow)
PHOENIX_BASE_URL=http://localhost:6006 npm run phoenix  # log the eval set to Arize Phoenix (free; quality history)
npm run conductor-zip  # build tests/out/conductor.zip (publish puts one on the public site)
npm run vendor       # rebuild vendor/anthropic-sdk.mjs from @anthropic-ai/sdk
npm run share-assets # remake the QR code and the 1200x630 link-preview card (assets/share/)
npm run publish      # copy the committed app to gh-pages/flowsmith/ and push (public site)
ANTHROPIC_API_KEY=... node tests/evals/run-claude-evals.mjs   # costs money; asks Claude 20 times
python3 -m http.server -d . 8000   # then open http://localhost:8000
```

Content lives in `data/*.json` (schema: `data/SCHEMA.md`). Agent spec cards and the kernel checklist:
`CLAUDE.md`. Build prompt: `../../prompts/claude/flowsmith.md`. Optional Supabase sync schema:
`supabase/migrations/0001_flowsmith_bridge.sql` (not applied).
