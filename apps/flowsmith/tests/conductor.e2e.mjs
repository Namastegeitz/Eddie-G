// End-to-end test of Agent orchestration: FLOWSMITH (Agents tab) → Resonara Conductor extension →
// a stand-in Flow Music site (tests/mock-flow) → MP3 files on disk in Flow Music Albums/<album>/<NN - song>/.
//
// Chromium is started directly (not through Playwright) because a debugger attached to a tab changes how the
// browser saves downloads; the tests talk to FLOWSMITH and the extension through short DevTools connections
// and never keep one on the Flow tab.
// Usage: node tests/conductor.e2e.mjs
import { createRequire } from "node:module";
import { execSync, spawn } from "node:child_process";
import { cpSync, existsSync, mkdirSync, readFileSync, readdirSync, rmSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import { startMockFlow } from "./mock-flow/server.mjs";
import * as L from "../conductor/lib.js";
import * as C from "../assets/js/conductor.js";

const require = createRequire(execSync("npm root -g").toString().trim() + "/");
const { chromium } = require("playwright");
const root = join(dirname(fileURLToPath(import.meta.url)), "..");
const OUT = join(root, "tests", "out", "conductor-e2e");
const FLOW_PORT = 8791, APP_PORT = 8792, DBG = 9341;
const FLOW = `http://127.0.0.1:${FLOW_PORT}`, APP = `http://127.0.0.1:${APP_PORT}`;
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
let pass = 0, fail = 0;
const ok = (c, name) => { if (c) pass++; else { fail++; console.log("  FAIL", name); } };

rmSync(OUT, { recursive: true, force: true });
const EXT = join(OUT, "ext"), DL = join(OUT, "downloads"), UDD = join(OUT, "profile");
mkdirSync(DL, { recursive: true }); mkdirSync(join(UDD, "Default"), { recursive: true });

// ---- a test copy of the extension that points at the stand-in site and the local FLOWSMITH ----
cpSync(join(root, "conductor"), EXT, { recursive: true });
writeFileSync(join(EXT, "config.js"), `export const CONFIG = { flowOrigin: "${FLOW}", flowHosts: ["127.0.0.1"], flowsmithUrl: "${APP}/index.html#studio" };\n`);
// the status bar's shadow root is closed for real use; the test copy opens it so the test can read and press its buttons
writeFileSync(join(EXT, "flow.js"), readFileSync(join(EXT, "flow.js"), "utf8").replace("const TEST = !!globalThis.__CONDUCTOR_TEST__;", "const TEST = true;"));
const mf = JSON.parse(readFileSync(join(EXT, "manifest.json"), "utf8"));
mf.host_permissions = [`${FLOW}/*`];
mf.content_scripts[0].matches = [`${FLOW}/*`];
mf.content_scripts[1].matches = [`${APP}/*`];
mf.permissions.push("debugger"); // the real Conductor asks for this only when Real clicks is switched on
writeFileSync(join(EXT, "manifest.json"), JSON.stringify(mf, null, 2));
// The person presses Allow once when the browser asks about multiple downloads; the test profile starts with that answer.
writeFileSync(join(UDD, "Default", "Preferences"), JSON.stringify({ download: { default_directory: DL, prompt_for_download: false },
  profile: { content_settings: { exceptions: { automatic_downloads: { [`${FLOW},*`]: { last_modified: "13300000000000000", setting: 1 } } } } } }));

for (const port of [DBG, FLOW_PORT, APP_PORT]) {
  const busy = await fetch(`http://127.0.0.1:${port}/`).then(() => true, () => false);
  if (busy) { console.error(`Port ${port} is busy (an earlier test run still going?). Stop it and try again.`); process.exit(2); }
}
const mock = await startMockFlow(FLOW_PORT);
const app = spawn("python3", ["-m", "http.server", String(APP_PORT), "--bind", "127.0.0.1"], { cwd: root, stdio: "ignore" });
const browser = spawn(chromium.executablePath(), ["--headless=new", "--no-sandbox", `--remote-debugging-port=${DBG}`, `--user-data-dir=${UDD}`,
  `--disable-extensions-except=${EXT}`, `--load-extension=${EXT}`, "--no-first-run", "--window-size=1280,900", "about:blank"], { stdio: "ignore" });
const cleanup = () => { try { browser.kill(); } catch {} try { app.kill(); } catch {} };
process.on("exit", cleanup);
process.on("uncaughtException", (e) => { console.error(e); cleanup(); process.exit(1); });
await sleep(2500);

// ---- tiny DevTools helpers ----
const targets = async () => (await fetch(`http://127.0.0.1:${DBG}/json/list`)).json();
async function evalOnce(wsUrl, expression) {
  const ws = new WebSocket(wsUrl);
  await new Promise((r, j) => { ws.onopen = r; ws.onerror = j; });
  const res = await new Promise((r) => { ws.onmessage = (m) => { const d = JSON.parse(m.data); if (d.id === 1) r(d); }; ws.send(JSON.stringify({ id: 1, method: "Runtime.evaluate", params: { expression, awaitPromise: true, returnByValue: true } })); });
  ws.close();
  if (res.result?.exceptionDetails) throw new Error(res.result.exceptionDetails.exception?.description || res.result.exceptionDetails.text);
  return res.result?.result?.value;
}
// Chromium has a built-in extension whose worker is also called background.js: find ours by its test hook.
let swUrl = null;
async function sw(expr) {
  for (let i = 0; i < 60; i++) {
    if (swUrl) { try { return await evalOnce(swUrl, expr); } catch (e) { if (!/ECONNREFUSED|closed|WebSocket|Event/i.test(String(e?.message || e))) throw e; swUrl = null; } }
    for (const t of (await targets()).filter((x) => x.type === "service_worker" && x.url.endsWith("/background.js"))) {
      try { if (await evalOnce(t.webSocketDebuggerUrl, `typeof __conductor !== "undefined"`)) { swUrl = t.webSocketDebuggerUrl; break; } } catch {}
    }
    if (!swUrl) await sleep(250);
  }
  throw new Error("extension worker not found");
}
const view = () => sw("__conductor.view()");
async function until(fn, ms, label) {
  const end = Date.now() + ms;
  for (;;) { const v = await fn(); if (v) return v; if (Date.now() > end) { console.log("  timed out waiting for", label); return null; } await sleep(400); }
}
async function openPage(url) {
  const t = await (await fetch(`http://127.0.0.1:${DBG}/json/new?${url}`, { method: "PUT" })).json();
  const e = (expr) => evalOnce(t.webSocketDebuggerUrl, expr);
  return { id: t.id, eval: e };
}
const flowTab = async () => (await targets()).find((x) => x.type === "page" && x.url.startsWith(FLOW));
const files = (dir) => existsSync(dir) ? readdirSync(dir).sort() : [];
const albumDir = (folder) => join(DL, L.ROOT, folder);
const isMp3 = (p) => { try { return /format_name=mp3/.test(execSync(`ffprobe -v error -show_entries format=format_name -of compact "${p}"`).toString()); } catch { return false; } };

await sw(`__conductor.patch({ testFast: true, paceSec: 3 })`);

// ======================= A: the whole flow from FLOWSMITH's Agents tab =======================
console.log("A: FLOWSMITH Agents tab → log in → 3 songs → 6 MP3s filed");
{
  mock.config({ signedIn: false, editor: "contenteditable", unlabeledSend: false, creditsAfter: 999, genMs: 1500, linkEarly: true });
  const page = await openPage(`${APP}/index.html#studio`);
  await until(() => page.eval(`!!document.querySelector(".pad")`), 15000, "FLOWSMITH");
  await page.eval(`[...document.querySelectorAll(".seg.modes button")].find((b) => /Agent/.test(b.textContent)).click()`);
  await sleep(300);
  ok(await until(() => page.eval(`/connected/.test(document.querySelector("#condcard")?.textContent || "")`), 8000, "Conductor connected"), "FLOWSMITH sees the Conductor (green light)");
  await page.eval(`(() => { const S = __flowsmith.S; S.st.albumTitle = "Night Bus: Test/One"; const a = document.querySelector("#ask"); a.value = "3 songs, dark lo-fi, rainy night, 808 drums"; a.dispatchEvent(new Event("input", { bubbles: true })); return true; })()`);
  await page.eval(`[...document.querySelectorAll(".askbtns button")].find((b) => b.textContent === "Plan it").click()`);
  await until(() => page.eval(`!!document.querySelector(".gate")`), 8000, "plan");
  ok(await page.eval(`__flowsmith.S.albumOut.tracks.length`) === 3, "the bar's “3 songs” sets the album size");
  ok(await page.eval(`!/3 songs/i.test(__flowsmith.S.albumOut.tracks.map((t) => t.prompt).join(" "))`), "“3 songs” stays out of the prompts");
  const lights = await page.eval(`[...document.querySelectorAll(".crew .agent")].map((e) => e.className.replace("agent ", ""))`);
  ok(lights.slice(0, 3).every((c) => c === "done") && lights[3] === "idle", `Producer, Songwriter, Critic done; Operator waiting (${lights})`);
  const prompts = await page.eval(`__flowsmith.S.albumOut.tracks.map((t) => t.prompt.trim())`);
  const titles = await page.eval(`__flowsmith.S.albumOut.tracks.map((t) => t.title)`);
  await page.eval(`[...document.querySelectorAll(".gate button")].find((b) => b.textContent === "Start in Flow Music").click()`);
  await sleep(300);
  ok(await page.eval(`/Flow Music credits/.test(document.querySelector(".dlg")?.textContent || "")`), "Start asks first and mentions Flow credits");
  await page.eval(`[...document.querySelectorAll(".dlg button")].find((b) => b.textContent === "Start").click()`);
  const v1 = await until(async () => { const v = await view(); return v.need?.kind === "login" ? v : null; }, 20000, "login prompt");
  ok(!!v1, "the Conductor asks you to log in to Flow Music");
  ok(await until(() => page.eval(`/log in to Flow Music/.test(document.querySelector("#runpanel")?.textContent || "")`), 5000, "login shown in FLOWSMITH"), "FLOWSMITH shows the log-in request too");
  ok(await page.eval(`document.querySelector(".crew .agent:nth-child(4)")?.classList.contains("you")`), "Operator light says it needs you");
  mock.login(); // you log in
  const done = await until(async () => { const v = await view(); return ["done", "paused", "stopped"].includes(v.status) ? v : null; }, 120000, "run A to finish");
  ok(done?.status === "done", `run finished (${done?.status} ${done?.message || ""})`);
  ok(done?.songs.every((s) => s.status === "filed" && s.takes.length === 2 && s.takes.every((t) => t.ok)), "every song filed with 2 takes");
  if (process.env.DEBUG) console.log(JSON.stringify(done?.songs.map((s) => s.takes), null, 1), mock.state.downloads);
  ok(mock.state.creates.length === 3, `3 prompts were sent (${mock.state.creates.length})`);
  ok(mock.state.creates.every((c, i) => c.prompt === prompts[i]), "Flow got exactly the planned prompts, in order");
  const folder = C.safeSegment("Night Bus: Test/One");
  ok(folder === "Night Bus Test One", `album folder is Windows-safe (${folder})`);
  const ad = albumDir(folder);
  const made = new Set(mock.state.creates.flatMap((c) => c.ids));
  ok(mock.state.downloads.length === 6 && mock.state.downloads.every((id) => made.has(id)), "only this run's 6 takes were downloaded (not the player bar or Try something new)");
  for (let i = 0; i < 3; i++) {
    const sd = join(ad, L.songFolder(i + 1, titles[i]));
    const f = files(sd);
    const mp3s = f.filter((x) => x.endsWith(".mp3"));
    ok(mp3s.length === 2 && mp3s[0].startsWith("take 1 - ") && mp3s[1].startsWith("take 2 - "), `song ${i + 1}: take 1 and take 2 MP3s (${f.join(", ")})`);
    ok(mp3s.every((m) => isMp3(join(sd, m))), `song ${i + 1}: both files are real MP3s`);
    ok(readFileSync(join(sd, "prompt.txt"), "utf8").trim() === prompts[i], `song ${i + 1}: prompt.txt is the pasted prompt`);
    ok(JSON.parse(readFileSync(join(sd, "brief.json"), "utf8")).title === titles[i], `song ${i + 1}: brief.json (Resonara Song Brief)`);
    ok(mock.state.creates[i].ids.every((id) => readFileSync(join(sd, "links.txt"), "utf8").includes(id)), `song ${i + 1}: links.txt has both Flow links`);
  }
  ok(files(ad).includes("album.txt") && files(ad).includes("receipts.jsonl"), "album.txt and receipts.jsonl in the album folder");
  const receipts = readFileSync(join(ad, "receipts.jsonl"), "utf8").trim().split("\n").map((l) => JSON.parse(l));
  ok(await L.verifyReceipts(receipts), `receipts form an unbroken hash chain (${receipts.length} lines)`);
  ok(receipts.filter((r) => r.action === "take-saved").length === 6 && receipts.some((r) => r.action === "signed-in"), "receipts record the log-in and all 6 saved takes");
  ok(await until(() => page.eval(`/Done: 3 of 3 songs filed/.test(document.querySelector("#runpanel")?.textContent || "")`), 5000, "done in FLOWSMITH"), "FLOWSMITH shows Done: 3 of 3 songs filed");
  ok(await page.eval(`[...document.querySelectorAll(".crew .agent")].slice(3).every((e) => e.classList.contains("done"))`), "Operator and Librarian lights are green");
  ok(await page.eval(`JSON.parse(localStorage.getItem("flowsmith.runs"))[0]?.status === "done"`), "FLOWSMITH keeps the run in its history");
  // the next run of the same album gets its own folder
  await page.eval(`[...document.querySelectorAll(".gate p")].map((p) => p.textContent).join(" ")`).then((t) => ok(/Night Bus Test One \(2\)/.test(t), "a second run of the same album would go to “Night Bus Test One (2)”"));
}

// ======================= B: a button it has to be shown, then out of credits =======================
console.log("B: teach the send button once, pause on credits, resume");
{
  mock.config({ editor: "textarea", unlabeledSend: true, creditsAfter: mock.state.creates.length + 1, genMs: 1200, linkEarly: false });
  const album = { title: "Teach Me", tracks: [{ n: 1, title: "First Light", prompt: "Lo-fi hip-hop, warm and dusty, Rhodes chords, 84 BPM in A minor, instrumental." }, { n: 2, title: "Second Wind", prompt: "Trap, dark and wide, booming 808s, 140 BPM in C minor, breathy female vocal." }] };
  const job = C.buildJob(album, { usedFolders: [] });
  const r = await sw(`__conductor.start(${JSON.stringify(job)}, "test")`);
  ok(r.ok, `job accepted (${r.error || ""})`);
  const v1 = await until(async () => { const v = await view(); return v.need?.kind === "teach" ? v : null; }, 30000, "teach request");
  ok(v1?.need.step === "sendButton", "when its click does nothing, it asks you to press the send button once");
  const t = await flowTab();
  await evalOnce(t.webSocketDebuggerUrl, `document.getElementById("send").click(); true`); // you press it
  const v2 = await until(async () => { const v = await view(); return v.status === "paused" ? v : null; }, 60000, "credits pause");
  ok(/credits/i.test(v2?.message || ""), `pauses when Flow says you're out of credits (${v2?.message || v2?.status})`);
  ok(v2?.songs[0].status === "filed" && v2?.songs[1].status === "pasting", "song 1 was filed; song 2 waits to be pasted again");
  mock.config({ creditsAfter: 999 });
  await sw(`__conductor.userAction("resume")`);
  const v3 = await until(async () => { const v = await view(); return ["done", "stopped"].includes(v.status) || v.need ? v : null; }, 60000, "run B to finish");
  ok(v3?.status === "done" && !v3.need, `after Resume it finishes on its own, using the button it was shown (${v3?.status} ${v3?.need?.kind || ""})`);
  const rec = await sw(`__conductor.receipts()`);
  ok(rec.filter((x) => x.action === "taught").length === 1, "it needed showing only once");
  ok(files(join(albumDir("Teach Me"), "02 - Second Wind")).filter((x) => x.endsWith(".mp3")).length === 2, "song 2's two MP3s are filed");
}

// ======================= C: Real clicks (browser debugger) =======================
console.log("C: Real clicks mode");
{
  mock.config({ editor: "contenteditable", unlabeledSend: false, genMs: 1000 });
  await sw(`__conductor.patch({ realClicks: true })`);
  const job = C.buildJob({ title: "Real Clicks", tracks: [{ n: 1, title: "Pressed For Real", prompt: "Synthwave, neon and nostalgic, Juno pads, gated drums, 104 BPM in E minor, instrumental." }] });
  await sw(`__conductor.start(${JSON.stringify(job)}, "test")`);
  const v = await until(async () => { const x = await view(); return ["done", "paused", "stopped"].includes(x.status) || x.need ? x : null; }, 60000, "run C");
  ok(v?.status === "done", `real clicks run finished (${v?.status} ${v?.message || ""} ${v?.need?.text || ""})`);
  const f = files(join(albumDir("Real Clicks"), "01 - Pressed For Real"));
  ok(f.filter((x) => x.endsWith(".mp3")).length === 2, `real clicks: both MP3s filed (${f.join(", ")})`);
  ok(mock.state.creates.at(-1).prompt === job.songs[0].prompt, "real clicks typed the exact prompt");
  await sw(`__conductor.patch({ realClicks: false })`);
}

// ======================= D: Stop =======================
console.log("D: Stop sends nothing more");
{
  mock.config({ genMs: 4000 });
  const before = mock.state.creates.length;
  const job = C.buildJob({ title: "Stopper", tracks: [1, 2, 3].map((n) => ({ n, title: `Song ${n}`, prompt: `Ambient, calm, soft pads and field recordings, 70 BPM, take ${n}.` })) });
  await sw(`__conductor.start(${JSON.stringify(job)}, "test")`);
  await until(() => mock.state.creates.length > before, 30000, "first prompt of D");
  await sw(`__conductor.userAction("stop")`);
  await sleep(3000);
  ok(mock.state.creates.length === before + 1, `after Stop no more prompts are sent (${mock.state.creates.length - before})`);
  ok((await view()).status === "stopped", "status is stopped");
  const again = await sw(`__conductor.start(${JSON.stringify(job)}, "test").then((r) => r)`);
  ok(again.ok, "a new run can start after a stop");
  await sw(`__conductor.userAction("stop")`);
}

// ======================= E: one track at a time (the Christmas lane) =======================
console.log("E: ask before each song, keep track numbers, one album folder and manifest across runs");
{
  mock.config({ genMs: 900, editor: "textarea", unlabeledSend: false, creditsAfter: 999, signedIn: true });
  const A = { title: "Wild Songs, No Words", folder: "Wild Songs, No Words", no: 5 };
  const song = (no, title) => ({ n: no, no, title, prompt: `Wild, bright solo ${title.toLowerCase()}, a pristine classical instrumental. Instrumental: one theme. Track ${no}.` });
  const job = C.buildJob({ ...A, tracks: [song(4, "Wren at First Light"), song(5, "Mouse Beneath the Snow")] }, { confirmEach: true, project: "Five Christmas albums" });
  ok(job.confirmEach === true && job.songs[0].no === 4 && job.album.folder === A.folder, "the job keeps its track numbers, its album folder, and asks before each song");
  const before = mock.state.creates.length;
  const r = await sw(`__conductor.start(${JSON.stringify(job)}, "test")`);
  ok(r.ok, `one-at-a-time job accepted (${r.error || ""})`);
  const v1 = await until(async () => { const v = await view(); return v.need?.kind === "approve-song" ? v : null; }, 30000, "approval request");
  ok(v1?.need.no === 4 && v1.need.prompt === job.songs[0].prompt, "it shows song 4's exact prompt and waits for you");
  ok(v1?.songs[0].status === "waiting" && v1?.songs[0].folder === "04 - Wren at First Light", "song 4 waits, filed under its own number");
  await sleep(1500);
  ok(mock.state.creates.length === before, "nothing is sent to Flow before you press Generate");
  const t = await flowTab();
  const bar = await evalOnce(t.webSocketDebuggerUrl, `(() => { const r = document.getElementById("resonara-conductor-overlay")?.shadowRoot; return r ? { gen: !!r.querySelector('button[data-a="approve"]'), skip: !!r.querySelector('button[data-a="skip"]'), prompt: r.querySelector(".pr")?.textContent || "" } : null; })()`);
  ok(bar?.gen && bar?.skip && bar.prompt === job.songs[0].prompt, "the bar on the Flow page shows the prompt with Generate this one and Skip");
  await evalOnce(t.webSocketDebuggerUrl, `document.getElementById("resonara-conductor-overlay").shadowRoot.querySelector('button[data-a="approve"]').click(); true`);
  const v2 = await until(async () => { const v = await view(); return v.need?.kind === "approve-song" && v.need.no === 5 ? v : null; }, 60000, "song 5 approval");
  ok(v2?.songs[0].status === "filed", "after Generate, song 4 is made, downloaded and filed");
  ok(mock.state.creates.length === before + 1 && mock.state.creates.at(-1).prompt === job.songs[0].prompt, "exactly one prompt was sent: song 4's");
  await sw(`__conductor.userAction("skip")`);
  const v3 = await until(async () => { const v = await view(); return v.status === "done" ? v : null; }, 30000, "run E to finish");
  ok(v3?.songs[1].status === "skipped" && mock.state.creates.length === before + 1, "Skip sends nothing for song 5");
  const dir = albumDir(A.folder);
  ok(files(join(dir, "04 - Wren at First Light")).filter((x) => x.endsWith(".mp3")).length === 2, "song 4's two MP3s are in 04 - Wren at First Light");
  ok(!existsSync(join(dir, "05 - Mouse Beneath the Snow")), "a skipped song gets no folder");
  const m1 = existsSync(join(dir, "manifest.json")) ? JSON.parse(readFileSync(join(dir, "manifest.json"), "utf8")) : null;
  ok(m1?.format === L.MANIFEST_FORMAT && m1.album.no === 5 && m1.project === "Five Christmas albums", "the album folder has manifest.json");
  ok(m1?.tracks.map((x) => `${x.no}:${x.status}`).join(" ") === "4:filed 5:skipped", `the manifest lists track 4 filed and 5 skipped (${m1?.tracks.map((x) => `${x.no}:${x.status}`).join(" ")})`);
  ok(m1?.tracks[0].takes.every((k) => k.saved && k.file.endsWith(".mp3") && k.review === "pending" && /^http/.test(k.url)), "each take has its file, Flow link and review: pending");
  ok(existsSync(join(dir, "manifest.txt")), "and manifest.txt for people");
  // the next run of the same album: same folder, the manifest grows
  const job2 = C.buildJob({ ...A, tracks: [song(6, "The Squirrel Plants a Forest")] }, { confirmEach: true, project: "Five Christmas albums" });
  await sw(`__conductor.start(${JSON.stringify(job2)}, "test")`);
  await until(async () => { const v = await view(); return v.need?.kind === "approve-song" ? v : null; }, 30000, "run E2 approval");
  await sw(`__conductor.userAction("approve")`);
  await until(async () => { const v = await view(); return v.status === "done" ? v : null; }, 60000, "run E2");
  const m2 = JSON.parse(readFileSync(join(dir, "manifest.json"), "utf8"));
  ok(m2.tracks.map((x) => x.no).join(",") === "4,5,6", `a later run adds to the same manifest (${m2.tracks.map((x) => x.no).join(",")})`);
  ok(!existsSync(albumDir(`${A.folder} (2)`)) && files(join(dir, "06 - The Squirrel Plants a Forest")).filter((x) => x.endsWith(".mp3")).length === 2, "and files into the same album folder, not a “(2)” copy");
  const rec = await sw(`__conductor.receipts()`);
  ok(rec.some((x) => x.action === "song-approved" && x.agent === "you"), "your Generate press is a receipt");
}

browser.kill(); app.kill(); await mock.close();
console.log(`\nConductor end-to-end: ${pass} passed, ${fail} failed`);
process.exit(fail ? 1 : 0);
