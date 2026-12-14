#pragma once
// The chamber controller core: protocol v1 (same normalization as packages/core-protocol), the drive
// synth behind the drive guard, LED scenes behind the flicker guard, the 3 s heartbeat watchdog
// (fade to safe idle over 2 s) and the thermal cut. Platform-independent: runs on the ESP32 and in the
// native tests.
#include <ArduinoJson.h>
#include <cmath>
#include <string>
#include "lights.h"
#include "synth.h"
#ifndef CLC_FW_VERSION
#define CLC_FW_VERSION "dev"
#endif
#ifndef CLC_BOARD
#define CLC_BOARD "unknown"
#endif
#ifndef CLC_ALLOW_LAB
#define CLC_ALLOW_LAB 1
#endif
namespace clc {
enum class WatchdogState : uint8_t { Ok, Fading, Idle };
struct NormalizeResult { bool ok = false; const char* code = ""; const char* message = ""; };
// Validates and normalizes one message into `out` (exactly what validate() in core-protocol returns).
NormalizeResult normalize(JsonVariantConst in, JsonDocument& out);

class Chamber {
 public:
  Chamber(float sampleRate, int pixels) : synth_(sampleRate), lights_(pixels) {}
  // One JSON line in; reply lines (each ending in "\n") appended to `reply`.
  void handleLine(const char* line, uint32_t nowMs, std::string& reply);
  // Watchdog and thermal checks; event lines appended to `events`.
  void tick(uint32_t nowMs, std::string& events);
  void renderAudio(float* out, int frames) { synth_.render(out, frames); }
  const RGB* lightFrame(uint32_t nowMs) { return lights_.frame(nowMs); }
  // °C, NAN when there is no sensor
  void setTemps(float ampC, float transducerC) { ampC_ = ampC; transC_ = transducerC; }
  WatchdogState watchdog() const { return wd_; }
  bool thermalCut() const { return thermal_; }
  Synth& synth() { return synth_; }
  Lights& lights() { return lights_; }
 private:
  void drive(JsonVariantConst m, uint32_t now, std::string& reply);
  void light(JsonVariantConst m, uint32_t now);
  void stopAll(uint32_t fadeMs, uint32_t now);
  void hello(std::string& reply);
  void status(uint32_t now, std::string& reply);
  Synth synth_;
  Lights lights_;
  WatchdogState wd_ = WatchdogState::Idle;
  uint32_t lastBeat_ = 0, fadeStart_ = 0, bootMs_ = 0;
  bool booted_ = false;
  bool silenced_ = true;  // after the watchdog, a stop or a thermal cut: no sound until a new drive command
  bool thermal_ = false;
  float ampC_ = NAN, transC_ = NAN;
  Tone tones_[MAX_TONES];
  int nTones_ = 0;
  uint32_t guardCount_ = 0;
  std::string lastGuard_;
};
}  // namespace clc
