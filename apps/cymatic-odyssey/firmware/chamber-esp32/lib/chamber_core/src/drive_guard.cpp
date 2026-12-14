#include "drive_guard.h"
#include <cmath>
namespace clc {
DriveGuardResult guardDriveTones(Tone* t, int n, bool lab) {
  DriveGuardResult r;
  for (int i = 0; i < n; i++) {
    float f = std::fmin(DRIVE_HZ_MAX, std::fmax(DRIVE_HZ_MIN, t[i].f));
    float a = std::fmin(1.f, std::fmax(0.f, t[i].a));
    if (f != t[i].f || a != t[i].a) r.changed = true;
    t[i].f = f;
    t[i].a = a;
  }
  for (int i = 0; i < n; i++)
    for (int j = i + 1; j < n; j++) {
      if (t[i].a < 0.02f || t[j].a < 0.02f) continue;
      const float d = std::fabs(t[i].f - t[j].f);
      if (d == 0) continue;
      float beat = 0;
      if (inFlickerBand(d)) beat = d;
      else if (inFlickerBand(d / 2)) beat = d / 2;
      if (beat == 0) continue;
      r.beats++;
      if (beat > r.worstBeatHz) r.worstBeatHz = beat;
      if (lab) continue;
      Tone& weak = t[i].a <= t[j].a ? t[i] : t[j];
      const Tone& strong = &weak == &t[i] ? t[j] : t[i];
      const float cap = strong.a * BEAT_AMPLITUDE_RATIO;
      if (weak.a > cap) { weak.a = cap; r.changed = true; }
    }
  return r;
}
}  // namespace clc
