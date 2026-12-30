#include "flicker_guard.h"
#include <cmath>
namespace clc {
static float clamp01(float v) { return v < 0 ? 0 : v > 1 ? 1 : v; }

RGB FlickerGuard::process(uint32_t t, RGB tgt) {
  tgt.r = clamp01(tgt.r); tgt.g = clamp01(tgt.g); tgt.b = clamp01(tgt.b);
  const float dt = started_ ? (t > lastT_ ? float(t - lastT_) : 0.f) : 0.f;
  started_ = true;
  lastT_ = t;
  const bool red = saturatedRed(tgt) || saturatedRed(out_);
  const float thr = red ? LIGHT_RED_THRESHOLD : LIGHT_THRESHOLD;
  const int budget = red ? MAX_RED_TRANSITIONS : MAX_TRANSITIONS;
  // 1) slew limit per channel
  RGB cand = out_;
  float* c[3] = {&cand.r, &cand.g, &cand.b};
  const float o[3] = {out_.r, out_.g, out_.b}, g[3] = {tgt.r, tgt.g, tgt.b};
  for (int k = 0; k < 3; k++) {
    const float gap = g[k] - o[k];
    const float maxStep = (std::fmax(std::fabs(gap), thr) / MIN_FADE_MS) * dt;
    *c[k] = o[k] + (gap > 0 ? 1.f : gap < 0 ? -1.f : 0.f) * std::fmin(std::fabs(gap), maxStep);
  }
  // 2) transition budget in the rolling window
  int used = 0;
  for (int i = 0; i < nTrans_; i++) if (t < WINDOW_MS || trans_[i] > t - WINDOW_MS) trans_[used++] = trans_[i];
  nTrans_ = used;
  const float yOut = luminance(out_);
  float yC = luminance(cand);
  bool wouldComplete = false;
  float lim = 0;
  if (dir_ >= 0 && yC <= ext_ - thr) { wouldComplete = true; lim = ext_ - thr + 1e-6f; }
  else if (dir_ <= 0 && yC >= ext_ + thr) { wouldComplete = true; lim = ext_ + thr - 1e-6f; }
  if (wouldComplete && used >= budget) {
    float s = yC == yOut ? 0.f : (lim - yOut) / (yC - yOut);
    s = s < 0 ? 0 : s > 1 ? 1 : s;
    cand.r = out_.r + s * (cand.r - out_.r);
    cand.g = out_.g + s * (cand.g - out_.g);
    cand.b = out_.b + s * (cand.b - out_.b);
    yC = luminance(cand);
    events++;
  }
  // 3) track extremes, record completed transitions
  if (dir_ == 0) {
    if (yC >= ext_ + thr) complete(t, 1, yC);
    else if (yC <= ext_ - thr) complete(t, -1, yC);
  } else if (dir_ > 0) {
    if (yC > ext_) ext_ = yC;
    else if (yC <= ext_ - thr) complete(t, -1, yC);
  } else {
    if (yC < ext_) ext_ = yC;
    else if (yC >= ext_ + thr) complete(t, 1, yC);
  }
  out_ = cand;
  return cand;
}

void FlickerGuard::complete(uint32_t t, int dir, float y) {
  if (nTrans_ < 8) trans_[nTrans_++] = t;
  dir_ = dir;
  ext_ = y;
}
}  // namespace clc
