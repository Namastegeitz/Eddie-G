# Android (Google Play): ✅ Built, ⏳ waiting for the upload key to sign (version 1.5.0, versionCode 6)

## What's here
- **Dec 13, 2026: the game is now called Alien Protocol.** The files below still show the old name
  (Alien Sudoku) on the phone. The next build, made when the upload key is here, is
  `AlienProtocol-1.5.0-play.aab` (same version 1.5.0 / code 6, nothing was uploaded yet). A rebuild on
  Dec 13 could not download libraries: Maven Central answered 429 Too Many Requests; run it again later.
- `files/AlienSudoku-1.5.0-play-UNSIGNED.aab` and `files/AlienSudoku-1.5.0-UNSIGNED.apk` (built Dec 8, 2026):
  1.5.0 with hints, the Supply Drop and hint packs. **Not signed yet**: the upload key is with the owner,
  not in the cloud machine. Google Play refuses an unsigned file. With the key back
  (`android/keystore.properties`), `./gradlew bundleRelease assembleRelease` makes the signed
  `AlienSudoku-1.5.0-play.aab` and `.apk` from the same code.
- `files/AlienSudoku-1.5.0-mapping.txt`: R8 map for readable crash reports (also inside the AAB).
- Checked: versionCode 6 / 1.5.0, `com.android.vending.BILLING`, Play Billing Library 9.1.0 (merged
  manifest), every native library 16 KB-aligned (`zipalign -c -P 16`, ELF LOAD alignment 0x4000).
- Size: APK 13.7 MB, AAB 16.7 MB (1.4.0: 13.0 / 14.5 MB; RevenueCat and Play Billing added).
- 1.4.0 (versionCode 5, signed Dec 3) is in the owner's Claude chat; it has no billing, so the hint
  products (Go Live G6b) can only be created after 1.5.0 is uploaded.
- `files/` is not in git. It exists on the machine that built it; ask Claude to send the files.
- Ads: Google's **test** ads until the real AdMob ids are set (step G6). Hint packs: hidden until the
  RevenueCat Android key is set (step G6b, `store-launch/iap-setup.md`). Crash reports and Remote Config
  switch on when the Firebase file and Sentry DSN are added (guide C1, C2).

## The upload key
- `alien-sudoku-upload.jks` (alias `upload`), certificate `CN=Alien Sudoku, O=Eddie G`,
  SHA-256 `C3:9A:0C:31:14:D3:72:F5:75:E1:5F:60:4B:82:52:47:1C:87:15:47:12:EA:E0:3E:2C:1D:1F:80:CB:6A:E7:77`.
- The owner keeps the `.jks` and its password; they are **never** committed. To build an update,
  give Claude the `.jks` and password (or put them in `game/android/keystore.properties`, which git ignores).
- If the key is ever lost: Play Console → Test and release → App integrity → request an upload key reset.

## How to build it
```bash
cd ALIEN-SUDOKU/game
npm run build && npx cap sync android
cd android && ./gradlew bundleRelease assembleRelease
# outputs: app/build/outputs/bundle/release/app-release.aab, app/build/outputs/apk/release/app-release.apk
```
Needs the Android SDK (platform 36, build-tools 36) and `android/keystore.properties`
(storeFile, storePassword, keyAlias=upload, keyPassword). In a Claude session, the "eddie-g"
cloud environment allows the SDK download. Release builds use R8 shrinking
(`app/proguard-rules.pro` keeps the Capacitor plugins).

## What the store needs
- Play Console account, the 14-day closed test, real AdMob ids. Follow **Google Play** in
  `store-launch/STEP-BY-STEP.md`.

Live status: the **Launch checklist** in [`../../README.md`](../../README.md) and the Launch Control page.
