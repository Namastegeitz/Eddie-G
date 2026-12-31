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

## Gate 1: which lanes to build. DECIDED 31 December 2026: A ("Build both speed-ups")

- **A (recommended):** build adaptive quality and the lighter monkey, each with its own setting that
  restores today's behaviour. No neural parts. Then full tests, new installer, final report.
- **B:** A, plus the neural upscaler as an experiment that is off by default. More code and tests to
  look after, for a picture 0.3 dB closer that was slower on the test machine.
- **C:** change nothing; keep 1.1.0 as it is.

Ed's answer also accepts or changes the budgets.

## After gate 1 (31 December 2026)

7. **Both settings start off.** `CLAUDE.md` says a new setting's default keeps today's behaviour, and
   whether to turn them on was always meant to be its own gate (gate 2).
8. **Never softer than one drawn pixel per screen point.** On an ordinary PC monitor 70% would look
   clearly blurry, so Soften first does nothing there.
9. **Independent review found two faults in Soften first, both fixed and now tested:** changing
   Sharpness while Auto was measuring threw an error every frame, and in play it kept softening when
   that didn't help (Medium came after about 89 s instead of 9; now about 7 s later than before).
   My own tests had already caught a third: stopping too early after a sharpness step.
10. **Three benchmark runs thrown out** (598 ms total): a reviewer's scripts were running at the same
   time. Old and new builds were then run in turn on a quiet machine.
11. **The budget check now takes three runs and counts the fastest.** Single runs of the unchanged
   1.1.0 also went over the 578 ms limit (589). The limits themselves are as Ed accepted them.
12. **Version stays 1.1.0.** The installer is named `-build-one` to tell the two apart.

## Gate 2: turn the new settings on for everyone? OPEN, waiting for Ed

- **A (recommended):** leave both off until someone has tried them on a real older phone. Nothing here
  was measured on a real graphics chip.
- **B:** turn both on by default. Players on slow phones benefit without finding the settings.
- **C:** turn on Soften first only; it has the larger effect.

## Later gates

- Removing `dxcompiler.dll` (about 6.4 MB), only after the installer has run on a real Windows PC.
- Version number and publishing.
