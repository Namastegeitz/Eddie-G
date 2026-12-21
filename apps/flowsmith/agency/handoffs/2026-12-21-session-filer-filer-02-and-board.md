# Filer 0.2, backend records and the agency board
session: session_01QbbmFNXbSLjFjc9qEGyB4h (FLOWSMITH Filer, relay and albums)
when: 2026-12-21 (UTC)

## Did
- Filer 0.2 (commit 4852809): album zips and album packs in Downloads are read and filed by themselves; the Desktop holds
  only album folders, song folders and songs (0.1's notes are moved behind the scenes on start); relay instructions
  (routes, now-making, rule, assign, adopt) and records (manifest, routes, pack, intake, settings).
- Relay Edge Function v2 deployed; migration 0003 views (flowsmith_albums, _takes, _song_list, _packs, _intake,
  _messages, _deliveries, _events, _audit, _devices) applied. Skill .claude/skills/flowsmith-filer.
- Sent Ed FLOWSMITH-Filer.zip (STEP 1). Queued the Album 3 song list on the relay (msg_mxwcgkiuJkob6bkd, 15 titles
  from the v2 pack) for the filer to pick up once it runs 0.2.
- This board (agency/board.json, npm run board), handoffs, skill .claude/skills/agency-comms.

## Verified
- npm test all green: filer 176, relay 78 (SIMULATED Desktop and relay), plus every other suite.
- Live relay: DESKTOP-K0OLADP connected at 2026-12-21 03:45 UTC, still filer 0.1.0, 1 song filed (the Album 5 test
  tone), 3 skipped. No album manifest in the backend yet: Albums 1-3 filed on the Desktop = 0.

## Open
- Ed hasn't installed 0.2 yet (Q1). The Album 1/2 zips' contents are unknown (songs or only prompts).
- Owner token owner2 expired 2026-12-21 02:39 UTC: mint a new one (skill flowsmith-filer, step 1) before relay commands.

## Next
- When Ed says "updated": check flowsmith_devices shows 0.2.0 and msg_mxwcgkiuJkob6bkd is done; then STEP 2 (zips and
  packs into Downloads), then owner.mjs report and the generated / downloaded / filed table (Q3).
- Q6: Album 3 into data/christmas-albums.json; give Ed Track 9's download click, then Track 10's exact prompt.
- Q7: Album 4's 15 prompts per D-2026-12-20-a4.

## For Ed
- STEP 1 is still open: install the filer update (the zip in the chat), then reply "updated".
