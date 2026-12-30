#pragma once
// Port of packages/core-safety/src/driveGuard.ts: two drive tones that beat at 3-60 Hz (or whose water
// response, half that, does) make the reflected light flicker; the weaker one is limited to 10 % unless Lab.
#include "clc_limits.h"
namespace clc {
enum class Wave : uint8_t { Sine, Triangle, SoftSquare };
struct Tone { float f = 40; float a = 0; Wave wave = Wave::Sine; };
struct DriveGuardResult { bool changed = false; int beats = 0; float worstBeatHz = 0; };
// Clamps every tone to 5-1440 Hz and 0-1, then applies the beat rule in place.
DriveGuardResult guardDriveTones(Tone* tones, int n, bool lab);
// Low-frequency drive cap: full level from 20 Hz up, proportionally less below.
inline float driveLowFrequencyCap(float hz) { return hz >= DRIVE_LOW_CAP_HZ ? 1.f : (hz > 0 ? hz / DRIVE_LOW_CAP_HZ : 0.f); }
inline bool inFlickerBand(float hz) { return hz >= MOD_BLOCK_LO && hz <= MOD_BLOCK_HI; }
}  // namespace clc
