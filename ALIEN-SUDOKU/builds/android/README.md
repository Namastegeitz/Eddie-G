# Android (Google Play): ✅ 1.5.0 versionCode 8 built Dec 13, 2026 (Alien Protocol name, native symbols inside, Sentry on)

## What's here
- **Dec 13, 2026, versionCode 8 (uploaded Dec 18, 2026 to closed test Alpha; published to testers the same day):** `files/AlienProtocol-1.5.0-v8-play.aab` (+ `-v8.apk`,
  `-v8-mapping.txt`). Same as version 7 plus Sentry crash reports (project `aethertek/alien-sudoku`; crash
  reports only, off when the player turns them off). Signed with the upload key (SHA-256 69:41:…:80:B6),
  `check_aab.py`: ready for Play, 12 symbol files. Still test ads and no RevenueCat key.
  Version 7 below was never uploaded: skip it. Real AdMob ids → versionCode 9.
- **Dec 13, 2026, versionCode 7:** `files/AlienProtocol-1.5.0-v7-play.aab` (signed with the new upload key,
  SHA-256 69:41:…:80:B6). Shows **Alien Protocol** on the phone. Carries the native debug symbols for all
  12 native libraries (`BUNDLE-METADATA/com.android.tools.build.debugsymbols`), so Play no longer asks
  for a symbols upload; R8 map inside too. Still Google's **test** ads and no RevenueCat key (same as
  version 6). Not uploaded yet: fine for the closed test; build versionCode 8 with the real AdMob ids
  before production.
- `files/AlienProtocol-1.5.0-v6-native-debug-symbols.zip`: the symbols for version 6 (already on Play).
  Upload: App bundle explorer → version code 6 → Downloads → Native debug symbols.
- Native symbols, how: `ndk { debugSymbolLevel 'SYMBOL_TABLE' }` plus NDK 28.2.13676358, and a step at the
  end of `app/build.gradle` that copies the prebuilt libraries in (Sentry and AndroidX ship them stripped,
  and AGP skips stripped libraries). Check any bundle with
  `python3 .claude/skills/android-play-release/scripts/check_aab.py <aab>`.
- **Dec 13, 2026: the game is now called Alien Protocol.** Maven Central answered 429 Too Many Requests,
  so the renamed build could not be made that day. For the first upload, the Dec 8 bundle below was signed
  with the new upload key as `AlienProtocol-1.5.0-play.aab` (1.5.0, versionCode 6). On the phone it still
  says Alien Sudoku. The next upload (with the real AdMob ids) needs versionCode 7 and carries the new name.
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
- **Since Dec 13, 2026:** `alien-protocol-upload.jks` (PKCS12, alias `upload`), certificate
  `CN=Alien Protocol, O=Eddie G`, SHA-256
  `69:41:11:06:E5:3E:35:6C:7C:A8:8A:61:B1:B0:5D:FE:DB:CD:61:A8:C6:F9:14:DF:DB:94:75:7E:22:97:80:B6`.
  Made when the owner created the app in Play Console; it signed the first upload, so Google registers it.
- The older `alien-sudoku-upload.jks` (`CN=Alien Sudoku`) was never uploaded to Google Play and is retired.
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
