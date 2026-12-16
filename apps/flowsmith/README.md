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
- **Next**: additive prompts per song: Compose / Extend / Cover / Replace moves for Flow, and the
  next songs in the series ("Start this song" makes a linked folder).
- **Library**: snippets per instrument, drum machine, tuning, beat, genre recipes, Flow edit moves,
  your own snippets. The 30 beat grids **play**: Play/Stop, a tempo slider, a moving playhead, and tap
  a drum's name to mute it. Drums are synthesized in the browser (no samples), so they work offline
  and inside Claude.
- **Learn**: theory, the producer's ear (solfeggio honestly, chord colour, voice leading and registers,
  arrangement, tuning references, how a Maestro prompt is built, how the Tuner works, drones and world
  instruments), instruments, synths, drums, mixing, songwriting, genres, glossary, Flow guide.
- **Setup**: Claude connection, daily limit, lessons to approve, usage + status light, backup.

## Develop

```
npm install          # SDK + esbuild (only needed to rebuild vendor/ or run the Claude evals)
npm test             # data validator + engine, theory and tuner tests + bridge + Conductor + Phoenix logger + eval cases (free)
npm run smoke        # Chromium: standalone + mocked Claude artifact, Deep dive, a real Tuner retune, phone widths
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
