# 02 · The app file (Android App Bundle)

Google Play takes the game as an **Android App Bundle** (`.aab`). The one in
this folder was built from the game's code on 14 December 2026 and checked
with Google's own `bundletool`.

## What was checked

| Check | Result | Google's rule |
|---|---|---|
| App ID | `com.namastegeitz.monkeydo` (can never change after the first upload) | |
| Version | **1.1.0**, version code **2** | Every upload needs a higher version code |
| Android versions | Runs on **Android 7.0 and newer**; targets **Android 16 (API 36)** | New apps must target API 36 since 31 Aug 2026: **met** |
| Google Play Billing Library | **9.0.0** | Version 8 or newer required: **met** |
| 16 KB memory pages | No native code in the app, so nothing to align | Required for apps targeting Android 15+: **met** |
| Permissions | In-app purchases (`BILLING`), vibration, and internet / network state (these two come from Google's own billing library) | |
| Advertising ID | **Not** in the app | Families policy: apps for children mustn't use it: **met** |
| Crash-report tool | Firebase Crashlytics is **left out** of this build (crash reports are off). It's added back automatically if you ever switch crash reports on | Families policy: no SDKs that aren't approved for children: **met** |
| Size | 4.7 MB bundle (players download about 5 MB) | Limit 200 MB |
| Icon, splash screen, name | The monkey icon, "Monkey See, Monkey Do" splash, home-screen name **Monkey Do** | |
| Game inside | Version 1.1.0 with the Your Move! mini game | |

Not checked here: running on a real phone (this computer can't run Android).
That happens in step 6 of [START-HERE](../START-HERE.md) (your phone, through
internal testing) and in Google's automatic **pre-launch report**, which runs
the game on real devices when you upload to a test track.

## Signing: one decision

Google Play keeps the key that signs the game for players (**Play App
Signing**, standard for new apps). You keep a second key, the **upload key**,
that proves uploads come from you. The bundle here is **not signed yet**, so
Play Console won't accept it until it's signed with your upload key.

Pick one:

**A. Claude makes the upload key and signs the bundle (easiest).** Claude
creates the key in this session, signs the bundle, and sends you the key file
and its password privately. They are never saved in the project or on GitHub.
You keep them safe.

**B. You make the key on your computer.** You need Java (free: "Temurin 21"
from adoptium.net). In a terminal, in this folder:

```
keytool -genkeypair -v -keystore monkeydo-upload.jks -alias upload -keyalg RSA -keysize 2048 -validity 10000
bash sign-bundle.sh monkeydo-upload.jks
```

On Windows (Command Prompt), sign with:

```
jarsigner -keystore monkeydo-upload.jks -sigalg SHA256withRSA -digestalg SHA-256 monkey-see-monkey-do-1.1.0-build2-unsigned.aab upload
```

(then rename the file without `-unsigned`).

**C. Android Studio.** Open `apps/monkey-see-monkey-do/mobile/android`, then
*Build > Generate Signed App Bundle*, and create the key there.

### Keep the upload key safe

- Keep **two copies** of the key file (`.jks`) and its password: for example
  in a password manager and on a USB stick in a drawer.
- Never email it to anyone, put it in the project, or upload it anywhere
  except Play Console's own "upload key" screens.
- Lost it? Play Console can reset an upload key (*Test and release > Setup >
  App signing > Request upload key reset*); it takes a few days. Because
  Google holds the app signing key, players aren't affected.

## When you upload

- The first upload decides the app ID for good. Play Console then offers
  **Play App Signing**: accept Google's generated key (the default).
- The same version code can only be uploaded once. If you need to change
  something after uploading build 2, make build 3 (see below).

## Making the next version

From `apps/monkey-see-monkey-do` (Claude can do all of this for you):

```
node scripts/set_version.mjs 1.1.1     # version name, version code + 1
cd mobile && npm ci && npm run android:release && cd ..
node scripts/make_play_folder.mjs      # copies the new bundle here
```

To sign automatically during the build instead, put the key details in
`mobile/android/keystore.properties` (never commit it):

```
storeFile=/full/path/monkeydo-upload.jks
storePassword=...
keyAlias=upload
keyPassword=...
```
