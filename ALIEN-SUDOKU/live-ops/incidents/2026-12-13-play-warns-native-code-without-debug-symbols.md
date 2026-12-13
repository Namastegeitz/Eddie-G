---
id: 2026-12-13-play-warns-native-code-without-debug-symbols
title: Play warns: native code without debug symbols
severity: P3
status: verified
opened: 2026-12-13
platforms: android
versions: 1.5.0 (versionCode 6)
---
# Play warns: native code without debug symbols

## Summary
No player impact: Play Console shows a warning on the versionCode 6 upload. Cause: the 12 native
libraries (Sentry, AndroidX datastore) ship pre-stripped and AGP skips stripped libraries, so the
bundle had no symbols. Fixed in the build (commit 1f4dea7): versionCode 7 carries symbols for all 12.
Handled in the chat before the crew existed; the hand-offs below were recorded afterwards by the lead.
Close it when Play shows no warning for version 6 (zip uploaded) and for the next upload.

## Owner decisions
- 2026-12-13: Eddie asked for the fix and for it to be in every build ("add it to the total file").
- Waiting: upload `AlienProtocol-1.5.0-v6-native-debug-symbols.zip` for version 6.

## Hand-offs
<!-- Appended by liveops.py log. Do not edit by hand: the hash chain shows any change. -->

### 2026-12-13T21:08:16Z · lead-triage · hash 5f49d1adc8c90498
prev: 0000000000000000
```json
{
  "note": "Recorded by the lead after the fact: handled in the chat before the crew existed.",
  "checked": [
    "Play Console screenshot from Eddie (upload of versionCode 6)",
    "AlienProtocol-1.5.0-play.aab"
  ],
  "incidents": [
    {
      "id": "2026-12-13-play-warns-native-code-without-debug-symbols",
      "severity": "P3",
      "title": "Play warns the bundle has native code but no debug symbols",
      "evidence": [
        {
          "source": "Play Console",
          "ref": "versionCode 6 upload",
          "detail": "This App Bundle contains native code, and you've not uploaded debug symbols.",
          "count": null
        }
      ],
      "versions": [
        "1.5.0 (6)"
      ],
      "platforms": [
        "android"
      ],
      "suspected_cause": {
        "files": [
          "ALIEN-SUDOKU/game/android/app/build.gradle"
        ],
        "why": "12 .so files (Sentry, AndroidX datastore) ship pre-stripped; no symbols in BUNDLE-METADATA",
        "first_bad_commit": null,
        "confidence": "high"
      },
      "mitigation": {
        "switch": null,
        "effect": "warning only, no player impact",
        "needs_go": false
      },
      "owner_needed": [
        "upload the v6 symbols zip in App bundle explorer"
      ]
    }
  ]
}
```

### 2026-12-13T21:08:16Z · lead-fix · hash b827a0864dd226d0
prev: 5f49d1adc8c90498
```json
{
  "note": "Recorded by the lead after the fact.",
  "incident": "2026-12-13-play-warns-native-code-without-debug-symbols",
  "status": "fixed",
  "root_cause": "AGP's extractReleaseNativeSymbolTables skips libraries that are already stripped ('native debug metadata has already been stripped'), so debugSymbolLevel alone adds nothing for SDK-only native code.",
  "repro_test": {
    "file": ".claude/skills/android-play-release/scripts/check_aab.py",
    "name": "check on the v6 bundle",
    "failed_before": "Native debug symbols inside: NO"
  },
  "commit": "1f4dea7",
  "files_changed": [
    "ALIEN-SUDOKU/game/android/app/build.gradle",
    "codemagic.yaml"
  ],
  "tests": [
    {
      "cmd": "check_aab.py app-release.aab (versionCode 7)",
      "result": "ready for Play: 12 symbol files, build IDs match, 16 KB aligned, signed CN=Alien Protocol"
    }
  ],
  "risk": "the copy step depends on AGP task property names; an AGP upgrade could rename them (build fails loudly)",
  "lesson_proposal": "SDK .so files come pre-stripped; copy them in as .sym files"
}
```

### 2026-12-13T21:08:16Z · lead-release · hash ef4bd67b3e5fdc63
prev: b827a0864dd226d0
```json
{
  "note": "Recorded by the lead after the fact. Owner actions pending.",
  "version": "1.5.0",
  "build_numbers": {
    "android_version_code": 7,
    "ios_build": null
  },
  "artifacts": [
    {
      "platform": "android",
      "path": "builds/android/files/AlienProtocol-1.5.0-v7-play.aab",
      "checks": "check_aab.py: ready for Play"
    },
    {
      "platform": "android",
      "path": "builds/android/files/AlienProtocol-1.5.0-v6-native-debug-symbols.zip",
      "checks": "same bytes as the v6 bundle's libraries"
    }
  ],
  "owner_actions": [
    "Play Console > App bundle explorer > versionCode 6 > Downloads > Native debug symbols > upload the zip",
    "Upload versionCode 7 for the closed test when ready"
  ]
}
```
