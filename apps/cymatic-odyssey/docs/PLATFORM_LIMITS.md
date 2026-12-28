# Platform limits

What each platform can and can't do. The app doesn't rely on this table: `apps/web/src/capabilities.ts` feature-detects every capability at runtime (never from the browser name), and the UI reads the result. This table is the expectation; **"verify"** marks cells nobody has tested on a real device yet.

| Capability | Chrome/Edge desktop | Safari macOS | Android Chrome (PWA) | iOS Safari (PWA) | Tauri desktop (P8) | Capacitor iOS/Android (P8) |
|---|---|---|---|---|---|---|
| Web Audio multi-tone / binaural | Yes | Yes | Yes | Yes | Yes | Yes |
| Choose audio output device (`setSinkId`) | Yes | No (verify) | Partial | No | Windows (WebView2) likely yes; macOS/Linux need a native audio route (verify) | Native plugin |
| Web Serial | Yes | **No** | Verify (recent versions only) | **No** | Native serial via Rust | n/a |
| Web Bluetooth | Yes | **No** | Yes | **No** | Native | Native BLE plugin |
| Reach LAN devices (WLED / ESP32 over `http://`, `ws://`) | Blocked from an HTTPS page (mixed content) | Blocked | Blocked | Blocked | Yes, native HTTP/WS | Yes, native HTTP |
| Camera (`getUserMedia`) | Yes | Yes | Yes | Yes | Yes | Yes |
| Vibration / haptics | Vibration API | No | Vibration API | No | n/a | Haptics plugin |
| Long sessions with the screen locked | n/a | n/a | May pause | **Likely pauses** | Yes | Background-audio mode |
| Screen Wake Lock | Yes | Verify | Yes | Verify | Yes | Keep-awake plugin |

## What this means in the product

- **iPhone / iPad in the browser:** listener (Silent Sound Bath), remote viewer, Lab and Forge. **Not** a chamber controller; the app says so on the "This device" panel. Hardware on iOS goes through the Capacitor app (BLE) or a desktop/tablet hub.
- **Phones with the OS "Mono Audio" accessibility setting on** collapse binaural beats into monaural. The Headphone Check (P1) catches this and keeps binaural modes off until it passes.
- **LAN gear (WLED, ESP32 over Wi-Fi)** can't be reached from the hosted HTTPS web app; use the desktop or mobile build, BLE, or USB serial.

## Chamber hardware (P3)

- **Chamber page** (`#/chamber`): the Connect buttons appear only where the browser has the API (feature-detected): **Connect by USB** needs Web Serial, **Connect by Bluetooth** needs Web Bluetooth. Every browser gets the **Simulated chamber**.
- **Chrome / Edge on a computer:** USB and Bluetooth. **Chrome on Android (the website):** Bluetooth; USB only on recent versions (verify). **iPhone / iPad:** neither.
- **The installed Android and iPhone apps (Capacitor WebView) have no Web Bluetooth or Web Serial**, so from app 1.4.0 they connect through the native plugin `@capacitor-community/bluetooth-le` (approved by Eddie, MIT, free). Same service, characteristics, framing and 180-byte pieces (smaller if the phone's MTU is smaller), writes confirmed one at a time. Android 12+ asks only for "Nearby devices" (`neverForLocation`); Android 11 and older need location permission for any Bluetooth search (the app never reads location). iOS shows the Bluetooth permission text from `Info.plist`. USB stays computer-only. App 1.3.0 and older (no plugin) still show the "use Chrome" note. Not yet run on a real phone with a real chamber.
- **USB-audio drive path:** the Tone Studio's *Drive bus device* uses `AudioContext.setSinkId` (Chrome/Edge on a computer). Device names appear only after microphone permission ("Show device names"); without it the list shows numbered outputs.
- **Wi-Fi to the chamber:** not built. A page served over HTTPS can't open `ws://` to a LAN device (mixed content), so Wi-Fi control waits for the native apps.
- Not verified on real hardware: no ESP32 has run this firmware yet. The protocol, guard, watchdog and synth are verified by native C++ tests, both board images compile, and the app is verified end to end against the simulated chamber in a browser test (`pnpm chamber:check`).

## Tuner (Dec 2026)

- **Microphone:** `getUserMedia` with echo cancellation, noise suppression and auto-gain turned off (they bend the pitch). Feature-detected; without it the lists, drone and water tools still work. The installed apps declare `RECORD_AUDIO` (Android) and `NSMicrophoneUsageDescription` (iOS); the WebView asks the first time.
- **Pitch range** 25-2000 Hz, about 20 readings a second from an 85 ms window. Phone microphones roll off below about 80 Hz, so very low notes may read an octave high. Verified with recorded test tones through Chromium's fake microphone (bowl-like 213.4 Hz read to ±0.1 Hz; A4 440 Hz read as A4 +0 cents), not yet with a real bowl and phone.
- **Screen-off drone:** "Keep playing with the screen off" sends the guarded output through an `<audio>` element and sets Media Session lock-screen controls. Expected to keep playing in **Chrome on Android**; **iPhone browsers** may still pause when locked; **inside the installed apps** the WebView may keep playing for a while but Android can stop it, because reliable background playback needs a native foreground service (an add-on question). Not verified with a real locked phone.
- **Keep the screen on** uses the Screen Wake Lock API where present (Chrome, Safari 16.4+).

## Water simulator (P2)

- Uses **WebGL2** (all current browsers, iOS 15+). Without it, a CPU renderer draws the same model at lower resolution.
- **WebGPU** is not used yet.
- Quality tiers lower the resolution automatically until the frame rate holds 30 fps; the fps shows on screen. Not yet measured on real phones.

## Audio engine (P1)

- Needs Web Audio with **AudioWorklet** (all current browsers, iOS 14.5+). Without it the Studio says so and stays off; the Voyage console still works.
- **Output device choice** shows only where the browser has both `AudioContext.setSinkId` and `navigator.mediaDevices.selectAudioOutput` (some desktop browsers). Elsewhere the system output is used.
- **Rotating Field** uses an HRTF `PannerNode` when the Headphone Check has passed, otherwise equal-power stereo panning.
- Phones with **Mono Audio** on fail the Headphone Check ("both the same"), so binaural and hemispheric modes stay off.
- Not verified on real devices yet: iOS Safari's AudioWorklet timing with the screen locked, Android WebView in the Capacitor app.

## Runtime checks implemented (P0)

Web Audio, AudioWorklet, `setSinkId`, Web Serial, Web Bluetooth, LAN access (https vs native shell), camera, vibration, Wake Lock, WebGL2, WebGPU, OffscreenCanvas, installed-PWA. Unit tests cover an iOS-like, a Chrome-desktop-like and a native-shell environment, and confirm that the user-agent string is never read.

## Native apps (built Nov 2026, ahead of P8)

`apps/mobile` wraps the same web build with Capacitor 8 for Android and iOS. From 1.4.0 the one native feature is **Bluetooth LE to the chamber** (`@capacitor-community/bluetooth-le`); haptics and native background audio are not added yet, so the table's Capacitor column still partly describes what P8 will add. The 1.4.0 Android app compiles with the plugin (debug build here, merged permissions checked); the signed 1.4.0 release waits for the upload key. The Android app was built and signature-checked here but not run on a device; the iOS app is built on a cloud Mac (Codemagic).

## Not verified yet

Nothing in this table has been checked on physical devices in P0. Real-device runs come with Playwright (P8, plugin question at that checkpoint) and with Eddie's own phone/tablet testing.
