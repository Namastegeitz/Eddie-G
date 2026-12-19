// Resonara Conductor: background worker. Runs the Operator and Librarian agents of FLOWSMITH's crew:
// for each song it opens Flow Music, pastes the approved prompt, waits for both takes, downloads each as MP3
// and files everything under Downloads/Flow Music Albums/<Album>/<NN - Song>/.
// Safety (Eddie Agent Kernel step 5): only flowmusic.app, a daily prompt cap, a step budget, pause on any
// credits message, never touches sign-in pages, and a hash-chained receipt for every action.
import { CONFIG } from "./config.js";
import * as L from "./lib.js";

const FLOW_HOME = `${CONFIG.flowOrigin}/`;
const local = chrome.storage.local;
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
class Halt extends Error { constructor() { super("halted"); } }
class SongFailed extends Error {}

let run = null;
let settings = { ...L.DEFAULT_SETTINGS };
let loaded = null;
let driving = null;
let haltWaiters = [];
const ports = new Set();
const own = new Map(); // our own text files: data URL -> path
let armed = null; // the next Flow audio download is filed here
const ownDone = new Map(); // download id -> resolve

// ---------------- state ----------------
function load() {
  return (loaded ||= local.get(["run", "settings"]).then((r) => { run = r.run || null; settings = { ...L.DEFAULT_SETTINGS, ...(r.settings || {}) }; }));
}
const view = () => L.publicState(run, settings);
async function save() {
  if (!run) return;
  run.updatedAt = Date.now();
  await local.set({ run });
  broadcast();
}
function broadcast() {
  const v = view();
  for (const p of ports) { try { p.postMessage({ type: "state", payload: v }); } catch { ports.delete(p); } }
  if (run?.tabId != null) chrome.tabs.sendMessage(run.tabId, { type: "overlay", view: v }).catch(() => {});
}
async function note(action, detail = {}) {
  const r = await L.receipt(run.head, { run: run.job.jobId, agent: detail.agent || "operator", action, ...detail });
  run.receipts.push(r);
  run.head = r.hash;
}
function setStatus(status, message = "") {
  run.status = status;
  run.message = message;
  if (status !== "running") { const w = haltWaiters; haltWaiters = []; w.forEach((f) => f()); }
}
function check() { if (!run || run.status !== "running") throw new Halt(); }
const halted = () => new Promise((_, reject) => { if (!run || run.status !== "running") reject(new Halt()); else haltWaiters.push(() => reject(new Halt())); });
/** Waits shrink in the automated tests only (settings.testFast is never set by the menu). */
const T = (ms) => (settings.testFast ? Math.max(40, Math.round(ms / 25)) : ms);
async function nap(ms) { ms = T(ms); const end = Date.now() + ms; while (Date.now() < end) { check(); await sleep(Math.min(500, end - Date.now())); } check(); }

// ---------------- talking to the Flow tab ----------------
async function tab() {
  const t = run.tabId != null ? await chrome.tabs.get(run.tabId).catch(() => null) : null;
  if (!t) { run.tabId = null; throw new Error("The Flow Music window was closed"); }
  return t;
}
const hostOf = (u) => { try { return new URL(u).hostname; } catch { return ""; } };
/** Ask the page to do one thing; retries while the page is still loading; gives up on pause/stop. */
async function ask(type, payload = {}, timeout = 15000) {
  const end = Date.now() + timeout;
  for (;;) {
    check();
    try {
      const r = await Promise.race([chrome.tabs.sendMessage(run.tabId, { type, ...payload }), sleep(Math.max(500, end - Date.now())).then(() => ({ ok: false, timeout: true })), halted()]);
      if (r !== undefined) return r;
    } catch (e) {
      if (e instanceof Halt) throw e;
      if (Date.now() > end) return { ok: false, error: String(e?.message || e) };
    }
    if (Date.now() > end) return { ok: false, timeout: true };
    await sleep(300);
  }
}
async function openFlow(url) {
  let t = run.tabId != null ? await chrome.tabs.get(run.tabId).catch(() => null) : null;
  if (!t) {
    const w = await chrome.windows.create({ url, focused: true, width: 1280, height: 900, type: "normal" });
    t = w.tabs[0]; run.tabId = t.id; run.windowId = w.id; await save();
  } else {
    await chrome.tabs.update(t.id, { url });
    await sleep(400);
  }
  for (let i = 0; i < 160; i++) { check(); const x = await chrome.tabs.get(run.tabId).catch(() => null); if (!x) throw new Error("The Flow Music window was closed"); if (x.status === "complete") break; await sleep(250); }
  if (!CONFIG.flowHosts.includes(hostOf((await tab()).url))) return null; // e.g. Google's sign-in page: hands off
  for (let i = 0; i < 60; i++) { check(); const r = await chrome.tabs.sendMessage(run.tabId, { type: "hello" }).catch(() => null); if (r?.ok) { broadcast(); return r; } await sleep(250); }
  return null;
}
async function focusFlow() {
  if (run.windowId != null) await chrome.windows.update(run.windowId, { focused: true }).catch(() => {});
  if (run.tabId != null) await chrome.tabs.update(run.tabId, { active: true }).catch(() => {});
}
async function needYou(kind, text, extra = {}) { run.need = { kind, text, ...extra }; await save(); await focusFlow(); }
async function clearNeed() { if (run.need) { run.need = null; await save(); } }

