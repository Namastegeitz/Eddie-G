# Build One: decision log

Append only. "Gate" entries are Ed's to decide; the rest were made during the work.

## 2026-12-31

1. **Skill text kept word for word** in `.claude/skills/build-one/SKILL.md`. Everything specific to
   this game (numbers, budgets, commands, this log) is in `build-one/`.
2. **Baseline is 1.1.0 build 2, source `0f855f5`**: three benchmark runs plus an inventory.
3. **Installer first.** Ed asked for the current game's Windows installer before any rebuild. It is
   also the "before" build. Two packaging changes were made for it: no spell-check download at
   start-up, and English-only browser files.
4. **Experiments don't touch the game.** `build-one/lanes/` only reads or patches files on their way
   to a test browser.
5. **Two bad measurements thrown out and redone** (misaligned frames, no control). See ASSESSMENT.md.
6. **Budgets proposed** in `budgets.json`: today's numbers plus a small margin. Neural model budget
   is 0 bytes, because no neural lane is recommended.

## Gate 1: which lanes to build. OPEN, waiting for Ed

- **A (recommended):** build adaptive quality and the lighter monkey, each with its own setting that
  restores today's behaviour. No neural parts. Then full tests, new installer, final report.
- **B:** A, plus the neural upscaler as an experiment that is off by default. More code and tests to
  look after, for a picture 0.3 dB closer that was slower on the test machine.
- **C:** change nothing; keep 1.1.0 as it is.

Ed's answer also accepts or changes the budgets.

## Later gates

- Whether each new setting is on by default, after the before and after numbers are in.
- Removing `dxcompiler.dll` (about 6.4 MB), only after the installer has run on a real Windows PC.
- Version number and publishing.
