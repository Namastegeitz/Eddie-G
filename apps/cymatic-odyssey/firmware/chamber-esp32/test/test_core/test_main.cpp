// Native unit tests of the chamber firmware core: pio test -e native
#include <unity.h>
#include <cmath>
#include <cstdint>
#include <fstream>
#include <sstream>
#include <string>
#include <vector>
#include <ArduinoJson.h>
#include "chamber.h"
using namespace clc;

void setUp() {}
void tearDown() {}

// ---- shared protocol vectors (packages/core-protocol/vectors.json)
static void test_protocol_vectors() {
  std::ifstream f(CLC_VECTORS);
  TEST_ASSERT_TRUE_MESSAGE(f.good(), "vectors.json not found");
  std::stringstream ss;
  ss << f.rdbuf();
  JsonDocument doc;
  TEST_ASSERT_FALSE(deserializeJson(doc, ss.str()));
  int n = 0;
  for (JsonVariantConst c : doc["cases"].as<JsonArrayConst>()) {
    JsonDocument out;
    const NormalizeResult r = normalize(c["in"], out);
    const char* name = c["name"];
    if (!c["error"].isNull()) {
      TEST_ASSERT_FALSE_MESSAGE(r.ok, name);
      TEST_ASSERT_EQUAL_STRING_MESSAGE(c["error"].as<const char*>(), r.code, name);
    } else {
      TEST_ASSERT_TRUE_MESSAGE(r.ok, name);
      std::string a, b;
      serializeJson(out, a);
      serializeJson(c["out"], b);
      TEST_ASSERT_TRUE_MESSAGE(out.as<JsonVariantConst>() == c["out"], (std::string(name) + ": got " + a + " want " + b).c_str());
    }
    n++;
  }
  TEST_ASSERT_GREATER_THAN(15, n);
}

// ---- flicker guard property test (spec 9.1)
static uint32_t rng = 7;
static float rnd() { rng = rng * 1664525u + 1013904223u; return float(rng) / 4294967296.f; }
static int worstTransitionsPerSecond(const std::vector<std::pair<uint32_t, float>>& ys, float thr) {
  std::vector<uint32_t> marks;
  int dir = 0;
  float ext = ys[0].second;
  for (auto& [t, y] : ys) {
    if (dir >= 0) { if (y > ext) ext = y; else if (ext - y >= thr) { marks.push_back(t); dir = -1; ext = y; } }
    if (dir <= 0) { if (y < ext) ext = y; else if (y - ext >= thr) { marks.push_back(t); dir = 1; ext = y; } }
  }
  int worst = 0;
  for (size_t i = 0; i < marks.size(); i++) { int c = 0; for (size_t j = i; j < marks.size() && marks[j] < marks[i] + 1000; j++) c++; if (c > worst) worst = c; }
  return worst;
}
static void test_flicker_guard_property() {
  for (int run = 0; run < 200; run++) {
    FlickerGuard g;
    std::vector<std::pair<uint32_t, float>> ys;
    RGB target;
    const uint32_t hold = 5 + uint32_t(rnd() * 120);  // targets switch every 5-125 ms: strobe attempts
    for (uint32_t t = 0; t <= 8000; t += 5) {
      if (t % hold == 0) target = {rnd() < 0.5f ? 0.f : rnd(), rnd() < 0.5f ? 0.f : rnd(), rnd()};
      ys.push_back({t, luminance(g.process(t, target))});
    }
    TEST_ASSERT_LESS_OR_EQUAL(MAX_TRANSITIONS, worstTransitionsPerSecond(ys, LIGHT_THRESHOLD));
  }
}
static void test_flicker_guard_red_is_stricter() {
  FlickerGuard g;
  std::vector<std::pair<uint32_t, float>> ys;
  for (uint32_t t = 0; t <= 6000; t += 5) {
    const RGB red = ((t / 40) % 2) ? RGB{1, 0, 0} : RGB{0, 0, 0};  // 12.5 Hz red strobe attempt
    ys.push_back({t, luminance(g.process(t, red))});
  }
  TEST_ASSERT_LESS_OR_EQUAL(MAX_RED_TRANSITIONS, worstTransitionsPerSecond(ys, LIGHT_RED_THRESHOLD * 0.2126f));
}

