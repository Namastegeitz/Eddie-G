#pragma once
// Port of packages/core-safety/src/flickerGuard.ts. One guard per light output (each LED pixel):
// at most 3 completed luminance transitions (>= 10 %) in any 1 s, large swings become fades of >= 333 ms,
// stricter for saturated red.
#include <cstdint>
#include "clc_limits.h"
namespace clc {
struct RGB { float r = 0, g = 0, b = 0; };
inline float luminance(const RGB& c) { return 0.2126f * c.r + 0.7152f * c.g + 0.0722f * c.b; }
inline bool saturatedRed(const RGB& c) { return c.r >= 0.6f && c.g <= 0.25f * c.r && c.b <= 0.25f * c.r; }

class FlickerGuard {
 public:
  RGB process(uint32_t t, RGB target);
  uint32_t events = 0;  // times the budget held a transition back
  const RGB& current() const { return out_; }
 private:
  void complete(uint32_t t, int dir, float y);
  RGB out_;
  bool started_ = false;
  uint32_t lastT_ = 0;
  int dir_ = 0;
  float ext_ = 0;
  uint32_t trans_[8] = {0};
  int nTrans_ = 0;
};
}  // namespace clc
