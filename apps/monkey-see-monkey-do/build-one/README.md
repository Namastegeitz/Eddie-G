# Build One for Monkey See, Monkey Do

Rules: `../.claude/skills/build-one/SKILL.md` (Ed's text). Start prompt:
`prompts/claude/monkey-see-monkey-do-build-one.md` at the top of the repo.

- `ASSESSMENT.md`: what was measured and which lanes are worth building.
- `REPORT.md`: the finished result, before and after.
- `DECISIONS.md`: the decision log and the gates waiting for Ed.
- `budgets.json`: the limits. `check-budgets.js` fails if the game goes over.
- `results/`: raw numbers. `baseline-*` is before any Build One change; `lane-*` are experiments;
  `final-*` and `after-*` are the finished build.

## Repeat the measurements

From `apps/monkey-see-monkey-do`, with `node scripts/build_web.mjs` done first:

```
python3 -m http.server 8765 --bind 127.0.0.1 &
(cd dist/www && python3 -m http.server 8766 --bind 127.0.0.1) &
node build-one/inventory.js
node tests/benchmark.js
node build-one/check-budgets.js
node build-one/lanes/adaptive.js
node build-one/lanes/monkey-detail.js
for m in jungle beach disco moon; do node build-one/lanes/capture-frames.js $m frames; done
python3 build-one/lanes/upscale.py frames conventional.json conventional
python3 build-one/lanes/upscale.py frames net.json net 8 3 90
```

`upscale.py` needs PyTorch, NumPy and Pillow. They are for this experiment only and never ship.
Its training is limited by time, so scores move slightly from run to run.
