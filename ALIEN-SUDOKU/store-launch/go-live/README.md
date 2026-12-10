# Go Live: the guided launch page

**Open it:** https://claude.ai/artifact/UCgq13s1wsroUotYYzM4hQ (private to you; sign in to Claude on any phone).

Press **Start** (or **Continue**). The page shows one step at a time:

- **Open**: buttons that go straight to the right page (Play Console, App Store Connect, AdMob,
  Codemagic, the store sites) and to the folders with your files and images.
- **Do this**: the clicks, one per line. Tick them as you go.
- **Copy and paste**: every name, description and form answer, with a Copy button.
- **Save for Claude**: the few things Claude needs from you (support email, AdMob IDs …).
  Never passwords or key files.
- **Claude's part**: what Claude already did and what it does next. **Send to Claude** copies a
  ready-made message and opens a note to Claude on the page; sending it wakes the Claude chat.
- **Stuck? Ask Claude**: type a question or add a screenshot of the screen you're on.
- **Done, next step** moves on. **I'm waiting on this** (ID checks, reviews) lets you carry on
  elsewhere; the 14-day closed test and Steam's 21 days have a countdown.

Progress is saved to your Claude account, so any phone or computer opens where you left off.
After you paste your app's Play Console address (G2) and App Store Connect address (A3), the
links open the exact pages of your app. Each step also has its own link (`…#g3`).

## For Claude

- Source: `steps.mjs` (every step; store text comes from `../listing/listing.json`), `page.html`
  (the page), `build.mjs` (checks the steps and writes `index.html`), `artifact.json` (slug and url).
- Checklist: `node checklist.mjs` writes `../CHECKLIST.md` and an email body (`checklist-email.html`, `.txt`)
  from the same steps, each item linking to its screen on the page. Rerun it after changing a step.
- Change a step: edit `steps.mjs`, `node build.mjs`, then republish `index.html` to the slug in
  `artifact.json` with publish_files (keep the declared capabilities: db, user, sample, comments).
- The page's database: `steps/<id>` (done, ticks, wait, clock, sent dates), `go/state` (current
  step `cur`, typed values `vals`: supportEmail, playUrl, ascUrl, AdMob IDs, sentryDsn, pcPrice,
  msIdentity, steamAppId, admobPub), `go/agent` (Claude writes here: `feed` [{t, step, at}] shows on
  the start screen, `notes` {stepId: {t, at}} shows on that step).
- When a note from the page wakes the chat: read the comment, `db_get` `go/state` for the values,
  do the work, then write the result into `go/agent` (feed and the step's note) so it shows on the page.