/** You show the Conductor a button with one click; it remembers it for next time. */
async function teach(step, text) {
  await needYou("teach", text, { step });
  const r = await ask("teach", { step, text }, 20 * 60 * 1000);
  run.need = null;
  if (!r?.ok) { await save(); return r; }
  const taught = (await local.get("taught")).taught || {};
  taught[step] = r.descriptor;
  await local.set({ taught });
  await note("taught", { step });
  await save();
  return r;
}

// ---------------- real clicks (optional, uses the browser's debugger) ----------------
async function dbg(fn) {
  if (!(await chrome.permissions.contains({ permissions: ["debugger"] }))) throw new Error("Real clicks need permission: turn Real clicks on again in the Conductor menu");
  const target = { tabId: run.tabId };
  await chrome.debugger.attach(target, "1.3");
  const send = (m, p) => chrome.debugger.sendCommand(target, m, p);
  try {
    await fn({
      click: async (x, y) => {
        await send("Input.dispatchMouseEvent", { type: "mouseMoved", x, y });
        await send("Input.dispatchMouseEvent", { type: "mousePressed", x, y, button: "left", clickCount: 1 });
        await send("Input.dispatchMouseEvent", { type: "mouseReleased", x, y, button: "left", clickCount: 1 });
      },
      selectAll: async () => {
        const mod = /Mac/i.test(navigator.userAgent) ? 4 : 2;
        await send("Input.dispatchKeyEvent", { type: "keyDown", modifiers: mod, key: "a", code: "KeyA", windowsVirtualKeyCode: 65, commands: ["selectAll"] });
        await send("Input.dispatchKeyEvent", { type: "keyUp", modifiers: mod, key: "a", code: "KeyA", windowsVirtualKeyCode: 65 });
      },
      insertText: (text) => send("Input.insertText", { text }),
    });
  } finally { await chrome.debugger.detach(target).catch(() => {}); } // detach at once: downloads must not see a debugger
}
async function realPress(step) {
  const p = await ask("point", { step });
  if (!p.ok) return p;
  if (p.disabled) return { ok: false, notReady: true, step };
  await dbg((d) => d.click(p.x, p.y));
  return { ok: true, how: "real" };
}

