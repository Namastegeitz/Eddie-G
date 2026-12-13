# Alien Protocol: lessons (append-only)

Verified lessons only (evidence: a verified fix plus the problem gone, or Eddie's approval).
Proposed lessons wait in `quarantine.md`. Lessons for every app: `.claude/skills/live-ops-crew/lessons.md`.

| Id | Lesson | Evidence | Date |
|---|---|---|---|
| A1 | All 12 native libraries in the Android bundle (Sentry, AndroidX datastore) come pre-stripped; the copy step at the end of `game/android/app/build.gradle` is what puts their symbols in the bundle. Keep it when upgrading AGP, Sentry or Capacitor. | incident 2026-12-13-play-native-symbols; v7 bundle checked with check_aab.py | 2026-12-13 |
