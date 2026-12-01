# Air Fryer Music Box on phones (iPhone, iPad, Android)

Three ways to put it on a phone. They all run the same code (`dist/www`,
built by `node scripts/build_web.mjs`).

| Way | Works on | What you need | Offline | Store |
|---|---|---|---|---|
| **1. Browser + Add to Home Screen** | iPhone (Safari, iOS 14.5+) and Android (Chrome 87+) | `dist/www` on any HTTPS site | yes, after the first visit | no |
| **2. Android app** (`mobile/android`) | Android 7.0+ | Android Studio on a PC, or the GitHub build | yes | Google Play (optional) |
| **3. iPhone / iPad app** (`mobile/ios`) | iOS 15+ | a Mac with Xcode, or the GitHub build + an Apple Developer account | yes | App Store / TestFlight |

## 1. Browser (fastest)

1. Upload `dist/www` to any HTTPS static host (GitHub Pages, Netlify,
   Cloudflare Pages, surge).
2. Open the link on the phone once.
   - **iPhone (Safari):** Share > **Add to Home Screen**.
   - **Android (Chrome):** tap the app's own **Install app** button, or menu > Install app.
3. It opens full screen with its own icon and plays with no connection.

The single file `dist/air-fryer-music-box.html` also plays in any phone
browser (send it to yourself and open it), without the install or offline parts.

## 2. Android app

On a PC with [Node 22+](https://nodejs.org) and [Android Studio](https://developer.android.com/studio):

```
cd apps/air-fryer-music-box/mobile
npm ci
npm run sync              # builds dist/www and copies it into both apps
npx cap open android      # opens Android Studio
```

Plug in the phone (USB debugging on) and press **Run**, or
**Build > Build App Bundle(s) / APK(s) > Build APK(s)** and copy
`android/app/build/outputs/apk/debug/app-debug.apk` to the phone.

**Google Play:** make an upload key once and keep it safe (Play needs the same key for every update):

```
keytool -genkeypair -v -keystore upload.jks -alias upload -keyalg RSA -keysize 2048 -validity 10000
```

Then create `mobile/android/keystore.properties` (it's git-ignored):

```
storeFile=/full/path/to/upload.jks
storePassword=...
keyAlias=upload
keyPassword=...
```

`npm run android:release` writes the signed `.aab` to
`android/app/build/outputs/bundle/release/`. Upload it in
[Play Console](https://play.google.com/console) to Internal testing first.

## 3. iPhone / iPad app

On a Mac:

```
cd apps/air-fryer-music-box/mobile
npm ci
npm run ios:open        # builds, copies, opens Xcode
```

In Xcode: the **App** target > Signing & Capabilities > pick your Team (a free
Apple ID runs it on your own phone for 7 days; the $99/year Apple Developer
Program is needed for TestFlight and the App Store). Plug in the iPhone and press **Run**.

## Builds on GitHub

`.github/workflows/air-fryer-music-box.yml` builds the APK, the Play bundle,
an iOS Simulator app and an unsigned `.ipa` when you start it (Actions tab >
*Air Fryer Music Box* > Run workflow) or push a tag like `music-box-v1.0.0`.
For a signed Play bundle add the secrets `AFMB_KEYSTORE_BASE64` (base64 of
`upload.jks`), `AFMB_KEYSTORE_PASSWORD`, `AFMB_KEY_ALIAS` and `AFMB_KEY_PASSWORD`.

The repo's other workflows have been refused by GitHub at the account level
since early November (runs stop in about 3 seconds with no log). If this one
does the same, check Settings > Billing and plans > Actions.

## How the phone apps behave

- **Sound** starts on the first tap (phones require it) and plays even with
  the ring/silent switch on silent: the iPhone app sets its audio session to
  "playback" at launch (`AppDelegate.swift`, and your own music keeps playing);
  in iPhone browsers the page plays a looping second of silence while it's
  open, which does the same and stops when the page is hidden. If a call,
  Siri or the screen lock leaves the sound stuck, the next tap restarts it.
- **Haptics:** a light tap on each key, a buzz on a wrong key in Learn mode
  (Settings > Vibrate on each tap).
- **Any orientation.** Upright: the board on top, everything else below.
  Sideways: the board on the left, the rest on the right.
- **Nothing under the notch, camera hole or gesture bar** (safe areas).
- **No network.** The Android app doesn't ask for the Internet permission; tunes
  and stars stay on the phone.
- **Old Android WebView** (older than version 87): the app shows a page that
  explains how to update Android System WebView.

## Project facts

| | |
|---|---|
| Name on the home screen | Music Box |
| App ID / bundle ID | `com.namastegeitz.airfryermusicbox` (to change it before the first store upload: `capacitor.config.json`, `android/app/build.gradle`, the Java package folder and the iOS target's bundle identifier) |
| Version | 1.3.1 (Android versionCode 5, iOS build 1) |
| Minimum OS | Android 7.0 (API 24), iOS 15 |
| Engine | Capacitor 8.5.3 with Haptics, Splash Screen, Filesystem and Share (saving recordings: Download opens the share sheet: Save to Files, Photos, Messages) |
| Icons and splash | drawn from the board by `node scripts/make_icons.mjs` |
