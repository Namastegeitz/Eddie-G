# Copy-paste prompt: add live ops to an app

Paste this into a new Claude Code session in the Eddie-G repo (replace `<app folder>`):

```
Use the live-ops-crew skill, Set up mode, for <app folder>.
1. Create <app folder>/live-ops/ from the skill's templates: fill LIVE-OPS.md from the project
   itself (CLAUDE.md, crash reporting code, remote switches or feature flags, test and build
   commands, store status). Create incidents/, lessons.md, quarantine.md, checks.md.
2. Write evals/triage-cases.json with at least 5 cases about this app's real features
   (same format as ALIEN-SUDOKU/live-ops/evals/triage-cases.json).
3. Add a "Live ops" line to <app folder>/CLAUDE.md pointing at live-ops/LIVE-OPS.md.
4. If it has an Android build, apply the android-play-release skill's section 1.
5. Run the web smoke test if it has a live web page, then liveops.py status.
6. List the gaps that keep the crew blind (crash reporting off, no remote switches, no support
   email) as my to-dos. Commit and push. Do not upload, publish or change anything live.
```
