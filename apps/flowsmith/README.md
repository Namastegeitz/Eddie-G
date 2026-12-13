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

- **Studio**: search bar + mic, BPM / key / length / vocals / language, 600+ sound pads in 18 groups,
  Write it (Claude) or Build (instant). Score card checks the prompt against Google's guidance.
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
- **Learn**: theory, instruments, synths, drums, mixing, songwriting, genres, glossary, Flow guide.
- **Setup**: Claude connection, daily limit, lessons to approve, usage + status light, backup.

## Develop

```
npm install          # SDK + esbuild (only needed to rebuild vendor/ or run the Claude evals)
npm test             # data validator + engine tests + bridge + Conductor + eval cases (free)
npm run smoke        # Chromium: standalone + mocked Claude artifact, phone widths, screenshots
npm run e2e          # the Conductor extension driving a stand-in Flow Music site (tests/mock-flow)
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
