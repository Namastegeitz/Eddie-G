---
name: android-play-release
description: Use whenever one of Eddie's games or apps gets an Android build for Google Play, in any project or engine (Capacitor, plain Gradle, Godot, Unity, Flutter, React Native) - setting up a new game's Android project, making a release .aab, bumping the version code, or fixing a Play Console warning about a bundle (native debug symbols, deobfuscation or mapping file, version code already used, wrong or debug signing key, target API level, 16 KB page size). Apply its baseline to every new game without being asked.
---

# Android Play release

Every game Eddie ships on Google Play goes out the same way, so Play Console shows no avoidable
warnings and crash reports are readable. Section 1 once per project, section 2 for every upload,
section 3 when Play Console shows a warning. The scripts need only Python 3.

## 1. Baseline for every new Android project (once, no need to ask)

It changes nothing players see. Put it in the app module's Gradle file: `android/app/build.gradle`
(Capacitor, React Native, Flutter, plain Gradle) or `android/build/build.gradle` (Godot Gradle build).

```groovy
android {
    ndkVersion = "28.2.13676358"   // an installed stable NDK; pinned so builds repeat
    defaultConfig {
        versionCode((project.findProperty('versionCode') ?: '1') as Integer)
        versionName(project.findProperty('versionName') ?: '1.0.0')
    }
    buildTypes {
        release {
            minifyEnabled true        // R8; AGP puts mapping.txt inside the .aab by itself
            shrinkResources true
            proguardFiles getDefaultProguardFile('proguard-android-optimize.txt'), 'proguard-rules.pro'
            ndk { debugSymbolLevel 'SYMBOL_TABLE' }   // native symbols inside the .aab
        }
    }
}
```
Kotlin DSL (`build.gradle.kts`): `ndkVersion = "28.2.13676358"` and `ndk { debugSymbolLevel = "SYMBOL_TABLE" }`.

Then add this at the end of the same file. Most SDKs (Sentry, AndroidX datastore, Crashlytics NDK,
ad SDKs) ship their `.so` files **already stripped**, and AGP leaves stripped libraries out (its
`--info` log says "native debug metadata has already been stripped"). Without this step a
Capacitor-style app gets no symbols at all and Play keeps warning:

```groovy
// Prebuilt SDK libraries come stripped and AGP skips them: copy each in as its own symbol file
// (same file, same build ID). Libraries AGP did extract are left alone.
tasks.matching { it.name == 'extractReleaseNativeSymbolTables' }.configureEach { task ->
    def libsDir = task.inputDir
    def symbolsDir = task.outputDir
    task.doLast {
        libsDir.get().asFile.eachFileRecurse(groovy.io.FileType.FILES) { so ->
            if (!so.name.endsWith('.so')) return
            def sym = new File(symbolsDir.get().asFile, "${so.parentFile.name}/${so.name}.sym")
            if (!sym.exists()) {
                sym.parentFile.mkdirs()
                sym.bytes = so.bytes
            }
        }
    }
}
```
Checked with AGP 8.13: the bundle then holds
`BUNDLE-METADATA/com.android.tools.build.debugsymbols/<abi>/<lib>.so.sym` for every library, with build
IDs that match. After an AGP major update, run the check again; if the task or its `inputDir` /
`outputDir` properties were renamed, the build fails loudly rather than shipping without symbols.

- **Native debug symbols.** Any `.so` in the app (Sentry, Crashlytics NDK, AndroidX datastore, game
  engines) makes Play warn "contains native code, and you've not uploaded debug symbols". The two
  pieces above fix it for every later upload, **but only with the NDK installed**:
  `sdkmanager "ndk;28.2.13676358"` (comes from dl.google.com). Without the NDK the build still
  passes and quietly leaves the symbols out, so always run the check in section 2. CI (Codemagic,
  GitHub Actions) needs the same `sdkmanager` line before the build.
  Use `SYMBOL_TABLE`; `FULL` only when the game has its own C/C++ code worth line numbers.
