# <App name>: live ops runbook

For the live-ops crew (skill `live-ops-crew`). Keep it true: the crew acts on what this file says.

## Where it is live
| Platform | Store / URL | Track | Version (build) | Since |
|---|---|---|---|---|
| Android | Google Play `<package id>` | internal / closed / production | x.y.z (versionCode N) | date |
| iOS | App Store `<bundle id>` | TestFlight / production | | |
| Web | <URL> | public | | |
| Desktop | <store or download page> | | | |

## Signals: where problems show up
| Source | On? | How the crew reads it |
|---|---|---|
| Crash reporting (Sentry / Crashlytics) | | connector, API token, or exports Eddie sends |
| Store vitals (Play Android vitals, App Store crashes) | | screenshots or CSV from Eddie |
| Reviews | | screenshots or CSV from Eddie |
| Player reports (in-game, email, bug board) | | |
| Web smoke test | yes | `node .claude/skills/live-ops-crew/scripts/smoke_web.mjs <URL>` |

## Switches: turn a broken part off without a release (Eddie's go first)
| Key | Default | Effect when changed | Where to change it |
|---|---|---|---|

## Reproduce and test
- Unit: `<command>` · End to end: `<command>`
- Repro helpers (mock store, mock ads, debug flags):

## Release
- Steps: `<project>/CLAUDE.md` → Release. Android: skill `android-play-release`.
- Last numbers uploaded: Android versionCode N; iOS build N.
- Roll back: Play Console → Halt rollout; App Store → Pause phased release; then a higher build.

## Owner-only (Eddie)
Store consoles, Remote Config changes, signing keys, replies to players, money.

## Gaps (to-dos that make the crew blind)
-