// ---------------- downloads: file Flow's MP3s and our text files ----------------
chrome.downloads.onDeterminingFilename.addListener((item, suggest) => {
  if (own.has(item.url)) { suggest({ filename: own.get(item.url), conflictAction: "overwrite" }); own.delete(item.url); return; }
  if (item.byExtensionId === chrome.runtime.id) { suggest(); return; }
  if (armed && !armed.id && Date.now() < armed.until && L.isFlowAudio(item, CONFIG.flowHosts)) {
    armed.id = item.id;
    armed.path = `${armed.base}.${L.safeExt(L.extOf(item.filename) || "mp3")}`;
    suggest({ filename: armed.path, conflictAction: "uniquify" });
    return;
  }
  suggest();
});
chrome.downloads.onChanged.addListener(async (d) => {
  const st = d.state?.current;
  if (!st || st === "in_progress") return;
  const [item] = await chrome.downloads.search({ id: d.id });
  if (armed && d.id === armed.id) { const a = armed; armed = null; a.resolve(item); }
  const f = ownDone.get(d.id); if (f) { ownDone.delete(d.id); f(item); }
});
function arm(base) {
  let resolve; const done = new Promise((r) => { resolve = r; });
  armed = { base, until: Date.now() + 20 * 60 * 1000, id: null, resolve };
  return done;
}
// The type matters: Chrome renames files whose extension doesn't match their type (brief.json → brief.txt).
const TYPE_BY_EXT = { json: "application/json", jsonl: "application/octet-stream", txt: "text/plain" };
async function saveText(path, text) {
  const url = `data:${TYPE_BY_EXT[L.extOf(path)] || "text/plain"};charset=utf-8,${encodeURIComponent(text)}`;
  own.set(url, path);
  const id = await chrome.downloads.download({ url, filename: path, conflictAction: "overwrite", saveAs: false });
  const item = await Promise.race([new Promise((r) => ownDone.set(id, r)), sleep(15000).then(() => null)]);
  if (item?.state !== "complete") throw new Error(`Couldn't save ${path.split("/").pop()}`);
}
const relPath = (abs) => { const s = String(abs || "").replace(/\\/g, "/"); const i = s.lastIndexOf(`${L.ROOT}/`); return i >= 0 ? s.slice(i) : s.split("/").pop(); };

// ---------------- the run ----------------
async function start(rawJob, from) {
  await load();
  if (run && ["running", "paused"].includes(run.status)) return { ok: false, error: "A run is already going. Stop it first (Conductor menu, or the bar on Flow Music)." };
  const v = L.validateJob(rawJob, settings);
  if (!v.ok) return { ok: false, error: v.errors.join(" ") };
  const { daily } = await local.get("daily");
  const used = daily?.date === L.today() ? daily.prompts : 0;
  if (used + v.job.songs.length > settings.dailyCap) return { ok: false, error: `Today's limit is ${settings.dailyCap} prompts and ${used} are used. Send fewer songs, or raise the limit in the Conductor menu.` };
  run = { job: v.job, status: "running", need: null, message: "", i: 0, startedAt: Date.now(), updatedAt: Date.now(), tabId: null, windowId: null, from, head: "", receipts: [], steps: 0,
    songs: v.job.songs.map((s, idx) => ({ idx, no: s.no, title: s.title, folder: s.folder, status: "queued", phase: "queued", takes: [], before: [] })) };
  await note("run-start", { songs: v.job.songs.length, takes: v.job.takes, from, confirmEach: v.job.confirmEach });
  await save();
  chrome.alarms.create("tick", { periodInMinutes: 1 });
  drive();
  return { ok: true, jobId: v.job.jobId };
}

function drive() {
  if (driving) return driving;
  driving = (async () => {
    try {
      await load();
      while (run && run.status === "running") {
        const s = run.songs[run.i];
        if (!s) { await finish(); break; }
        await doSong(s);
        if (run.status !== "running") break;
        run.i++;
        await save();
        if (run.songs[run.i]) await nap(settings.paceSec * 1000 + Math.random() * 3000);
      }
    } catch (e) {
      if (!(e instanceof Halt) && run) {
        setStatus("paused", `${e.message}. Press Resume to try again.`);
        await note("error", { error: String(e.message).slice(0, 200) }).catch(() => {});
        await save();
      }
    } finally { driving = null; }
  })();
  return driving;
}

