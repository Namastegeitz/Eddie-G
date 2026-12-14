# Signing and building the Play version

## How signing works on Google Play

- **App signing key**: Google creates and keeps it (Play App Signing, required for new apps). It signs what players download.
- **Upload key**: yours. Every `.aab` you upload must be signed with it. If it's ever lost or leaked, Google can reset it (Play Console > Test and release > Setup > App signing > Request upload key reset); that takes a few days.
- Never put the key or its password in the repo, a chat or a screenshot.

## 1. Make the upload key (👤, on your own computer, 5 min)

You need Java's `keytool` (it comes with any Java JDK or Android Studio).

```
keytool -genkeypair -v -keystore canopy-upload.keystore -alias canopy-upload \
  -keyalg RSA -keysize 2048 -validity 10000
```

It asks for a password (use a long one; use the same answer when it asks for
the key password) and your name and country. Then:

- Back up `canopy-upload.keystore` and the password in **two** safe places (a password manager and an offline USB stick, for example).
- Don't put the file inside the `Eddie-G` folder.

## 2. Give it to GitHub (👤, 5 min)

Repository > **Settings > Secrets and variables > Actions > New repository secret**:

| Secret | Value |
|---|---|
| `CANOPY_ANDROID_KEYSTORE_BASE64` | The keystore as one line of base64: macOS/Linux `base64 -w0 canopy-upload.keystore` (macOS: `base64 -i canopy-upload.keystore`); Windows PowerShell `[Convert]::ToBase64String([IO.File]::ReadAllBytes("canopy-upload.keystore"))` |
| `CANOPY_ANDROID_KEY_ALIAS` | `canopy-upload` |
| `CANOPY_ANDROID_KEY_PASSWORD` | the password |

Leave `SENTRY_DSN` and `FIREBASE_ANDROID_CONFIG` **unset** for the first
release (see `app-content-answers.md`, "Crash reports").

## 3. Build (👤 one click, about 40 min)

GitHub > **Actions** > **Canopy Crossing release builds** > **Run workflow**
(branch: the one with the Play changes; after merging, `main`).

The workflow:

1. Sets the version from the game (**1.0.0**) and the **build number** from the commit count, so every build has a higher number (Google refuses a number it has seen before).
2. Exports the Play bundle with the **Android AAB** preset: tagged `play` (Google Play purchases), Gradle build with the Google Play Billing plugin, target API 36, signed with your upload key.
3. Runs the Play pre-checks (`apps/CANOPY-CROSSING/tools/check_android.sh`): 16 KB memory pages, target API 36, only the permissions the game needs (INTERNET, BILLING, VIBRATE, network state), no advertising ID, Play Billing inside, tagged `play`.
4. Uploads the files as the artifact **canopy-crossing-android-1.0.0-N**: `CanopyCrossing.aab` (for Play) and `CanopyCrossing.apk` (for installing directly on a phone).

If its log says it used a **throwaway test key**, the secrets are missing:
don't upload that build (Google would make that key your upload key).

A test bundle built this way on 14 Dec 2026 (with a throwaway key, never
uploaded) passed every check:

```
  ok   tagged 'play' (purchases go through Google Play, never the free sandbox)
  ok   arm64-v8a/libc++_shared.so align 0x4000
  ok   arm64-v8a/libgodot_android.so align 0x4000
  perm android.permission.ACCESS_NETWORK_STATE android.permission.INTERNET android.permission.VIBRATE com.aethertek.canopycrossing.DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION com.android.vending.BILLING
  ok   asks for com.android.vending.BILLING
  ok   asks for android.permission.INTERNET
  ok   Google Play Billing and the purchases plugin are inside
  ok   targetSdk 36
  ok   bundle declares 16 KB page alignment
ANDROID CHECKS OK
```

## 4. Upload

Play Console > Test and release > (Internal testing / Closed testing /
Production) > Create new release > upload `CanopyCrossing.aab`. The first
upload asks you to accept Play App Signing.

## What's in the Play version (for reference)

| | |
|---|---|
| Package name | `com.aethertek.canopycrossing` (can never change once uploaded) |
| Version | 1.0.0, build number = commit count |
| Target / minimum Android | API 36 (Android 16) / API 24 (Android 7.0) |
| Purchases | Godot Google Play Billing plugin 3.3.0 (MIT), Play Billing Library 9.1.0 (Google accepts 8+ until Aug 2027 and 9 until Aug 2028) |
| Ads | none (`[canopy] ads/enabled=false`) |
| Crash reports | none unless the keys are set |
| Permissions | INTERNET (purchases, settings check), BILLING, VIBRATE (haptics), ACCESS_NETWORK_STATE (added by Google's billing library) |
| Building it on your own computer | `tools/build_all.sh aab` with the Android SDK and the `GODOT_ANDROID_KEYSTORE_RELEASE_*` variables (see `apps/CANOPY-CROSSING/RUN.md`) |
