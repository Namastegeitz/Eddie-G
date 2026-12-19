# FLOWSMITH on your phone

Two things, both from your phone: **make songs** in FLOWSMITH, and **run the project** with Claude Code in the
Claude app. Your computer can be off for both. (Written 2026-12-18, v1.11.0; Christmas and release added 2026-12-19, v1.12.0.)

## 1. Make songs

- **The Claude version (use this one):** https://claude.ai/artifact/EWvVq4N26pJoT8vtwFJC3D
  Open it on your phone while signed in to Claude (the first time, Claude asks you to allow it). Your song folders,
  albums, Prompter, Crew and sparks live in your Claude account, so your phone and computer show the same ones.
  Claude's help runs on your Claude plan, with no API key. Only you can open it until you share it.
- **The public app:** https://namastegeitz.github.io/Eddie-G/flowsmith/
  Songs made here stay on that one device. To add it as an icon: on iPhone, open it in Safari, tap Share, then
  Add to Home Screen. On Android, open it in Chrome, then menu, Install app.
- **Move songs into the Claude version** (if you made some in the public app): in the public app, Setup → Your songs
  and backup → Copy backup. Then in the Claude version, Setup → Restore / import → paste → Import. Songs already
  there are kept.
- **Into Flow Music:** copy a prompt in FLOWSMITH and paste it into Flow Music (flowmusic.app, or its iPhone and
  Android apps), then generate.
- **⚡ Sparks:** the ⚡ button shows three new ideas each day. The daily report brings the same three.
- **The Christmas albums (v1.12):** Prompter → **Christmas** shows the next song of the album you're on. Copy its prompt
  (and lyrics) into Flow, generate, then press **I made it in Flow myself**. When an album's last song is kept,
  FLOWSMITH asks whether to start its release production; **Prompter → Release** is the checklist, and `RELEASE.md`
  has the same steps with every link.

**Still needs a computer:**
- **The Resonara Conductor.** It's the browser extension that pastes a whole album into Flow and files the MP3s,
  and it runs only in Chrome or Edge on a computer. On the phone, Agent orchestration still plans and writes the
  album: tap Copy all, then paste each song into Flow.
- **Review & file's "File them on my Desktop".** Keeping songs on your Desktop, checked by playing them back, needs
  Chrome or Edge on the computer. On the phone you can still listen and press Keep or Dispose.
- **The Tuner's "Save next to the originals".** It also needs Chrome or Edge on a computer. Anywhere else, the
  retuned song downloads instead.

## 2. Run the project

- **Keep going in the chat where FLOWSMITH was built:** Claude app → **Code** → open that session and type as usual.
- **Start a new job:** Claude app → **Code**. Pick the repository **namastegeitz/Eddie-G**, and the branch
  **claude/ai-music-google-flow-app-fup0ia** if the app asks. Paste a prompt from below and send it. You can also
  open claude.ai/code/new in your phone's browser.
- **Always name the branch.** FLOWSMITH isn't on the repository's default branch, so every prompt below names its branch.
- **It runs in the cloud.** A job keeps going after you close the app. Come back to it from the Code tab.
- **Nothing goes public on its own.** Jobs commit and push to the FLOWSMITH branch. The public site and the
  Claude version change only when you say "publish".
- **Every morning at 7:39 (New York time)** the daily report arrives on your phone. Its "Prompts for you" are ready
  to paste into a new job.
- **You don't need Remote Control.** It's for steering Claude Code that runs on your own computer, which has to
  stay on. FLOWSMITH's jobs run in the cloud.

## 3. Ready prompts

Copy one, fill in the `<...>` part, and paste it into a new job.

**Check-up** (changes nothing)
```
FLOWSMITH check-up. Repo namastegeitz/Eddie-G, app folder apps/flowsmith, branch claude/ai-music-google-flow-app-fup0ia (fetch it and check it out first). Run npm test, npm run smoke and npm run e2e, and check the live site https://namastegeitz.github.io/Eddie-G/flowsmith/. Tell me in 5 short lines what works and what's broken. Change nothing.
```

**Add or change something**
```
FLOWSMITH change. Repo namastegeitz/Eddie-G, app folder apps/flowsmith, branch claude/ai-music-google-flow-app-fup0ia (fetch it and check it out first; commit and push there). What I want: <in your own words>. Follow apps/flowsmith/CLAUDE.md, keep every feature, add tests, run npm test, npm run smoke and npm run e2e, update the docs, then commit and push. Don't publish until I say.
```

**Fix something you saw**
```
FLOWSMITH fix. Repo namastegeitz/Eddie-G, app folder apps/flowsmith, branch claude/ai-music-google-flow-app-fup0ia (fetch it and check it out first; commit and push there). On my phone I saw: <what happened and on which screen; attach a screenshot if you have one>. Find the cause, fix it, add a test that would have caught it, run npm test, npm run smoke and npm run e2e, then commit and push. Don't publish until I say.
```

**Publish**
```
FLOWSMITH publish. Repo namastegeitz/Eddie-G, app folder apps/flowsmith, branch claude/ai-music-google-flow-app-fup0ia (fetch it and check it out first). Run npm test, then publish the public site with npm run publish and update the Claude version, both as apps/flowsmith/CLAUDE.md says under "Where it's live". Check both live and show me the two links.
```

**Christmas albums** (prepares, makes nothing in Flow)
```
FLOWSMITH Christmas albums. Repo namastegeitz/Eddie-G, app folder apps/flowsmith, branch claude/ai-music-google-flow-app-fup0ia (fetch it and check it out first; commit and push there). Follow the flow-music-generation skill (.claude/skills) and apps/flowsmith/CHRISTMAS.md. <What you want: e.g. here is Album 2's pack, put it in; or: show me the next song's prompt>. One song at a time, in album order. Never claim a song was made or saved; label anything unverified. Run npm test before you commit.
```

**Release** (tells you the next step, publishes nothing)
```
FLOWSMITH release. Repo namastegeitz/Eddie-G, app folder apps/flowsmith, branch claude/ai-music-google-flow-app-fup0ia (fetch it and check it out first). Follow the album-release skill (.claude/skills) and apps/flowsmith/RELEASE.md. Album <N> is complete. My route is <A, B or C>, artist name <name>, release date <date or not set>. Tell me the next 3 steps, who does each, what to click and the link, and the deadlines. Never sign up, upload, publish or pay for me.
```

**Ideas**
```
FLOWSMITH ideas. Repo namastegeitz/Eddie-G, app folder apps/flowsmith, branch claude/ai-music-google-flow-app-fup0ia (fetch it and check it out first). Run npm run sparks and show me today's three sparks. Then suggest the 3 upgrades that would help me most when making songs from my phone, ranked, each with its size. Build nothing until I pick one.
```
