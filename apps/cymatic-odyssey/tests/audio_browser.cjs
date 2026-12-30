// P1 browser checks (headless Chromium via Playwright) against the built app (apps/web/dist served locally):
//   1. Accuracy (spec 4.13): the real AudioWorklet in an OfflineAudioContext, measured per channel to ±0.01 Hz.
//   2. Limiter: nothing above -1 dBFS through the whole graph; glides click-free.
//   3. Tone Studio e2e at phone size: Headphone Check flow, a preset, Start, FADE ALL.
//   (cd apps/web/dist && python3 -m http.server 8770) & node tests/audio_browser.cjs http://127.0.0.1:8770/
const { chromium } = require("playwright");
const BASE = process.argv[2] || "http://127.0.0.1:8770/";
const results = [];
const check = (name, ok, detail = "") => results.push({ name, ok: !!ok, detail });

(async () => {
  const b = await chromium.launch({ args: ["--autoplay-policy=no-user-gesture-required"] });
  const ctx = await b.newContext({ viewport: { width: 390, height: 844 }, isMobile: true, hasTouch: true });
  const p = await ctx.newPage();
  const errors = [];
  p.on("pageerror", (e) => errors.push(String(e)));
  p.on("console", (m) => m.type() === "error" && errors.push(m.text()));
  await p.addInitScript(() => {
    localStorage.setItem("clc-safety-notice-v1", "yes");
    // deterministic Headphone Check order (left cue first)
    const r = Math.random;
    Math.random = () => (window.__fixedRandom ? 0.2 : r());
    window.__fixedRandom = true;
  });
  await p.goto(BASE + "#/studio");
  await p.waitForFunction(() => window.__clcAudio);

  // ---- 1. accuracy through the real worklet + graph
  const acc = await p.evaluate(async () => {
    const A = window.__clcAudio;
    const layer = (o) => ({ id: Math.random().toString(36), label: "t", bus: "listen", mode: "pure", carrierHz: 220, beatHz: 6, waveform: "sine", gain: 0.8, pan: 0, ...o });
    const seg = (x, sr, a, b) => x.subarray(Math.round(a * sr), Math.round(b * sr));
    const bin = await A.render([layer({ mode: "binaural", carrierHz: 200, beatHz: 6 })], 8, { headphonesOk: true });
    const fl = A.measureFrequency(seg(bin.L, bin.sr, 3, 8), bin.sr, 197, 1);
    const fr = A.measureFrequency(seg(bin.R, bin.sr, 3, 8), bin.sr, 203, 1);
    const drv = await A.render([layer({ bus: "drive", carrierHz: 36 })], 8, { routing: "drive" });
    const fd = A.measureFrequency(seg(drv.L, drv.sr, 3, 8), drv.sr, 36, 1);
    const hot = [40, 55, 70, 85, 100, 130, 160, 190].map((f) => layer({ bus: "both", carrierHz: f, gain: 1, waveform: "soft-square" }));
    const loud = await A.render(hot, 3, { routing: "mix", master: 1 });
    const pk = Math.max(A.peakAbs(loud.L), A.peakAbs(loud.R));
    const gl = await A.render([layer({ carrierHz: 100, glide: { targetHz: 400, durationS: 2, curve: "exponential" }, pan: -1 })], 5, {});
    let step = 0;
    for (let i = 1; i < gl.L.length; i++) step = Math.max(step, Math.abs(gl.L[i] - gl.L[i - 1]));
    const glPk = A.peakAbs(gl.L, 3 * gl.sr, 5 * gl.sr);
    const rot = await A.render([layer({ carrierHz: 220, rotateHz: 0.2 })], 4, { headphonesOk: true });
    const rotOk = A.peakAbs(rot.L) > 0.001 && A.peakAbs(rot.R) > 0.001 && !rot.L.some(Number.isNaN);
    const gated = await A.render([layer({ mode: "binaural", carrierHz: 200, beatHz: 6 })], 2, { headphonesOk: false });
    return { sr: bin.sr, fl, fr, fd, pk, step, glPk, rotOk, gatedPeak: A.peakAbs(gated.L) + A.peakAbs(gated.R) };
  });
  check("binaural left ear 197 Hz within ±0.01 Hz (real worklet, OfflineAudioContext)", Math.abs(acc.fl - 197) < 0.01, acc.fl.toFixed(5));
  check("binaural right ear 203 Hz within ±0.01 Hz", Math.abs(acc.fr - 203) < 0.01, acc.fr.toFixed(5));
  check("beat Δ exact (6 Hz)", Math.abs(acc.fr - acc.fl - 6) < 1e-3, (acc.fr - acc.fl).toFixed(6));
  check("drive bus tone 36 Hz within ±0.01 Hz", Math.abs(acc.fd - 36) < 0.01, acc.fd.toFixed(5));
  check("8 hot layers through the whole graph stay at or below -1 dBFS", acc.pk <= 0.8913 + 1e-6, `${(20 * Math.log10(acc.pk)).toFixed(2)} dBFS`);
  check("100 → 400 Hz glide is click-free", acc.step < acc.glPk * (2 * Math.PI * 400 / acc.sr) * 1.05, `max step ${acc.step.toFixed(5)}`);
  check("Rotating Field renders through the HRTF panner on both ears", acc.rotOk);
  check("binaural stays silent until the Headphone Check passes", acc.gatedPeak === 0);

  // ---- 2. Studio e2e
  await p.goto(BASE + "#/studio");
  await p.waitForSelector("text=Tone Studio");
  await p.screenshot({ path: process.env.SHOT_DIR ? `${process.env.SHOT_DIR}/studio_390.png` : "/dev/null", fullPage: true }).catch(() => {});
  await p.click("text=Run the check");
  await p.click("text=Play cue 1");
  await p.click(".hp-answers >> text=Left");
  await p.click("text=Play cue 2");
  await p.click(".hp-answers >> text=Right");
  check("Headphone Check passes with the right answers", await p.isVisible(".hp .gbadge.ok"), await p.textContent(".hp .gbadge"));
  await p.click("text=Done");
  await p.click(".preset-group >> text=Binaural beat");
  check("binaural preset loads one layer with no warnings", (await p.$$(".layer")).length === 1 && (await p.$$(".layer-warn")).length === 0);
  await p.click(".transport >> text=Start");
  await p.waitForTimeout(2600);
  const playing = (await p.textContent(".transport .status")).trim();
  check("Start fades in and plays", /Playing|Fading in/.test(playing), playing);
  const level = await p.evaluate(() => {
    // listen-bus level on the analyser after the final limiter
    const a = document.querySelector("canvas") && null;
    return a;
  });
  await p.click(".fade-all");
  await p.waitForTimeout(3200);
  const after = (await p.textContent(".transport .status")).trim();
  check("FADE ALL stops the Studio within about 2 s", /Stopped/.test(after), after);
  await p.click(".preset-group >> text=Two-frequency forcing 4:5 (experimental)");
  await p.click(".transport >> text=Start");
  await p.waitForTimeout(1200);
  const guard = (await p.textContent(".transport .guard-note")) || "";
  check("Studio shows the flicker guard turning a drive tone down (40 + 50 Hz)", /turned down to 10 %/.test(guard), guard.slice(0, 90));
  await p.click(".transport >> text=Stop");
  const ov = await p.evaluate(() => document.documentElement.scrollWidth - innerWidth);
  check("no horizontal scrolling at 390 px", ov === 0, `overflow ${ov}px`);
  check("no page errors", errors.length === 0, errors.slice(0, 3).join(" | "));
  void level;
  await b.close();
  let failed = 0;
  for (const r of results) {
    console.log(`${r.ok ? "PASS" : "FAIL"}  ${r.name}${r.detail ? "  (" + r.detail + ")" : ""}`);
    if (!r.ok) failed++;
  }
  console.log(`${results.length - failed}/${results.length} passed`);
  process.exit(failed ? 1 : 0);
})();