// ---- drive guard (spec 9.1, 9.2)
static void test_drive_guard() {
  Tone t[2] = {{40, 0.6f, Wave::Sine}, {50, 0.5f, Wave::Sine}};
  DriveGuardResult r = guardDriveTones(t, 2, false);
  TEST_ASSERT_EQUAL(1, r.beats);
  TEST_ASSERT_FLOAT_WITHIN(1e-6, 0.06f, t[1].a);  // 10 % of the stronger tone
  Tone l[2] = {{40, 0.6f, Wave::Sine}, {50, 0.5f, Wave::Sine}};
  guardDriveTones(l, 2, true);
  TEST_ASSERT_FLOAT_WITHIN(1e-6, 0.5f, l[1].a);  // Lab: untouched
  Tone far[2] = {{40, 0.6f, Wave::Sine}, {170, 0.5f, Wave::Sine}};  // Δ 130, water Δ 65: outside the band
  TEST_ASSERT_EQUAL(0, guardDriveTones(far, 2, false).beats);
  Tone top[2] = {{1440, 0.3f, Wave::Sine}, {1000, 0.3f, Wave::Sine}};  // the top of the range is kept
  guardDriveTones(top, 2, false);
  TEST_ASSERT_EQUAL_FLOAT(1440, top[0].f);
  TEST_ASSERT_EQUAL_FLOAT(0.3f, top[1].a);
  Tone hiBeat[2] = {{1400, 0.6f, Wave::Sine}, {1410, 0.5f, Wave::Sine}};  // the beat rule applies up here too
  TEST_ASSERT_EQUAL(1, guardDriveTones(hiBeat, 2, false).beats);
  TEST_ASSERT_FLOAT_WITHIN(1e-6, 0.06f, hiBeat[1].a);
  Tone clamp[1] = {{2000, 2, Wave::Sine}};
  guardDriveTones(clamp, 1, false);
  TEST_ASSERT_EQUAL_FLOAT(1440, clamp[0].f);
  TEST_ASSERT_EQUAL_FLOAT(1, clamp[0].a);
  TEST_ASSERT_FLOAT_WITHIN(1e-6, 0.25f, driveLowFrequencyCap(5));
  TEST_ASSERT_EQUAL_FLOAT(1, driveLowFrequencyCap(40));
}

// ---- synth: hard ceiling, click-free glides, ramps (spec 3.2)
static void test_synth_ceiling() {
  Synth s(44100);
  Tone t[4] = {{40, 1, Wave::SoftSquare}, {55, 1, Wave::SoftSquare}, {80, 1, Wave::SoftSquare}, {120, 1, Wave::SoftSquare}};
  s.setTones(t, 4, 20);
  std::vector<float> buf(44100);
  s.render(buf.data(), int(buf.size()));
  for (float y : buf) TEST_ASSERT_TRUE(std::fabs(y) < AMP_CEILING);
  TEST_ASSERT_GREATER_THAN(0u, s.clips);  // the knee was needed
}
static void test_synth_glide_click_free() {
  Synth s(44100);
  Tone a[1] = {{40, 0.5f, Wave::Sine}};
  s.setTones(a, 1, 200);
  std::vector<float> warm(44100);
  s.render(warm.data(), int(warm.size()));
  Tone b[1] = {{200, 0.5f, Wave::Sine}};
  s.setTones(b, 1, 1000);
  std::vector<float> buf(2 * 44100);
  s.render(buf.data(), int(buf.size()));
  float maxStep = 0;
  for (size_t i = 1; i < buf.size(); i++) maxStep = std::fmax(maxStep, std::fabs(buf[i] - buf[i - 1]));
  const float bound = 0.5f * 6.2832f * 200.f / 44100.f * 1.1f;
  TEST_ASSERT_LESS_THAN_FLOAT(bound, maxStep);
}
static void test_synth_ramp() {
  Synth s(44100);
  Tone a[1] = {{40, 0.5f, Wave::Sine}};
  s.setTones(a, 1, 1000);
  std::vector<float> buf(22050);  // half the ramp
  s.render(buf.data(), int(buf.size()));
  TEST_ASSERT_FLOAT_WITHIN(0.02f, 0.25f, s.voiceAmp(0));
}

