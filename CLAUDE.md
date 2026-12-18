# Eddie-G: notes for Claude

Each app keeps its own notes in its folder (`ALIEN-SUDOKU/CLAUDE.md`, `apps/<name>/`): read those first.

## Skills and agents for every app (`.claude/`)
- `android-play-release`: every Google Play build (release setup, version codes, signing, debug symbols, `check_aab.py`).
- `live-ops-crew`: once an app is live or in a store test track: live checks, incidents, fix, verify, patch,
  lessons. Agents: `.claude/agents/live-triage.md`, `live-fixer.md`, `live-verifier.md`, `live-release.md`.
  Each live app has a `live-ops/` folder (runbook `LIVE-OPS.md`, incidents, lessons).
- `store-launch-copilot`: filling in store and developer consoles page by page.

## New app
As part of its first store build: apply `android-play-release` section 1 (Android), and run
`live-ops-crew` Set up mode (`.claude/skills/live-ops-crew/setup-prompt.md`).
Every game also gets optional player accounts (email + password, Firebase Authentication, free; Firebase
sends the password-reset links), cloud save, an in-app "Delete account" and a web deletion page (Google Play
requires both). The model is Alien Protocol's plan in `ALIEN-SUDOKU/ROADMAP.md` (phase 7).

## Always
Never upload, submit, publish or flip a live switch without Eddie's go. Never commit keys, passwords,
`keystore.properties` or store service-account files.
