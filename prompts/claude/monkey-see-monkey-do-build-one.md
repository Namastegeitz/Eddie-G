# Monkey See, Monkey Do: Build One (Claude Code)

Neural rendering, neural compression and the techniques around them, applied to the whole
game with measured results. Copy this into a Claude Code session on this repo:

```
Run Build One on Monkey See, Monkey Do (apps/monkey-see-monkey-do only; touch no other project).

1. Follow the skill apps/monkey-see-monkey-do/.claude/skills/build-one/SKILL.md exactly, plus the
   app's CLAUDE.md. If the two disagree, use the stricter rule.
2. Read apps/monkey-see-monkey-do/build-one/ first: ASSESSMENT.md, DECISIONS.md, budgets.json.
   Don't redo what is already measured. If js/ has changed since the baseline, measure again first.
3. Do only what is open: build the lanes Ed approved in DECISIONS.md, each behind its own setting in
   js/save.js, with today's behaviour as the tested fallback. Stop at every gate and ask Ed.
4. After each lane: node tests/unit.mjs, tests/smoke.js, tests/acceptance.js, tests/devices.js,
   tests/desktop.js, tests/benchmark.js, then build-one/check-budgets.js. Someone who didn't write
   the lane checks it.
5. Rebuild dist/www and the Windows installer (release/05-desktop/README.md), and write the final
   report: before and after numbers, each lane's status, budgets, fallback tests, open gates.
6. Never call an ordinary technique neural or AI. If a lane doesn't beat the baseline, say so and
   leave it out.
```

The full text of Build One is the skill file itself, so there is only one copy to keep up to date.
