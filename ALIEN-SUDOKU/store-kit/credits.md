# Credits and rights

Every asset must allow commercial use in app stores. ⚠️ = needs the owner's action before release.

| Asset | Source | License / rights | Status |
|---|---|---|---|
| Glyph art (10 lineups, 90+ aliens) | Drawn as SVG for this game (AI-assisted) | Original work of the game | ✅ |
| Music (12 songs) and sound effects | Synthesized in code at play time (`src/audio/`) | Original work of the game | ✅ |
| Living cosmos (the animated sky, planets, UFO and ground, 1.4.0) | Drawn in code at play time by the game's own WebGL / Canvas2D engine (`src/scene/deepfield/`) | Original work of the game | ✅ |
| Six space backdrops (`public/space/`, all 30 cuts) | Rendered by the same engine with `tools/plates/render-plates.mjs` (1.4.0). They replace the prototype's photos of unknown origin, which are no longer in the game or the repository | Original work of the game | ✅ |
| Fonts: Orbitron, Space Grotesk, Audiowide, Black Ops One, Bungee, Cinzel, Creepster, Exo 2, Fredoka, Quicksand | Google Fonts via Fontsource | SIL Open Font License 1.1 | ✅ (credit in Settings → About) |
| App icon, store graphics | Made from the game's own glyphs and backdrops | Original work of the game | ✅ (store graphics rebuilt from the engine backdrops in 1.4.0) |
| Capacitor, Electron, Vite and the other libraries | Open source | MIT / Apache-2.0 / BSD | ✅ |
| Sentry SDK | Sentry | MIT | ✅ |
| Firebase Crashlytics and Remote Config SDKs, Capawesome plugins | Google, Capawesome | Apache-2.0 / MIT | ✅ |
| Google Mobile Ads SDK, UMP | Google | Google's SDK terms | ✅ |

To do in the game: Settings → About lists only two fonts today; expand it to all ten.

The old photo backdrops (1.0.0 to 1.3.0) remain in the git history only. Builds from 1.4.0 on
do not contain them.
