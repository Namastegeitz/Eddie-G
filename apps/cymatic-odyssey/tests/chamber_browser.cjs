// P3 browser checks of the Chamber page with the simulated chamber (built app served locally):
//   node tests/chamber_browser.cjs http://127.0.0.1:8770/ [shotDir]
const { chromium } = require("playwright");
const path = require("path");
const BASE = process.argv[2] || "http://127.0.0.1:8770/";
const SHOTS = process.argv[3] || null;
const results = [];
const check = (name, ok, detail = "") => results.push({ name, ok: !!ok, detail });

(async () => {
  const b = await chromium.launch();
  const ctx = await b.newContext({ viewport: { width: 390, height: 844 }, isMobile: true, hasTouch: true });
  const p = await ctx.newPage();
  const errors = [];
  p.on("pageerror", (e) => errors.push(String(e)));
  p.on("console", (m) => m.type() === "error" && errors.push(m.text()));
  p.on("dialog", (d) => d.dismiss());
  await p.addInitScript(() => localStorage.setItem("clc-safety-notice-v1", "yes"));
  await p.goto(BASE + "#/chamber");
  await p.click("button:has-text(\"Simulated chamber\")");
  await p.waitForSelector("text=Its own limits", { timeout: 5000 });
  check("connects to the simulated chamber and shows its limits", await p.isVisible("text=watchdog 3 s"));
  await p.click("text=Play (0.8 s ramp)");
  await p.waitForTimeout(2600);
  const st1 = await p.textContent(".status-line");
  check("test tone reaches the chamber", /watchdog: ok/.test(st1) && /40\.0 Hz at/.test(st1), st1.trim().slice(0, 80));
  await p.click(".chips >> text=Pattern-sync");
  await p.click("text=Show on the ring");
  await p.waitForTimeout(1600);
  const lit = await p.$$eval("circle.led", (cs) => cs.filter((c) => c.getAttribute("fill") !== "rgb(0,0,0)" && c.getAttribute("fill") !== "#000").length);
  check("LED ring shows the pattern-sync scene", lit >= 8, `${lit} LEDs lit`);
  if (SHOTS) await p.screenshot({ path: path.join(SHOTS, "chamber_390.png"), fullPage: true });
  // watchdog test: pause the heartbeat
  await p.check("text=Watchdog test: pause the heartbeat");
  const t0 = Date.now();
  let fadingAt = 0;
  const lum = async () => p.$$eval("circle.led", (cs) => cs.reduce((s, c) => { const m = (c.getAttribute("fill") || "").match(/\d+/g); return s + (m ? +m[0] + +m[1] + +m[2] : 0); }, 0));
  while (Date.now() - t0 < 9000) {
    const log = await p.textContent(".log").catch(() => "");
    if (!fadingAt && /"kind":"watchdog"/.test(log || "")) fadingAt = Date.now() - t0;
    if (fadingAt && Date.now() - t0 > fadingAt + 2300) break;
    await p.waitForTimeout(100);
  }
  const ringAfter = await lum();
  check("pausing the heartbeat trips the chamber's watchdog in about 3 s", fadingAt > 2000 && fadingAt < 4500, `event after ${(fadingAt / 1000).toFixed(1)} s`);
  check("the LED ring has faded to dark 2 s later", ringAfter < 30, `ring sum ${ringAfter}`);
  await p.uncheck("text=Watchdog test: pause the heartbeat");
  await p.waitForTimeout(2500);
  const st2 = await p.textContent(".status-line");
  check("after resuming, sound stays off until you play again", /drive off/.test(st2), st2.trim().slice(0, 60));
  // guard on two beating tones
  await p.check("text=Second tone");
  await p.click("text=Play (0.8 s ramp)");
  await p.waitForTimeout(800);
  const note = (await p.textContent(".guard-note.lim").catch(() => "")) || "";
  check("two tones beating at 10 Hz are limited by the chamber's guard", /limited to 10 %/.test(note), note.slice(0, 70));
  // the top of the drive range (1440 Hz), typed into the frequency box
  await p.uncheck("label.tog:has-text(\"Second tone\") input");
  await p.fill('input[aria-label="Frequency in hertz"]', "1440");
  await p.press('input[aria-label="Frequency in hertz"]', "Enter");
  await p.click("text=Play (0.8 s ramp)");
  await p.waitForTimeout(2300);
  const stHi = await p.textContent(".status-line");
  const hiNote = await p.isVisible("text=Above 200 Hz the ripples");
  check("drive reaches 1440 Hz, with the high-range note", /1440\.0 Hz at/.test(stHi) && hiNote, stHi.trim().slice(0, 60));
  // FADE ALL reaches the chamber
  await p.click(".fade-all");
  await p.waitForTimeout(4500);
  const st3 = await p.textContent(".status-line");
  check("FADE ALL fades the chamber out", /drive (off|.*at 0 %)/.test(st3), st3.trim().slice(0, 70));
  await p.click("text=Disconnect");
  await p.waitForTimeout(300);
  check("disconnects cleanly", await p.isVisible("button:has-text(\"Simulated chamber\")"));
  const ov = await p.evaluate(() => document.documentElement.scrollWidth - innerWidth);
  check("no horizontal scrolling at 390 px; no page errors", ov === 0 && errors.length === 0, errors.slice(0, 2).join(" | ") || `overflow ${ov}`);
  // Studio shows the chamber/device controls without errors
  await p.goto(BASE + "#/studio");
  await p.waitForTimeout(800);
  check("Studio offers to connect a chamber", await p.isVisible("text=Have a chamber?"));
  // the in-app hardware guides open offline-capable pages that fit a phone
  for (const [file, must] of [["build-guide.html", "Wiring"], ["hardware-safety.html", "Builder safety checklist"], ["bom.html", "Parts list"]]) {
    await p.goto(BASE + "hardware/" + file);
    const ok = (await p.isVisible(`h2:has-text("${must}"), h1:has-text("${must}")`).catch(() => false));
    const ovh = await p.evaluate(() => document.documentElement.scrollWidth - innerWidth);
    const broken = await p.$$eval("a[href]", (as) => as.map((a) => a.getAttribute("href")).filter((h) => /\.md(#|$)/.test(h) && !/^https:/.test(h)));
    check(`hardware page ${file} renders at 390 px`, ok && ovh === 0 && broken.length === 0, `overflow ${ovh}${broken.length ? ", raw .md links " + broken.join(",") : ""}`);
    if (SHOTS) await p.screenshot({ path: path.join(SHOTS, `hw-${file.replace(".html", "")}.png`), fullPage: false });
  }
  await p.goto(BASE + "#/build");
  await p.click("text=Controller firmware");
  const fw = await p.$$eval("a[href*='firmware/']", (as) => as.map((a) => a.getAttribute("href")));
  check("Build page lists both firmware images and checksums", fw.length === 3 && fw.every((h) => /files\/firmware\//.test(h)), fw.map((h) => h.split("/").pop()).join(", "));
  // the simulator can light its ring like the chamber's last scene
  await p.goto(BASE + "#/chamber");
  await p.click("button:has-text(\"Simulated chamber\")");
  await p.waitForSelector("text=Its own limits", { timeout: 5000 });
  await p.click(".chips >> text=Octave Colour");
  await p.click("text=Show on the ring");
  await p.evaluate(() => { location.hash = "#/learn/simulator"; });
  await p.waitForTimeout(1000);
  const opt = await p.$$eval("option[value=chamber]", (o) => o.length);
  check("simulator offers the chamber's LED ring colours", opt === 1);
  await b.close();
  let failed = 0;
  for (const r of results) { console.log(`${r.ok ? "PASS" : "FAIL"}  ${r.name}${r.detail ? "  (" + r.detail + ")" : ""}`); if (!r.ok) failed++; }
  console.log(`${results.length - failed}/${results.length} passed`);
  process.exit(failed ? 1 : 0);
})();
