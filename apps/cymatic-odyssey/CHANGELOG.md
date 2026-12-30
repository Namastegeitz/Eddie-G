# Changelog

Every phase appends: what was built, what is stubbed, what is untested, and what couldn't be verified.

## Tuner and phone Bluetooth (2026-12-28)

Eddie's add-ons after P3: "a backscreen tuner with customizable frequencies" and "yes add the bluetooth plugin and build the tuner".

**Built**
- **Bluetooth from the Android and iPhone apps** (`@capacitor-community/bluetooth-le` 8.4.0, MIT, approved by Eddie). New `openNativeBluetooth` link in `apps/web/src/hardware/links.ts`: same service, characteristics, line framing and 180-byte pieces as Web Bluetooth (smaller pieces if the phone's MTU is small), each write confirmed before the next so pieces never arrive out of order; one close event on a dropped link; "Bluetooth is off" and "permission is off" messages. The plugin is loaded only inside the apps (a separate 16 kB chunk the website never downloads). Android: "Nearby devices" only on Android 12+ (`neverForLocation`), location only on Android 11 and older where the system needs it for any Bluetooth search; iOS: Bluetooth usage text. The Chamber page shows **Connect by Bluetooth** in the app; the capability panel reports it.
- **Tuner** (`#/tuner`, a new bottom tab and a Home tile):
  - **Listen**: microphone pitch to 0.1 Hz with the note and cents (A = 440, 432 or any value 400-480), a needle against the nearest target or note, "steady" and "held" badges, input level. Own pitch detector (`packages/core-audio/src/pitch.ts`): YIN with an FFT-based difference function (about 20 readings a second), plus a **bowl mode**: when a bowl's inharmonic partials fake a lower "virtual" pitch, the spectrum is checked and the bowl's real lowest partial is used.
  - **Pick up my bowl**: saves the median pitch of the last 2 s as "My bowl N" (and its strongest overtones in the log).
  - **Target lists**: your own lists (new, rename, duplicate, delete, add by typing or "add what I hear", paste or share as text) and built-in lists: the 30 styles' drive frequencies, the tradition frequencies (labelled Tradition, C-SOL-01, no benefits claimed) and notes A2-A5 following the reference pitch.
  - **Drone** with a **harmony helper** (pure-ratio second tone), through the one audio engine (master level, limiter, fades, FADE ALL). **Keep playing with the screen off**: routes the guarded output through an `<audio>` element with Media Session lock-screen controls (opt-in; `AudioEngine.setScreenOffPlayback`). **Keep the screen on** (Wake Lock).
  - **Send to the water**: the note moved by whole octaves into 5-1440 Hz, each with its simulated ripple size for your water depth, the octave nearest 8 mm suggested; play it on your chamber (20 %, 1.5 s fade-in, guarded), or open it in the simulator (`#/learn/simulator?f=`) or the Console (`#/play?f=`, new console deep link).
  - **Session log** of saved readings and bowls, copy as text or clear; kept only on the device (500 entries).
- Privacy policy, TRANSPARENCY, PLATFORM_LIMITS, DEPENDENCIES, store listing (description, what's new, permissions for the Data safety form), STEP-BY-STEP and README updated. App 1.4.0 (Android versionCode 5).

**Tests**
- Vitest 188 (was 153). New: pitch 20 (pure tones 30-1900 Hz within 1.5 cents, rich tone at its fundamental, bowl-like tones including one whose second partial is louder, silence and noise rejected, DC offset, speed, tracker steadiness, octave slips, bowl capture), tuner model 9 (built-in lists, never-say check, nearest target, share and paste round trip, damaged saves, water octaves and ripple sizes, harmonies, log text), native Bluetooth 5 (UUIDs and no-location init, 180-byte and small-MTU chunking in order, notification framing, one close, Bluetooth off), capabilities 1.
- Browser: `pnpm tuner:check` **25/25** with Chromium's fake microphone playing generated sounds: a bowl-like 213.4 Hz tone read as 213.4 Hz in bowl mode, saved by Pick up my bowl with overtones 213.4 / 578.3 / 1109.7 Hz; A4 440 Hz read as A4 +0 cents and +32 cents at A = 432; Hold; drone with harmony; screen-off route on; lock-screen title; FADE ALL stops the drone; lists add, paste and survive a reload; tradition label; 390 px layout; simulator and Console deep links; Send to the water plays on the simulated chamber. Bottom bar with 7 tabs fits 320-390 px. Earlier suites still pass: chamber 17/17, console 20/20, learn 9/9, audio 15/15.
- Android: the 1.4.0 project with the plugin compiles (`assembleDebug`); merged permissions checked with aapt2.

**Stubbed**
- Reliable screen-off playback **inside the installed apps** needs a native foreground-service audio plugin (add-on question).

**Untested**
- No real phone has used the Tuner's microphone or the app's Bluetooth with a real chamber. A real singing bowl hasn't been measured (only generated bowl-like tones).
- Screen-off playback on a real locked phone (Chrome on Android expected to work; iPhone browsers may pause).

**Couldn't verify**
- **The signed 1.4.0 Android release:** this build machine is new and the upload key (made earlier, sent to Eddie, never committed) isn't on it. A new key must not be made: Google Play would refuse updates signed with it. The website keeps the signed 1.3.0 installer until the key is back.

## P3 - Hardware and light (2026-12-14)

**Built**
- **Protocol v1** (`packages/core-protocol`): newline-delimited JSON over USB serial (115200 baud) and Bluetooth LE (custom GATT service, 180-byte chunks, device name `LightChamber-XXXX`). `validate()` normalizes every message and clamps every number to its range; refuses unknown types, bad colours, more than 4 tones and unknown light modes (there is no "strobe"). **Shared test vectors** (`vectors.json`, 20 cases) run in both the TypeScript tests and the firmware's C++ tests.
- **Light engine** (`packages/core-light`): Palette (slow drift), Frequency colour (log map over the drive range), **Octave Colour** (tone transposed up by octaves to 400-790 THz, then wavelength → RGB; labelled "artistic metaphor, not a physical equivalence"), Pattern-sync (n-fold LED groups), Left/right halves, Off. `LightEngine` runs **every pixel through the flicker guard** and crossfades scenes over ≥333 ms.
- **Chamber firmware** (`firmware/chamber-esp32`, PlatformIO, ESP32-S3 and classic ESP32): 4-voice synth (sine, triangle, soft square) with phase-continuous exponential glides, linear ramps, a **hard output ceiling** (0.8 FS, tanh knee) and the low-frequency cap; the drive-beat guard on every message; **3 s watchdog → 2 s fade to idle** (any valid message counts as proof of life; silent until the next `drive`); FastLED SK6812 RGBW at ≤60 fps with its own per-LED flicker guard and an LED current budget (2 A); optional NTC thermal cut (70 °C amplifier, 60 °C transducer, 5 °C hysteresis); USB serial and BLE. Ready-to-flash merged images (address 0x0) with SHA-256 sums.
- **App: Your chamber** (`#/chamber`): Connect by USB (Web Serial) or Bluetooth (Web Bluetooth), shown only where the browser has them; a **Simulated chamber** everywhere (same rules as the firmware). Shows the board, firmware and the chamber's own limits, a live status line, a **Watchdog test** switch, a drive test (log frequency slider plus a type-in box, level ≤60 %, waveform, optional second tone), the LED ring with a live guarded preview, the message log, and hardware safety links. FADE ALL sends `stop` with a 2 s fade.
- **Tone Studio → chamber**: "Send drive layers to the chamber" (pure and monaural drive layers become chamber tones, guarded before sending), and a **Drive bus device** picker (`setSinkId`) for the USB-audio path, with the drive bus mirrored onto its own output.
- Simulator: the "camera above, LED ring" view can use **your chamber's last LED scene** (a P2 stub, now done).
- **Drive range 5-1440 Hz** (Eddie's request; the spec said 5-200 Hz), one constant (`AUDIO.driveHz`) used by the safety core, Tone Studio drive bus, protocol, light engine, simulated chamber, firmware, Chamber page, simulator, Learn (dispersion chart now on a log axis to 1440 Hz) and the **Voyage console** (log slider 5-1440 Hz, ±10 buttons, a type-in box, and a note above 200 Hz: finer ripples, more shake needed, clearly audible). The beat guard, ceilings and ramps apply at every frequency.
- Docs: `docs/BUILD_GUIDE.md` (reference build, wiring diagram, pins, flashing three ways, connecting, calibration, the high range, troubleshooting), `docs/BOM.csv` (21 lines by part class, estimated price ranges, "verify current quote"; about $135-345), `docs/HARDWARE_SAFETY.md` (spec 3.3, builder checklist, compliance before selling). All three ship **inside the app** as offline pages (`public/hardware/`, generated by `pnpm hardware:pages`, checked in CI), linked from Your chamber, Build and Safety. Firmware README, DEPENDENCIES (ArduinoJson, FastLED, Unity, PlatformIO toolchain), PLATFORM_LIMITS, TRANSPARENCY updated.
- Website and desktop folder: firmware images, checksums and the hardware docs under `files/`; a new **desktop app icon** one-liner (`add-desktop-icon.ps1` for Windows, `add-desktop-icon.sh` for Mac/Linux) that opens the app in its own Edge/Chrome window; the full-folder scripts add it too.
- CI: a firmware job (native tests, both board builds) and the hardware-pages check. App 1.3.0 (Android versionCode 4).

**Tests**
- Vitest 153 (P2: 117). New: protocol 23 (one per vector, clamps, framing, chunking), light 7 (Octave Colour reference 440 Hz → 483.785 THz / 619.68 nm, hue monotonic over 5-1440 Hz, **property test: random scene changes every 50 ms for 20 s never exceed 3 transitions per second on any LED**, swatches), hardware 8 (simulated watchdog trip and fade, guard note, errors, client handshake and heartbeats, watchdog switch, quiet app → watchdog, FADE ALL, Studio mapping, drive range consistent across safety core, protocol and simulated chamber).
- Firmware native (`pnpm firmware:test`): 11 Unity tests: all protocol vectors, flicker-guard property (200 random runs), red stricter, drive guard (including 1440 Hz and a beat near 1400 Hz), synth ceiling, click-free glides, ramps, **watchdog fades within 2 s**, stop and thermal cut, replies, lights. Both board images compile (ESP32-S3 31 % flash, ESP32 40 %).
- Browser: `pnpm chamber:check` 17/17 (connect, tone, LED ring, **watchdog trips ~2.7 s after the heartbeat stops and the ring is dark 2 s later**, stays silent after resuming, guard on a 10 Hz beat, 1440 Hz typed with the high-range note, FADE ALL, disconnect, 390 px layout, hardware pages at 390 px, firmware links, simulator ring colours); `console:check` 20/20 (new: 1440 Hz and log slider); `learn:check` 9/9; `audio:check` 15/15.

**Stubbed**
- Wi-Fi WebSocket transport (an HTTPS page can't open `ws://` to a LAN device; waits for the native apps), WLED control, DMX (Tauri, P8), Philips Hue (ask first), signed OTA (ask first).
- Breath-sync and coherence-glow light modes (P6), projection mode with kaleidoscope (P5).
- The installed Android/iOS apps can't reach the chamber yet: they need a native Bluetooth LE plugin (add-on question).

**Untested**
- **No real ESP32 has run this firmware**, and no real serial or Bluetooth link has been opened: the P3 acceptance item "hardware test page works over Serial and BLE" needs Eddie's board. Everything else is verified against the native tests and the simulated chamber.
- The USB-audio drive path (`setSinkId`) with a real USB DAC; the PCM5102A wiring; LED level shifting; thermistor readings.
- The desktop icon scripts were checked for syntax and the Linux/Mac file layout, but not run on Windows or a Mac.

**Couldn't verify**
- How the water behaves from 200 to 1440 Hz: the ripple sizes are estimated from the dispersion relation (about 1 mm at 1440 Hz in 5 mm of water); onset levels up there are unmeasured.
- Web Serial availability on Chrome for Android (feature-detected; the button only shows where it works).

## P2 - Physics, simulator and Learn basics (2026-12-14)

**Built**
- `packages/core-physics` (spec 5):
  - **Bessel functions** J_n (integral form, trapezoid rule: matches scipy to 1e-15), J_n′, J_n″ and the zeros of J_n and J_n′ (incremental scanner, cached). The spec's nine j′ fixtures match **exactly to 3 decimals**.
  - **Bowl modes**: candidate (n, m) patterns for a drive frequency, bowl radius, depth and temperature (k_nm = j′_n,m / R within 3 %, closest first, each with its exactly-resonant drive frequency); ring count k·R/π; radial profiles for the simulator. A 150 mm bowl at 200 Hz (about 80 rings) works; the first search there takes about 0.35 s, later ones under 1 ms.
  - **Chladni's law** f = C·(m + 2n)^p with C fitted from one measured mode; square-plate nodal approximation; round-plate pictures (membrane approximation, labelled).
  - **N-wave superposition** ψ = Σ cos(k(x cosθ_j + y sinθ_j) + φ_j) and its symmetry (even N → N-fold, odd N → 2N-fold), the crystallographic restriction, and the **Symmetry Map** data for n = 2-12 (star polygons {n/k} and compounds, roses, bowl mode, N-wave, Chladni diameters, forcing ratios, console Atlas labels).
  - Dispersion fixtures (spec 5.2) still within 1 % at 10 and 30 mm.
- **Water simulator** (`apps/web/src/sim`, Learn → Water simulator):
  - WebGL2 fragment shader with analytic height, slope and curvature: bowl modes (up to 4 together, from a half-float lookup table of J, J′, J″) or an N-wave pattern (N = 2-12).
  - Two views: **on the wall** (caustics, 1/|det(I + D·H)|, for the projection chamber) and **camera above with an LED ring** (reflection of the ring's colours, for the reflection chamber).
  - Controls: drive, depth, bowl diameter, temperature, N, steepness, wall distance or ring angle, zoom, breathing rate, light colours (including the 30 style palettes), "Use my Studio drive" (reads the Tone Studio's drive layers and picks bowl modes or the predicted N-wave order).
  - **Safety Guardian on screen**: the standing wave is slowed to a breath of at most 0.5 Hz (brightness changes at most once a second, checked with `guardModulationHz`); the overall brightness runs through the flicker guard every frame, and switching view, source or modes fades through dark (≥333 ms) instead of jumping; full-screen "projection mode" caps contrast at 60 % and shows a warning; `prefers-reduced-motion` freezes the motion.
  - Always marked SIMULATION; candidates and numbers labelled Estimated with the spec's honesty note.
  - **Quality tiers** (High, Medium, Low, Lowest render scale) chosen from the measured frame rate to hold 30 fps; an fps readout on screen. **CPU fallback** (same model, same lookup table) when WebGL2 is missing.
- **Learn** tab: Water simulator, How big are the ripples (dispersion with an interactive chart: three depths, validated colours, crosshair tooltip, the spec's table), Bowl modes (candidate pictures), Chladni's law (prediction table, square and round plates), **Symmetry Map** (n = 2-12 side by side, crystallographic restriction, your console Atlas entries for that symmetry, labelled Measured), Binaural vs monaural, **What the science says** (every graded claim with grade, evidence summary, our wording and sources; ungraded ones hidden).
- Navigation: Learn tab added; Styles and Shows share one **Library** tab with a switch. Home has Simulator and Tone Studio tiles.
- App 1.2.0 (Android versionCode 3); store listing and screenshots include the simulator.

**Tests**
- Vitest 117 tests in total (new: core-physics 27: Bessel references and the spec fixtures, zeros, bowl candidates and resonances, large-bowl case, Chladni, N-wave rotations for N = 2-12, star polygons, rose petals for n = 2-12, Symmetry Map; simulator model 8: analytic gradient and Hessian against finite differences for N-wave and bowl modes, lookup table against the exact field, slope normalization, shading range, projection contrast cap, CPU renderer, shader formulas in step; Learn: shown claims pass the never-say rules).
- Browser (`pnpm learn:check`): the WebGL2 shader compiles and runs (60 fps at 390 × 844, quality High, in headless software rendering without a GPU); SIMULATION mark visible; **the rendered picture's brightness, filmed for 9 s through a view switch, made at most 2 transitions in any second (limit 3)**; CPU fallback with WebGL off (60 fps at reduced resolution); every Learn and Library page at 390, 820 and 1440 px without horizontal scroll or errors.

**Stubbed**
- WebGPU: not used. WebGL2 covers every current browser; the spec's "WebGPU when available" is left for later.
- The LED ring in the reflection view is a fixed three-colour ring; it follows the real ring's state once the light engine exists (P3).
- The Symmetry Map's "your Atlas" reads the console's simple pattern log; the camera Atlas arrives in P5.

**Untested**
- **≥30 fps on a mid-range phone** (the P2 target): not measured on a real phone. Headless software rendering at phone size holds 60 fps at the top tier, and the on-screen fps readout plus the automatic tiers are there for a real check.
- Real bowls: no pattern here has been compared with water yet (P5 calibration).

**Couldn't verify**
- How closely the "camera above" view matches a real ring-lit bowl; the geometry (ring angle and width) is a reasonable guess until it is filmed.

## P1 - Audio (2026-11-29)

**Built**
- `packages/core-audio`: the audio engine (spec 4).
  - **Oscillator bank** (`dsp.ts`): sample-accurate and phase-continuous (each oscillator integrates its own frequency), up to 8 layers, the same code in the AudioWorklet and in the Node tests. Per layer: bus (listen / drive / both), mode (pure, binaural, monaural, isochronic, bilateral), carrier, beat or rate, waveform (sine, triangle, soft square), level, pan, glide (linear, exponential, ease), slow swell (≤0.5 Hz), ratio lock, mute, solo.
  - Binaural L = carrier − Δ/2, R = carrier + Δ/2 (carrier 100-1000 Hz, Δ 0.5-30 Hz); monaural beats summed in both channels; isochronic raised-cosine gates (duty 40-60 %, edges ≥5 ms).
  - **Hemispheric Alternation suite**, labelled "experiential audio modes" (claim C-HEMI-01, grade D, no hemisphere-sync claim): a. Ear Swap (offset swaps L↔R every T s with an equal-power crossfade), b. Bilateral Pulse (soft tone or pink noise, one side at a time, 0.5-1.5 Hz), c. Rotating Field (0.05-0.2 Hz; HRTF panner on headphones, equal-power stereo otherwise), d. Hemisphere Split → Convergence (3:2 left, 5:4 right, gliding to unison).
  - **Buses**: LISTEN (stereo), DRIVE (mono, to the transducer), SPATIAL (to the HRTF panner). Each ends in a stereo-linked look-ahead limiter (threshold −2 dBFS, provably no overshoot) and the −1 dBFS hard clip; the browser graph adds a final limiter after routing.
  - **Safety Guardian in the audio path**: master starts at −18 dBFS (max −6), fades ≥2 s in / ≥3 s out, FADE ALL in 2 s, every parameter change ramped ≥20 ms, drive tones 5-200 Hz, a **live drive-beat guard** on the frequencies playing right now (glides included; second tone to 10 % when the drive or water beat is 3-60 Hz, unless Lab mode), isochronic rate on the drive bus clamped to 3 Hz, a low-frequency drive cap (below 20 Hz the level falls in proportion; new `driveLowFrequencyCap` in core-safety), binaural and bilateral never on the drive bus.
  - **Headphone Check** (left-only and right-only cues in random order; pass, swapped, mono/speaker, missed). Binaural and hemispheric layers stay muted until it passes.
  - **Ratio Composer** maths: just ratios, equal temperament from A4 (440, 432 or custom 400-480 Hz), harmonic series, chord names, note names with cents, beat rates between near-unison partials. Tradition bank 174-963 Hz (labelled Tradition, no benefit text) and a 7.83 Hz preset (claim C-SCH-01).
  - Browser engine (`engine.ts`): AudioWorklet node, routing (listen / drive / both / split), HRTF rotation, output-device choice where the browser has `setSinkId` + `selectAudioOutput` (feature-detected), offline rendering for tests.
- `packages/core-physics` (early, for the composer): dispersion solver (spec 5.2, σ(T)) and drive-pattern prediction for one or two drive tones, labelled Estimated with the spec's honesty note.
- **Tone Studio** page (new Studio tab): Start/Stop, master level, output routing, Lab mode behind a warning, live flicker-guard note, session-length reminders at 30/60/90/120 min, headphone and "not while driving" notices, Headphone Check, presets (basics, Hemispheric Alternation, water drive, resonance, tradition), the layer editor, reference pitch, the Ratio Composer (Lissajous figure, beat rates, predicted water pattern; a drive chord moves down whole octaves into 5-200 Hz) and a Learn section with claim IDs. The old Play tab is now "Console".
- App 1.1.0 (Android versionCode 2): rebuilt APK and Play bundle with the Studio, store listing and screenshots updated (6 per device).

**Tests**
- Vitest, 94 tests (35 new audio, 12 new physics): every channel within ±0.01 Hz (pure, binaural L/R with exact Δ, stacked binaural, monaural, drive), click-free glides and mid-stream changes (frequency, level, pan, mute, mode, waveform), isochronic edges, 8 hot layers and 400 random spiky sequences never above the limiter threshold, fade times, master ceiling, live drive-beat guard (static, Lab, during a glide), LF cap, gating, cue, all four hemispheric modes, composer maths, ratio locks, every preset; dispersion fixtures (all 9 spec rows within 1 % at 10 and 30 mm).
- Browser (`pnpm audio:check`, headless Chromium): the **real AudioWorklet through the whole graph in an OfflineAudioContext** measured 197.00000 / 203.00000 Hz (±0.01 Hz), Δ 6.000000, drive 36.00000 Hz, 8 hot layers at −2.00 dBFS, click-free glide, HRTF rotation on both ears, gating; Tone Studio at 390 px: Headphone Check flow, preset, Start, FADE ALL, live guard note on 40 + 50 Hz, no horizontal scroll, no page errors.

**Stubbed / not in P1**
- Live Instrument Follow (mic pitch detection, spec 4.10) and Music-to-Water (spec 4.11) are not built yet; the spec's P1 list doesn't include them. Suggest P2/P6.
- A separate output device per bus (listen on headphones and drive on a USB interface at the same time) needs two audio contexts; P1 has one device plus routing. The USB-audio drive path is P3 with the hardware.

**Untested**
- Real headphones, real phones and real exciters: nothing in P1 was listened to by a person; everything was measured. iOS Safari and the Capacitor apps weren't run.
- `selectAudioOutput` exists only in some desktop browsers; the button is hidden elsewhere.

**Couldn't verify**
- Whether the Ear Swap crossfade (each ear briefly hears both tones, which beat at Δ) is pleasant; it is equal-power by measurement.
- CI on GitHub still gets no runner (account Actions settings); all checks pass locally.

## Phone app, store builds and public link (2026-11-27, ahead of P8 at Eddie's request)

Eddie asked to have the project on his phone, built for the iOS and Android app stores, with a public link that works on other phones and tablets, and a folder on his desktop. Audiorective (P1 add-on checkpoint): skipped, revisit only if needed later.

**Built**
- **The Voyage console now runs through the Safety Guardian.** `packages/core-safety` is bundled for the browser (`pnpm console:safety`, checked in CI with `--check`) and injected into `console/index.html`. Volume starts at −18 dBFS (slider max −6 dBFS), fades in over 2 s and out over 3 s (Stop) or 2 s (FADE ALL), a hard ceiling at −1 dBFS follows the limiter, two tones that beat at 3-60 Hz (drive or water beat) get the second tone at 10 % unless Lab mode is switched on behind a warning, pulses are capped at 3 per second, drive tones stay in 5-200 Hz, and the preview and style thumbnails carry a SIMULATION mark. A guard note under the controls says what the guard is doing. This resolves the console conflicts in ARCHITECTURE_NOW §6 (fade 0.4 s, limiter −6 dB, pulse 4/s, missing watermark); the water-beat styles still need re-tuning (P1/P2).
- Deep links into the console (`#style=S05`, `#show=genesis`): the style or show is set up, and audio still starts only when you press Start.
- **App hub** (`apps/web`): Home, Play (the console in a same-origin frame that keeps playing while you browse; FADE ALL reaches it), 30 styles with filters and a page each (wall, water and 3D-render pictures, signal with Setting/Estimated labels, parts, guard status), 15 shows with a page each (video preview, timeline with guarded steps), Build (manual, five models, all downloads, desktop-folder commands), Safety and science, Install and share (home-screen steps, share link, capability table). Hash routes, relative paths, offline service worker that never intercepts downloads, skipped inside the native apps.
- Media for phones (`apps/web/scripts/build_media.py`, 5.3 MB): every simulated picture has a burned-in SIMULATION badge, renders say 3D RENDER. New app icon (a drawn standing-wave lattice, not a picture of water), maskable icon, social preview card.
- Privacy policy and support pages (`/privacy/`, `/support/`), both scanned by the claims linter. The privacy policy says the app collects nothing; it should get a quick review before store submission.
- **Android and iOS apps** (`apps/mobile`, Capacitor 8.6.3, MIT): `com.eddieg.cymaticlightchamber` 1.0.0, Android target SDK 36, release signing from a git-ignored `keystore.properties`. Built here: a signed APK and Play bundle (AAB), signature verified with apksigner. New upload key generated and delivered to Eddie, never committed. iOS: Swift Package Manager project plus `codemagic.yaml` (repository root) that builds and uploads to TestFlight on a cloud Mac.
- Store kit (`store-launch/`): `STEP-BY-STEP.md` (phones today, Google Play G1-G7, App Store A1-A8), `LISTING.md` (names, descriptions, keywords, categories, privacy/data-safety and content-rating answers, review notes), screenshots from the real app at 1290 × 2796, 2064 × 2752 and 1080 × 1920, Play feature graphic and icons, all claims-linted.
- **Public link** on GitHub Pages (`gh-pages` branch, new `cymatic-light-chamber/` folder only, assembled by `store-launch/publish_site.py`): the app plus `files/` (manual, sourcing guide, all zips, 15 videos, the APK).
- **Desktop folder**: one command (Mac `get-desktop-folder.sh`, Windows `get-desktop-folder.ps1`) builds "Cymatic Light Chamber" on the Desktop with 51 files in six numbered folders; re-running fetches only what's missing. The Mac/Linux script was tested end to end against a local copy of the site.
- Tests: 47 Vitest tests (adds console wiring, app data and router tests: 12 guarded styles and 52 guarded show steps, every picture present), `tests/console_guard.cjs` (18 browser checks of the console's fades, beat guard, Lab mode, ceiling and FADE ALL; `pnpm console:check`), app screenshots at 390 × 844, 820 × 1180 and 1440 × 900 with no horizontal scrolling and no console errors.

**Stubbed**
- Native features (BLE, haptics, keep-awake, background audio, camera) are not in the apps yet (P8). The screen can sleep during a long show.

**Untested**
- The Android app on a real phone or emulator (built and signature-checked only). The iOS app has not been built (needs Codemagic's Mac and Eddie's Apple account).
- The Windows desktop-folder script (no PowerShell here). Real iPhone Safari and Android Chrome installs of the PWA.
- External links inside the native apps should open the system browser (Capacitor's default); not checked on devices.

**Couldn't verify**
- Store acceptance: nothing has been submitted (needs Eddie's accounts and his go-ahead).
- Maven Central rate-limits this container (HTTP 429); Android builds here use Google's Maven Central mirror through a machine-local Gradle init script, which is not part of the project.

## P0 - Audit & scaffold (2026-11-27)

**Built**
- `docs/ARCHITECTURE_NOW.md`: audit of the existing project (Python generator, console, styles/shows, Bambu/Blender/video tools), how STLs are made, what the spec can reuse, what's fragile, and the conflicts with the new rules.
- pnpm monorepo inside `apps/cymatic-odyssey/` (`apps/web`, `packages/*`), TypeScript base config, Vitest.
- `packages/core-safety`: Safety Guardian skeleton. Flicker guard (transition budget, ≥333 ms fades, stricter red), periodic-modulation clamp (3-60 Hz → 3 Hz), drive-tone beat guard (limit / shift / lab policies, plus a stricter check of the Faraday half-beat), audio limits (−18 dBFS master, ≥2 s / ≥3 s fades, −1 dBFS hard clip, frequency and binaural ranges), FADE ALL fan-out. 23 tests, including 400 randomized property sequences.
- `packages/content`: seeded claims register (21 claims, sources from spec §17), approved phrase bank, never-say list, and `pnpm claims:lint` (fails on hits; per-line allowlist with reasons). It passes on the current repo; a planted claim makes it fail.
- `packages/core-protocol`: v1 message types and envelope check. `packages/core-geometry`: legacy adapter that exposes the Python generator's 355 looks and 30 styles.
- `apps/web`: React 19 + Vite 8 PWA shell: startup safety notice, always-visible FADE ALL, six mode cards labelled with their phase, runtime capability check with device role, existing-library summary.
- `docs/TRANSPARENCY.md`, `docs/PLATFORM_LIMITS.md`, `docs/DEPENDENCIES.md` (generated by `tools/deps_report.py`), `requirements.txt`.
- CI: `.github/workflows/cymatic-light-chamber-ci.yml` runs the Python tests, a generator smoke test, type-check, Vitest, the claims linter and the web build.
- `tools/generate.py --no-package` so smoke runs can't overwrite the committed zips.

- **Manual v2** (`docs/CYMATIC_ODYSSEY_Manual.pdf`, 77 pages, about 18.6 MB, was 37 pages). Eddie asked for a more detailed, high-resolution manual. Adds a "how to read this manual" page, a contents page, a quick start, a wavelength chart, 7 assembly-step pages rendered in Blender from the real STLs (the parts added in each step are highlighted), Bambu Lab printing, an annotated console guide, one full page per style and per show (with the flicker-guard status of every style and show step), troubleshooting, a glossary and a file index. Every picture carries a burned-in mark: **SIMULATION**, **3D RENDER** or **REAL FOOTAGE** (frames from Eddie's own jar test). Numbers are tagged ESTIMATED. Builders: `docs/manual/build_assets.py` (pictures into the gitignored `docs/manual/hires/`), `docs/manual/diagrams.py` and `docs/manual/build_manual.py`. The v1 picture folder `docs/manual/img/` is removed because nothing uses it now.
- Every page was checked by machine for content running into the footer (none does), and all 77 pages were checked by eye on contact sheets.
- `tools/blender/cymatic_blender.py --stage 1-7`: builds the chamber up to one assembly step and highlights that step's new parts; adds the four support posts to the model.

**Stubbed**
- `packages/core-audio`, `core-physics`, `core-light`, `core-session`, `core-cv`, `ui-kit` (status exports only).
- `apps/desktop`, `apps/mobile`, `firmware/chamber-esp32`, `supabase` (READMEs describing their phase).
- The FADE ALL button logs and notifies listeners, but no real output is registered yet (there's no audio or light engine until P1/P3).

**Untested**
- No real device or browser matrix runs (PLATFORM_LIMITS "verify" cells). The web shell was checked only as a headless Chromium screenshot at three viewport sizes.
- The red-flash rule is a design choice (1 transition per second, 5 % threshold); it isn't calibrated against a published red-flash standard yet.

**Couldn't verify**
- **CI on GitHub.** Both jobs of the new workflow fail in about 3 seconds without ever getting a runner (no logs exist). The same happens to every workflow run in this repo since Nov 17 (Alien Sudoku too), while GitHub Pages deploys still succeed. That points to the account's Actions settings or billing (minutes or spending limit), not to the code. Every CI step passes when run locally.
- Whether the inherent f/2 oscillation of a single-tone Faraday pattern counts as hazardous flicker (needs a photodiode measurement in P5).
- The §17 source links were copied from the spec, not re-opened.
- The installed plugin: Eddie approved `frontend-design`; enabling it happens on his side (install card shown). `Security Guidance` was deferred to P7/P9 at his choice.