async function doSong(s) {
  const song = jobSong(s);
  if (++run.steps > run.job.songs.length * 40) throw new Error("The step budget for this run is used up (something kept repeating)");
  try {
    if (s.phase === "queued" || s.phase === "pasting") {
      s.status = "pasting"; s.phase = "pasting"; s.note = "opening Flow Music"; await save();
      await openFlow(FLOW_HOME);
      let p = await whenSignedIn();
      if (!p.promptBox) { await openFlow(FLOW_HOME); p = await ask("probe"); }
      if (!(await approveSong(s, song))) {
        s.status = "skipped"; s.phase = "done"; s.note = "skipped by you";
        await recordSong(s);
        await save();
        return;
      }
      s.status = "pasting"; s.note = "pasting the prompt"; await save();
      await fill(song.prompt);
      s.before = ((await ask("songs", {})).all || []).map((x) => x.id);
      s.phase = "submitting"; await save();
      const r = await submit(s);
      s.submittedAt = Date.now(); s.phase = "generating"; s.status = "generating"; s.note = "Flow is making both takes";
      await bumpDaily();
      await note("prompt-sent", { song: s.no, title: s.title, chars: song.prompt.length, how: r.how });
      await save();
      await nap(2500);
      s.sessionUrl = (await tab()).url; await save();
    }
    if (s.phase === "submitting") { s.phase = "generating"; s.status = "generating"; s.submittedAt ||= Date.now(); await save(); } // restarted mid-send: never send twice
    if (s.phase === "generating") { await collectTakes(s); s.phase = "downloading"; s.status = "downloading"; await save(); }
    if (s.phase === "downloading") { for (const t of s.takes) if (!t.ok && !t.error) await downloadTake(s, t); s.phase = "files"; await save(); }
  } catch (e) {
    if (!(e instanceof SongFailed)) throw e;
    s.error = e.message; s.phase = "files";
    await note("song-failed", { song: s.no, reason: e.message.slice(0, 200) });
  }
  if (s.phase === "files") {
    await writeSongFiles(s, song);
    const ok = s.takes.filter((t) => t.ok).length;
    s.status = ok ? "filed" : "failed";
    s.note = ok >= run.job.takes ? `filed ${ok} MP3s` : ok ? `filed ${ok} of ${run.job.takes} takes` : (s.error ? `Flow said: ${s.error}` : "no MP3s were saved");
    s.phase = "done";
    await note("song-filed", { agent: "librarian", song: s.no, files: s.takes.filter((t) => t.ok).map((t) => t.file) });
    await recordSong(s);
    await save();
  }
}

const jobSong = (s) => run.job.songs[s.idx ?? s.no - 1];

/** One track at a time: Ed reads the prompt and presses "Generate this one" (it uses his Flow credits) or Skip. */
async function approveSong(s, song) {
  if (!run.job.confirmEach || s.approved) return true;
  s.status = "waiting"; s.note = "waiting for you to press Generate";
  await needYou("approve-song", `Song ${s.no}: “${s.title}”. Read the prompt, then press Generate this one (it uses your Flow credits), or Skip.`, { no: s.no, title: s.title, prompt: String(song.prompt || "").slice(0, 4000) });
  await note("asked-approval", { agent: "operator", song: s.no, title: s.title });
  while (!s.approved && !s.skipped) { check(); await sleep(300); }
  await clearNeed();
  return !s.skipped;
}

/** The album's manifest: this song folded into the ledger for its folder (kept across runs), saved next to the MP3s. */
async function recordSong(s) {
  try {
    const key = run.job.album.folder;
    const { albums = {} } = await local.get("albums");
    const led = L.ledgerUpdate(albums[key], run.job, s);
    albums[key] = led;
    await local.set({ albums });
    const dir = `${L.ROOT}/${key}`;
    await saveText(`${dir}/manifest.json`, `${JSON.stringify(led, null, 2)}\n`);
    await saveText(`${dir}/manifest.txt`, L.manifestText(led));
    await note("manifest", { agent: "librarian", song: s.no, tracks: led.tracks.length });
  } catch (e) { await note("manifest-failed", { agent: "librarian", song: s.no, error: String(e?.message || e).slice(0, 160) }).catch(() => {}); }
}

async function whenSignedIn() {
  for (;;) {
    check();
    const t = await tab();
    const onFlow = CONFIG.flowHosts.includes(hostOf(t.url));
    const p = onFlow ? await ask("probe", {}, 8000) : null;
    if (p?.blocker) await blocker(p.blocker, null);
    if (p?.ok && p.signedIn) {
      if (run.need?.kind === "login") { await note("signed-in"); await clearNeed(); if (!p.promptBox) await openFlow(FLOW_HOME); }
      return p.promptBox ? p : (await ask("probe", {}, 8000));
    }
    if (run.need?.kind !== "login") await needYou("login", "Please log in to Flow Music in this window. I'll start by myself as soon as you're in.");
    await nap(2500);
  }
}

