#pragma once
// LED scenes (port of packages/core-light): palette (slow drift), frequency hue, Octave Colour
// (artistic metaphor), pattern-sync (n lit groups), bilateral halves. Every pixel then goes through
// its own FlickerGuard. Scene changes crossfade over fade_ms (never under 333 ms).
#include <cstdint>
#include "flicker_guard.h"
namespace clc {
enum class LightMode : uint8_t { Off, Palette, Hue, Octave, Pattern, Bilateral };
struct Scene {
  LightMode mode = LightMode::Off;
  RGB colors[8];
  int nColors = 0;
  uint32_t fadeMs = 1500;
  float brightness = 1;
  int n = 6;
  float hz = 40;
};
struct OctaveColour { float thz; float nm; int octaves; RGB rgb; };
OctaveColour octaveColour(float hz);
RGB wavelengthToRgb(float nm);
float frequencyHue(float hz);
RGB hsvToRgb(float h, float s, float v);
RGB sceneColour(const Scene& s, int pixel, int pixels, float tSec);

constexpr int MAX_PIXELS = 144;
class Lights {
 public:
  explicit Lights(int pixels) : n_(pixels > MAX_PIXELS ? MAX_PIXELS : pixels) {}
  void setScene(const Scene& s, uint32_t nowMs);
  // guarded colours for this moment (call at <= LED_FPS)
  const RGB* frame(uint32_t nowMs);
  int pixels() const { return n_; }
  const Scene& scene() const { return scene_; }
  uint32_t guardEvents() const;
 private:
  int n_;
  Scene scene_;
  uint32_t start_ = 0, t0_ = 0;
  bool hasT0_ = false;
  RGB prev_[MAX_PIXELS];
  RGB last_[MAX_PIXELS];
  FlickerGuard guard_[MAX_PIXELS];
};
}  // namespace clc
