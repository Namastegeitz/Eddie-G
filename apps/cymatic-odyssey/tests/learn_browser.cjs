// P2 browser checks against the built app (apps/web/dist served locally):
//   node tests/learn_browser.cjs http://127.0.0.1:8770/ [shotDir]
// 1. Simulator: WebGL2 shader compiles and renders; fps and quality tier reported; SIMULATION mark visible.
// 2. Flicker: the rendered picture's mean brightness, sampled over ~9 s including a view switch, never makes
//    more than 3 transitions (>=10 % luminance swings) in any 1 s window.
// 3. CPU fallback with WebGL switched off.
// 4. Learn pages at 390, 820 and 1440 px: no horizontal scroll, no page errors.
const { chromium } = require("playwright");
const fs = require("fs");
const path = require("path");
const BASE = process.argv[2] || "http://127.0.0.1:8770/";
const SHOTS = process.argv[3] || null;
const results = [];
const check = (name, ok, detail = "") => results.push({ name, ok: !!ok, detail });

async function meanLuma(page) {
  const buf = await page.locator(".sim-stage canvas").screenshot({ type: "png" });
  return await page.evaluate(async (b64) => {
    const img = new Image();
    img.src = "data:image/png;base64," + b64;
    await img.decode();
    const c = document.createElement("canvas");
    c.width = 64; c.height = 64;
    const g = c.getContext("2d");
    g.drawImage(img, 0, 0, 64, 64);
    const d = g.getImageData(0, 0, 64, 64).data;
    let s = 0, n = 0;
    const lin = (v) => { v /= 255; return v <= 0.04045 ? v / 12.92 : ((v + 0.055) / 1.055) ** 2.4; };
    for (let i = 0; i < d.length; i += 4) { s += 0.2126 * lin(d[i]) + 0.7152 * lin(d[i + 1]) + 0.0722 * lin(d[i + 2]); n++; }
    return s / n;
  }, buf.toString("base64"));
}

/** transitions = excursions of >= 10 % of the brightest level that reverse direction; max count in any 1 s window */
function maxTransitionsPerSecond(samples) {
  const peak = Math.max(...samples.map((s) => s.y), 1e-6), thr = 0.1 * peak;
  const marks = [];
  let dir = 0, ext = samples[0].y;
  for (const s of samples) {
    if (dir >= 0) { if (s.y > ext) ext = s.y; else if (ext - s.y >= thr) { marks.push(s.t); dir = -1; ext = s.y; } }
    if (dir <= 0) { if (s.y < ext) ext = s.y; else if (s.y - ext >= thr) { marks.push(s.t); dir = 1; ext = s.y; } }
  }
  let worst = 0;
  for (let i = 0; i < marks.length; i++) worst = Math.max(worst, marks.filter((t) => t >= marks[i] && t < marks[i] + 1000).length);
  return { worst, transitions: marks.length };
}