async function fill(text) {
  for (let attempt = 0; attempt < 2; attempt++) {
    let r;
    if (settings.realClicks) {
      const p = await ask("point", { step: "promptBox" });
      r = p.ok ? (await dbg(async (d) => { await d.click(p.x, p.y); await d.selectAll(); await d.insertText(text); }), { ok: true, how: "real" }) : p;
    } else r = await ask("fill", { text });
    if (r.ok) return r;
    if (r.missing === "promptBox") { const t = await teach("promptBox", "Click the box where you type a song idea (the “Let's create…” box). I'll remember it."); if (!t?.ok) throw new Halt(); continue; }
    throw new Error(r.error || "Couldn't type the prompt into Flow Music");
  }
  throw new Error("Couldn't find Flow Music's prompt box");
}

async function submit(s) {
  const r = settings.realClicks ? await realPress("sendButton") : await ask("submit", {}, 20000);
  if (r.ok) return r;
  const b = r.blocker ? L.classifyBlocker(r.blocker) : null;
  if (b) {
    s.phase = "pasting"; s.status = "pasting"; await save(); // Flow refused it, so nothing was sent: paste again after Resume
    await blocker(r.blocker, null); // credits: pauses here
    if (b.kind === "captcha" && !s.captchaRetry) { s.captchaRetry = true; s.phase = "submitting"; await save(); return submit(s); }
    throw new SongFailed(b.text);
  }
  const text = r.noEffect ? "My click on the send arrow didn't go through. Please press it once (or turn on Real clicks in the Conductor menu)."
    : "Press the button that sends your prompt (the arrow in the “Let's create…” box). I'll remember it.";
  const t = await teach("sendButton", text);
  if (!t?.ok) throw new Halt();
  return { ok: true, how: "you" };
}

async function collectTakes(s) {
  const need = run.job.takes, song = jobSong(s);
  if (s.sessionUrl && s.takes.length < need && (await tab()).url !== s.sessionUrl) await openFlow(s.sessionUrl);
  for (;;) {
    check();
    const r = await ask("songs", { promptHint: song.prompt });
    if (r?.ok) {
      const pool = r.after ?? r.all; // when your prompt is on the page, only songs below it count
      for (const x of L.newTakes(s.before, pool, need)) if (s.takes.length < need && !s.takes.some((t) => t.id === x.id)) s.takes.push({ k: s.takes.length + 1, id: x.id, url: x.url, title: x.title });
    }
    if (s.takes.length >= need) { s.note = "both takes are out"; await save(); return; }
    const p = await ask("probe", {}, 8000);
    if (p?.blocker) await blocker(p.blocker, s);
    if (Date.now() - s.submittedAt > T(settings.maxWaitMin * 60000)) {
      if (s.takes.length) { s.note = `only ${s.takes.length} take showed up`; await save(); return; }
      await findSongsWithYou(s);
      return;
    }
    s.note = s.takes.length ? "take 1 is out, waiting for take 2" : "Flow is making both takes";
    await save();
    await nap(4000);
  }
}

/** Fallback: you open the new songs; the Conductor picks them up from the address bar. */
async function findSongsWithYou(s) {
  run.flags = { continue: false };
  await needYou("find-songs", "I can't spot the new songs on this page. Click the first new song to open it; I'll take it from there. If only one came out, press “Continue with what I have”.");
  const need = run.job.takes;
  while (s.takes.length < need && !run.flags.continue) {
    check();
    const id = L.songIdFromUrl((await tab()).url);
    if (id && !s.before.includes(id) && !s.takes.some((t) => t.id === id)) { s.takes.push({ k: s.takes.length + 1, id, url: (await tab()).url, title: "" }); await save(); }
    await nap(1000);
  }
  await clearNeed();
  if (!s.takes.length) throw new SongFailed("no new songs were found");
}

