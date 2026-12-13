# Crew lessons (all apps)

Append-only. A lesson gets here only with evidence (a verified fix plus the problem gone, or Eddie's
approval). Each project keeps its own in `<project>/live-ops/lessons.md`; lessons that would help any
app are copied here. Triage reads this file first.

| Id | Lesson | Evidence | Date |
|---|---|---|---|
| X1 | Play warns "native code ... no debug symbols" even with `debugSymbolLevel` set when every `.so` comes pre-stripped from SDKs (Sentry, AndroidX); AGP skips stripped libraries. Copy them in as `.sym` files (android-play-release skill) and check with `check_aab.py`. | Alien Protocol incident 2026-12-13-play-native-symbols; commit 1f4dea7; v7 bundle has 12 symbol files with matching build IDs | 2026-12-13 |
| X2 | In cloud sessions Maven Central can answer 429 to Gradle's HEAD requests while plain GETs work. Wait a minute and rerun the same build; Gradle keeps what it already downloaded. Do not route around it through other mirrors without Eddie's go. | Alien Protocol builds, Dec 13, 2026 (failed, then passed on retry 2) | 2026-12-13 |
| X3 | Renaming an app changes only what players see: keep storage keys, URLs, file names and the desktop save folder, or players lose progress. | Alien Sudoku → Alien Protocol, commit ff77092 | 2026-12-13 |
| X4 | When an upload key changes, grep every CI config (Codemagic, GitHub Actions) for the old key name; a stale reference signs with the wrong key and Play refuses the upload. | codemagic.yaml still named the retired key; fixed in commit 1f4dea7 | 2026-12-13 |
| X5 | Agent briefs: a rule in words is followed most of the time, not always (a sentence still landed in a machine-read field; an explicit P0 rule was still rated P1). Put must-hold rules in a script or the lead's own check, read agent output leniently, and judge brief changes on like-for-like eval runs (one run per case varies about 2 points in 40). | ALIEN-SUDOKU/live-ops/evals/RESULTS.md, Dec 13 runs v1 to v3 | 2026-12-13 |
