// Tuner browser checks (built app served locally), with Chromium's fake microphone playing a WAV file:
//   node tests/tuner_browser.cjs http://127.0.0.1:8770/ [shotDir]
// Makes its own test sounds: a singing-bowl-like tone (213.4 Hz with an inharmonic 2.71x partial) and A4 = 440 Hz.
const { chromium } = require("playwright");
const fs = require("fs");
const os = require("os");
const path = require("path");
const BASE = process.argv[2] || "http://127.0.0.1:8770/";
const SHOTS = process.argv[3] || null;
const results = [];
const check = (name, ok, detail = "") => results.push({ name, ok: !!ok, detail });

function wav(file, partials, seconds = 12, sr = 48000) {
  const n = seconds * sr, data = Buffer.alloc(n * 2);
  for (let i = 0; i < n; i++) {
    let v = 0;
    for (const [f, a] of partials) v += a * Math.sin(2 * Math.PI * f * (i / sr));
    data.writeInt16LE(Math.max(-32767, Math.min(32767, Math.round(v * 32767))), i * 2);
  }
  const h = Buffer.alloc(44);
  h.write("RIFF", 0); h.writeUInt32LE(36 + data.length, 4); h.write("WAVE", 8); h.write("fmt ", 12);
  h.writeUInt32LE(16, 16); h.writeUInt16LE(1, 20); h.writeUInt16LE(1, 22); h.writeUInt32LE(sr, 24);
  h.writeUInt32LE(sr * 2, 28); h.writeUInt16LE(2, 32); h.writeUInt16LE(16, 34); h.write("data", 36); h.writeUInt32LE(data.length, 40);
  fs.writeFileSync(file, Buffer.concat([h, data]));
}

async function session(wavFile, fn) {
  const b = await chromium.launch({ args: ["--use-fake-ui-for-media-stream", "--use-fake-device-for-media-stream", `--use-file-for-fake-audio-capture=${wavFile}`, "--autoplay-policy=no-user-gesture-required"] });
  const ctx = await b.newContext({ viewport: { width: 390, height: 844 }, isMobile: true, hasTouch: true, permissions: ["microphone"] });
  const p = await ctx.newPage();
  const errors = [];
  p.on("pageerror", (e) => errors.push(String(e)));
  p.on("console", (m) => m.type() === "error" && errors.push(m.text()));
  p.on("dialog", (d) => (d.type() === "prompt" ? d.accept("Test list") : d.accept()));
  await p.addInitScript(() => localStorage.setItem("clc-safety-notice-v1", "yes"));
  try {
    await fn(p);
  } finally {
    check(`no page errors (${path.basename(wavFile)})`, errors.length === 0, errors.slice(0, 3).join(" | "));
    await b.close();
  }
}
const hzShown = async (p) => parseFloat((await p.textContent(".readout .hz")) || "NaN");