async function downloadTake(s, t) {
  const started = Date.now();
  s.note = `downloading take ${t.k} of ${s.takes.length}`; await save();
  await openFlow(t.url);
  const info = await ask("songInfo");
  if (info?.title) t.title = info.title;
  const base = `${L.ROOT}/${run.job.album.folder}/${s.folder}/${L.takeFile(t.k, t.title).replace(/\.mp3$/, "")}`;
  let from = "moreButton", tries = 0, missing = 0, noStart = 0;
  for (;;) {
    check();
    const done = arm(base);
    let r = settings.realClicks ? await realDownload(from) : await ask("download", { from }, 20000);
    missing = r.missing && !r.generating ? missing + 1 : 0;
    if (r.missing && !r.generating && (missing >= 3 || Date.now() - s.submittedAt > T(4 * 60000))) {
      const words = { moreButton: "Click the ⋯ (more) button next to this song's title. I'll remember it.", downloadItem: "Click “Download” in the menu. I'll remember it.", mp3Item: "Click “MP3”. I'll remember it." };
      const tt = await teach(r.missing, words[r.missing]);
      if (!tt?.ok) throw new Halt();
      if (r.missing === "mp3Item") r = { ok: true, how: "you" };
      else { from = r.missing === "moreButton" ? "downloadItem" : "mp3Item"; continue; }
    }
    if (r.ok) {
      const item = await Promise.race([done, sleep(T(45000)).then(() => null), halted()]);
      if (item?.state === "complete") {
        if (run.need?.kind === "allow-downloads") await clearNeed();
        t.ok = true; t.file = relPath(item.filename); t.bytes = item.fileSize || item.bytesReceived || 0;
        await note("take-saved", { agent: "librarian", song: s.no, take: t.k, file: t.file, bytes: t.bytes, mime: item.mime || "" });
        await save();
        return;
      }
      armed = null;
      if (!item) {
        // Browsers hold back a site's second and later downloads until you allow "multiple downloads" once.
        noStart++;
        if (noStart === 1) await needYou("allow-downloads", "Is your browser asking whether Flow Music may download multiple files? Press Allow (near the address bar). I'll try again in a moment.");
        if (noStart >= 6) { await clearNeed(); t.error = "no download started after choosing MP3 (allow Flow Music to download multiple files in your browser's site settings)"; await note("take-failed", { song: s.no, take: t.k, reason: t.error }); await save(); return; }
        await nap(15000); await openFlow(t.url); from = "moreButton"; continue;
      }
      if (++tries >= 3) { t.error = `the download stopped (${item.error || "interrupted"})`; await note("take-failed", { song: s.no, take: t.k, reason: t.error }); await save(); return; }
      from = "moreButton"; await nap(3000); continue;
    }
    armed = null;
    if (r.notReady || r.missing || r.timeout) {
      if (Date.now() - started > T(settings.maxWaitMin * 60000)) { t.error = "Flow didn't finish this take in time"; await note("take-failed", { song: s.no, take: t.k, reason: t.error }); await save(); return; }
      s.note = `take ${t.k} is still being made`; await save();
      await nap(10000);
      await openFlow(t.url);
      from = "moreButton"; continue;
    }
    if (++tries >= 3) { t.error = r.error || "the download didn't work"; await note("take-failed", { song: s.no, take: t.k, reason: t.error }); await save(); return; }
    await nap(3000);
  }
}
async function realDownload(from) {
  const steps = ["moreButton", "downloadItem", "mp3Item"];
  for (let i = steps.indexOf(from); i < steps.length; i++) {
    const r = await realPress(steps[i]);
    if (!r.ok) return r;
    await sleep(400);
  }
  return { ok: true, how: "real" };
}

async function blocker(text, s) {
  const b = L.classifyBlocker(text);
  if (!b) return;
  if (b.kind === "credits") {
    setStatus("paused", `Flow Music says: “${b.text}” Get more credits (or wait for them to refill), then press Resume.`);
    await note("paused-credits", { text: b.text });
    await save(); await focusFlow();
    throw new Halt();
  }
  if (b.kind === "captcha") {
    await needYou("captcha", "Flow Music wants you to confirm you're a person. Do that in this window; I'll wait.");
    while (L.classifyBlocker((await ask("probe", {}, 8000))?.blocker)?.kind === "captcha") await nap(3000);
    await clearNeed();
    return;
  }
  if (b.kind === "error" && s && s.phase === "generating" && !s.takes.length) throw new SongFailed(b.text);
}

