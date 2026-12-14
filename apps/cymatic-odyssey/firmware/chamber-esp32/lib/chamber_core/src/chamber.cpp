#include "chamber.h"
#include <cstring>
namespace clc {
static double clampd(double v, double lo, double hi) { return v < lo ? lo : v > hi ? hi : v; }
static double numOr(JsonVariantConst v, double lo, double hi, double dflt) {
  double x = dflt;
  if (v.is<double>() || v.is<long>() || v.is<int>()) { const double y = v.as<double>(); if (std::isfinite(y)) x = y; }
  return clampd(x, lo, hi);
}
static bool isNum(JsonVariantConst v) { return (v.is<double>() || v.is<long>() || v.is<int>()) && std::isfinite(v.as<double>()); }
static bool isColor(const char* s) {
  if (!s || std::strlen(s) != 7 || s[0] != '#') return false;
  for (int i = 1; i < 7; i++) { const char c = s[i]; if (!((c >= '0' && c <= '9') || (c >= 'a' && c <= 'f') || (c >= 'A' && c <= 'F'))) return false; }
  return true;
}
static const char* WAVES[] = {"sine", "triangle", "soft-square"};
static const char* MODES[] = {"off", "palette", "hue", "octave", "pattern", "bilateral"};

NormalizeResult normalize(JsonVariantConst in, JsonDocument& out) {
  NormalizeResult r;
  out.clear();
  if (!in.is<JsonObjectConst>()) { r.code = "not_object"; r.message = "message must be a JSON object"; return r; }
  if (!(in["v"].is<int>() && in["v"].as<int>() == 1)) { r.code = "bad_version"; r.message = "protocol version must be 1"; return r; }
  const char* type = in["type"] | "";
  out["v"] = 1;
  if (!std::strcmp(type, "hello") || !std::strcmp(type, "status")) { out["type"] = type; r.ok = true; return r; }
  if (!std::strcmp(type, "heartbeat")) { out["type"] = "heartbeat"; out["t"] = numOr(in["t"], 0, 9007199254740991.0, 0); r.ok = true; return r; }
  if (!std::strcmp(type, "stop")) { out["type"] = "stop"; out["fade_ms"] = numOr(in["fade_ms"], 2000, 60000, 2000); r.ok = true; return r; }
  if (!std::strcmp(type, "drive")) {
    JsonArrayConst tones = in["tones"];
    if (tones.isNull() || !in["tones"].is<JsonArrayConst>()) { out.clear(); r.code = "bad_tones"; r.message = "tones must be an array"; return r; }
    if (tones.size() > size_t(MAX_TONES)) { out.clear(); r.code = "too_many_tones"; r.message = "at most 4 tones"; return r; }
    out["type"] = "drive";
    JsonArray ot = out["tones"].to<JsonArray>();
    for (JsonVariantConst t : tones) {
      if (!t.is<JsonObjectConst>() || !isNum(t["f"])) { out.clear(); r.code = "bad_tones"; r.message = "each tone needs a numeric frequency"; return r; }
      JsonObject o = ot.add<JsonObject>();
      o["f"] = numOr(t["f"], DRIVE_HZ_MIN, DRIVE_HZ_MAX, DRIVE_HZ_MIN);
      o["a"] = numOr(t["a"], 0, 1, 0);
      const char* w = t["wave"] | "";
      const char* wave = "sine";
      for (const char* x : WAVES) if (!std::strcmp(w, x)) wave = x;
      o["wave"] = wave;
    }
    out["ramp_ms"] = numOr(in["ramp_ms"], 20, 60000, 800);
    if (in["lab"].is<bool>() && in["lab"].as<bool>()) out["lab"] = true;
    r.ok = true;
    return r;
  }
  if (!std::strcmp(type, "light")) {
    JsonVariantConst s = in["scene"];
    if (!s.is<JsonObjectConst>()) { out.clear(); r.code = "bad_scene"; r.message = "scene must be an object"; return r; }
    const char* mode = s["mode"] | "";
    const char* m = nullptr;
    for (const char* x : MODES) if (!std::strcmp(mode, x)) m = x;
    if (!m) { out.clear(); r.code = "bad_mode"; r.message = "unknown light mode"; return r; }
    JsonVariantConst cs = s["colors"];
    if (!cs.isNull() && (!cs.is<JsonArrayConst>() || cs.size() > 8)) { out.clear(); r.code = "bad_color"; r.message = "colors must be up to 8 #rrggbb strings"; return r; }
    out["type"] = "light";
    JsonObject os = out["scene"].to<JsonObject>();
    os["mode"] = m;
    JsonArray oc = os["colors"].to<JsonArray>();
    if (!cs.isNull())
      for (JsonVariantConst c : cs.as<JsonArrayConst>()) {
        const char* str = c.is<const char*>() ? c.as<const char*>() : nullptr;
        if (!isColor(str)) { out.clear(); r.code = "bad_color"; r.message = "colors must be #rrggbb"; return r; }
        char low[8];
        for (int i = 0; i < 7; i++) low[i] = char(std::tolower(str[i]));
        low[7] = 0;
        oc.add(std::string(low));
      }
    os["fade_ms"] = numOr(s["fade_ms"], 333, 60000, 1500);
    os["brightness"] = numOr(s["brightness"], 0, 1, 1);
    os["n"] = std::floor(numOr(s["n"], 2, 12, 6) + 0.5);
    os["hz"] = numOr(s["hz"], 5, 2000, 40);
    r.ok = true;
    return r;
  }
  out.clear();
  r.code = "unknown_type";
  r.message = "unknown message type";
  return r;
}

static void line(const JsonDocument& d, std::string& out) {
  serializeJson(d, out);
  out += '\n';
}
static void error(const char* code, const char* msg, std::string& out) {
  JsonDocument d;
  d["v"] = 1; d["type"] = "error"; d["code"] = code; d["message"] = msg;
  line(d, out);
}
static void event(const char* kind, const std::string& detail, std::string& out) {
  JsonDocument d;
  d["v"] = 1; d["type"] = "event"; d["kind"] = kind; d["detail"] = detail;
  line(d, out);
}

void Chamber::handleLine(const char* text, uint32_t now, std::string& reply) {
  if (!booted_) { bootMs_ = now; booted_ = true; }
  JsonDocument in;
  if (deserializeJson(in, text)) { error("bad_json", "could not read the message as JSON", reply); return; }
  JsonDocument m;
  const NormalizeResult r = normalize(in.as<JsonVariantConst>(), m);
  if (!r.ok) { error(r.code, r.message, reply); return; }
  // any valid message is proof that the app is alive
  lastBeat_ = now;
  if (wd_ != WatchdogState::Ok) wd_ = WatchdogState::Ok;
  const char* type = m["type"];
  if (!std::strcmp(type, "hello")) hello(reply);
  else if (!std::strcmp(type, "status")) status(now, reply);
  else if (!std::strcmp(type, "drive")) drive(m.as<JsonVariantConst>(), now, reply);
  else if (!std::strcmp(type, "light")) { light(m.as<JsonVariantConst>(), now); JsonDocument a; a["v"] = 1; a["type"] = "ack"; a["of"] = "light"; a["notes"].to<JsonArray>(); line(a, reply); }
  else if (!std::strcmp(type, "stop")) { stopAll(m["fade_ms"].as<uint32_t>(), now); JsonDocument a; a["v"] = 1; a["type"] = "ack"; a["of"] = "stop"; a["notes"].to<JsonArray>(); line(a, reply); }
  // heartbeat: nothing to send back
}

void Chamber::drive(JsonVariantConst m, uint32_t now, std::string& reply) {
  JsonDocument a;
  a["v"] = 1; a["type"] = "ack"; a["of"] = "drive";
  JsonArray notes = a["notes"].to<JsonArray>();
  nTones_ = 0;
  for (JsonVariantConst t : m["tones"].as<JsonArrayConst>()) {
    Tone& x = tones_[nTones_++];
    x.f = t["f"].as<float>();
    x.a = t["a"].as<float>();
    const char* w = t["wave"];
    x.wave = !std::strcmp(w, "triangle") ? Wave::Triangle : !std::strcmp(w, "soft-square") ? Wave::SoftSquare : Wave::Sine;
  }
  const bool lab = m["lab"].is<bool>() && CLC_ALLOW_LAB;
  if (m["lab"].is<bool>() && !CLC_ALLOW_LAB) notes.add("lab mode is switched off in this firmware");
  const DriveGuardResult g = guardDriveTones(tones_, nTones_, lab);
  if (g.beats && !lab) {
    char buf[96];
    std::snprintf(buf, sizeof buf, "a tone was limited to 10 %% (beat %.1f Hz in the 3-60 Hz flicker band)", g.worstBeatHz);
    notes.add(buf);
    lastGuard_ = buf;
    guardCount_++;
  } else if (g.beats && lab) notes.add("LAB MODE: beats in the flicker band left as they are");
  if (thermal_) {
    notes.add("thermal cut: drive stays off until the amp and transducer cool down");
  } else {
    const uint32_t ramp = m["ramp_ms"].as<uint32_t>();
    synth_.setTones(tones_, nTones_, ramp);
    if (silenced_ || synth_.masterGain() < 1.f) { synth_.fadeMaster(1.f, ramp); silenced_ = false; }
  }
  line(a, reply);
}

void Chamber::light(JsonVariantConst m, uint32_t now) {
  JsonVariantConst s = m["scene"];
  Scene sc;
  const char* mode = s["mode"];
  sc.mode = !std::strcmp(mode, "palette") ? LightMode::Palette : !std::strcmp(mode, "hue") ? LightMode::Hue : !std::strcmp(mode, "octave") ? LightMode::Octave
          : !std::strcmp(mode, "pattern") ? LightMode::Pattern : !std::strcmp(mode, "bilateral") ? LightMode::Bilateral : LightMode::Off;
  for (JsonVariantConst c : s["colors"].as<JsonArrayConst>()) {
    if (sc.nColors >= 8) break;
    const char* h = c;
    unsigned v = 0;
    std::sscanf(h + 1, "%6x", &v);
    sc.colors[sc.nColors++] = {float((v >> 16) & 255) / 255.f, float((v >> 8) & 255) / 255.f, float(v & 255) / 255.f};
  }
  sc.fadeMs = s["fade_ms"].as<uint32_t>();
  sc.brightness = s["brightness"].as<float>();
  sc.n = s["n"].as<int>();
  sc.hz = s["hz"].as<float>();
  lights_.setScene(sc, now);
}

void Chamber::stopAll(uint32_t fadeMs, uint32_t now) {
  if (fadeMs < MIN_STOP_FADE_MS) fadeMs = MIN_STOP_FADE_MS;
  synth_.fadeMaster(0.f, fadeMs);
  silenced_ = true;
  Scene off;
  off.fadeMs = fadeMs;
  lights_.setScene(off, now);
}

void Chamber::tick(uint32_t now, std::string& events) {
  if (!booted_) { bootMs_ = now; booted_ = true; }
  if (wd_ == WatchdogState::Ok && now - lastBeat_ > WATCHDOG_MS) {
    wd_ = WatchdogState::Fading;
    fadeStart_ = now;
    stopAll(WATCHDOG_FADE_MS, now);
    event("watchdog", "no heartbeat for 3 s: fading drive and lights to safe idle over 2 s", events);
  } else if (wd_ == WatchdogState::Fading && now - fadeStart_ >= WATCHDOG_FADE_MS) {
    wd_ = WatchdogState::Idle;
    nTones_ = 0;
    synth_.setTones(tones_, 0, MIN_RAMP_MS);
  }
  const bool hot = (std::isfinite(ampC_) && ampC_ >= AMP_CUT_C) || (std::isfinite(transC_) && transC_ >= TRANSDUCER_CUT_C);
  const bool cool = (!std::isfinite(ampC_) || ampC_ < AMP_CUT_C - THERMAL_HYST_C) && (!std::isfinite(transC_) || transC_ < TRANSDUCER_CUT_C - THERMAL_HYST_C);
  if (!thermal_ && hot) {
    thermal_ = true;
    synth_.fadeMaster(0.f, WATCHDOG_FADE_MS);
    silenced_ = true;
    event("thermal", "too hot: drive faded out; it stays off until things cool down", events);
  } else if (thermal_ && cool) {
    thermal_ = false;
    event("thermal", "cooled down: drive can be started again", events);
  }
}

void Chamber::hello(std::string& reply) {
  JsonDocument d;
  d["v"] = 1; d["type"] = "hello_ok"; d["protocol"] = "clc-chamber/1"; d["fw"] = CLC_FW_VERSION; d["board"] = CLC_BOARD;
  d["leds"] = lights_.pixels(); d["rgbw"] = true;
  JsonArray tr = d["transports"].to<JsonArray>();
  tr.add("serial"); tr.add("ble");
  JsonObject l = d["limits"].to<JsonObject>();
  JsonArray hz = l["driveHz"].to<JsonArray>();
  hz.add(DRIVE_HZ_MIN); hz.add(DRIVE_HZ_MAX);
  l["maxTones"] = MAX_TONES; l["ampCeiling"] = AMP_CEILING; l["watchdogMs"] = WATCHDOG_MS; l["watchdogFadeMs"] = WATCHDOG_FADE_MS;
  l["ledFps"] = LED_FPS; l["minLightFadeMs"] = int(MIN_FADE_MS);
  d["labAllowed"] = bool(CLC_ALLOW_LAB);
  line(d, reply);
}

void Chamber::status(uint32_t now, std::string& reply) {
  JsonDocument d;
  d["v"] = 1; d["type"] = "status"; d["uptime_ms"] = now - bootMs_;
  d["watchdog"] = wd_ == WatchdogState::Ok ? "ok" : wd_ == WatchdogState::Fading ? "fading" : "idle";
  JsonArray dr = d["drive"].to<JsonArray>();
  for (int i = 0; i < nTones_; i++) { JsonObject o = dr.add<JsonObject>(); o["f"] = synth_.voiceFreq(i); o["a"] = synth_.voiceAmp(i) * synth_.masterGain(); }
  static const char* names[] = {"off", "palette", "hue", "octave", "pattern", "bilateral"};
  JsonObject li = d["light"].to<JsonObject>();
  li["mode"] = names[int(lights_.scene().mode)];
  li["brightness"] = lights_.scene().brightness;
  JsonObject t = d["temps"].to<JsonObject>();
  if (std::isfinite(ampC_)) t["amp"] = ampC_; else t["amp"] = nullptr;
  if (std::isfinite(transC_)) t["transducer"] = transC_; else t["transducer"] = nullptr;
  d["thermalCut"] = thermal_;
  d["clips"] = synth_.clips;
  d["guardEvents"] = guardCount_ + lights_.guardEvents();
  d["lastGuard"] = lastGuard_;
  line(d, reply);
}
}  // namespace clc
