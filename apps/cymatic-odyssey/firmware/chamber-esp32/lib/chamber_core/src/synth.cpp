#include "synth.h"
#include <cmath>
namespace clc {
static constexpr float TAU = 6.28318530718f;

float waveSample(Wave w, float p) {
  const float s = std::sin(TAU * p);
  if (w == Wave::Triangle) return 0.63661977f * std::asin(s);  // (2/π)·asin(sin)
  if (w == Wave::SoftSquare) return std::tanh(3.f * s) / 0.99505475f;  // tanh(3)
  return s;
}

void Synth::setTones(const Tone* t, int n, uint32_t rampMs) {
  if (rampMs < MIN_RAMP_MS) rampMs = MIN_RAMP_MS;
  const uint32_t len = uint32_t(rampMs * sr_ / 1000.f);
  for (int i = 0; i < MAX_TONES; i++) {
    Voice& v = v_[i];
    const bool on = i < n;
    const float aTo = on ? t[i].a : 0.f;
    if (on) {
      v.wave = t[i].wave;
      if (v.a <= 1e-6f && v.aLeft == 0) { v.f = v.fFrom = v.fTo = t[i].f; v.gLen = 0; }  // silent voice: jump, no glide needed
      else if (t[i].f != v.fTo) { v.fFrom = v.f; v.fTo = t[i].f; v.gLen = len; v.gPos = 0; }
    }
    v.aTo = aTo;
    v.aLeft = len;
    v.aStep = (aTo - v.a) / float(len);
  }
}

void Synth::fadeMaster(float target, uint32_t ms) {
  const uint32_t len = uint32_t((ms < MIN_RAMP_MS ? MIN_RAMP_MS : ms) * sr_ / 1000.f);
  masterTo_ = target;
  masterLeft_ = len;
  masterStep_ = (target - master_) / float(len);
}

void Synth::render(float* out, int frames) {
  for (int k = 0; k < frames; k++) {
    float y = 0;
    for (int i = 0; i < MAX_TONES; i++) {
      Voice& v = v_[i];
      if (v.aLeft) { v.a += v.aStep; if (--v.aLeft == 0) v.a = v.aTo; }
      if (v.gLen) {
        const float u = float(++v.gPos) / float(v.gLen);
        v.f = v.fFrom * std::pow(v.fTo / v.fFrom, u);
        if (v.gPos >= v.gLen) { v.f = v.fTo; v.gLen = 0; }
      }
      if (v.a <= 0.f) continue;
      v.phase += v.f / sr_;
      if (v.phase >= 1.f) v.phase -= 1.f;
      y += v.a * driveLowFrequencyCap(v.f) * waveSample(v.wave, v.phase);
    }
    if (masterLeft_) { master_ += masterStep_; if (--masterLeft_ == 0) master_ = masterTo_; }
    y *= master_;
    if (std::fabs(y) > AMP_CEILING) clips++;
    y = AMP_CEILING * std::tanh(y / AMP_CEILING);  // smooth knee, never reaches the ceiling
    const float ay = std::fabs(y);
    if (ay > peak) peak = ay;
    out[k] = y;
  }
}
}  // namespace clc