(async () => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), "clc-tuner-"));
  const bowl = path.join(dir, "bowl.wav"), a440 = path.join(dir, "a440.wav");
  wav(bowl, [[213.4, 0.3], [2.71 * 213.4, 0.4], [5.2 * 213.4, 0.08]]);
  wav(a440, [[440, 0.25], [880, 0.08], [1320, 0.04]]);

  await session(bowl, async (p) => {
    await p.goto(BASE + "#/tuner");
    check("Tuner tab in the bottom bar", await p.isVisible(".tabs a[href='#/tuner']"));
    await p.click("text=Start listening");
    await p.waitForTimeout(3000);
    const hz = await hzShown(p);
    check("reads the bowl at its fundamental (213.4 Hz)", Math.abs(hz - 213.4) < 0.6, `${hz} Hz`);
    check("shows bowl mode for inharmonic partials", await p.isVisible(".readout >> text=bowl mode"));
    await p.click("text=Pick up my bowl");
    await p.waitForTimeout(300);
    const row = await p.textContent(".targets li:has-text('My bowl 1')").catch(() => "");
    const saved = parseFloat((row.match(/([\d.]+) Hz/) || [])[1]);
    check("Pick up my bowl saves it to My bowls", Math.abs(saved - 213.4) < 0.6, row.trim());
    const logLine = await p.textContent(".tlog li").catch(() => "");
    check("the bowl goes in the session log with its overtones", /bowl/.test(logLine) && /overtones/.test(logLine) && /578/.test(logLine), logLine.trim().slice(0, 120));
    check("the needle points at My bowl 1 and reads in tune", /in tune/.test(await p.textContent(".readout")));
    await p.click("text=Hold");
    const h1 = await hzShown(p);
    await p.waitForTimeout(600);
    check("Hold freezes the reading", (await hzShown(p)) === h1 && (await p.isVisible(".readout >> text=held")));
    await p.click("text=Release");
    await p.click("text=Use for drone + water");
    const sugg = await p.textContent(".oct:has(em)");
    check("Send to the water suggests an octave in the drive range", /Hz/.test(sugg) && /down/.test(sugg), sugg.replace(/\s+/g, " "));
    const simHref = await p.getAttribute("a:has-text('See it in the simulator')", "href");
    const sf = parseFloat(simHref.split("f=")[1]);
    check("simulator link carries the chosen frequency", sf > 5 && sf < 1440 && Math.abs(Math.log2(213.4 / sf) - Math.round(Math.log2(213.4 / sf))) < 0.01, simHref);
    // drone with the harmony helper, and screen-off routing
    await p.selectOption("select[aria-label='Harmony helper']", "3:2");
    await p.click("text=Play drone");
    await p.waitForTimeout(800);
    check("drone plays", await p.isVisible(".card[aria-label='Drone'] >> text=Stop"));
    await p.check("text=Keep playing with the screen off");
    await p.waitForTimeout(400);
    check("screen-off route switches on in Chrome", !(await p.isVisible("text=can't route the drone")));
    const media = await p.evaluate(() => ({ title: navigator.mediaSession?.metadata?.title, state: navigator.mediaSession?.playbackState }));
    check("lock-screen controls get a title", /Drone 213\.\d+ Hz \+ perfect 5th/.test(media.title || "") && media.state === "playing", JSON.stringify(media));
    await p.click("text=FADE ALL");
    await p.waitForTimeout(2600);
    check("FADE ALL stops the drone", await p.isVisible(".card[aria-label='Drone'] >> text=Play drone"));
    // lists: new list, add, paste, persist
    await p.click("text=New list");
    await p.fill("input[aria-label='Name for the new frequency']", "Heart bowl");
    await p.fill("input[aria-label='New frequency in hertz']", "341.3");
    await p.click(".add-row >> text=Add");
    await p.click("text=Paste a list");
    await p.fill("textarea[aria-label^='Frequencies to paste']", "136.1 Hz Om\n528, Tradition");
    await p.click("text=Add these");
    const names = await p.$$eval(".targets .tgt b", (bs) => bs.map((b) => b.textContent));
    check("custom list: add and paste", JSON.stringify(names) === JSON.stringify(["Om", "Heart bowl", "Tradition"]), JSON.stringify(names));
    await p.reload();
    await p.waitForSelector(".targets");
    const sel = await p.$eval("select[aria-label='Target list']", (s) => s.options[s.selectedIndex].text);
    check("lists are kept on the device after a reload", /Test list \(3\)/.test(sel) && (await p.$$(".tlog li")).length >= 1, sel);
    await p.selectOption("select[aria-label='Target list']", "tradition");
    check("tradition list is labelled with its claim", (await p.isVisible("text=Tradition (not science)")) && (await p.isVisible("text=(C-SOL-01)")));
    const over = await p.evaluate(() => document.scrollingElement.scrollWidth - innerWidth);
    check("fits a 390 px phone (no sideways scroll)", over <= 0, `${over}px`);
    if (SHOTS) await p.screenshot({ path: path.join(SHOTS, "tuner_390.png"), fullPage: true });
    // deep links
    await p.goto(BASE + "#/learn/simulator?f=53.35");
    await p.waitForTimeout(800);
    const simF = await p.inputValue("input[aria-label='Drive in hertz']").catch(async () => p.inputValue("input[aria-label$='in hertz']"));
    check("simulator opens at the Tuner's frequency", simF === "53.35", simF);
    await p.goto(BASE + "#/play?f=53.4");
    const fr = p.frameLocator("iframe.console");
    await fr.locator("#fVal").waitFor({ timeout: 8000 });
    await p.waitForTimeout(800);
    const cf = await fr.locator("#fVal").textContent();
    check("Console opens at the Tuner's frequency", /53\.4 Hz/.test(cf), cf);
    // chamber: simulated chamber receives the note
    await p.goto(BASE + "#/chamber");
    await p.click("button:has-text(\"Simulated chamber\")");
    await p.waitForSelector("text=Its own limits", { timeout: 5000 });
    await p.goto(BASE + "#/tuner");
    await p.click(".targets .tgt >> nth=0");
    const btn = await p.textContent("button:has-text('on my chamber')");
    await p.click("button:has-text('on my chamber')");
    await p.goto(BASE + "#/chamber");
    await p.waitForTimeout(2500);
    const st = await p.textContent(".status-line");
    const want = parseFloat(btn.match(/([\d.]+) Hz/)[1]).toFixed(1);
    check("Send to the water plays on the (simulated) chamber at 20 %", st.includes(`${want} Hz at 20 %`), `${btn.trim()} -> ${st.trim().slice(0, 70)}`);
  });

  await session(a440, async (p) => {
    await p.goto(BASE + "#/tuner");
    await p.click("text=Start listening");
    await p.waitForTimeout(2500);
    const hz = await hzShown(p);
    const note = await p.textContent(".readout .note");
    check("reads A4 = 440 Hz as A4, in tune", Math.abs(hz - 440) < 0.5 && /A4/.test(note) && /\+0|−0/.test(note), `${hz} Hz ${note}`);
    check("periodic sound is not shown as bowl mode", !(await p.isVisible(".readout >> text=bowl mode")));
    await p.click("button:has-text('432 Hz')");
    await p.waitForTimeout(400);
    const n2 = await p.textContent(".readout .note");
    check("A = 432 reference: 440 reads about +32 cents", /\+3[12]/.test(n2), n2);
  });

  fs.rmSync(dir, { recursive: true, force: true });
  let fail = 0;
  for (const r of results) {
    if (!r.ok) fail++;
    console.log(`${r.ok ? "PASS" : "FAIL"}  ${r.name}${r.detail ? `  (${r.detail})` : ""}`);
  }
  console.log(`\n${results.length - fail}/${results.length} passed`);
  process.exit(fail ? 1 : 0);
})().catch((e) => {
  console.error(e);
  process.exit(1);
});