async function writeSongFiles(s, song) {
  const dir = `${L.ROOT}/${run.job.album.folder}/${s.folder}`;
  await saveText(`${dir}/prompt.txt`, `${song.prompt}\n`);
  for (const [name, text] of Object.entries(song.files || {})) await saveText(`${dir}/${name}`, text);
  const links = s.takes.map((t) => `Take ${t.k}${t.title ? ` · ${t.title}` : ""}: ${t.url}${t.ok ? `\n  saved as ${t.file.split("/").pop()}` : t.error ? `\n  not saved: ${t.error}` : ""}`).join("\n");
  await saveText(`${dir}/links.txt`, `${s.title}\n\n${links || "No takes were found."}\n`);
}

async function finish() {
  const dir = `${L.ROOT}/${run.job.album.folder}`;
  const lines = run.songs.map((s) => `${L.pad2(s.no)}. ${s.title}: ${s.status}${s.takes.length ? `\n${s.takes.map((t) => `    take ${t.k}${t.title ? ` · ${t.title}` : ""}: ${t.ok ? t.file.split("/").pop() : t.error || "not saved"}\n      ${t.url}`).join("\n")}` : ""}`);
  setStatus("done");
  run.endedAt = Date.now();
  await note("run-done", { agent: "librarian", filed: run.songs.filter((s) => s.status === "filed").length });
  await saveText(`${dir}/album.txt`, `${run.job.album.title}\n${run.job.album.concept ? `\n${run.job.album.concept}\n` : ""}\nMade with Flow Music, conducted by FLOWSMITH's agents on ${new Date(run.startedAt).toLocaleString()}.\n\n${lines.join("\n")}\n${run.job.albumText ? `\n---------------- The prompts ----------------\n\n${run.job.albumText}\n` : ""}`).catch(() => {});
  await saveText(`${dir}/receipts.jsonl`, `${run.receipts.map((r) => JSON.stringify(r)).join("\n")}\n`).catch(() => {});
  chrome.alarms.clear("tick");
  await save();
}

async function bumpDaily() {
  const { daily } = await local.get("daily");
  const d = daily?.date === L.today() ? daily : { date: L.today(), prompts: 0 };
  d.prompts++;
  await local.set({ daily: d });
}

async function userAction(action) {
  await load();
  if (!run) return { ok: false, error: "Nothing is running." };
  if (action === "pause" && run.status === "running") { setStatus("paused", "You paused it. Press Resume to carry on."); await note("paused"); await save(); return { ok: true }; }
  if (action === "resume" && run.status === "paused") {
    if (run.songs[run.i]?.phase === "submitting") run.songs[run.i].phase = "generating";
    setStatus("running"); run.need = null; await note("resumed"); await save(); chrome.alarms.create("tick", { periodInMinutes: 1 }); drive(); return { ok: true };
  }
  if (action === "stop" && ["running", "paused"].includes(run.status)) {
    setStatus("stopped", "Stopped. Nothing else will be sent."); armed = null; run.need = null; run.endedAt = Date.now();
    await note("stopped");
    if (run.tabId != null) chrome.tabs.sendMessage(run.tabId, { type: "teach-cancel" }).catch(() => {});
    await saveText(`${L.ROOT}/${run.job.album.folder}/receipts.jsonl`, `${run.receipts.map((r) => JSON.stringify(r)).join("\n")}\n`).catch(() => {});
    chrome.alarms.clear("tick");
    await save(); return { ok: true };
  }
  if (action === "continue") { run.flags = { ...(run.flags || {}), continue: true }; return { ok: true }; }
  if (action === "approve" || action === "skip") {
    const s = run.songs[run.i];
    if (run.status !== "running" || run.need?.kind !== "approve-song" || !s || s.no !== run.need.no) return { ok: false, error: "No song is waiting for your go-ahead." };
    if (action === "approve") s.approved = true; else s.skipped = true;
    await note(action === "approve" ? "song-approved" : "song-skipped", { agent: "you", song: s.no, title: s.title });
    await save();
    return { ok: true };
  }
  return { ok: false, error: `Can't ${action} now.` };
}

