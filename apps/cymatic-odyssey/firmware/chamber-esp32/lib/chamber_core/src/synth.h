#pragma once
// Drive synth (spec 3.2): 4 oscillators (sine / triangle / soft-square), phase-continuous exponential
// glides, linear amplitude ramps, a master fade, the low-frequency cap, and a hard ceiling at
// AMP_CEILING of full scale (smooth tanh knee: the output never reaches the ceiling).
#include <cstdint>
#include "drive_guard.h"
namespace clc {
class Synth {
 public:
  explicit Synth(float sampleRate) : sr_(sampleRate) {}
  // Tones beyond n ramp to silence. Ramps never shorter than MIN_RAMP_MS.
  void setTones(const Tone* tones, int n, uint32_t rampMs);
  // Master gain to `target` over ms (watchdog, stop, thermal cut).
  void fadeMaster(float target, uint32_t ms);
  void render(float* out, int frames);
  float masterGain() const { return master_; }
  float voiceAmp(int i) const { return v_[i].a; }
  float voiceFreq(int i) const { return v_[i].f; }
  uint32_t clips = 0;
  float peak = 0;
 private:
  struct Voice {
    float f = 40, fFrom = 40, fTo = 40;
    uint32_t gLen = 0, gPos = 0;
    float a = 0, aStep = 0, aTo = 0;
    uint32_t aLeft = 0;
    float phase = 0;
    Wave wave = Wave::Sine;
  };
  float sr_;
  Voice v_[MAX_TONES];
  float master_ = 1, masterStep_ = 0, masterTo_ = 1;
  uint32_t masterLeft_ = 0;
};
float waveSample(Wave w, float phase01);
}  // namespace clc