// ---- watchdog (spec 3.2): no heartbeat for 3 s -> fade drive and lights to safe idle over 2 s
static float blockPeak(Chamber& c, int frames) {
  std::vector<float> b(frames);
  c.renderAudio(b.data(), frames);
  float p = 0;
  for (float y : b) p = std::fmax(p, std::fabs(y));
  return p;
}
static void test_watchdog_fades_within_2s() {
  const float SR = 44100;
  Chamber c(SR, 24);
  std::string out, ev;
  c.handleLine("{\"v\":1,\"type\":\"hello\"}", 0, out);
  c.handleLine("{\"v\":1,\"type\":\"drive\",\"tones\":[{\"f\":40,\"a\":0.5}],\"ramp_ms\":200}", 0, out);
  c.handleLine("{\"v\":1,\"type\":\"light\",\"scene\":{\"mode\":\"palette\",\"colors\":[\"#ffffff\"],\"fade_ms\":333}}", 0, out);
  uint32_t t = 0;
  float playing = 0;
  // the app sends heartbeats for 2.5 s, then goes silent
  for (; t <= 2500; t += 10) {
    if (t % 1000 == 0) c.handleLine("{\"v\":1,\"type\":\"heartbeat\",\"t\":1}", t, out);
    c.tick(t, ev);
    playing = blockPeak(c, int(SR / 100));
    c.lightFrame(t);
  }
  TEST_ASSERT_GREATER_THAN_FLOAT(0.3f, playing);
  TEST_ASSERT_TRUE(c.watchdog() == WatchdogState::Ok);
  uint32_t tripped = 0;
  for (; t <= 9000; t += 10) {
    c.tick(t, ev);
    if (!tripped && c.watchdog() == WatchdogState::Fading) tripped = t;
    const float p = blockPeak(c, int(SR / 100));
    c.lightFrame(t);
    if (tripped && t >= tripped + 2000 + 10) TEST_ASSERT_LESS_THAN_FLOAT(1e-4f, p);  // silent within 2 s
  }
  TEST_ASSERT_TRUE(tripped >= 2000 + 3000 && tripped <= 2000 + 3000 + 20);  // last heartbeat at 2000 ms
  TEST_ASSERT_TRUE(ev.find("\"kind\":\"watchdog\"") != std::string::npos);
  TEST_ASSERT_TRUE(c.watchdog() == WatchdogState::Idle);
  const RGB* px = c.lightFrame(9000);
  for (int i = 0; i < 24; i++) TEST_ASSERT_LESS_THAN_FLOAT(0.01f, luminance(px[i]));
  // a heartbeat alone does not bring the sound back; a new drive command does
  c.handleLine("{\"v\":1,\"type\":\"heartbeat\",\"t\":2}", 9000, out);
  TEST_ASSERT_LESS_THAN_FLOAT(1e-4f, blockPeak(c, 4410));
}

