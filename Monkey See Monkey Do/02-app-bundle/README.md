# 02 · The app file (Android App Bundle)

Google Play takes the game as an **Android App Bundle** (`.aab`). The one in
this folder was built from the game's code on 14 December 2026 (rebuilt that
evening with the animals' signature moves, and on 31 December with the
Robo-Monkey's, Ghost's and Ninja's), **signed with
your upload key** and checked with Google's own `bundletool`. Upload
`monkey-see-monkey-do-1.1.0-build2.aab` as it is.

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
| Game inside | Version 1.1.0 with the Your Move! mini game, a signature move for every animal skin and for the Robo-Monkey, Ghost and Ninja, and keyboard letters hidden on touch screens | |
| Signature | Signed with your upload key (alias `upload`, SHA-256 `3A:90:FC:49:83:95:DD:12:44:66:2C:C8:DC:87:A5:62:FB:C1:BD:B4:9C:AC:A8:CA:D7:1E:EE:B4:9E:65:AF:4D`) | Uploads must be signed: **met** |

Not checked here: running on a real phone (this computer can't run Android).
That happens in step 6 of [START-HERE](../START-HERE.md) (your phone, through
internal testing) and in Google's automatic **pre-launch report**, which runs
the game on real devices when you upload to a test track.

## Signing: done

Google Play keeps the key that signs the game for players (**Play App
Signing**, standard for new apps). You keep a second key, the **upload key**,
that proves uploads come from you.

As you chose, Claude made your upload key on 14 December 2026 and signed this
bundle with it. You received three files privately in the chat (they are
**not** in this folder or on GitHub):

- `monkeydo-upload.jks`: the key itself
- `monkeydo-upload-key-PRIVATE.txt`: its password and these instructions
- `upload_certificate.pem`: the key's public certificate (only needed if you
  ever ask Google to reset the upload key)

To sign a later version yourself (needs Java, free: "Temurin 21" from
adoptium.net), refresh the kit, then in this folder:

```
bash sign-bundle.sh /path/to/monkeydo-upload.jks
```

On Windows (Command Prompt):

```
jarsigner -keystore monkeydo-upload.jks -sigalg SHA256withRSA -digestalg SHA-256 monkey-see-monkey-do-<version>-build<n>-unsigned.aab upload
```

(then rename the file without `-unsigned`). Or give the key to Claude in a new
session and ask it to sign.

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