// ---------------- messages ----------------
chrome.runtime.onMessage.addListener((msg, sender, reply) => {
  (async () => {
    await load();
    switch (msg?.type) {
      case "flow-ready": return { view: run && sender.tab?.id === run.tabId ? view() : null };
      case "heartbeat": if (run?.status === "running" && !driving) drive(); return { ok: true };
      case "user": return userAction(msg.action);
      case "popup-get": { const { daily } = await local.get("daily"); return { view: view(), settings, today: daily?.date === L.today() ? daily.prompts : 0 }; }
      case "popup-start": return start(msg.job, "popup");
      case "settings": {
        const p = msg.patch || {};
        if ("realClicks" in p) settings.realClicks = !!p.realClicks;
        if ("paceSec" in p) settings.paceSec = Math.max(3, Math.min(120, Number(p.paceSec) || 8));
        if ("dailyCap" in p) settings.dailyCap = Math.max(1, Math.min(200, Number(p.dailyCap) || 40));
        if ("maxWaitMin" in p) settings.maxWaitMin = Math.max(2, Math.min(30, Number(p.maxWaitMin) || 8));
        if ("testFast" in p) settings.testFast = !!p.testFast;
        await local.set({ settings }); broadcast(); return { ok: true, settings };
      }
      case "forget": {
        await local.remove("taught");
        for (const t of await chrome.tabs.query({ url: CONFIG.flowHosts.map((h) => `${new URL(CONFIG.flowOrigin).protocol}//${h}/*`) })) chrome.tabs.sendMessage(t.id, { type: "taught", value: {} }).catch(() => {});
        return { ok: true };
      }
      case "diagnose": {
        const [t] = await chrome.tabs.query({ url: CONFIG.flowHosts.map((h) => `${new URL(CONFIG.flowOrigin).protocol}//${h}/*`) });
        if (!t) return { ok: false, error: "Open Flow Music first." };
        return chrome.tabs.sendMessage(t.id, { type: "diagnose" });
      }
      case "open-flow": {
        if (run?.tabId != null && (await chrome.tabs.get(run.tabId).catch(() => null))) { await focusFlow(); return { ok: true }; }
        await chrome.tabs.create({ url: FLOW_HOME }); return { ok: true };
      }
      default: return { ok: false };
    }
  })().then(reply, (e) => reply({ ok: false, error: String(e?.message || e) }));
  return true;
});

chrome.runtime.onConnect.addListener((port) => {
  if (port.name !== "bridge" || port.sender?.id !== chrome.runtime.id) return;
  ports.add(port);
  port.onDisconnect.addListener(() => ports.delete(port));
  port.onMessage.addListener(async (m) => {
    await load();
    let r = { ok: true };
    try {
      if (m.type === "run") r = await start(m.payload?.job, "flowsmith");
      else if (["pause", "resume", "stop", "approve", "skip"].includes(m.type)) r = await userAction(m.type);
      else if (m.type === "open-flow") { if (run?.tabId != null) await focusFlow(); else await chrome.tabs.create({ url: FLOW_HOME }); }
    } catch (e) { r = { ok: false, error: String(e?.message || e) }; }
    try { port.postMessage({ type: "reply", payload: { to: m.type, id: m.id, ...r } }); port.postMessage({ type: "state", payload: view() }); } catch {}
  });
  load().then(() => { try { port.postMessage({ type: "state", payload: view() }); } catch {} });
});

chrome.tabs.onRemoved.addListener(async (tabId) => {
  await load();
  if (!run || tabId !== run.tabId) return;
  run.tabId = null; run.windowId = null;
  if (run.status === "running") { setStatus("paused", "The Flow Music window was closed. Press Resume and I'll open it again."); await note("paused", { reason: "window closed" }); }
  await save();
});
chrome.alarms.onAlarm.addListener(async (a) => {
  if (a.name !== "tick") return;
  await load();
  if (run?.status === "running" && !driving) drive();
  if (!run || !["running", "paused"].includes(run.status)) chrome.alarms.clear("tick");
});
chrome.runtime.onStartup.addListener(async () => {
  await load();
  if (run?.status === "running") { setStatus("paused", "The browser restarted. Press Resume to carry on."); await save(); }
});

// Test hook: lets the automated tests read state without a debugger on the Flow tab.
globalThis.__conductor = { view, start, userAction, settings: () => settings, patch: async (p) => { await load(); Object.assign(settings, p); await local.set({ settings }); return settings; }, receipts: () => run?.receipts || [], verify: () => L.verifyReceipts(run?.receipts || []) };