- **Signing.** Release signing reads `android/keystore.properties` (git-ignored) or env vars
  (`ANDROID_KEYSTORE_PATH`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`).
  In Play Console choose Play App Signing with a Google-generated key; Eddie's upload key only
  signs uploads. Give Eddie the `.jks` and password; never commit them.
- **Package name** (`applicationId`): chosen once with Eddie, never changed after the first upload.
- **Target API.** Play raises the required `targetSdkVersion` every August (36 since Aug 31, 2026).
- **16 KB pages.** 64-bit native libraries must be 16 KB-aligned. After adding any native SDK,
  run the check below.
- Write a **Play release** note in the project's `CLAUDE.md`: NDK version, the last version code
  uploaded, where the key lives, and the check command.

## 2. Every upload

1. **Version code up.** Higher than every code ever uploaded to any track, including releases
   that were discarded. Build with `-PversionCode=N -PversionName=x.y.z` or raise the default,
   then record N in `CLAUDE.md`.
2. **Build.** Capacitor: `npm run build && npx cap sync android` first. Then
   `cd android && ./gradlew bundleRelease`. Output: `app/build/outputs/bundle/release/app-release.aab`.
   If Maven Central answers 429 Too Many Requests, wait a minute and run the same command again:
   Gradle keeps what it already downloaded, so each try gets further.
   Godot: export with "Use Gradle Build" on. Unity: Build App Bundle.
3. **Check:**
   `python3 .claude/skills/android-play-release/scripts/check_aab.py <the .aab>`.
   It must say **ready for Play**: signed, symbols inside (when there are native libraries),
   R8 mapping inside, every 64-bit library 16 KB-aligned.
4. **Keep the exact file you upload** (outside git, and send it to Eddie). A symbols or mapping
   upload for that version later has to come from that same file.
5. Never upload, submit, roll out or publish without Eddie's go.

## 3. Play Console warnings and the fix

| Play Console says | Fix |
|---|---|
| "This App Bundle contains native code, and you've not uploaded debug symbols" | Later uploads: the `ndk` line, the copy step and the NDK (section 1). The version already uploaded: `python3 scripts/symbols_from_aab.py <that exact .aab> symbols.zip`, then Play Console → Test and release → **App bundle explorer** → choose that version → **Downloads** tab → **Native debug symbols** → upload the zip. It is only a recommendation; it never blocks a release. |
| "There is no deobfuscation file associated with this App Bundle" | AGP puts the R8 map inside the `.aab`; if it is missing, upload `app/build/outputs/mapping/release/mapping.txt` in the same Downloads tab (**ReTrace mapping file**). No R8 (minify off): ignore. |
| "Version code N has already been used" | Raise the version code and build again. |
| "Your Android App Bundle is signed with the wrong key" | Sign with the registered upload key. Compare `keytool -list -v -keystore <key>.jks` SHA-256 with App integrity → Upload key certificate. Lost key: App integrity → request upload key reset. |
| "You uploaded an APK or Android App Bundle that was signed in debug mode" | The release signing config was missing: add `keystore.properties` and rebuild. |
| "Your app currently targets API level X" | Raise `targetSdkVersion` (and `compileSdk`), test, rebuild. |
| "does not support 16 KB memory page sizes" | Update the native SDK named by `check_aab.py` to a 16 KB build; keep AGP 8.5.1 or newer. |
| "Advertising ID" declaration | Ad SDKs add `AD_ID`: App content → Advertising ID → Yes, for advertising. |

Upload screen extras: **Play Games Sidekick** and **automatic translation** can stay off unless Eddie
wants them.

## 4. Engines

- **Capacitor, React Native, Flutter, plain Gradle:** section 1 as written.
- **Godot 4:** turn on "Use Gradle Build" in the Android export preset (Project → Install Android
  Build Template), then add the lines and the copy step to `android/build/build.gradle`. Without the Gradle build, use
  `symbols_from_aab.py` on each exported `.aab` and upload the zip.
- **Unity:** Player Settings → Publishing Settings → Symbols → **Public**.
- `symbols_from_aab.py` works for any engine: it takes the libraries from the bundle itself, so
  the build IDs always match what Play has.

## Never

- Commit a keystore, its password, `keystore.properties`, or any store service-account file.
- Change the package name of an app that is already on Play.
- Reuse or lower a version code.
- Upload, submit or publish for Eddie without his go.