(async () => {
  const b = await chromium.launch({ args: ["--use-angle=swiftshader", "--enable-unsafe-swiftshader"] });
  const ctx = await b.newContext({ viewport: { width: 390, height: 844 }, isMobile: true, hasTouch: true, deviceScaleFactor: 2 });
  const p = await ctx.newPage();
  const errors = [], warns = [];
  p.on("pageerror", (e) => errors.push(String(e)));
  p.on("console", (m) => { if (m.type() === "error") errors.push(m.text()); if (m.type() === "warning") warns.push(m.text()); });
  await p.addInitScript(() => localStorage.setItem("clc-safety-notice-v1", "yes"));

  // ---- 1. simulator on WebGL2
  await p.goto(BASE + "#/learn/simulator");
  await p.waitForTimeout(5000);
  const stats = (await p.textContent(".sim-stats")) || "";
  check("simulator runs on WebGL2 (shader compiled)", /WebGL2/.test(stats) && !warns.some((w) => /unavailable/.test(w)), stats.slice(0, 60));
  const fps = +(stats.match(/(\d+) fps/) || [0, 0])[1];
  check("simulator reports fps and a quality tier", fps > 0 && /quality (High|Medium|Low|Lowest)/.test(stats), `${fps} fps in headless software rendering (no GPU)`);
  check("SIMULATION mark is visible on the simulator", await p.isVisible(".sim-stage .simmark"));
  if (SHOTS) await p.screenshot({ path: path.join(SHOTS, "sim_390_project.png"), fullPage: true });

  // ---- 2. flicker check on the real rendered output, across a view switch (fade through dark)
  const samples = [];
  const t0 = Date.now();
  let switched = false;
  while (Date.now() - t0 < 9000) {
    if (!switched && Date.now() - t0 > 4000) { await p.click("text=Camera above, LED ring"); switched = true; }
    samples.push({ t: Date.now() - t0, y: await meanLuma(p) });
  }
  const fl = maxTransitionsPerSecond(samples);
  check("rendered brightness: at most 3 transitions in any 1 s (view switch included)", fl.worst <= 3, `${samples.length} samples, worst ${fl.worst} in 1 s, ${fl.transitions} in 9 s`);
  await p.click("text=N-wave pattern");
  await p.waitForTimeout(1500);
  if (SHOTS) await p.locator(".sim-stage").screenshot({ path: path.join(SHOTS, "sim_reflect_nwave.png") });
  check("no page errors on the simulator", errors.length === 0, errors.slice(0, 2).join(" | "));

  // ---- 3. CPU fallback
  const b2 = await chromium.launch({ args: ["--disable-3d-apis"] });
  const p2 = await (await b2.newContext({ viewport: { width: 820, height: 1180 } })).newPage();
  const e2 = [];
  p2.on("pageerror", (e) => e2.push(String(e)));
  await p2.addInitScript(() => localStorage.setItem("clc-safety-notice-v1", "yes"));
  await p2.goto(BASE + "#/learn/simulator");
  await p2.waitForTimeout(4000);
  const s2 = (await p2.textContent(".sim-stats")) || "";
  check("with WebGL off the simulator falls back to the CPU renderer", /CPU/.test(s2) && e2.length === 0, s2.slice(0, 50));
  if (SHOTS) await p2.locator(".sim-stage").screenshot({ path: path.join(SHOTS, "sim_cpu.png") });
  await b2.close();

  // ---- 4. Learn pages at three sizes
  const pages = ["learn", "learn/dispersion", "learn/bowl", "learn/chladni", "learn/symmetry", "learn/beats", "learn/science", "styles", "shows"];
  for (const [w, h] of [[390, 844], [820, 1180], [1440, 900]]) {
    const c3 = await b.newContext({ viewport: { width: w, height: h }, isMobile: w < 700, hasTouch: w < 700 });
    const q = await c3.newPage();
    const e3 = [];
    q.on("pageerror", (e) => e3.push(String(e)));
    q.on("console", (m) => m.type() === "error" && e3.push(m.text()));
    await q.addInitScript(() => localStorage.setItem("clc-safety-notice-v1", "yes"));
    let worst = 0, where = "";
    for (const r of pages) {
      await q.goto(BASE + "#/" + r);
      await q.waitForTimeout(r === "learn/bowl" || r === "learn/symmetry" ? 1500 : 600);
      if (r === "learn/symmetry") { await q.click("text=12-fold"); await q.waitForTimeout(400); }
      const ov = await q.evaluate(() => document.documentElement.scrollWidth - innerWidth);
      if (ov > worst) { worst = ov; where = r; }
      if (SHOTS && (w === 390 || w === 1440) && ["learn/symmetry", "learn/dispersion", "learn/bowl"].includes(r)) await q.screenshot({ path: path.join(SHOTS, `${r.replace("/", "_")}_${w}.png`), fullPage: true });
    }
    check(`Learn and Library pages at ${w} px: no horizontal scrolling, no errors`, worst === 0 && e3.length === 0, worst ? `${worst}px on ${where}` : e3.slice(0, 2).join(" | "));
    await c3.close();
  }
  await b.close();
  let failed = 0;
  for (const r of results) { console.log(`${r.ok ? "PASS" : "FAIL"}  ${r.name}${r.detail ? "  (" + r.detail + ")" : ""}`); if (!r.ok) failed++; }
  console.log(`${results.length - failed}/${results.length} passed`);
  process.exit(failed ? 1 : 0);
})();
