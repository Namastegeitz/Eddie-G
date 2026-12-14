#pragma once
// Safety limits, the same numbers as packages/core-safety/src/limits.ts (spec 9.1, 9.2, 3.2).
#include <cstdint>
namespace clc {
// light (flicker guard)
constexpr float LIGHT_THRESHOLD = 0.10f;      // a luminance change this big counts as a transition
constexpr float LIGHT_RED_THRESHOLD = 0.05f;  // stricter while saturated red is involved
constexpr int MAX_TRANSITIONS = 3;            // per window (1.5 flashes per second)
constexpr int MAX_RED_TRANSITIONS = 1;
constexpr uint32_t WINDOW_MS = 1000;
constexpr float MIN_FADE_MS = 333.0f;
constexpr int LED_FPS = 60;
// periodic modulation and drive beats
constexpr float MOD_BLOCK_LO = 3.0f, MOD_BLOCK_HI = 60.0f;
constexpr float BEAT_AMPLITUDE_RATIO = 0.10f;
// drive
constexpr float DRIVE_HZ_MIN = 5.0f, DRIVE_HZ_MAX = 1440.0f;  // raised from 200 Hz at Eddie's request
constexpr float DRIVE_LOW_CAP_HZ = 20.0f;
constexpr int MAX_TONES = 4;
constexpr float AMP_CEILING = 0.8f;   // hard ceiling of the drive output (fraction of full scale)
constexpr uint32_t MIN_RAMP_MS = 20;
// watchdog and stop
constexpr uint32_t WATCHDOG_MS = 3000, WATCHDOG_FADE_MS = 2000;
constexpr uint32_t MIN_STOP_FADE_MS = 2000;
// thermal cut (°C) with hysteresis
constexpr float AMP_CUT_C = 70.0f, TRANSDUCER_CUT_C = 60.0f, THERMAL_HYST_C = 5.0f;
}  // namespace clc
