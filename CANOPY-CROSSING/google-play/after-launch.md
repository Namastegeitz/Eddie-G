# After launch

## Updates

1. Claude changes the game; tests run; you say go.
2. Raise the version when players should notice (`python3 tools/set_version.py 1.0.1`); the build number goes up by itself.
3. Run **Canopy Crossing release builds**, upload the `.aab` to **Production** with release notes, and use a **staged rollout**: 5% > 20% > 50% > 100%, a day or more each, moving on only while Play vitals stay healthy (crash rate under 1.09%, ANR rate under 0.47%). Halt the rollout if they don't. Full plan: `apps/CANOPY-CROSSING/store-kit/release-plan.md`.
4. Remote switches can turn a shipped feature off without an update (`apps/CANOPY-CROSSING/docs/REMOTE_CONFIG.md`). The switch file goes on the same GitHub Pages site as the policy pages (`https://namastegeitz.github.io/Eddie-G/canopy-crossing/config.json`), but it isn't published there yet; until it is, the game simply uses its built-in settings.

## Seasons and the Expedition Pass

Each season needs its own Play product, created **before** it starts
(`in-app-products.md`). The last season in the game ends **31 Jan 2027**: decide
the next ones before launch.

## Dates to watch (from Google's policy deadlines page, checked 14 Dec 2026)

| Date | What | Canopy Crossing |
|---|---|---|
| 1 Feb 2027 | Trader status must be declared (new accounts: at sign-up) | Done in step 1 |
| 1 Feb 2027 | Updates must support 16 KB memory pages | Done (checked on every build) |
| 15 Feb 2027 | Memory-use limits for games (P90 thresholds) start to affect visibility | Watch Android vitals > Memory after launch |
| 1 Mar 2027 | Trader details shown on Play in the EU and UK | Your name, address, phone, email visible |
| ~31 Aug 2027 | Next target API (37) expected (not yet announced) | Claude updates the export presets |
| 31 Aug 2027 | Play Billing Library 9 becomes the minimum (8 no longer accepted) | Already on 9.1 (fine until 31 Aug 2028) |

## Day to day

- **Reviews**: reply in Play Console (Ratings and reviews). Be brief and kind.
- **Refunds**: players can ask Google Play for a refund within 48 hours of buying; after that they write to you, and you can refund from Play Console > Order management. The game keeps what a refunded purchase unlocked (it doesn't check for refunds), which is usual for small games; tell Claude if refunds are ever abused.
- **Policy emails**: read every email from Google Play. Most problems can be fixed by an update or an answer within the deadline they give.
- **Vitals**: Play Console > Android vitals shows crashes and ANRs from Google's own reports, even without crash reporting in the game.
- **Bug reports**: testers and players can use the launch page; Claude reads it at the start of each session.