static void test_stop_and_thermal() {
  Chamber c(44100, 8);
  std::string out, ev;
  c.handleLine("{\"v\":1,\"type\":\"drive\",\"tones\":[{\"f\":40,\"a\":0.5}],\"ramp_ms\":20}", 0, out);
  blockPeak(c, 4410);
  c.handleLine("{\"v\":1,\"type\":\"stop\",\"fade_ms\":10}", 100, out);  // raised to 2000 ms
  TEST_ASSERT_GREATER_THAN_FLOAT(0.1f, blockPeak(c, 44100));  // still fading after 1 s
  blockPeak(c, 44100 + 4410);                                 // past the 2 s fade
  TEST_ASSERT_LESS_THAN_FLOAT(1e-4f, blockPeak(c, 4410));     // silent
  // thermal cut
  c.handleLine("{\"v\":1,\"type\":\"drive\",\"tones\":[{\"f\":40,\"a\":0.5}]}", 3000, out);
  c.setTemps(75.f, NAN);
  c.tick(3001, ev);
  TEST_ASSERT_TRUE(c.thermalCut());
  TEST_ASSERT_TRUE(ev.find("\"kind\":\"thermal\"") != std::string::npos);
  out.clear();
  c.handleLine("{\"v\":1,\"type\":\"drive\",\"tones\":[{\"f\":40,\"a\":0.5}]}", 3100, out);
  TEST_ASSERT_TRUE(out.find("thermal cut") != std::string::npos);
  c.setTemps(60.f, NAN);
  c.tick(3200, ev);
  TEST_ASSERT_FALSE(c.thermalCut());
}

static void test_replies() {
  Chamber c(44100, 24);
  std::string out;
  c.handleLine("{\"v\":1,\"type\":\"hello\"}", 0, out);
  TEST_ASSERT_TRUE(out.find("\"type\":\"hello_ok\"") != std::string::npos);
  TEST_ASSERT_TRUE(out.find("\"watchdogMs\":3000") != std::string::npos);
  out.clear();
  c.handleLine("not json", 0, out);
  TEST_ASSERT_TRUE(out.find("\"code\":\"bad_json\"") != std::string::npos);
  out.clear();
  c.handleLine("{\"v\":1,\"type\":\"light\",\"scene\":{\"mode\":\"strobe\"}}", 0, out);
  TEST_ASSERT_TRUE(out.find("\"code\":\"bad_mode\"") != std::string::npos);
  out.clear();
  c.handleLine("{\"v\":1,\"type\":\"drive\",\"tones\":[{\"f\":40,\"a\":0.6},{\"f\":50,\"a\":0.5}]}", 0, out);
  TEST_ASSERT_TRUE(out.find("limited to 10 %") != std::string::npos);
  out.clear();
  c.handleLine("{\"v\":1,\"type\":\"status\"}", 10, out);
  TEST_ASSERT_TRUE(out.find("\"type\":\"status\"") != std::string::npos);
  TEST_ASSERT_TRUE(out.find("\"amp\":null") != std::string::npos);
}

// ---- lights (spec 7)
static void test_lights() {
  const OctaveColour o = octaveColour(440);
  TEST_ASSERT_EQUAL(40, o.octaves);
  TEST_ASSERT_FLOAT_WITHIN(0.05f, 619.68f, o.nm);
  Scene s;
  s.mode = LightMode::Pattern;
  s.n = 6;
  s.colors[0] = {1, 1, 1};
  s.nColors = 1;
  for (int i = 0; i < 48; i++) TEST_ASSERT_EQUAL_FLOAT(sceneColour(s, i, 48, 0).r, sceneColour(s, (i + 8) % 48, 48, 0).r);
  Lights L(12);
  L.setScene(s, 0);
  const RGB* f = L.frame(16);
  TEST_ASSERT_LESS_THAN_FLOAT(0.1f, luminance(f[0]));  // fades, never jumps
}

int main() {
  UNITY_BEGIN();
  RUN_TEST(test_protocol_vectors);
  RUN_TEST(test_flicker_guard_property);
  RUN_TEST(test_flicker_guard_red_is_stricter);
  RUN_TEST(test_drive_guard);
  RUN_TEST(test_synth_ceiling);
  RUN_TEST(test_synth_glide_click_free);
  RUN_TEST(test_synth_ramp);
  RUN_TEST(test_watchdog_fades_within_2s);
  RUN_TEST(test_stop_and_thermal);
  RUN_TEST(test_replies);
  RUN_TEST(test_lights);
  return UNITY_END();
}
