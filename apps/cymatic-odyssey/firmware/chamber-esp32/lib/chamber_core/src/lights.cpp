#include "lights.h"
#include <cmath>
namespace clc {
static const RGB DEFAULT_PALETTE[3] = {{1.f, 0.851f, 0.659f}, {0.498f, 0.831f, 1.f}, {0.706f, 0.549f, 1.f}};
static constexpr float PALETTE_DRIFT = 0.02f;  // turns per second

OctaveColour octaveColour(float hz) {
  double f = (hz > 1e-6 ? hz : 1e-6) / 1e12;
  int oct = 0;
  while (f < 400.0) { f *= 2; oct++; }
  const float thz = float(f < 790.0 ? f : 790.0);
  const float nm = 299792.458f / thz;
  return {thz, nm, oct, wavelengthToRgb(nm)};
}

RGB wavelengthToRgb(float nm) {
  float r = 0, g = 0, b = 0;
  if (nm >= 380 && nm < 440) { r = -(nm - 440) / 60; b = 1; }
  else if (nm >= 440 && nm < 490) { g = (nm - 440) / 50; b = 1; }
  else if (nm >= 490 && nm < 510) { g = 1; b = -(nm - 510) / 20; }
  else if (nm >= 510 && nm < 580) { r = (nm - 510) / 70; g = 1; }
  else if (nm >= 580 && nm < 645) { r = 1; g = -(nm - 645) / 65; }
  else if (nm >= 645 && nm <= 780) { r = 1; }
  float edge = nm < 420 ? 0.3f + 0.7f * (nm - 380) / 40 : nm > 700 ? 0.3f + 0.7f * (780 - nm) / 80 : 1.f;
  edge = edge < 0 ? 0 : edge > 1 ? 1 : edge;
  auto gam = [edge](float c) { return c <= 0 ? 0.f : std::pow(c * edge, 0.8f); };
  return {gam(r), gam(g), gam(b)};
}

float frequencyHue(float hz) {
  const float f = hz < DRIVE_HZ_MIN ? DRIVE_HZ_MIN : hz > DRIVE_HZ_MAX ? DRIVE_HZ_MAX : hz;
  return 280.f * (std::log(f) - std::log(DRIVE_HZ_MIN)) / (std::log(DRIVE_HZ_MAX) - std::log(DRIVE_HZ_MIN));
}

RGB hsvToRgb(float h, float s, float v) {
  const float c = v * s;
  float hp = std::fmod(std::fmod(h, 360.f) + 360.f, 360.f) / 60.f;
  const float x = c * (1 - std::fabs(std::fmod(hp, 2.f) - 1)), m = v - c;
  float r, g, b;
  if (hp < 1) { r = c; g = x; b = 0; } else if (hp < 2) { r = x; g = c; b = 0; } else if (hp < 3) { r = 0; g = c; b = x; }
  else if (hp < 4) { r = 0; g = x; b = c; } else if (hp < 5) { r = x; g = 0; b = c; } else { r = c; g = 0; b = x; }
  return {r + m, g + m, b + m};
}

RGB sceneColour(const Scene& s, int i, int pixels, float t) {
  const RGB* pal = s.nColors ? s.colors : DEFAULT_PALETTE;
  const int np = s.nColors ? s.nColors : 3;
  const float pos = float(i) / float(pixels);
  RGB c;
  switch (s.mode) {
    case LightMode::Off: break;
    case LightMode::Palette: {
      float u = std::fmod(std::fmod(pos + PALETTE_DRIFT * t, 1.f) + 1.f, 1.f) * np;
      const int k = int(std::floor(u)) % np;
      const float f = u - std::floor(u), e = f * f * (3 - 2 * f);
      const RGB& a = pal[k];
      const RGB& b = pal[(k + 1) % np];
      c = {a.r + (b.r - a.r) * e, a.g + (b.g - a.g) * e, a.b + (b.b - a.b) * e};
      break;
    }
    case LightMode::Hue: c = hsvToRgb(frequencyHue(s.hz), 0.85f, 1.f); break;
    case LightMode::Octave: c = octaveColour(s.hz).rgb; break;
    case LightMode::Pattern: if (std::fmod(pos * s.n, 1.f) < 0.5f) c = pal[0]; break;
    case LightMode::Bilateral: c = pos < 0.5f ? pal[0] : (np > 1 ? pal[1] : pal[0]); break;
  }
  const float bri = s.brightness < 0 ? 0 : s.brightness > 1 ? 1 : s.brightness;
  return {c.r * bri, c.g * bri, c.b * bri};
}

void Lights::setScene(const Scene& s, uint32_t nowMs) {
  for (int i = 0; i < n_; i++) prev_[i] = last_[i];
  scene_ = s;
  if (scene_.fadeMs < uint32_t(MIN_FADE_MS)) scene_.fadeMs = uint32_t(MIN_FADE_MS);
  start_ = nowMs;
}

const RGB* Lights::frame(uint32_t nowMs) {
  if (!hasT0_) { t0_ = nowMs; hasT0_ = true; }
  const float t = float(nowMs - t0_) / 1000.f;
  float u = float(nowMs - start_) / float(scene_.fadeMs);
  u = u < 0 ? 0 : u > 1 ? 1 : u;
  const float e = u * u * (3 - 2 * u);
  for (int i = 0; i < n_; i++) {
    const RGB c = sceneColour(scene_, i, n_, t), p = prev_[i];
    last_[i] = guard_[i].process(nowMs, {p.r + (c.r - p.r) * e, p.g + (c.g - p.g) * e, p.b + (c.b - p.b) * e});
  }
  return last_;
}

uint32_t Lights::guardEvents() const {
  uint32_t s = 0;
  for (int i = 0; i < n_; i++) s += guard_[i].events;
  return s;
}
}  // namespace clc
