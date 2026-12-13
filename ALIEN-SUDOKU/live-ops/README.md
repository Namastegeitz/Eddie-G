# Alien Protocol: live ops, in plain words

This folder is how Alien Protocol is watched, fixed and patched once players have it.
The agents read and write it; this page is for you, Eddie.

## What runs by itself

**Sentry: crash reports (on since Dec 13, 2026)**
- When the game hits an error on someone's phone, PC or browser, Sentry gets a short report:
  the error, where in the code it happened, the version and the platform. No names, no game progress,
  no IP address. Nothing else is sent, and nothing at all once a player turns
  Settings → Privacy & data → Send crash reports off.
- See them yourself: https://aethertek.sentry.io/projects/alien-sudoku/
- Which versions report: the web game, and Android from versionCode 8. Desktop and iPhone will report
  from their next build.

**The daily check: every day at 12:43 UTC (7:43 AM US Eastern)**
- A fresh Claude session does a live check. It:
  1. reads the last 24 hours of Sentry issues;
  2. opens the live web game;
  3. checks that crash reports still work;
  4. reads the bug board.
- When it finds something, the triage agent ranks it, and the fixer and verifier agents can fix it on the
  branch, with tests.
- You get a phone notification with a status light:
  - **GREEN:** nothing new.
  - **AMBER:** something to look at.
  - **RED:** players are hurt now.
- Each check adds one line to `checks.md`.
- It **never** uploads, publishes or flips a switch. Those wait for you.
- To change the time or pause it: the scheduled tasks list in Claude, or just ask.
- **One thing to do once:** open https://claude.ai/code/routines/trig_01DWxabmWAT2R7xbus3WMsQa and add
  the **Sentry** connector to it. Claude couldn't attach it from the chat. Without it, the check still runs,
  but can't read Sentry, and says so.

## When something breaks
Say "live check", "dive in" or "fix and patch", and paste what you have: a crash, a Play Console
screenshot, a review or a tester's message. The crew does the rest:

| Agent | Job | Can it change things? |
|---|---|---|
| **live-triage** | Ranks each problem P0 (urgent) to P3 (polish), finds the code, suggests a switch | No, read-only |
| **live-fixer** | Writes a test that shows the bug, makes the smallest fix, runs every test | On the branch only |
| **live-verifier** | Checks the fix independently and tries to break it | No |
| **live-release** | Bumps the version, builds and checks the store files, writes your upload steps | Builds files, never uploads |

Every problem gets a file in `incidents/` with the whole story: what happened, each agent's
report and your decisions. What the crew learns goes into `lessons.md`, so the same bug is caught
faster next time.

## Only you do these
- Upload to Google Play or the App Store, and press any publish or rollout button.
- Flip a Remote Config switch, for example turning ads off.
- Anything in Play Console, App Store Connect, AdMob, Firebase or Sentry settings.
- Keep the upload key and its password.
- Reply to players and reviews.

## Your to-do list now
1. Add the Sentry connector to the daily check (link above).
2. Upload **`AlienProtocol-1.5.0-v8-play.aab`**, with the new name, symbols and Sentry.
   Skip the version 7 file: 8 replaces it.
3. Sentry: turn on **Prevent Storing of IP Addresses** (one switch):
   https://aethertek.sentry.io/settings/projects/alien-sudoku/security-and-privacy/
4. Firebase (launch guide C2). This turns on Crashlytics, and it makes the emergency switches work
   (turning ads or hints off without an update).
5. A support email, so the in-game "report a bug" button appears.
6. Optional: upload the version 6 symbols zip (Play Console → App bundle explorer → 6 → Downloads).

## Files here
| File | What it is |
|---|---|
| `LIVE-OPS.md` | The runbook the agents follow: where the game is live, signals, switches, version numbers |
| `checks.md` | One line per live check |
| `incidents/` | One file per problem, with a tamper-proof log of every agent hand-off |
| `lessons.md` | What this game taught the crew |
| `quarantine.md` | Lessons on hold until they're proven |
| `evals/` | Practice cases that test the triage agent |

The skill and the agents live in `.claude/skills/live-ops-crew/` and `.claude/agents/live-*.md` and work
for every app in this repo. For a new game, ask Claude to "set up live ops" for it.
