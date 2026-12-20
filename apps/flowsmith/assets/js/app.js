// FLOWSMITH app: Studio, Songs (folders + versions), Next (additive prompts), Library, Learn, Setup.
import * as E from "./engine.js";
import { AGENTS, API_MODELS, runAgent, statusLight, buildRequest } from "./ai.js";
import { openStore, newId, exportAll, importAll, putList, getList } from "./store.js";
import { BeatPlayer, defaultBpm, bpmRange, beatsPerBar } from "./drums.js";
import { StemPlayer, collectAudio, STEM_TYPES, fmtTime, zipStore, unzip, AUDIO_EXT, baseName, encodeWav } from "./stems.js";
import * as U from "./tuner.js";
import { toSongBrief, libraryZip, flowPromptsZip, readPromptFiles } from "./resonara.js";
import * as C from "./conductor.js";
import * as T from "./theory.js";
import { HarmonyPlayer } from "./harmony.js";
import { createPrompter } from "./prompter-ui.js";
import { createAtlas } from "./atlas-ui.js";
import { studioStateOf } from "./prompter.js";
import { createDashboard } from "./ops-ui.js";
import * as O from "./ops.js";
import * as FL from "./filer.js";

const VERSION = "1.12.1";
export const PUBLIC_URL = "https://namastegeitz.github.io/Eddie-G/flowsmith/";
const ARTIFACT_URL = "https://claude.ai/artifact/EWvVq4N26pJoT8vtwFJC3D";
const VIEWS = ["studio", "prompter", "dashboard", "songs", "next", "library", "learn", "setup", "stems", "tuner"];
const IN_ARTIFACT = !!globalThis.claude;
const DEFAULT_SETTINGS = { aiMode: "auto", tier: "default", apiModel: "claude-opus-5-5", apiEffort: "medium", dailyCap: 80, claudeCritic: false, autoLesson: true };

const S = {
  cat: E.makeCatalog([]), blend: { transitions: [], glue: [], roles: [], journeys: [] }, beats: { patterns: [] }, recipes: { recipes: [], tunings: [], edits: [] }, learn: { sections: [] }, flow: { sections: [] },
  store: null, storeReady: null, songs: [], songsLoaded: false, songsNote: "",
  settings: { ...DEFAULT_SETTINGS }, lessons: { items: [] }, traces: { days: {}, recent: [] }, snippets: { items: [] },
  st: E.blankState(), out: { title: "", prompt: "", lyrics: "", source: "none", why: "", variations: [], stale: false, critic: null, changeNote: "" },
  edit: null, albumOut: null, catId: "genre", padFilter: "", infoId: null, busy: null,
  openId: null, versions: [], vUnsub: null, selN: null, cmpN: null, tweakOps: [], tweakText: "", rate: null,
  lib: { tab: "snippets", q: "", cat: "all", limit: 60 }, learnId: "fl-what", learnQ: "", nextSongId: null,
  ai: { sample: null, sampleBlocked: false, dict: null, desk: null }, installEvt: null, pendingRender: false,
  agents: { phase: "idle", critic: null, criticFor: null, songwriter: "" }, cond: { present: false, version: "", view: null, pending: new Map() },
};

// ---------- tiny DOM helpers ----------
function h(tag, props, ...kids) {
  const el = document.createElement(tag);
  for (const [k, v] of Object.entries(props || {})) {
    if (v === undefined || v === null || v === false) continue;
    if (k === "class") el.className = v;
    else if (k === "text") el.textContent = v;
    else if (k === "style") el.setAttribute("style", v);
    else if (k.startsWith("on") && typeof v === "function") el.addEventListener(k.slice(2), v);
    else if (["value", "checked", "disabled", "hidden", "selected", "open"].includes(k)) el[k] = v;
    else el.setAttribute(k, v === true ? "" : String(v));
  }
  for (const kid of kids.flat(Infinity)) if (kid !== null && kid !== undefined && kid !== false) el.append(kid instanceof Node ? kid : document.createTextNode(String(kid)));
  return el;
}
const $ = (sel, root = document) => root.querySelector(sel);
const put = (el, items) => el && el.replaceChildren(...[items].flat(Infinity).filter((x) => x !== null && x !== undefined && x !== false));
const view = () => $("#view");
const fmtDate = (iso) => { try { return new Date(iso).toLocaleDateString(undefined, { month: "short", day: "numeric", year: "numeric" }); } catch { return ""; } };
const words = (s) => String(s || "").trim().split(/\s+/).filter(Boolean).length;
const toneOf = (chip) => E.CAT_BY_ID[chip?.cat]?.tone || "cream";
const safeUrl = (u) => (/^https:\/\/[^\s]+$/i.test(String(u || "").trim()) ? String(u).trim() : "");
const ls = { get(k, d) { try { const v = localStorage.getItem(k); return v === null ? d : JSON.parse(v); } catch { return d; } }, set(k, v) { try { localStorage.setItem(k, JSON.stringify(v)); } catch {} } };

function linkify(text) {
  const parts = String(text).split(/(https:\/\/[^\s)]+)/g);
  return parts.map((p) => (/^https:\/\//.test(p) ? h("a", { href: p, target: "_blank", rel: "noopener" }, p) : p));
}

let toastTimer;
function toast(msg, action = null) {
  document.querySelector(".toast")?.remove();
  const t = h("div", { class: "toast", role: "status" }, h("span", { text: msg }),
    action ? h("button", { class: "toastbtn", type: "button", onclick: () => { t.remove(); action.run(); } }, action.label) : null);
  document.body.append(t);
  clearTimeout(toastTimer); toastTimer = setTimeout(() => t.remove(), action ? 8000 : 3200);
}

function dialog({ title, body, actions = [{ label: "Close", value: null }] }) {
  return new Promise((resolve) => {
    const prev = document.activeElement;
    const close = (v) => { wrap.remove(); document.removeEventListener("keydown", onKey); prev?.focus?.(); resolve(v); };
    const onKey = (e) => { if (e.key === "Escape") close(null); };
    const box = h("div", { class: "dlgbox", role: "dialog", "aria-modal": "true", "aria-label": title },
      h("h2", { text: title }), body,
      h("div", { class: "acts" }, actions.map((a) => h("button", { class: `btn ${a.primary ? "primary" : a.danger ? "danger" : "soft"}`, onclick: async () => { const r = a.onClick ? await a.onClick() : a.value; if (r !== false) close(a.onClick ? r : a.value); } }, a.label))));
    const wrap = h("div", { class: "dlg", onclick: (e) => { if (e.target === wrap) close(null); } }, box);
    document.body.append(wrap);
    document.addEventListener("keydown", onKey);
    (box.querySelector("textarea,input,button.primary") || box.querySelector("button"))?.focus();
  });
}
const confirmBox = (title, text, yes = "Yes", danger = false) => dialog({ title, body: h("p", { text }), actions: [{ label: "Cancel", value: false }, { label: yes, value: true, primary: !danger, danger }] });

/** The text exactly as shown, minus stray spaces and blank lines at the ends: nothing added. */
const cleanCopy = (text) => String(text ?? "").replace(/\r\n?/g, "\n").replace(/[ \t]+$/gm, "").trim();

async function copy(text, what = "Copied") {
  try { await navigator.clipboard.writeText(text); toast(`${what} ✓`); return; } catch {}
  try {
    const ta = h("textarea", { style: "position:fixed;opacity:0" }); ta.value = text; document.body.append(ta); ta.select();
    const ok = document.execCommand("copy"); ta.remove(); if (ok) { toast(`${what} ✓`); return; }
  } catch {}
  const ta = h("textarea", { rows: 10, readonly: true }); ta.value = text;
  dialog({ title: "Copy this", body: h("div", {}, h("p", { class: "hint", text: "Your browser blocked copying. Select all and copy by hand." }), ta) });
  setTimeout(() => ta.select(), 50);
}

// ---------- data + boot ----------
async function getJson(path) { const r = await fetch(path, { cache: "no-cache" }); if (!r.ok) throw new Error(`${path}: ${r.status}`); return r.json(); }

async function loadData() {
  const files = ["chips-sound.json", "chips-instruments.json", "chips-voice-mix.json", "beats.json", "recipes.json", "learn.json", "flow-guide.json", "transitions.json"];
  const res = await Promise.allSettled(files.map((f) => getJson("data/" + f)));
  const val = (i, d) => (res[i].status === "fulfilled" ? res[i].value : d);
  S.cat = E.makeCatalog([val(0, null), val(1, null), val(2, null)]);
  S.beats = val(3, { patterns: [] }); S.recipes = val(4, { recipes: [], tunings: [], edits: [] });
  S.learn = val(5, { sections: [] }); S.flow = val(6, { sections: [] });
  S.blend = val(7, { transitions: [], glue: [], roles: [], journeys: [] });
  const failed = res.map((r, i) => (r.status === "rejected" ? files[i] : null)).filter(Boolean);
  if (failed.length) console.warn("FLOWSMITH: could not load", failed);
}

async function boot() {
  S.apiKey = ls.get("flowsmith.apiKey", "");
  const draft = ls.get("flowsmith.draft", null);
  if (draft && draft.st) { S.st = { ...E.blankState(), ...draft.st }; if (draft.out) S.out = { ...S.out, ...draft.out }; if (draft.edit) S.edit = draft.edit; if (draft.album) S.albumOut = draft.album; }
  await loadData();
  route();
  window.addEventListener("hashchange", route);
  document.addEventListener("focusout", () => setTimeout(() => { if (S.pendingRender && !isTyping()) { S.pendingRender = false; render(); } }, 0));
  S.storeReady = openStore().then(async (store) => {
    S.store = store;
    S.settings = { ...DEFAULT_SETTINGS, ...(await store.getDoc("settings", {})) };
    S.lessons = await store.getDoc("lessons", { items: [] });
    S.traces = await store.getDoc("traces", { days: {}, recent: [] });
    S.snippets = await getList(store, "snippets");
    store.watchSongs((songs) => { S.songs = songs; S.songsLoaded = true; S.songsNote = ""; softRender(); }, (e) => { S.songsNote = e.code === "slow" ? "Your saved songs are taking a while to load." : "Couldn't load your songs right now."; softRender(); });
    updateChrome();
    return store;
  });
  if (IN_ARTIFACT) {
    claude.use("sample").then((s) => { S.ai.sample = s; updateChrome(); });
    claude.use("dictation").then((d) => { S.ai.dict = d; wireDictation(); if (["studio", "prompter"].includes(current())) render(); });
    claude.use("downloads").then((d) => { S.ai.downloads = d; });
    claude.use("desktop").then(async (d) => { S.ai.desk = d; if (d?.app?.dock) d.app.dock.setIcon(drawIcon()).catch(() => {}); if (current() === "setup") render(); });
  } else if ("serviceWorker" in navigator && location.protocol !== "file:") {
    navigator.serviceWorker.register("sw.js").catch(() => {});
  }
  window.addEventListener("beforeinstallprompt", (e) => { e.preventDefault(); S.installEvt = e; });
  conductorInit();
  updateChrome();
  atlas.startSparks();
}

function drawIcon() {
  const c = document.createElement("canvas"); c.width = c.height = 256; const g = c.getContext("2d");
  g.fillStyle = "#1c1c20"; g.beginPath(); g.roundRect(0, 0, 256, 256, 56); g.fill();
  ["#d2382b", "#e9782a", "#efbf35", "#e6dcc6"].forEach((col, i) => { g.fillStyle = col; g.beginPath(); g.roundRect(28 + i * 52, 70, 44, 116, 10); g.fill(); });
  g.fillStyle = "#ff3b2f"; g.beginPath(); g.roundRect(38, 52, 24, 8, 4); g.fill();
  return c.toDataURL("image/png");
}

// ---------- AI wiring ----------
function backendFor() {
  const m = S.settings.aiMode || "auto";
  const sampleOk = S.ai.sample && !S.ai.sampleBlocked;
  if (m === "offline") return "offline";
  if (m === "claude") return sampleOk ? "claude" : "bridge";
  if (m === "api") return !IN_ARTIFACT && S.apiKey ? "api" : "bridge";
  if (m === "bridge") return "bridge";
  if (sampleOk) return "claude";
  if (!IN_ARTIFACT && S.apiKey) return "api";
  return "bridge";
}
const BACKEND_LABEL = { claude: "Claude · your account", api: "Claude · API key", bridge: "Claude · copy & paste", offline: "Offline engine" };

function updateChrome() {
  const b = backendFor();
  $("#aiBadge").textContent = BACKEND_LABEL[b];
  $("#storeBadge").textContent = S.store ? (S.store.kind === "cloud" ? "Synced to Claude" : "This device") : "…";
  $("#storeBadge").title = S.store ? S.store.label : "Opening storage";
  const L = statusLight(S.traces, S.settings);
  $("#led").className = "led " + L.color; $("#statusTxt").textContent = L.text; $("#status").title = L.text;
}

function openBridge(fullText) {
  return new Promise((resolve, reject) => {
    const reply = h("textarea", { rows: 8, placeholder: "Paste Claude's whole answer here" });
    const req = h("textarea", { rows: 6, readonly: true }); req.value = fullText;
    dialog({
      title: "Ask Claude in the Claude app",
      body: h("div", {},
        h("p", { text: "1. Copy this request and paste it into a new chat in the Claude app (it uses your Claude plan, no API key needed)." }),
        req, h("div", { class: "row", style: "margin:8px 0 14px" }, h("button", { class: "btn primary sm", onclick: () => copy(fullText, "Request copied") }, "Copy request"), h("a", { class: "btn soft sm", href: "https://claude.ai/new", target: "_blank", rel: "noopener" }, "Open Claude")),
        h("p", { text: "2. Paste Claude's answer below." }), reply),
      actions: [{ label: "Cancel", value: null }, { label: "Use this answer", primary: true, onClick: () => (reply.value.trim() ? reply.value : false) }],
    }).then((v) => (v ? resolve(v) : reject(Object.assign(new Error("Stopped."), { code: "cancelled" }))));
  });
}

async function callAgent(agent, payload, { label } = {}) {
  const backend = backendFor();
  if (backend === "offline") throw Object.assign(new Error("Claude is switched off (Setup → Claude connection). Use Build instead."), { code: "offline" });
  const ctl = new AbortController();
  S.busy = { agent, label: label || `${AGENTS[agent].label} is working…`, ctl, chars: 0 };
  refreshBusy();
  try {
    return await runAgent(agent, { ...payload, catalog: S.cat, lessons: S.lessons.items, blend: S.blend }, {
      backend, settings: { ...S.settings, apiKey: S.apiKey }, sample: S.ai.sample, bridge: openBridge, signal: ctl.signal,
      onText: ({ text }) => { if (S.busy) { S.busy.chars = text.length; refreshBusy(); } },
      traces: S.traces, saveTraces: (t) => { S.store?.putDoc("traces", t).catch(() => {}); updateChrome(); },
    });
  } catch (e) {
    if (["not_granted", "sampling_disabled", "capability_disabled", "capability_removed", "not_declared"].includes(e.code)) { S.ai.sampleBlocked = true; updateChrome(); }
    throw e;
  } finally { S.busy = null; refreshBusy(); }
}

function refreshBusy() {
  for (const el of document.querySelectorAll("[data-busy]")) {
    el.hidden = !S.busy;
    if (S.busy) el.querySelector("span").textContent = S.busy.chars ? `${S.busy.label} (${S.busy.chars} characters so far)` : S.busy.label;
  }
  for (const el of document.querySelectorAll("[data-needs-idle]")) el.disabled = !!S.busy;
}
const busyBar = () => h("div", { class: "notice", "data-busy": "", hidden: !S.busy }, h("span", { text: S.busy?.label || "" }), " ", h("button", { class: "btn sm soft", onclick: () => S.busy?.ctl.abort() }, "Stop"));

function reportError(e) {
  if (e && e.code === "cancelled") { toast("Stopped"); return; }
  toast(e?.message || "Something went wrong");
}

// ---------- routing ----------
const current = () => { const v = (location.hash || "#studio").slice(1).split("&")[0]; return VIEWS.includes(v) ? v : "studio"; };
function route() {
  for (const a of document.querySelectorAll(".tabs a, .botnav a")) {
    if (a.getAttribute("href") === "#" + current()) a.setAttribute("aria-current", "page"); else a.removeAttribute("aria-current");
  }
  render();
  window.scrollTo(0, 0);
}
const isTyping = () => { const a = document.activeElement; return a && view().contains(a) && /^(INPUT|TEXTAREA|SELECT)$/.test(a.tagName) && a.type !== "range"; };
function softRender() { if (isTyping()) { S.pendingRender = true; return; } render(); }
function render() {
  const v = current();
  if (!(v === "library" && S.lib.tab === "beats")) player.stop();
  if (v !== "stems") { stems.player.pause(); cancelAnimationFrame(stems.raf); }
  if (v !== "studio" && v !== "songs") harmony.stop();
  const root = view();
  if (v !== "tuner") tunerStopPreview();
  put(root, ({ studio: Studio, prompter: () => prompter.View(), dashboard: Dashboard, songs: Songs, next: Next, library: Library, learn: Learn, setup: Setup, stems: Stems, tuner: Tuner })[v]());
  updateChrome();
}

// ======================================================================
// STUDIO
// ======================================================================
function saveDraft() { ls.set("flowsmith.draft", { st: S.st, out: S.out, edit: S.edit, album: S.albumOut }); }

/** Album mode: re-plan instantly unless Claude wrote the album (then mark it out of date). */
function rebuildAlbum() {
  const hasInput = S.st.chips.length || (S.st.brief || S.st.query || "").trim();
  const A = S.albumOut;
  if (!A || A.source === "engine" || A.source === "none") {
    if (hasInput) { const plan = E.planAlbum(S.st, S.cat, S.blend, S.st.albumCount, { title: S.st.albumTitle }); S.albumOut = { ...plan, title: S.st.albumTitle || "", source: "engine", stale: false }; }
  } else A.stale = true;
}

function rebuildIfEngine() {
  if (S.st.albumOn) { rebuildAlbum(); return; }
  const hasInput = S.st.chips.length || (S.st.brief || S.st.query || "").trim();
  if (S.out.source === "engine" || S.out.source === "none") {
    if (hasInput) { const r = E.buildPrompt(S.st, S.cat, S.blend); S.out = { ...S.out, prompt: r.prompt, lyrics: r.lyrics, source: "engine", stale: false, variations: [], why: "", critic: null }; }
  } else S.out.stale = true;
  // Your own lyrics always flow straight into the Lyrics box, whoever wrote the prompt.
  if (S.st.lyricsMode === "mine") S.out.lyrics = E.vocalIntent(S.st) === "instrumental" ? "" : E.formatLyrics(S.st.lyrics);
}
/** Keep the section list in step with the genre buttons; two or more genres start as a blend. */
function syncBlend() {
  S.st.journey = E.syncJourney(S.st, S.cat);
  if (E.genreOrder(S.st, S.cat).length >= 2 && !["fusion", "journey"].includes(S.st.mode)) S.st.mode = "fusion";
}
function studioChanged() { syncBlend(); rebuildIfEngine(); saveDraft(); refreshStudio(); }
/** Same, but leaves the Genres panel alone (used while typing in it, so focus stays put). */
function blendChanged() { syncBlend(); rebuildIfEngine(); saveDraft(); refreshStudio({ panel: false }); }

function toggleChip(id) {
  const i = S.st.chips.indexOf(id);
  if (i >= 0) S.st.chips.splice(i, 1); else S.st.chips.push(id);
  if (id === "vo-instrumental" && i < 0) S.st.vocals = "instrumental";
  else if (id.startsWith("vo-") && i < 0 && S.st.vocals === "instrumental") { S.st.vocals = "auto"; S.st.chips = S.st.chips.filter((x) => x !== "vo-instrumental"); }
  S.infoId = i >= 0 ? null : id;
  studioChanged();
}

function applyQuery() {
  const q = $("#ask")?.value ?? S.st.query;
  // Apply typed words once, when they change: after that, buttons and panel choices you make win
  // (pressing Write it again must not re-add a removed button or undo a Blend/Take turns choice).
  if (q === S.st.appliedQuery) { S.st.query = q; return; }
  S.st.appliedQuery = q;
  // "6 songs" sets the album size and stays out of the prompts
  const count = S.st.albumOn ? C.parseCount(q) : null;
  if (count) S.st.albumCount = count;
  const p = E.parseQuery(S.st.albumOn ? C.stripCount(q) : q, S.cat);
  S.st.query = q; S.st.brief = p.rest;
  if (p.bpm) S.st.bpm = p.bpm;
  if (p.key) S.st.key = p.key;
  if (p.length) S.st.length = p.length;
  if (p.language) S.st.language = p.language;
  if (p.vocals) S.st.vocals = p.vocals;
  if (p.solfeggio) S.st.solfeggio = String(p.solfeggio);
  for (const id of p.chipIds) if (!S.st.chips.includes(id)) S.st.chips.push(id);
  // typed blends: "lo-fi into trap" takes turns, "trap meets bossa nova" blends; keep the typed order
  if (p.genreOrder.length >= 2) {
    const old = new Map(E.syncJourney(S.st, S.cat).map((l) => [l.id, l]));
    const typed = p.genreOrder.map((id) => old.get(id) || { id, bpm: null, trans: "", mood: "", note: "" });
    S.st.journey = [...typed, ...[...old.values()].filter((l) => !p.genreOrder.includes(l.id))];
    if (p.mode) S.st.mode = p.mode;
  }
  syncBlend();
}

function buildOffline() {
  applyQuery();
  if (S.st.albumOn) {
    if (S.albumOut) S.albumOut.source = "none";
    rebuildAlbum();
    if (!S.albumOut) { toast("Type a few words or tap some buttons first"); return; }
    saveDraft(); render(); return;
  }
  if (S.out.source !== "engine") S.out.source = "none";
  rebuildIfEngine();
  if (!S.out.prompt) { toast("Type a few words or tap some buttons first"); return; }
  if (!S.out.title) S.out.title = suggestTitle();
  saveDraft(); render();
}

function suggestTitle() {
  const g = S.st.chips.map((id) => S.cat.byId.get(id)).find((c) => c && c.cat === "genre");
  const m = S.st.chips.map((id) => S.cat.byId.get(id)).find((c) => c && c.cat === "mood");
  const brief = (S.st.brief || "").split(/[,.]/)[0].trim();
  return (brief ? brief.replace(/\b\w/g, (c) => c.toUpperCase()) : [m?.label, g?.label].filter(Boolean).join(" ")).slice(0, 48) || "Untitled song";
}

async function writeAlbumWithClaude() {
  const plan = E.planAlbum(S.st, S.cat, S.blend, S.st.albumCount, { title: S.st.albumTitle });
  try {
    const r = await callAgent("album", { state: S.st, count: plan.count, plan }, { label: `Claude is writing your ${plan.count}-song album…` });
    const opener = r.tracks[0] || {};
    S.albumOut = { ...plan, title: S.st.albumTitle || r.title || "", concept: r.concept, dnaText: r.dna, motifText: r.motifText, tracks: r.tracks, source: "claude", stale: false,
      homeKey: opener.key || plan.homeKey, base: opener.bpm || plan.base };
    if (!S.st.albumTitle && r.title) S.st.albumTitle = r.title;
    if (r.missing > 0) toast(`Claude wrote ${plan.count - r.missing} of ${plan.count} songs; the planner filled in the rest.`);
  } catch (e) { reportError(e); }
  saveDraft(); render();
}

async function writeWithClaude() {
  applyQuery();
  if (S.st.albumOn) return writeAlbumWithClaude();
  const draft = E.buildPrompt(S.st, S.cat, S.blend).prompt;
  try {
    let r;
    if (S.edit && S.out.prompt && S.out.source !== "engine") {
      const base = { prompt: S.out.prompt, lyrics: S.out.lyrics, chips: S.edit.baseChips || S.st.chips, state: S.edit.baseState || S.st };
      r = await callAgent("tweaker", { version: base, request: describeStudioChange() }, { label: "Claude is updating your prompt…" });
    } else {
      r = await callAgent("composer", { state: S.st, draft }, { label: "Claude is writing your prompt…" });
    }
    applySongResult(r);
    if (S.settings.claudeCritic) await runClaudeCritic(true);
  } catch (e) { reportError(e); }
  render();
}

function describeStudioChange() {
  const base = S.edit?.baseState || {};
  const d = E.chipDiff(S.edit?.baseChips || [], S.st.chips);
  const lab = (ids) => ids.map((id) => S.cat.byId.get(id)?.label || id).join(", ");
  const bits = [];
  if ((S.st.query || "").trim()) bits.push(`In their words: ${S.st.query.trim()}`);
  if (d.added.length) bits.push(`Add: ${lab(d.added)}`);
  if (d.removed.length) bits.push(`Remove: ${lab(d.removed)}`);
  if (base.bpm !== S.st.bpm && S.st.bpm) bits.push(`Tempo ${base.bpm || "auto"} → ${S.st.bpm} BPM`);
  if (base.key !== S.st.key && S.st.key) bits.push(`Key ${base.key || "auto"} → ${S.st.key}`);
  if (base.length !== S.st.length) bits.push(`Length → ${E.LENGTHS.find((l) => l.id === S.st.length)?.label}`);
  if (base.vocals !== S.st.vocals) bits.push(`Vocals → ${S.st.vocals}`);
  if (S.st.notes && S.st.notes !== base.notes) bits.push(`Notes: ${S.st.notes}`);
  return bits.join("\n") || "Polish it: same song, clearer and more specific.";
}

function applySongResult(r) {
  if (r.bpm) S.st.bpm = r.bpm;
  if (r.key) S.st.key = r.key;
  if (r.length) S.st.length = r.length;
  if (r.vocals) S.st.vocals = r.vocals;
  S.st.chips = [...new Set([...S.st.chips, ...r.chips])];
  S.out = { title: r.title || S.out.title || suggestTitle(), prompt: r.prompt, lyrics: r.lyrics, source: "claude", why: r.why, variations: r.variations, stale: false, critic: null, changeNote: r.changeNote || "" };
  saveDraft();
}

async function runClaudeCritic(quiet) {
  const c = E.critique(S.out.prompt, S.out.lyrics, S.st, S.cat);
  try {
    S.out.critic = await callAgent("critic", { prompt: S.out.prompt, lyrics: S.out.lyrics, rubric: c.checks, state: S.st }, { label: "Claude is reviewing the prompt…" });
    saveDraft();
  } catch (e) { if (!quiet) reportError(e); }
  render();
}

async function saveOutput(asNew = false) {
  if (!S.out.prompt.trim()) { toast("Nothing to save yet"); return; }
  const store = await S.storeReady;
  const now = new Date().toISOString();
  const crit = E.critique(S.out.prompt, S.out.lyrics, S.st, S.cat);
  const genres = S.st.chips.map((id) => S.cat.byId.get(id)).filter((c) => c && (c.cat === "genre" || c.cat === "mood")).map((c) => c.label).slice(0, 4);
  const settings = { bpm: S.st.bpm, key: S.st.key, length: S.st.length, vocals: E.vocalIntent(S.st), language: S.st.language };
  let song, n, prev = null;
  const editing = S.edit && !asNew && S.songs.some((s) => s.id === S.edit.songId);
  if (editing) {
    song = S.songs.find((s) => s.id === S.edit.songId);
    const vs = await store.listVersions(song.id);
    prev = vs[vs.length - 1] || null;
    n = (prev?.n || 0) + 1;
  } else {
    song = { id: newId("s"), title: S.out.title || suggestTitle(), createdAt: now, next: [], rating: 0, parentId: S.edit?.parentId || null };
    n = 1;
  }
  const changeNote = n === 1 ? "First version" : (S.out.changeNote || autoChangeNote(prev));
  const v = await E.sealVersion({ n, createdAt: now, prompt: S.out.prompt.trim(), lyrics: (S.out.lyrics || "").trim(), chips: [...S.st.chips], settings, state: { ...S.st }, source: S.out.source, changeNote, score: crit.score, grade: crit.grade, title: S.out.title || song.title }, prev?.hash);
  await store.putVersion(song.id, v);
  const meta = { ...song, title: S.out.title || song.title, updatedAt: now, latestN: n, latestHash: v.hash, score: crit.score, grade: crit.grade, tags: genres, preview: v.prompt.slice(0, 160) };
  await store.putSong(meta);
  S.edit = { songId: song.id, baseN: n, baseState: { ...S.st }, baseChips: [...S.st.chips], title: meta.title };
  S.out.changeNote = "";
  saveDraft();
  toast(n === 1 ? `Saved “${meta.title}” as a new song folder (v1)` : `Saved v${n} in “${meta.title}”`);
  S.openId = song.id; S.selN = n;
  render();
}

function autoChangeNote(prev) {
  if (!prev) return "Updated";
  const d = E.chipDiff(prev.chips, S.st.chips);
  const lab = (ids) => ids.map((id) => S.cat.byId.get(id)?.label || id).join(", ");
  const bits = [];
  if (d.added.length) bits.push(`added ${lab(d.added)}`);
  if (d.removed.length) bits.push(`removed ${lab(d.removed)}`);
  const ps = prev.settings || {};
  if (ps.bpm !== S.st.bpm) bits.push(`${S.st.bpm || "auto"} BPM`);
  if (ps.key !== S.st.key) bits.push(`key ${S.st.key || "auto"}`);
  if (!bits.length) bits.push("reworded the prompt");
  return bits.join("; ").replace(/^./, (c) => c.toUpperCase());
}

const blankOut = () => ({ title: "", prompt: "", lyrics: "", source: "none", why: "", variations: [], stale: false, critic: null, changeNote: "" });
/** Your preferences survive a fresh start: what you're making, how deep the producer goes, the tuning, the layout. */
const KEEP_ON_NEW = ["albumOn", "agentsOn", "albumCount", "depth", "solfeggio", "solTone", "format", "language"];
/** Start new: a clean search bar, no pads, no prompt. Undo puts everything back. */
function startNew() {
  S.busy?.ctl.abort(); // a late answer must not overwrite the fresh page
  harmony.stop();
  const snap = structuredClone({ st: S.st, out: S.out, edit: S.edit, album: S.albumOut });
  const keep = Object.fromEntries(KEEP_ON_NEW.filter((k) => S.st[k] !== undefined).map((k) => [k, S.st[k]]));
  S.st = { ...E.blankState(), ...keep };
  S.out = blankOut(); S.edit = null; S.albumOut = null; S.infoId = null; S.padFilter = "";
  S.agents = { ...S.agents, phase: "idle", critic: null, criticFor: null, songwriter: "" };
  saveDraft();
  if (current() !== "studio") location.hash = "#studio";
  render();
  setTimeout(() => $("#ask")?.focus(), 40);
  const had = snap.out.prompt || snap.album?.tracks?.length || snap.st.chips.length || (snap.st.query || "").trim();
  toast(had ? "Fresh start: new search, new prompt" : "Ready: type a few words or tap some pads", had ? { label: "Undo", run: () => { S.st = snap.st; S.out = snap.out; S.edit = snap.edit; S.albumOut = snap.album; saveDraft(); render(); toast("Put back as it was"); } } : null);
}
const newSong = startNew;

function loadVersionIntoStudio(song, v) {
  S.busy?.ctl.abort(); // a late answer must not overwrite what is being loaded
  S.st = { ...E.blankState(), ...(v.state || {}), chips: [...(v.chips || [])] };
  S.out = { title: song.title, prompt: v.prompt, lyrics: v.lyrics || "", source: v.source === "engine" ? "engine" : "manual", why: "", variations: [], stale: false, critic: null, changeNote: "" };
  S.edit = { songId: song.id, baseN: v.n, baseState: { ...S.st }, baseChips: [...S.st.chips], title: song.title };
  saveDraft(); location.hash = "#studio"; render();
}

let foundTimer;
function Studio() {
  const agentsOn = !!(S.st.albumOn && S.st.agentsOn);
  const mode = agentsOn ? "agents" : S.st.albumOn ? "album" : "single";
  const ask = h("input", { id: "ask", type: "search", value: S.st.query, placeholder: agentsOn ? "Tell the agents: 6 songs, dark lo-fi into trap, rainy night, 808s" : "A few words: dark trap, 140 bpm, rainy night, 808s, female vocals", "aria-label": agentsOn ? "Tell the agents what to make" : "Describe your song", autocomplete: "off", enterkeyhint: "go",
    oninput: (e) => { clearTimeout(foundTimer); foundTimer = setTimeout(() => showFound(e.target.value), 140); },
    onkeydown: (e) => { if (e.key === "Enter") { e.preventDefault(); if (agentsOn) runAgents(); else buildOffline(); } } });
  const mic = (S.ai.dict || speechApi()) ? h("button", { class: "mic", id: "mic", type: "button", "aria-label": "Speak your words", title: "Speak your words", onclick: toggleDictation }, "🎙") : null;
  const editing = S.edit && S.songs.find((s) => s.id === S.edit.songId);
  const wrap = h("div", { class: "studio" },
    h("section", { "aria-label": "Describe and pick sounds" },
      h("div", { class: "seg modes", role: "group", "aria-label": "What to make", style: "margin-bottom:12px" }, [["single", "One song"], ["album", "Album (1–20 songs)"], ["agents", "Agent orchestration"]].map(([v, t]) => h("button", { type: "button", "aria-pressed": String(v === mode), title: v === "agents" ? "Five agents plan the album, write every prompt, check them, then make each song in Flow Music and file the MP3s" : null, onclick: () => { S.st.albumOn = v !== "single"; S.st.agentsOn = v === "agents"; studioChanged(); render(); } }, t))),
      editing && !S.st.albumOn ? h("div", { class: "notice", style: "margin-bottom:12px" }, `Editing “${editing.title}”. Saving makes v${(editing.latestN || 0) + 1} in the same folder. `, h("button", { class: "btn sm soft", onclick: newSong }, "Start a new song")) : null,
      h("div", { class: "studiohead" },
        h("h1", {}, agentsOn ? "What should the agents make?" : S.st.albumOn ? "What should the album sound like?" : "What should it sound like?"),
        h("button", { class: "btn sm soft", id: "startNew", type: "button", onclick: startNew, title: "Clear the search, the pads and the prompt for a brand-new song (Undo is offered)" }, "＋ Start new")),
      h("div", { class: "ask" },
        h("div", { class: "askbox" }, ask, mic),
        agentsOn ? h("div", { class: "askbtns" },
          h("button", { class: "btn primary", "data-needs-idle": "", onclick: () => runAgents(), disabled: !!S.busy, title: "Producer → Songwriter → Critic, then you start the Flow Music run" }, "Run the agents"),
          h("button", { class: "btn soft", onclick: () => runAgents({ quick: true }), title: "Plan instantly with the built-in writer (no Claude)" }, "Plan it")) :
        h("div", { class: "askbtns" },
          h("button", { class: "btn primary", "data-needs-idle": "", onclick: writeWithClaude, disabled: !!S.busy, title: S.st.albumOn ? "Claude writes every song's prompt" : "Claude writes the Flow Music prompt" }, S.st.albumOn ? "Write the album" : editing && S.out.source !== "engine" && S.out.prompt ? "Update with Claude" : "Write it"),
          h("button", { class: "btn soft", onclick: buildOffline, title: "Build instantly without Claude" }, S.st.albumOn ? "Plan it" : "Build"))),
      h("p", { class: "found", id: "found" }),
      busyBar(),
      Knobs(),
      h("div", { id: "blend" }),
      h("div", { class: "tray", id: "tray" }),
      Pads()),
    h("aside", { class: "readout", id: "readout", "aria-label": "Your Flow Music prompt" }));
  setTimeout(() => { showFound(S.st.query); refreshStudio(); }, 0);
  return wrap;
}

function showFound(q) {
  const el = $("#found"); if (!el) return;
  const count = S.st.albumOn ? C.parseCount(q) : null;
  const p = E.parseQuery(S.st.albumOn ? C.stripCount(q) : q, S.cat);
  const bits = [];
  if (count) bits.push(`${count} song${count > 1 ? "s" : ""}`);
  if (p.bpm) bits.push(`${p.bpm} BPM`); if (p.key) bits.push(p.key); if (p.length) bits.push(E.LENGTHS.find((l) => l.id === p.length).label);
  if (p.language) bits.push(p.language); if (p.vocals) bits.push(p.vocals); if (p.solfeggio) bits.push(`${p.solfeggio} Hz solfeggio`);
  bits.push(...p.chipIds.map((id) => S.cat.byId.get(id)?.label).filter(Boolean));
  put(el, bits.length ? h("span", {}, "Will set: ", h("b", { text: bits.join(" · ") })) : h("span", { text: q ? "Press Enter to build, or Write it to let Claude write it." : "Tip: type BPM, a key (F minor), drum machines (808, 505), moods and genres." }));
}

function Knobs() {
  const st = S.st;
  const bpmNum = h("input", { type: "number", min: 40, max: 220, value: st.bpm ?? "", placeholder: "auto", "aria-label": "BPM", oninput: (e) => { const n = parseInt(e.target.value, 10); st.bpm = n >= 40 && n <= 220 ? n : null; $("#bpmRange").value = st.bpm || 100; studioChanged(); } });
  const range = h("input", { id: "bpmRange", type: "range", min: 40, max: 220, value: st.bpm || 100, "aria-label": "BPM slider", oninput: (e) => { st.bpm = +e.target.value; bpmNum.value = st.bpm; studioChanged(); } });
  const sel = (label, value, opts, on) => h("label", { class: "field" }, h("span", { text: label }), h("select", { onchange: (e) => on(e.target.value) }, opts.map(([v, t]) => h("option", { value: v, selected: v === value }, t))));
  const seg = (label, value, opts, on) => h("div", { class: "field" }, h("span", { text: label }), h("div", { class: "seg", role: "group", "aria-label": label }, opts.map(([v, t]) => h("button", { type: "button", "aria-pressed": String(v === value), onclick: () => { on(v); render(); } }, t))));
  const lyricBox = st.lyricsMode === "mine"
    ? h("label", { class: "field", style: "grid-column:1/-1" }, h("span", { text: "Your lyrics (use Verse/Chorus lines; tags are added for you)" }), h("textarea", { rows: 6, value: st.lyrics, oninput: (e) => { st.lyrics = e.target.value; studioChanged(); } }))
    : h("label", { class: "field", style: "grid-column:1/-1" }, h("span", { text: st.lyricsMode === "write" ? "What should Claude's lyrics be about?" : "Lyric theme (Flow writes the words)" }), h("input", { type: "text", value: st.lyricTheme, placeholder: "e.g. driving home after the last shift", oninput: (e) => { st.lyricTheme = e.target.value; studioChanged(); } }));
  return h("div", { class: "card", style: "margin-top:14px" },
    h("div", { class: "knobs" },
      h("div", { class: "bpm" }, h("b", { text: "BPM" }), range, bpmNum, h("button", { class: "btn sm soft", onclick: () => { st.bpm = null; render(); studioChanged(); } }, "Auto")),
      sel("Key", st.key, [["", "Auto"], ...E.ALL_KEYS.map((k) => [k, k])], (v) => { st.key = v; studioChanged(); }),
      sel("Length", st.length, E.LENGTHS.map((l) => [l.id, l.label]), (v) => { st.length = v; studioChanged(); }),
      seg("Vocals", st.vocals, [["auto", "Auto"], ["vocals", "Vocals"], ["instrumental", "Instr."]], (v) => { st.vocals = v; if (v === "instrumental") st.chips = st.chips.filter((x) => !x.startsWith("vo-") || x === "vo-instrumental"); else st.chips = st.chips.filter((x) => x !== "vo-instrumental"); studioChanged(); }),
      sel("Language", st.language, E.LANGUAGES.map((l) => [l, l]), (v) => { st.language = v; studioChanged(); }),
      sel("Solfeggio", String(st.solfeggio ?? "auto"), [["auto", "Auto (fits the mood)"], ...T.SOLFEGGIO.map((x) => [String(x.hz), `${x.hz} Hz · ${x.name}${x.syllable ? ` (${x.syllable})` : ""}`]), ...(st.albumOn ? [["ladder", "Rising journey (album)"]] : []), ["off", "Off (A4 = 440 Hz)"]], (v) => { st.solfeggio = v; studioChanged(); }),
      seg("Solfeggio tone", st.solTone !== false ? "on" : "off", [["on", "On"], ["off", "Off"]], (v) => { st.solTone = v === "on"; studioChanged(); }),
      seg("Producer", st.depth === "basic" ? "basic" : "maestro", [["maestro", "Maestro"], ["basic", "Basic"]], (v) => { st.depth = v; studioChanged(); })),
    h("p", { class: "solnote small", id: "solnote", text: solNote() }),
    h("details", { class: "more", open: st.lyricsMode !== "theme" || !!st.lyricTheme || !!st.notes },
      h("summary", {}, "Lyrics, layout and notes"),
      h("div", { class: "knobs" },
        seg("Lyrics", st.lyricsMode, [["theme", "Theme"], ["write", "Claude writes"], ["mine", "My lyrics"]], (v) => { st.lyricsMode = v; studioChanged(); }),
        seg("Prompt layout", st.format, [["prose", "Prose"], ["labeled", "Labeled"]], (v) => { st.format = v; studioChanged(); }),
        seg("Timestamps", st.timestamps ? "on" : "off", [["off", "Off"], ["on", "On"]], (v) => { st.timestamps = v === "on"; studioChanged(); }),
        lyricBox,
        h("label", { class: "field", style: "grid-column:1/-1" }, h("span", { text: "Extra notes (added at the end)" }), h("input", { type: "text", value: st.notes, placeholder: "e.g. ends on a held piano chord", oninput: (e) => { st.notes = e.target.value; studioChanged(); } })))));
}

/** One line under the knobs: which solfeggio frequency this song uses and how it is tuned. */
function solNote() {
  const st = S.st, mode = String(st.solfeggio ?? "auto");
  if (mode === "off") return "Solfeggio is off: standard tuning, A4 = 440 Hz.";
  if (st.albumOn) return mode === "ladder" ? "Every song gets its own solfeggio frequency, rising up the scale from 174 Hz towards 963 Hz (and back down on long albums)."
    : /^\d+$/.test(mode) ? `Every song is tuned so ${mode} Hz rings exactly, in a key where it's a note of the home chord.`
    : "Every song is tuned to the solfeggio frequency that fits its key best.";
  const bp = E.songBlueprint(st, S.cat), s = bp.sol;
  if (!s) return "A concert-pitch pad is on (like A = 432 Hz), so solfeggio steps aside. Choose a frequency here to use it instead.";
  const where = s.degree === "home note" ? `${s.note}, the home note,` : s.degree ? `${s.note}, the ${s.degree},` : s.note;
  return `${s.hz} Hz · ${s.name}${s.syllable ? ` (${s.syllable})` : ""}: A4 = ${T.fmtHz(s.aRef)} Hz, so ${where} rings at exactly ${s.hz} Hz${bp.keySet ? `. It sets the key: ${bp.key}.` : ` in ${bp.key}.`}${s.degree ? "" : " (Not a note of the home chord: see the Deep dive.)"}`;
}

// ---------- Album: 1 to 20 songs from one brief ----------
function AlbumPanel() {
  const n = S.st.albumCount || 8;
  const num = h("input", { type: "number", min: 1, max: E.MAX_ALBUM, value: n, "aria-label": "How many songs", style: "width:90px",
    onchange: (e) => { const v = Math.max(1, Math.min(E.MAX_ALBUM, parseInt(e.target.value, 10) || 1)); S.st.albumCount = v; studioChanged(); } });
  const range = h("input", { type: "range", min: 1, max: E.MAX_ALBUM, value: n, "aria-label": "How many songs (slider)",
    oninput: (e) => { S.st.albumCount = +e.target.value; num.value = e.target.value; label.textContent = albumLabel(+e.target.value); blendChanged(); } });
  const label = h("span", { class: "small muted", text: albumLabel(n) });
  return h("div", { class: "card blend" },
    h("h3", { text: "Album" }),
    h("div", { class: "albumcount" }, h("b", { text: "How many songs?" }), range, num, label),
    h("label", { class: "field" }, h("span", { text: "Album title (optional; Claude can name it)" }),
      h("input", { type: "text", value: S.st.albumTitle || "", placeholder: "e.g. Night Bus", oninput: (e) => { S.st.albumTitle = e.target.value; if (S.albumOut) S.albumOut.title = e.target.value; saveDraft(); } })),
    h("p", { class: "small muted", style: "margin:0", text: "Everything you pick is the album's shared sound. Genres are spread across the songs (the first is home), your BPM and key are the album's home base, and every song gets its own role, featured sound, mood, tempo and key, tied together by one recurring motif." }));
}
const albumLabel = (n) => n === 1 ? "a single" : n <= 3 ? "a short set" : n <= 6 ? "an EP" : n <= 12 ? "an album" : "a long album";

function AlbumReadout() {
  const A = S.albumOut;
  if (!A || !A.tracks?.length) return [h("div", { class: "screen" }, h("h2", { text: "Your album" }),
    h("p", { class: "hint", text: "Pick the album's sound (genres, drums, a signature instrument, the voice), set how many songs, then press Write the album (Claude) or Plan it (instant). You'll get one Flow prompt per song." }))];
  const chk = E.albumChecks(A, S.cat);
  const n = A.tracks.length;
  return [
    A.stale ? h("div", { class: "notice" }, "Your buttons changed since Claude wrote this album. ", h("button", { class: "btn sm primary", "data-needs-idle": "", onclick: writeWithClaude }, "Rewrite with Claude"), " ", h("button", { class: "btn sm soft", onclick: () => { S.albumOut.source = "none"; rebuildAlbum(); saveDraft(); refreshStudio(); } }, "Re-plan instantly")) : null,
    h("div", { class: "screen" },
      h("input", { class: "title", type: "text", value: A.title || "", placeholder: "Album title", "aria-label": "Album title", oninput: (e) => { A.title = e.target.value; S.st.albumTitle = e.target.value; saveDraft(); } }),
      h("p", { class: "small muted", style: "margin:2px 0 6px", text: `${n} song${n > 1 ? "s" : ""} · home key ${A.homeKey} · around ${A.base} BPM · ${A.source === "claude" ? "written by Claude" : "planned from your buttons"}` }),
      A.concept ? h("p", { text: A.concept }) : null,
      h("p", { class: "small" }, h("b", { text: "Shared sound: " }), A.dnaText || A.dna.join(", ") || "add drums, a signature instrument and a voice"),
      h("p", { class: "small" }, h("b", { text: "Motif: " }), A.motifText || A.motif.text)),
    h("div", { class: "row" },
      h("button", { class: "btn primary", type: "button", onclick: () => copy(E.albumAsText(A), `All ${n} prompts copied`) }, `Copy all ${n} prompts`),
      h("a", { class: "btn soft", href: E.FLOW_URL, target: "_blank", rel: "noopener" }, "Open Flow Music"),
      h("button", { class: "btn soft", type: "button", onclick: saveAlbum }, `Save album (${n} folder${n > 1 ? "s" : ""})`),
      h("button", { class: "btn ghost", type: "button", title: "One folder per song with prompt.txt and brief.json, Resonara Studio's library layout", onclick: () => saveFile(`${fileSafe(A.title || "Album")} (Resonara).zip`, libraryZip(A.tracks.map((t) => ({ folder: `${String(t.n).padStart(2, "0")} ${t.title}`, prompt: t.prompt, lyrics: "", brief: briefFor(t.title, { prompt: t.prompt, state: t.state, chips: t.state?.chips }) })), A.title || "Album")) }, "Export for Resonara (.zip)")),
    h("p", { class: "small muted", text: "Flow makes one song per prompt (two takes each), so paste these one at a time; every prompt works on its own. Keep the best take of each, then use Extend for any segues." }),
    h("div", { class: "card" }, h("b", { text: `Album check: ${chk.checks.filter((c) => c.ok).length}/${chk.checks.length}` }),
      h("ul", { class: "checks" }, chk.checks.map((c) => h("li", {}, h("span", { class: c.ok ? "y" : "n", text: c.ok ? "✓" : "!" }), h("span", {}, c.label, c.detail ? h("span", { class: "muted", text: ` (${c.detail})` }) : null))))),
    h("ol", { class: "tracks" }, A.tracks.map((t) => TrackCard(A, t))),
  ];
}

function TrackCard(A, t) {
  const ta = h("textarea", { rows: 6, value: t.prompt, "aria-label": `Track ${t.n} prompt`, oninput: (e) => { t.prompt = e.target.value; saveDraft(); } });
  const score = E.critique(t.prompt, "", t.state || null, t.state ? S.cat : null).score;
  return h("li", { class: "track" },
    h("div", { class: "row", style: "justify-content:space-between;flex-wrap:nowrap" },
      h("span", { class: "tno", text: String(t.n).padStart(2, "0") }),
      h("input", { class: "ttitle", type: "text", value: t.title, "aria-label": `Track ${t.n} title`, oninput: (e) => { t.title = e.target.value; saveDraft(); } }),
      h("span", { class: "grade sm", title: `Prompt check ${score}/100`, text: score >= 90 ? "A" : score >= 75 ? "B" : score >= 60 ? "C" : "D" })),
    h("p", { class: "small muted", style: "margin:2px 0 6px", text: [t.roleLabel, t.genre, `${t.bpm} BPM`, t.key, t.hz ? `${t.hz} Hz` : "", t.featured ? `featuring ${t.featured}` : "", t.mood, t.instrumental ? "instrumental" : ""].filter(Boolean).join(" · ") }),
    t.why ? h("p", { class: "small", style: "margin:0 0 6px", text: t.why }) : null,
    ta,
    h("div", { class: "row", style: "margin-top:6px" },
      h("button", { class: "btn sm primary", type: "button", onclick: () => copy(cleanCopy(ta.value), `Track ${t.n} copied`) }, "Copy"),
      h("button", { class: "btn sm soft", type: "button", onclick: () => openTrackInStudio(A, t) }, "Open in Studio")),
    LazyDeepDive(() => E.songInsight(ta.value, t.state || null, S.cat), `track-${t.n}`));
}
/** A closed "Deep dive" that builds itself the first time it is opened (albums can have 20 of these). */
function LazyDeepDive(insight, owner) {
  return h("details", { class: "deepwrap", ontoggle: (e) => { const d = e.currentTarget; if (d.open) { d.querySelector(".deep")?.remove(); d.append(DeepDive(insight(), owner)); } else if (harmony.owner === owner) harmony.stop(); } },
    h("summary", { class: "small" }, "Deep dive: chords, players, solfeggio"));
}

function openTrackInStudio(A, t) {
  S.busy?.ctl.abort();
  S.st = { ...E.blankState(), ...(t.state || {}), albumOn: false, agentsOn: false, query: `${t.title}`, appliedQuery: `${t.title}`, brief: "" };
  S.out = { title: t.title, prompt: t.prompt, lyrics: "", source: "manual", why: t.why || "", variations: [], stale: false, critic: null, changeNote: "" };
  S.edit = null; saveDraft(); render(); toast(`Track ${t.n} is in the Studio as a single song. Your album is kept: switch back to Album any time.`);
}

// ======================================================================
// AGENT ORCHESTRATION: five agents make the album in Flow Music
// Producer, Songwriter and Critic run here; Operator and Librarian run in the Resonara Conductor
// browser extension, which pastes each prompt into flowmusic.app and files both takes as MP3s.
// ======================================================================
const CONDUCTOR_ZIP_URL = `${PUBLIC_URL}${C.CONDUCTOR_ZIP}`;

function conductorInit() {
  window.addEventListener("message", (e) => {
    if (e.source !== window || e.origin !== location.origin || e.data?.resonara !== "conductor") return;
    const { type, payload } = e.data;
    if (type === "ready") { S.cond.present = true; S.cond.version = payload?.version || S.cond.version; postConductor("hello"); conductorChanged(); }
    else if (type === "state") onConductorState(payload);
    else if (type === "reply") { const f = S.cond.pending.get(payload?.id); if (f) { S.cond.pending.delete(payload.id); f(payload); } }
  });
  const v = document.documentElement.dataset.resonaraConductor;
  if (v) { S.cond.present = true; S.cond.version = v; postConductor("hello"); }
}
function postConductor(type, payload) {
  const id = Math.random().toString(36).slice(2);
  window.postMessage({ resonara: "page", type, id, payload }, location.origin);
  return new Promise((resolve) => {
    S.cond.pending.set(id, resolve);
    setTimeout(() => { if (S.cond.pending.delete(id)) resolve({ ok: false, error: "The Conductor didn't answer. Check it's switched on, then reload this page." }); }, 15000);
  });
}
function onConductorState(v) {
  S.cond.present = true;
  if (v?.version) S.cond.version = v.version;
  S.cond.view = v;
  if (v?.jobId) recordRun(v);
  try { prompter.onConductor(v); } catch (e) { console.warn(e); }
  conductorChanged();
}
/** Live updates touch only the crew strip and the run panel, so typing elsewhere is never interrupted. */
function conductorChanged() {
  if (current() === "studio" && S.st.albumOn && S.st.agentsOn) {
    const crew = $("#crew"); if (crew) put(crew, CrewStrip());
    const rp = $("#runpanel"); if (rp) put(rp, RunPanel());
    const cc = $("#condcard"); if (cc) put(cc, ConductorLine());
    const g = $("#gate"); if (g && S.albumOut?.tracks?.length) put(g, Gate(S.albumOut));
  }
  if (current() === "setup") { const el = $("#condstatus"); if (el) put(el, ConductorLine()); }
}
function recordRun(v) {
  const runs = ls.get("flowsmith.runs", []);
  const i = runs.findIndex((r) => r.jobId === v.jobId);
  const row = { jobId: v.jobId, title: v.album?.title || "", folder: String(v.album?.path || "").split("/").pop(), status: v.status, filed: (v.songs || []).filter((s) => s.status === "filed").length, total: v.total };
  if (i >= 0) runs[i] = { ...runs[i], ...row }; else runs.unshift({ ...row, at: new Date().toISOString() });
  ls.set("flowsmith.runs", runs.slice(0, 60));
}
const activeRun = () => { const v = S.cond.view; return v && ["running", "paused"].includes(v.status) ? v : null; };

async function runAgents({ quick = false } = {}) {
  applyQuery();
  const hasInput = S.st.chips.length || (S.st.brief || S.st.query || "").trim();
  if (!hasInput) { toast("Tell the agents what to make, or tap a few sound pads first"); return; }
  const useClaude = !quick && ["claude", "api"].includes(backendFor());
  const step = async (phase) => { S.agents.phase = phase; const crew = $("#crew"); if (crew) put(crew, CrewStrip()); await new Promise((r) => setTimeout(r, 120)); };
  S.agents = { ...S.agents, critic: null, criticFor: null, songwriter: "" };
  await step("planning"); // Producer: roles, keys, tempos, genres, motif
  const plan = E.planAlbum(S.st, S.cat, S.blend, S.st.albumCount, { title: S.st.albumTitle });
  const title = S.st.albumTitle || suggestTitle();
  await step("writing"); // Songwriter
  if (useClaude) {
    S.albumOut = null;
    await writeAlbumWithClaude();
    if (S.albumOut?.source === "claude") S.agents.songwriter = "written by Claude";
    else { S.albumOut = { ...plan, title, source: "engine", stale: false }; S.agents.songwriter = "built-in writer (Claude didn't answer)"; }
  } else {
    S.albumOut = { ...plan, title, source: "engine", stale: false };
    S.agents.songwriter = quick ? "built-in writer" : "built-in writer (connect Claude in Setup for Claude-written prompts)";
  }
  if (!S.albumOut.title) S.albumOut.title = title;
  await step("checking"); // Critic
  const c = C.criticPass(S.albumOut, S.cat, { state: S.st, blend: S.blend });
  S.albumOut.tracks = c.tracks;
  S.agents.critic = c; S.agents.criticFor = S.albumOut;
  S.agents.phase = "ready";
  saveDraft(); render();
  toast(`The agents planned ${c.tracks.length} songs. Check them, then press Start in Flow Music.`);
}

function currentCritic() {
  const A = S.albumOut;
  if (!A?.tracks?.length) return null;
  if (S.agents.criticFor !== A) { S.agents.critic = C.criticPass(A, S.cat); S.agents.criticFor = A; }
  return S.agents.critic;
}
function makeJob(A) {
  return C.buildJob(A, { brief: (t) => briefFor(t.title, { prompt: t.prompt, state: t.state, chips: t.state?.chips }), usedFolders: ls.get("flowsmith.runs", []).map((r) => r.folder) });
}
async function startFlowRun() {
  const A = S.albumOut;
  if (!A?.tracks?.length) return;
  if (!S.cond.present) { location.hash = "#setup"; toast("Set up the Resonara Conductor first (2 minutes)"); return; }
  if (activeRun()) { toast("A run is already going. Pause or stop it first."); return; }
  await runJobInFlow(makeJob(A));
}
/** Every Flow Music run goes through this one confirm, which names the credits. */
async function runJobInFlow(job) {
  if (!S.cond.present) { location.hash = "#setup"; toast("Set up the Resonara Conductor first (2 minutes)"); return; }
  if (activeRun()) { toast("A run is already going. Pause or stop it first."); return; }
  const n = job.songs.length;
  const ok = job.confirmEach
    ? await confirmBox(n > 1 ? `Make ${n} songs in Flow Music, one at a time?` : `Make “${job.songs[0].title}” in Flow Music?`, `Before each song the Flow Music window stops and shows you its exact prompt: nothing is sent until you press Generate this one (or Skip). Each song you generate uses your Flow Music credits and makes ${job.takes} takes. Log in there if it asks, and keep the window visible. Files go to ${C.albumPath(job)}.`, "Start")
    : await confirmBox("Make the album in Flow Music?", `${n} prompt${n > 1 ? "s" : ""} go to Flow Music, one at a time, and Flow makes ${n * job.takes} songs. This uses your Flow Music credits. A Flow Music window opens: log in there if it asks, and keep it visible. Files go to ${C.albumPath(job)}.`, "Start");
  if (!ok) return;
  const r = await postConductor("run", { job });
  if (!r?.ok) { toast(r?.error || "The Conductor couldn't start"); return; }
  recordRun({ jobId: job.jobId, album: { title: job.album.title, path: `${C.ROOT}/${job.album.folder}` }, status: "running", songs: [], total: n });
  toast("Started. Watch the Flow Music window.");
}
function copyJob() {
  const A = S.albumOut; if (!A?.tracks?.length) return;
  copyJobText(makeJob(A));
}
function copyJobText(job) {
  recordRun({ jobId: job.jobId, album: { title: job.album.title, path: `${C.ROOT}/${job.album.folder}` }, status: "copied", songs: [], total: job.songs.length });
  copy(JSON.stringify(job), "Job copied: paste it into the Conductor (puzzle icon → Resonara Conductor)");
}
async function conductorDo(type) { const r = await postConductor(type); if (!r?.ok) toast(r?.error || "The Conductor didn't answer"); }

const LIGHT_TEXT = { idle: "waiting", work: "working", done: "done", you: "needs you", warn: "check this", bad: "problem" };
function CrewStrip() {
  const run = S.cond.view && S.cond.view.status !== "idle" ? S.cond.view : null;
  const ctx = { phase: S.agents.phase, album: S.albumOut, critic: S.albumOut?.tracks?.length ? currentCritic() : null, run, songwriter: S.agents.songwriter };
  const L = C.crewLights(ctx), N = C.crewNotes(ctx);
  return h("ol", { class: "crew", "aria-label": "The five agents" }, C.CREW.map((a, i) => h("li", { class: `agent ${L[a.id]}`, title: a.job },
    h("div", { class: "row", style: "gap:6px;flex-wrap:nowrap" }, h("span", { class: `light ${L[a.id]}`, "aria-hidden": "true" }), h("b", { text: `${i + 1}. ${a.name}` })),
    h("span", { class: "small muted", text: N[a.id] || LIGHT_TEXT[L[a.id]] }),
    h("span", { class: "sr", text: `: ${LIGHT_TEXT[L[a.id]]}` }))));
}
function ConductorLine() {
  if (S.cond.present) return h("p", { class: "small" }, h("span", { class: "led green", style: "display:inline-block;margin-right:6px" }), `Resonara Conductor connected (v${S.cond.version || "?"}). The Operator and Librarian are ready.`);
  if (IN_ARTIFACT) return h("p", { class: "small" }, h("span", { class: "led amber", style: "display:inline-block;margin-right:6px" }), "Inside Claude the Conductor can't connect directly: press Copy job and paste it into the Conductor's menu, or open the ", h("a", { href: `${PUBLIC_URL}#studio`, target: "_blank", rel: "noopener" }, "public link"), " where Start works in one click.");
  return h("p", { class: "small" }, h("span", { class: "led red", style: "display:inline-block;margin-right:6px" }), "The Resonara Conductor isn't in this browser yet, so the Operator and Librarian can't work. ", h("a", { href: "#setup" }, "Set it up (2 minutes)"), ". You can still copy the prompts by hand.");
}
function RunPanel() {
  const v = S.cond.view;
  if (!v || v.status === "idle") return null;
  const done = v.songs.filter((s) => ["filed", "failed", "skipped"].includes(s.status)).length;
  const icon = { queued: "·", waiting: "⏸", pasting: "⌨", generating: "♪", downloading: "⇩", filed: "✓", failed: "✗", skipped: "–" };
  const head = v.status === "done" ? `Done: ${v.songs.filter((s) => s.status === "filed").length} of ${v.total} songs filed` : v.status === "stopped" ? "Stopped" : v.status === "paused" ? "Paused" : `Song ${v.i + 1} of ${v.total}`;
  return h("div", { class: "card run" },
    h("div", { class: "row", style: "justify-content:space-between" }, h("b", { text: `${v.album.title}: ${head}` }), h("span", { class: "small muted", text: `Downloads › ${v.album.path.replace(/\//g, " › ")}` })),
    v.message ? h("p", { class: "small", text: v.message }) : null,
    v.need ? h("p", { class: "ask-you", role: "alert", text: `👉 ${v.need.text}` }) : null,
    v.need?.kind === "approve-song" && v.need.prompt ? h("pre", { class: "needprompt", "aria-label": "The prompt waiting for you", text: v.need.prompt }) : null,
    v.need?.kind === "approve-song" && v.status === "running" ? h("div", { class: "row" },
      h("button", { class: "btn sm primary", onclick: () => conductorDo("approve") }, "Generate this one"),
      h("button", { class: "btn sm soft", onclick: () => conductorDo("skip") }, "Skip")) : null,
    h("div", { class: "meter", role: "progressbar", "aria-valuemin": 0, "aria-valuemax": v.total, "aria-valuenow": done }, h("i", { style: `width:${v.total ? Math.round((done / v.total) * 100) : 0}%` })),
    h("ol", { class: "runlist" }, v.songs.map((s, i) => h("li", { class: `rs ${s.status}${i === v.i && v.status === "running" ? " now" : ""}` },
      h("span", { class: "ri", "aria-hidden": "true", text: icon[s.status] || "·" }),
      h("span", {}, h("b", { text: s.title }), " ", h("span", { class: "small muted", text: s.note || s.status }),
        s.takes.length ? h("span", { class: "small takes" }, s.takes.map((t) => h("a", { href: safeUrl(t.url) || null, target: "_blank", rel: "noopener", class: t.ok ? "ok" : "", text: `take ${t.k}${t.title ? `: ${t.title}` : ""}${t.ok ? " ✓" : ""}` }))) : null)))),
    h("div", { class: "row", style: "margin-top:8px" },
      v.status === "running" ? h("button", { class: "btn sm soft", onclick: () => conductorDo("pause") }, "Pause") : null,
      v.status === "paused" ? h("button", { class: "btn sm primary", onclick: () => conductorDo("resume") }, "Resume") : null,
      ["running", "paused"].includes(v.status) ? h("button", { class: "btn sm danger", onclick: async () => { if (await confirmBox("Stop the run?", "Songs already made stay in Flow Music and in your Downloads folder. Nothing else will be sent.", "Stop", true)) conductorDo("stop"); } }, "Stop") : null,
      ["running", "paused"].includes(v.status) ? h("button", { class: "btn sm ghost", onclick: () => postConductor("open-flow") }, "Show the Flow window") : null,
      v.status === "done" && S.albumOut?.tracks?.length ? h("button", { class: "btn sm soft", onclick: saveAlbum }, "Save the prompts to my Songs") : null));
}

function AgentsReadout() {
  const A = S.albumOut;
  const crew = h("div", { id: "crew" }, CrewStrip());
  const cond = h("div", { id: "condcard" }, ConductorLine());
  if (!A?.tracks?.length) return [crew, cond, h("div", { class: "screen" }, h("h2", { text: "Agent orchestration" }),
    h("p", { class: "hint", text: "Tell the agents what you want above: genres, mood, tempo and how many songs (\"8 songs\", or use the bar). Tap sound pads to shape it. Press Run the agents: the Producer plans the album, the Songwriter writes one Flow prompt per song, and the Critic checks every prompt. Then press Start in Flow Music: the Operator pastes each prompt into Flow Music for you, and the Librarian downloads both takes as MP3s into Downloads › Flow Music Albums › your album › one folder per song." }))];
  const n = A.tracks.length;
  return [crew, cond,
    A.stale ? h("div", { class: "notice" }, "Your buttons changed since Claude wrote this album. ", h("button", { class: "btn sm primary", "data-needs-idle": "", onclick: () => runAgents() }, "Run the agents again")) : null,
    h("div", { class: "screen" },
      h("input", { class: "title", type: "text", value: A.title || "", placeholder: "Album title", "aria-label": "Album title", oninput: (e) => { A.title = e.target.value; S.st.albumTitle = e.target.value; saveDraft(); } }),
      h("p", { class: "small muted", style: "margin:2px 0 6px", text: `${n} song${n > 1 ? "s" : ""} · home key ${A.homeKey} · around ${A.base} BPM · ${A.source === "claude" ? "prompts by Claude" : "prompts by the built-in writer"}` }),
      A.concept ? h("p", { text: A.concept }) : null,
      h("p", { class: "small" }, h("b", { text: "Motif: " }), A.motifText || A.motif?.text || "")),
    h("div", { id: "gate" }, Gate(A)),
    h("div", { id: "runpanel" }, RunPanel()),
    h("h3", { style: "margin:14px 2px 6px", text: "The prompts (edit any before you start)" }),
    h("ol", { class: "tracks" }, A.tracks.map((t) => TrackCard(A, t))),
  ];
}
/** The approval gate: what will be sent, what it costs, where the files go. */
function Gate(A) {
  const critic = currentCritic();
  const n = A.tracks.length;
  const folder = C.freshFolder(A.title || "Untitled album", ls.get("flowsmith.runs", []).map((r) => r.folder));
  const busyRun = activeRun();
  return h("div", { class: "card gate" },
      h("h3", { text: "Make it in Flow Music" }),
      h("p", { class: "small", text: `${n} prompt${n > 1 ? "s" : ""} → ${n * C.TAKES} songs (Flow makes ${C.TAKES} takes per prompt). This uses your Flow Music credits.` }),
      h("p", { class: "small muted", text: `Files: Downloads › ${C.ROOT} › ${folder} › 01 - ${C.safeSegment(A.tracks[0].title)} › take 1 and take 2 (MP3), prompt.txt, brief.json, links.txt` }),
      critic?.weak.length ? h("p", { class: "small", text: `The Critic thinks song${critic.weak.length > 1 ? "s" : ""} ${critic.weak.join(", ")} could be stronger. Edit below, or start anyway.` }) : null,
      h("div", { class: "row" },
        h("button", { class: "btn primary", type: "button", disabled: !!busyRun, onclick: startFlowRun, title: S.cond.present ? "The Operator and Librarian take it from here" : "Set up the Resonara Conductor first" }, S.cond.present ? (busyRun ? "Run in progress…" : "Start in Flow Music") : "Set up the Conductor to start"),
        h("button", { class: "btn soft", type: "button", onclick: copyJob, title: "For the Conductor's menu (paste job), e.g. from the Claude version" }, "Copy job"),
        h("button", { class: "btn ghost", type: "button", onclick: () => copy(E.albumAsText(A), `All ${n} prompts copied`) }, `Copy all ${n} prompts`)));
}

async function saveAlbum() {
  const A = S.albumOut; if (!A?.tracks?.length) return;
  const store = await S.storeReady;
  const albumId = newId("a"), title = (A.title || S.st.albumTitle || "Untitled album").trim(), now = Date.now();
  toast(`Saving ${A.tracks.length} songs…`);
  for (const t of A.tracks) {
    const id = newId("s"), at = new Date(now - t.n).toISOString(); // track 1 is newest, so the album lists in order
    const crit = E.critique(t.prompt, "", t.state || null, t.state ? S.cat : null);
    const st = t.state || E.blankState();
    const v = await E.sealVersion({ n: 1, createdAt: at, prompt: t.prompt.trim(), lyrics: "", chips: [...(st.chips || [])], settings: { bpm: t.bpm, key: t.key, length: t.length, vocals: t.instrumental ? "instrumental" : st.vocals, language: st.language }, state: st, source: t.source || A.source, changeNote: `Track ${t.n} of ${A.tracks.length} on “${title}”`, score: crit.score, grade: crit.grade, title: t.title }, null);
    await store.putVersion(id, v);
    await store.putSong({ id, title: `${String(t.n).padStart(2, "0")} · ${t.title}`, createdAt: at, updatedAt: at, latestN: 1, latestHash: v.hash, score: crit.score, grade: crit.grade, tags: [t.genre, t.roleLabel].filter(Boolean), preview: t.prompt.slice(0, 160), next: [], rating: 0, parentId: null, albumId, albumTitle: title, trackNo: t.n, albumCount: A.tracks.length });
  }
  toast(`Saved “${title}”: ${A.tracks.length} song folders`);
  S.songQ = title; location.hash = "#songs";
}

// ---------- Genres panel: blend them (fusion) or take turns (journey) ----------
function BlendPanel() {
  const ids = E.genreOrder(S.st, S.cat);
  if (ids.length < 2) return ids.length === 1 ? h("p", { class: "hint small", style: "margin:10px 2px 0", text: "Tip: pick a second genre to blend them, or have them take turns and flow into each other." }) : null;
  const mode = E.blendMode(S.st, S.cat);
  const lab = (id) => S.cat.byId.get(id)?.label || id;
  const move = (i, d) => { const j = E.syncJourney(S.st, S.cat); const k = i + d; if (k < 0 || k >= j.length) return; [j[i], j[k]] = [j[k], j[i]]; S.st.journey = j; studioChanged(); };
  const setLeg = (i, patch, panel = true) => { const j = E.syncJourney(S.st, S.cat); j[i] = { ...j[i], ...patch }; S.st.journey = j; panel ? studioChanged() : blendChanged(); };
  const arrows = (i, n) => h("span", { class: "arrows" },
    h("button", { class: "chipbtn", type: "button", "aria-label": `Move ${lab(ids[i])} earlier`, disabled: i === 0, onclick: () => move(i, -1) }, "↑"),
    h("button", { class: "chipbtn", type: "button", "aria-label": `Move ${lab(ids[i])} later`, disabled: i === n - 1, onclick: () => move(i, 1) }, "↓"));
  const head = h("div", { class: "row", style: "justify-content:space-between;align-items:flex-start" },
    h("div", {}, h("h3", { text: `Genres: ${ids.length} picked` }), h("p", { class: "small muted", style: "margin:2px 0 0", text: E.BLEND_MODES.find((m) => m.id === mode).hint })),
    h("div", { class: "seg", role: "group", "aria-label": "How the genres combine" }, E.BLEND_MODES.map((m) => h("button", { type: "button", "aria-pressed": String(m.id === mode), onclick: () => { S.st.mode = m.id; studioChanged(); } }, m.label))));
  if (mode === "fusion") {
    const roles = (S.blend.roles || []).filter((r) => r.id !== "lead");
    return h("div", { class: "card blend" }, head,
      h("ol", { class: "legs" }, ids.map((id, i) => h("li", { class: "leg" },
        h("b", { text: lab(id) }),
        i === 0 ? h("span", { class: "small muted", text: "Leads the blend" })
          : h("select", { "aria-label": `What ${lab(id)} brings`, onchange: (e) => { S.st.roles = { ...S.st.roles, [id]: e.target.value }; studioChanged(); } },
            h("option", { value: "" }, "Brings: auto"), roles.map((r) => h("option", { value: r.id, selected: S.st.roles?.[id] === r.id }, `Brings: ${r.label}`))),
        arrows(i, ids.length)))),
      h("p", { class: "small muted", text: "The first genre leads. Two or three genres blend best." }));
  }
  const legs = E.planJourney(S.st, S.cat, S.blend);
  const moods = S.cat.byCat.get("mood") || [];
  const rel = { same: "same tempo", double: "double-time", half: "half-time", ramp: "tempo ramp", reset: "new tempo" };
  const lenSec = (E.LENGTHS.find((l) => l.id === S.st.length) || E.LENGTHS[3]).seconds;
  const rows = [];
  legs.forEach((L, i) => {
    rows.push(h("li", { class: "leg" },
      h("span", { class: "num", text: String(i + 1) }),
      h("div", { class: "legmain" },
        h("div", { class: "row" }, h("b", { text: L.label }), h("span", { class: "small muted", text: `${E.mmss(L.start)}–${E.mmss(L.end)} · ${L.bpm} BPM${i ? ` · ${rel[L.rel]}` : ""}` }), arrows(i, legs.length)),
        h("div", { class: "legctl" },
          h("input", { type: "number", min: 40, max: 220, value: S.st.journey[i]?.bpm || "", placeholder: `${L.bpm} BPM`, "aria-label": `${L.label} BPM`, onchange: (e) => { const n = parseInt(e.target.value, 10); setLeg(i, { bpm: n >= 40 && n <= 220 ? n : null }); } }),
          h("select", { "aria-label": `${L.label} mood`, onchange: (e) => setLeg(i, { mood: e.target.value }) }, h("option", { value: "" }, "Mood (optional)"), moods.map((m) => h("option", { value: m.id, selected: S.st.journey[i]?.mood === m.id }, `Mood: ${m.label}`))),
          h("input", { type: "text", value: S.st.journey[i]?.note || "", placeholder: "Note for this section (optional)", "aria-label": `${L.label} note`, oninput: (e) => setLeg(i, { note: e.target.value }, false) })))));
    if (L.transition) rows.push(h("li", { class: "trans" },
      h("span", { text: "↓ flows into the next with" }),
      h("select", { "aria-label": `Transition after ${L.label}`, onchange: (e) => setLeg(i, { trans: e.target.value }) },
        h("option", { value: "" }, `Auto: ${L.transition.label}`),
        (S.blend.transitions || []).map((t) => h("option", { value: t.id, selected: S.st.journey[i]?.trans === t.id }, t.label)))));
  });
  const tooMany = legs.length > Math.max(2, Math.floor(lenSec / 40));
  return h("div", { class: "card blend" }, head,
    h("ol", { class: "legs" }, rows),
    h("div", { class: "field", style: "margin-top:10px" }, h("span", { text: "Keep the same in every section (glue)" }),
      h("div", { class: "tweakbar" }, (S.blend.glue || []).map((g) => h("button", { class: "chipbtn", type: "button", title: g.desc, "aria-pressed": String((S.st.glue || []).includes(g.id)), onclick: () => { const set = new Set(S.st.glue || []); set.has(g.id) ? set.delete(g.id) : set.add(g.id); S.st.glue = [...set]; studioChanged(); } }, g.label)))),
    h("p", { class: "small " + (tooMany ? "" : "muted"), text: tooMany ? `That's a lot of genres for ${E.LENGTHS.find((l) => l.id === S.st.length)?.label.toLowerCase()}. Make the song longer or drop one, so each gets about 40 seconds.` : "Tempos line up automatically (same, half or double time where possible). Timing in Flow is approximate." }));
}

function Pads() {
  const counts = {};
  for (const id of S.st.chips) { const c = S.cat.byId.get(id); if (c) counts[c.cat] = (counts[c.cat] || 0) + 1; }
  const cats = E.CATEGORIES.filter((c) => (S.cat.byCat.get(c.id) || []).length);
  if (!cats.length) return h("div", { class: "empty" }, "The sound buttons haven't loaded. Check your connection and reload.");
  if (!cats.some((c) => c.id === S.catId)) S.catId = cats[0].id;
  const filter = h("input", { type: "search", placeholder: "Find a button (e.g. 505, Rhodes, dreamy)", value: S.padFilter, "aria-label": "Find a sound button", oninput: (e) => { S.padFilter = e.target.value; put($("#padgrid"), padGrid()); } });
  return h("section", { "aria-label": "Sound buttons", style: "margin-top:6px" },
    h("div", { class: "cats", role: "group", "aria-label": "Sound categories" }, cats.map((c) => h("button", { class: "cat", "aria-pressed": String(c.id === S.catId), onclick: () => { S.catId = c.id; S.padFilter = ""; render(); } },
      h("span", { class: "dot", style: `background:var(--${c.tone})` }), c.label, counts[c.id] ? h("span", { class: "n", text: `· ${counts[c.id]}` }) : null))),
    filter,
    h("div", { id: "padgrid" }, padGrid()),
    h("div", { class: "info", id: "info" }));
}

function padGrid() {
  const q = S.padFilter.trim().toLowerCase();
  const list = q ? S.cat.chips.filter((c) => (c.label + " " + c.group + " " + c.desc).toLowerCase().includes(q)) : (S.cat.byCat.get(S.catId) || []);
  if (!list.length) return [h("p", { class: "hint", text: "No buttons match." })];
  const groups = new Map();
  for (const c of list) { const g = q ? E.CAT_BY_ID[c.cat]?.label || c.cat : c.group; if (!groups.has(g)) groups.set(g, []); groups.get(g).push(c); }
  const out = [];
  for (const [g, cs] of groups) {
    out.push(h("div", { class: "grp", text: g }));
    out.push(h("div", { class: "pads" }, cs.map((c) => padBtn(c))));
  }
  return out;
}
function padBtn(c) {
  return h("button", { class: `pad ${toneOf(c)}`, "data-chip": c.id, "aria-pressed": String(S.st.chips.includes(c.id)), title: c.desc, onclick: () => toggleChip(c.id) }, c.label);
}

function refreshStudio(opts = {}) {
  if (opts.panel !== false) put($("#blend"), S.st.albumOn ? AlbumPanel() : BlendPanel());
  for (const b of document.querySelectorAll(".pad[data-chip]")) b.setAttribute("aria-pressed", String(S.st.chips.includes(b.dataset.chip)));
  const tray = $("#tray");
  if (tray) tray.replaceChildren(...(S.st.chips.length ? S.st.chips.map((id) => S.cat.byId.get(id)).filter(Boolean).map((c) => h("button", { class: `tag t-${toneOf(c)}`, title: `Remove ${c.label}`, onclick: () => toggleChip(c.id) }, c.label)) : [h("span", { class: "hint", text: "Your picks show here. Tap a pad below to add it; tap again to remove it." })]));
  const info = $("#info");
  if (info) {
    const c = S.infoId && S.cat.byId.get(S.infoId);
    put(info, (c ? [h("div", { class: "card" }, h("b", { text: c.label }), " ", h("span", { class: "muted small", text: `${c.group}${c.bpm ? ` · ${c.bpm[0]}–${c.bpm[1]} BPM` : ""}` }), h("p", { text: c.desc }), h("p", { class: "small muted" }, "Adds: “", c.prompt, "”"),
      (c.pairs || []).filter((id) => S.cat.byId.has(id)).length ? h("div", {}, h("span", { class: "small muted", text: "Goes well with:" }), h("div", { class: "pairs" }, c.pairs.filter((id) => S.cat.byId.has(id)).map((id) => { const p = S.cat.byId.get(id); return h("button", { class: `chipbtn`, "aria-pressed": String(S.st.chips.includes(id)), onclick: () => toggleChip(id) }, p.label); }))) : null)] : []));
  }
  const sn = $("#solnote"); if (sn) sn.textContent = solNote();
  const ro = $("#readout");
  if (ro) put(ro, S.st.albumOn && S.st.agentsOn ? AgentsReadout() : S.st.albumOn ? AlbumReadout() : Readout());
}

function Readout() {
  const o = S.out;
  if (!o.prompt) return [h("div", { class: "screen" }, h("h2", { text: "Your Flow Music prompt" }), h("p", { class: "hint", text: "Type a few words above and press Write it (Claude) or Build (instant). Tap pads to shape the sound: drum machines, synths, moods, keys." }),
    h("p", { class: "hint" }, "Then copy it into a New session at ", h("a", { href: E.FLOW_URL, target: "_blank", rel: "noopener" }, "Flow Music"), "."))];
  const crit = E.critique(o.prompt, o.lyrics, S.st, S.cat);
  const title = h("input", { class: "title", type: "text", value: o.title || "", placeholder: "Song title", "aria-label": "Song title", oninput: (e) => { o.title = e.target.value; saveDraft(); } });
  const ta = h("textarea", { rows: 9, "aria-label": "Flow Music prompt", value: o.prompt, oninput: (e) => { o.prompt = e.target.value; o.source = "manual"; saveDraft(); $("#wc").textContent = `${words(o.prompt)} words`; } });
  const lyr = o.lyrics || E.vocalIntent(S.st) !== "instrumental" && S.st.lyricsMode !== "theme" ? h("textarea", { rows: 7, "aria-label": "Lyrics", placeholder: "Lyrics:\n[Verse 1]\n…", value: o.lyrics, oninput: (e) => { o.lyrics = e.target.value; o.source = o.source === "engine" ? "manual" : o.source; saveDraft(); } }) : null;
  const editingSong = S.edit && S.songs.find((s) => s.id === S.edit.songId);
  return [
    o.stale ? h("div", { class: "notice" }, "Your buttons changed since this was written. ", h("button", { class: "btn sm primary", "data-needs-idle": "", onclick: writeWithClaude }, "Update with Claude"), " ", h("button", { class: "btn sm soft", onclick: () => { S.out.source = "none"; rebuildIfEngine(); saveDraft(); refreshStudio(); } }, "Rebuild instantly")) : null,
    h("div", { class: "screen" }, title, ta,
      h("div", { class: "screenbar" }, h("span", { id: "wc", text: `${words(o.prompt)} words` }), h("span", { text: o.source === "claude" ? "Written by Claude" : o.source === "engine" ? "Built from your buttons" : o.source === "prompter" ? "From the Prompter" : "Edited by you" }))),
    lyr ? h("div", { class: "screen" }, h("h3", { text: "Lyrics" }), lyr,
      h("div", { class: "screenbar" }, h("span", { text: "Lyrics are copied on their own" }), h("button", { class: "btn sm soft", type: "button", onclick: () => copy(cleanCopy(lyr.value), "Lyrics copied") }, "Copy lyrics"))) : null,
    h("div", { class: "row" },
      h("button", { class: "btn primary", type: "button", onclick: () => copy(cleanCopy(ta.value), "Prompt copied") }, "Copy prompt"),
      h("a", { class: "btn soft", href: E.FLOW_URL, target: "_blank", rel: "noopener" }, "Open Flow Music"),
      h("button", { class: "btn soft", onclick: () => saveOutput(false) }, editingSong ? `Save as v${(editingSong.latestN || 0) + 1}` : "Save as new song"),
      editingSong ? h("button", { class: "btn ghost", onclick: () => saveOutput(true) }, "Save as a new folder") : null),
    ScoreCard(crit, o.prompt),
    DeepDive(E.songInsight(o.prompt, S.st, S.cat), "studio", { studio: true }),
    o.why ? h("div", { class: "card" }, h("h3", { text: "Why Claude wrote it this way" }), h("p", { text: o.why })) : null,
    o.variations?.length ? h("div", { class: "card" }, h("h3", { text: "Try these variations" }), h("div", { class: "vars" }, o.variations.map((v) => h("div", { class: "var" }, h("b", { text: v.label }), h("p", { text: v.prompt }), h("div", { class: "row" }, h("button", { class: "btn sm soft", onclick: () => copy(v.prompt) }, "Copy"), h("button", { class: "btn sm soft", onclick: () => { o.prompt = v.prompt; o.source = "claude"; saveDraft(); refreshStudio(); } }, "Use this")))))) : null,
    o.critic ? h("div", { class: "card" }, h("h3", { text: `Claude's review: ${o.critic.score}/100` }), h("ul", {}, o.critic.issues.map((t) => h("li", { text: t }))), o.critic.improved ? h("div", {}, h("p", { class: "prompttext", text: o.critic.improved }), h("button", { class: "btn sm soft", onclick: () => { o.prompt = o.critic.improved; o.source = "claude"; o.critic = null; saveDraft(); refreshStudio(); } }, "Use the improved prompt")) : null) : null,
  ];
}

function ScoreCard(crit, prompt = "") {
  const missing = crit.checks.filter((c) => !c.ok);
  const mus = E.musicianship(prompt);
  return h("div", { class: "card" },
    h("div", { class: "score" }, h("div", { class: "grade", "aria-label": `Grade ${crit.grade}`, text: crit.grade }),
      h("div", {}, h("b", { text: `Prompt check: ${crit.score}/100` }), h("div", { class: "meter", "aria-hidden": "true" }, h("i", { style: `width:${crit.score}%` })), h("span", { class: "small muted", text: missing.length ? `${missing.length} thing${missing.length > 1 ? "s" : ""} to improve` : "Meets Google's prompting guidance" }))),
    h("details", { open: missing.length > 0 && missing.length <= 3 }, h("summary", { class: "small" }, "Checklist"),
      h("ul", { class: "checks" }, crit.checks.filter((c) => c.weight || !c.ok).map((c) => h("li", {}, h("span", { class: c.ok ? "y" : "n", text: c.ok ? "✓" : "!" }), h("span", {}, c.label, c.detail ? h("span", { class: "muted", text: ` (${c.detail})` }) : null, c.ok ? null : h("div", { class: "muted", text: c.fix })))))),
    prompt ? h("div", { class: "mus", "aria-label": "Musicianship" }, h("span", { class: "small muted", text: `Musicianship ${mus.filter((m) => m.ok).length}/${mus.length}:` }), mus.map((m) => h("span", { class: `pill${m.ok ? " ok" : ""}`, title: m.ok ? "In the prompt" : "Not in the prompt yet (Producer: Maestro adds it)", text: `${m.ok ? "✓" : "○"} ${m.label}` }))) : null,
    h("div", { class: "row", style: "margin-top:8px" }, h("button", { class: "btn sm soft", "data-needs-idle": "", onclick: () => runClaudeCritic(false) }, "Ask Claude to review")));
}

// ---------- Deep dive: the music inside a prompt ----------
const harmony = new HarmonyPlayer();
harmony.onChange(({ owner, kind, chord }) => {
  for (const b of document.querySelectorAll("[data-harm]")) {
    const on = b.dataset.harm === owner && b.dataset.kind === kind;
    b.setAttribute("aria-pressed", String(on));
    b.textContent = on ? "■ Stop" : b.dataset.label;
  }
  for (const t of document.querySelectorAll(".deep .ctile")) t.classList.toggle("on", t.closest(".deep")?.dataset.owner === owner && +t.dataset.i === chord);
});
const mmss = (s) => `${Math.floor(s / 60)}:${String(Math.round(s % 60)).padStart(2, "0")}`;
const ROLE_NAME = { low: "Low end", chords: "Chords", lead: "Lead", counter: "Counter-melody", drone: "Drone", air: "Air and shimmer", rhythm: "Rhythm", texture: "Texture", fx: "Transitions" };

/**
 * Everything musical about one prompt: key and scale, the chords with their numerals and jobs, why the
 * progression works, the colour move, who plays what in which register, groove and form, mix, and the
 * solfeggio tuning, with Hear it (the chords tuned to the song's A4, and the exact sine tone).
 */
function DeepDive(I, owner, { studio = false } = {}) {
  const bp = I.bp, sol = I.sol, planned = I.solPlanned;
  const hz = sol?.hz || planned?.hz || null;
  const info = hz ? T.solfeggio(hz) : null;
  const tone = !!hz && (sol ? sol.tone : !!planned?.drone);
  const plan = { chords: I.chords, aRef: I.aRef, bpm: bp.tempo, toneHz: tone ? hz : null };
  const sig = JSON.stringify([I.chords.map((c) => c.name), I.aRef, plan.toneHz]);
  if (harmony.owner === owner && harmony.sig !== sig) harmony.stop();
  const hear = (kind, label, p) => {
    const on = harmony.owner === owner && harmony.kind === kind;
    return h("button", { class: `btn sm ${kind === "chords" ? "primary" : "soft"}`, type: "button", "data-harm": owner, "data-kind": kind, "data-label": label, "aria-pressed": String(on),
      onclick: () => { if (harmony.owner === owner && harmony.kind === kind) { harmony.stop(); return; } try { harmony.play(owner, kind, p); harmony.sig = sig; } catch (e) { toast(e.message); } } }, on ? "■ Stop" : label);
  };
  const key = T.keyOf(I.key) || T.keyOf(bp.key);
  const scaleId = key.name === bp.key ? bp.scale.id : key.minor ? "minor" : "major";
  const colorUsed = bp.color && I.colorInPrompt;
  const sections = bp.sections || [];
  const sameKey = key.name === bp.key;

  const solCard = hz ? h("div", { class: "solcard" },
    h("div", { class: "solhz" }, h("b", { text: `${hz} Hz` }), h("span", { text: `${info?.name || ""}${info?.syllable ? ` · ${info.syllable}` : ""}` })),
    h("p", { class: "small", style: "margin:4px 0" }, info ? `Traditional intention: ${info.intent}. ` : "", "It's a creative tuning choice, not a medical claim."),
    sol ? h("p", { class: "small", style: "margin:4px 0" }, `A4 = ${T.fmtHz(sol.aRef)} Hz (${sol.cents >= 0 ? "+" : ""}${sol.cents.toFixed(1)} cents from standard), so ${sol.note}${sol.degree ? `, the ${sol.degree},` : ""} rings at exactly ${hz} Hz. ${sol.tone ? `A soft ${hz} Hz sine tone sits under the song.` : "No sine tone (turn on Solfeggio tone to add it)."}`)
      : h("p", { class: "small", style: "margin:4px 0", text: `This prompt doesn't have its tuning sentence${planned ? ` (planned: A4 = ${T.fmtHz(planned.aRef)} Hz so ${planned.note} rings at ${hz} Hz)` : ""}.` }),
    studio && !sol && planned ? h("button", { class: "btn sm soft", type: "button", onclick: () => { S.out.prompt = E.withTuning(S.out.prompt, E.tuningFor(S.st, S.cat, I.keyFromPrompt ? I.key : null)); saveDraft(); refreshStudio(); } }, "Add the tuning sentence") : null,
    studio && planned && !planned.degree && sameKey ? h("p", { class: "small warnline" }, `${hz} Hz isn't a note of the home chord in ${bp.key}, so it can sound out of place. `,
      h("button", { class: "btn sm soft", type: "button", onclick: () => { S.st.key = E.nearestKeyFor(bp.key, hz); studioChanged(); toast(`Key moved to ${S.st.key}`); } }, `Move to ${E.nearestKeyFor(bp.key, hz)}`)) : null,
    h("p", { class: "small muted", style: "margin:6px 0 0" }, "Flow Music follows tuning words loosely, so a song can land a little off. For exact tuning, run the MP3 Flow gives you through the ", h("a", { href: "#tuner" }, "Solfeggio tuner"), ": it measures the song's tuning and retunes it so the note rings at exactly ", `${hz} Hz.`))
    : h("p", { class: "small muted", text: "Solfeggio is off for this song: standard tuning, A4 = 440 Hz." });

  return h("div", { class: "card deep", "data-owner": owner },
    h("div", { class: "deephead" }, h("h3", { text: "Deep dive" }), h("span", { class: "small muted", text: [I.key, `${bp.familyLabel} family`, hz ? `${hz} Hz ${info?.name || ""}` : "A4 = 440 Hz"].join(" · ") })),
    h("div", { class: "row", style: "margin:8px 0" },
      hear("chords", "▶ Hear the chords", plan),
      hz ? hear("tone", `◉ ${hz} Hz tone`, { toneHz: hz }) : null,
      studio ? h("button", { class: "btn sm ghost", type: "button", title: `Progression ${((S.st.progPick || 0) % (bp.options || 1)) + 1} of ${bp.options || 1} for this style`, onclick: anotherProgression }, "↻ Another progression") : null),
    h("div", { class: "ctiles", role: "list", "aria-label": "Chords" }, I.chords.map((c, i) => h("div", { class: "ctile", role: "listitem", "data-i": i },
      h("b", { text: c.name }), h("span", { class: "rn", text: c.roman || "" }), h("span", { class: "fn", text: c.fn || "" })))),
    I.planMatch ? h("p", { class: "small", style: "margin:8px 0 4px" }, h("b", { text: `${bp.progression.name}. ` }), bp.progression.why)
      : I.chordsFromPrompt ? h("p", { class: "small", style: "margin:8px 0 4px" }, h("b", { text: "Chords as written in the prompt. " }), `Numerals are counted from ${key.name}.`)
      : h("p", { class: "small", style: "margin:8px 0 4px" }, h("b", { text: `Suggested: ${bp.progression.name}. ` }), `${bp.progression.why} This prompt doesn't name its chords yet. `,
        studio ? h("button", { class: "btn sm soft", type: "button", onclick: () => { S.out.prompt = E.withHarmony(S.out.prompt, T.harmonySentence(bp)); if (S.out.source === "engine") S.out.source = "manual"; saveDraft(); refreshStudio(); } }, "Add these chords") : null),
    colorUsed ? h("p", { class: "small", style: "margin:4px 0" }, h("b", { text: `Colour move: ${bp.color.label}. ` }), bp.color.why) : null,
    h("details", {}, h("summary", { class: "small" }, "Key and scale"),
      h("p", { class: "small" }, h("b", { text: `${key.name}, ${T.SCALES[scaleId].label}: ` }), T.scaleNotes(key.root, scaleId).join(" · ")),
      h("p", { class: "small muted", text: `Every chord above is built by stacking notes from this scale in thirds${bp.progression.level === "triad" ? " (three-note chords)" : bp.progression.level === "power" ? " (root and fifth power chords)" : " (sevenths, ninths and added colours for a richer sound)"}. ${key.minor ? "Minor keys lean darker and more inward." : "Major keys lean brighter and more open."}` })),
    h("details", {}, h("summary", { class: "small" }, "Who plays what"),
      bp.parts.length ? h("ul", { class: "parts" }, bp.parts.map((p) => h("li", {}, h("b", { text: p.label }), h("span", { class: "small muted", text: ` · ${ROLE_NAME[p.role] || p.role} · ${p.register}` }), h("div", { class: "small", text: `${p.does.charAt(0).toUpperCase()}${p.does.slice(1)}.` }))))
        : h("p", { class: "small muted", text: "Tap instrument pads (drums, bass, keys, synths, orchestra, world) and each one gets its own job and register here, so no two parts fight for the same space." }),
      bp.vocals === "vocals" ? h("p", { class: "small", text: "The voice carries the lead, so lead instruments step back and answer it with counter-melodies." }) : null),
    h("details", {}, h("summary", { class: "small" }, "Groove and form"),
      h("p", { class: "small" }, h("b", { text: "Groove: " }), `${bp.groove}${bp.swing ? `, swung at about ${bp.swing}%` : ""}.`),
      h("p", { class: "small" }, h("b", { text: "Bass: " }), `${bp.bassLine}.`),
      bp.tempo ? h("p", { class: "small" }, h("b", { text: "Tempo: " }), `${bp.tempo} BPM${bp.tempoAuto ? ` (the typical tempo for this style; set BPM to change it)` : ""}.`) : null,
      sections.length ? h("ol", { class: "form" }, sections.map((x) => h("li", { style: `--e:${x.energy}` }, h("span", { text: x.name }), h("span", { class: "muted", text: `${x.bars} bars${x.start != null ? ` · ${mmss(x.start)}` : ""}` })))) : null,
      h("p", { class: "small" }, h("b", { text: "Arc: " }), `${bp.arc}.`)),
    h("details", {}, h("summary", { class: "small" }, "Mix"),
      h("p", { class: "small" }, h("b", { text: "Mix: " }), `${bp.mix}.`),
      h("p", { class: "small" }, h("b", { text: "Voicing: " }), `chords ${bp.voicing}.`)),
    h("details", { open: studio }, h("summary", { class: "small" }, "Solfeggio tuning"), solCard));
}

/** Rotate to the style's next progression. A Claude-written or edited prompt keeps its words: only the chords sentence changes. */
function anotherProgression() {
  S.st.progPick = (S.st.progPick || 0) + 1;
  if (S.out.source === "engine" || S.out.source === "none" || !S.out.prompt) { studioChanged(); return; }
  const I = E.songInsight(S.out.prompt, S.st, S.cat);
  const bp = E.songBlueprint({ ...S.st, key: I.key }, S.cat);
  S.out.prompt = E.withHarmony(S.out.prompt, T.harmonySentence(bp));
  saveDraft(); refreshStudio();
}

// ---------- dictation ----------
function speechApi() { return !IN_ARTIFACT && (globalThis.SpeechRecognition || globalThis.webkitSpeechRecognition) || null; }
let dictOn = false, rec = null, dictBase = "";
/** Dictation writes into the Studio bar or the Prompter's intake, whichever is on screen. */
const dictEl = () => $("#ask") || $("#intake");
const dictSet = (a, text) => { if (!a) return; a.value = text; if (a.id === "intake") a.dispatchEvent(new Event("input", { bubbles: true })); else showFound(text); };
const micButton = () => ((S.ai.dict || speechApi()) ? h("button", { class: "mic", id: "mic", type: "button", "aria-label": "Speak your words", title: "Speak your words", onclick: toggleDictation }, "🎙") : null);
function wireDictation() {
  const d = S.ai.dict; if (!d) return;
  d.onPartial(({ text }) => { const a = dictEl(); if (a) a.value = (dictBase + " " + text).trim(); });
  d.onFinal(({ text }) => { dictBase = (dictBase + " " + text).trim(); dictSet(dictEl(), dictBase); });
  d.onState(({ state }) => { dictOn = state === "listening"; $("#mic")?.classList.toggle("on", dictOn); });
}
function toggleDictation() {
  const a = dictEl();
  if (S.ai.dict) {
    if (dictOn) { S.ai.dict.stop().catch(() => {}); return; }
    dictBase = a?.value || "";
    S.ai.dict.start().catch((e) => { if (e?.code === "not_granted") toast("Microphone not allowed. You can still type."); });
    return;
  }
  const SR = speechApi(); if (!SR) return;
  if (rec) { rec.stop(); return; }
  rec = new SR(); rec.interimResults = true; rec.lang = "en-US"; dictBase = a?.value || "";
  rec.onresult = (e) => { let t = ""; for (const r of e.results) t += r[0].transcript; dictSet(a, (dictBase + " " + t).trim()); };
  rec.onend = () => { rec = null; $("#mic")?.classList.remove("on"); };
  rec.onerror = () => toast("Couldn't hear that. You can type instead.");
  $("#mic")?.classList.add("on"); rec.start();
}

// ======================================================================
// SONGS (folders + versions)
// ======================================================================
function sortedSongs() { return [...S.songs].sort((a, b) => String(b.updatedAt || "").localeCompare(String(a.updatedAt || ""))); }

function openSong(id) {
  if (S.openId === id && S.vUnsub) return;
  S.vUnsub?.(); S.vUnsub = null; S.versions = []; S.selN = null; S.cmpN = null; S.tweakOps = []; S.tweakText = ""; S.rate = null;
  S.openId = id; S.nextSongId = id;
  if (S.store && id) S.vUnsub = S.store.watchVersions(id, (vs) => { S.versions = vs; if (!S.selN || !vs.some((v) => v.n === S.selN)) S.selN = vs.length ? vs[vs.length - 1].n : null; softRender(); });
}

function Songs() {
  if (S.openId) openSong(S.openId);
  const song = S.songs.find((s) => s.id === S.openId);
  return h("div", { class: "songs" + (song ? " open" : "") },
    h("section", { class: "list", "aria-label": "Song folders" },
      h("div", { class: "row", style: "justify-content:space-between" }, h("h1", { text: "Songs" }), h("button", { class: "btn sm primary", onclick: newSong }, "New song")),
      h("input", { type: "search", placeholder: "Search songs", value: S.songQ || "", "aria-label": "Search songs", oninput: (e) => { S.songQ = e.target.value; const l = $("#folders"); if (l) put(l, folderList()); } }),
      S.songsNote ? h("p", { class: "notice", text: S.songsNote }) : null,
      h("div", { id: "folders", class: "list" }, folderList()),
      h("p", { class: "small muted", text: S.store ? S.store.label : "Opening your storage…" })),
    song ? SongDetail(song) : h("section", { class: "detail" }, S.openId && S.songsLoaded ? h("p", { class: "hint", text: "Opening the folder…" }) : S.songs.length ? h("div", { class: "empty" }, "Open a song folder to see its versions, compare them, change it, rate what Flow made, and get the next prompts.") : null),
    song ? h("section", { class: "nextcol", "aria-label": "Next prompts" }, NextColumn(song)) : null);

  function folderList() {
    const items = sortedSongs().filter((s) => !(S.songQ || "") || (s.title + " " + (s.albumTitle || "") + " " + (s.tags || []).join(" ") + " " + (s.preview || "")).toLowerCase().includes((S.songQ || "").toLowerCase()));
    if (!S.songsLoaded) return [h("p", { class: "hint", text: "Loading your songs…" })];
    if (!items.length) return [h("div", { class: "empty" }, S.songs.length ? "No songs match." : "No songs yet. Write a prompt in the Studio and press Save: each song gets its own folder.")];
    return items.map((s) => h("button", { class: "folder", "aria-current": String(s.id === S.openId), onclick: () => { openSong(s.id); render(); } },
      h("span", { class: "tab", "aria-hidden": "true" }),
      h("span", {}, h("b", { text: s.title }), s.albumTitle ? h("small", { style: "display:block", text: `Album: ${s.albumTitle} · ${s.trackNo}/${s.albumCount}` }) : null, h("small", { text: `v${s.latestN || 1} · ${fmtDate(s.updatedAt)}${s.grade ? ` · ${s.grade}` : ""}${s.rating ? ` · ${"★".repeat(s.rating)}` : ""}` }), s.tags?.length ? h("small", { style: "display:block", text: s.tags.join(" · ") }) : null)));
  }
}

function SongDetail(song) {
  const vs = S.versions;
  const v = vs.find((x) => x.n === S.selN) || vs[vs.length - 1];
  const head = h("div", { class: "row", style: "justify-content:space-between" },
    h("button", { class: "btn sm ghost", onclick: () => { S.vUnsub?.(); S.vUnsub = null; S.openId = null; render(); } }, "← All songs"),
    h("span", { class: "small muted", text: `Created ${fmtDate(song.createdAt)}` }));
  const title = h("input", { class: "title", type: "text", value: song.title, "aria-label": "Song title", style: "font:800 26px/1.1 var(--disp);border:0;background:transparent;padding:0", onchange: async (e) => { const t = e.target.value.trim(); if (t && t !== song.title) { await S.store.putSong({ ...fresh(song), title: t, updatedAt: new Date().toISOString() }); toast("Renamed"); } } });
  const parent = song.parentId && S.songs.find((s) => s.id === song.parentId);
  if (!v) return h("section", { class: "detail" }, head, title, h("p", { class: "hint", text: "Loading versions…" }));
  const cmp = S.cmpN && vs.find((x) => x.n === S.cmpN);
  const lab = (ids) => ids.map((id) => S.cat.byId.get(id)?.label || id);
  return h("section", { class: "detail", "aria-label": "Song folder" },
    head, title,
    parent ? h("p", { class: "small muted" }, "Next song after ", h("button", { class: "btn sm ghost", onclick: () => { openSong(parent.id); render(); } }, parent.title)) : null,
    h("h3", { style: "margin:12px 0 6px", text: "Versions" }),
    h("div", { class: "vline", role: "group", "aria-label": "Versions" }, vs.map((x) => h("button", { class: "vbtn" + (x.n === S.cmpN ? " cmp" : ""), "aria-pressed": String(x.n === v.n), title: x.changeNote || "", onclick: () => { S.selN = x.n; if (S.cmpN === x.n) S.cmpN = null; S.rate = null; render(); } }, `v${x.n}`))),
    h("p", { class: "small", style: "margin-top:0" }, h("b", { text: `v${v.n}` }), ` · ${fmtDate(v.createdAt)} · ${v.changeNote || ""}`, v.grade ? ` · check ${v.grade}` : "", v.source === "claude" ? " · by Claude" : ""),
    cmp ? CompareView(cmp, v, lab) : h("div", { class: "prompttext", text: v.prompt }),
    !cmp && v.lyrics ? h("details", { style: "margin-top:8px" }, h("summary", {}, "Lyrics"), h("div", { class: "prompttext", text: v.lyrics })) : null,
    h("div", { class: "row", style: "margin:10px 0" },
      h("button", { class: "btn sm primary", type: "button", onclick: () => copy(cleanCopy(v.prompt), "Prompt copied") }, "Copy prompt"),
      v.lyrics ? h("button", { class: "btn sm soft", type: "button", onclick: () => copy(cleanCopy(v.lyrics), "Lyrics copied") }, "Copy lyrics") : null,
      h("a", { class: "btn sm soft", href: E.FLOW_URL, target: "_blank", rel: "noopener" }, "Open Flow Music"),
      h("button", { class: "btn sm soft", onclick: () => loadVersionIntoStudio(song, v) }, "Tweak in Studio"),
      h("button", { class: "btn sm soft", title: "Genre flips, covers that keep your vocal, section edits, stem swaps, translations", onclick: () => atlas.openRemix({ songId: song.id }) }, "Remix with Lyria 4"),
      h("a", { class: "btn sm soft", href: "#stems", title: "Play the stems you downloaded from Flow, in sync" }, "Play stems"),
      h("a", { class: "btn sm soft", href: "#tuner", title: "Retune the MP3 Flow made so its solfeggio note rings exactly" }, "Solfeggio tuner"),
      vs.length > 1 ? h("select", { "aria-label": "Compare with", class: "btn sm soft", style: "min-height:36px;width:auto", onchange: (e) => { S.cmpN = +e.target.value || null; render(); } }, h("option", { value: "" }, cmp ? "Stop comparing" : "Compare with…"), vs.filter((x) => x.n !== v.n).map((x) => h("option", { value: x.n, selected: x.n === S.cmpN }, `v${x.n}`))) : null),
    (v.chips || []).length ? h("p", { class: "small muted", text: "Buttons: " + lab(v.chips).join(" · ") }) : null,
    cmp ? null : LazyDeepDive(() => E.songInsight(v.prompt, { ...E.blankState(), ...(v.state || {}), chips: [...(v.chips || [])] }, S.cat), `song-${song.id}-v${v.n}`),
    ChangeIt(song, v),
    RateIt(song, v),
    h("details", { style: "margin-top:14px" }, h("summary", {}, "Folder tools"),
      h("div", { class: "row", style: "margin-top:8px" },
        h("button", { class: "btn sm soft", onclick: async () => { const r = await E.verifyChain(vs); dialog({ title: r.ok ? "History intact" : "History changed", body: h("p", { text: r.ok ? `All ${vs.length} versions link up: each one's fingerprint matches the one before it, so nothing was edited after saving.` : `The chain breaks at v${r.brokenAt}: that version was changed after it was saved.` }) }); } }, "Check history"),
        h("button", { class: "btn sm soft", onclick: () => branchSong(song, v) }, `Copy v${v.n} to a new folder`),
        h("button", { class: "btn sm soft", onclick: () => copy(JSON.stringify({ ...song, versions: vs }, null, 2), "Song copied as JSON") }, "Copy as JSON"),
        h("button", { class: "btn sm soft", title: "Resonara Studio's Song Brief format", onclick: () => saveFile(`${fileSafe(song.title)}.brief.json`, JSON.stringify(briefFor(song.title, v, { parentId: song.parentId, songId: song.id }), null, 2)) }, `Export v${v.n} for Resonara (brief.json)`),
        h("button", { class: "btn sm danger", onclick: async () => { if (await confirmBox("Delete this song?", `“${song.title}” and all ${vs.length} versions will be deleted. This can't be undone.`, "Delete", true)) { await S.store.deleteSong(song.id); S.vUnsub?.(); S.vUnsub = null; S.openId = null; if (S.edit?.songId === song.id) S.edit = null; toast("Deleted"); render(); } } }, "Delete song"))));
}

function CompareView(a, b, lab) {
  const d = E.diffWords(a.prompt, b.prompt);
  const cd = E.chipDiff(a.chips, b.chips);
  return h("div", {},
    h("p", { class: "small", text: `Changes from v${a.n} to v${b.n}: green was added, red was removed.` }),
    h("div", { class: "prompttext diff" }, d.map((p) => (p.t === "same" ? p.s : h(p.t === "add" ? "ins" : "del", { class: p.t, text: p.s })))),
    cd.added.length || cd.removed.length ? h("p", { class: "small" }, cd.added.length ? `Buttons added: ${lab(cd.added).join(", ")}. ` : "", cd.removed.length ? `Removed: ${lab(cd.removed).join(", ")}.` : "") : null);
}

function ChangeIt(song, v) {
  const n = (song.latestN || v.n) + 1;
  const ta = h("textarea", { rows: 2, placeholder: "What should change? e.g. harder drums, swap the sax for a muted trumpet, darker chorus", value: S.tweakText, oninput: (e) => { S.tweakText = e.target.value; } });
  return h("div", { class: "card", style: "margin-top:12px" },
    h("h3", { text: `Change it (makes v${n})` }),
    h("p", { class: "small muted", text: `Starts from v${v.n}. Add, subtract or tune; the old versions stay in this folder.` }),
    h("div", { class: "tweakbar", style: "margin:8px 0" }, E.QUICK_TWEAKS.map(([op, label]) => h("button", { class: "chipbtn", "aria-pressed": String(S.tweakOps.includes(op)), onclick: (e) => { S.tweakOps = S.tweakOps.includes(op) ? S.tweakOps.filter((x) => x !== op) : [...S.tweakOps, op]; e.currentTarget.setAttribute("aria-pressed", String(S.tweakOps.includes(op))); } }, label))),
    ta, busyBar(),
    h("div", { class: "row", style: "margin-top:8px" },
      h("button", { class: "btn sm primary", "data-needs-idle": "", disabled: !!S.busy, onclick: () => makeVersion(song, v, true) }, `Make v${n} with Claude`),
      h("button", { class: "btn sm soft", onclick: () => makeVersion(song, v, false) }, `Make v${n} instantly`)));
}

async function makeVersion(song, v, withClaude) {
  const ops = S.tweakOps, text = S.tweakText.trim();
  if (!ops.length && !text) { toast("Pick a quick change or type what should change"); return; }
  let state = { ...E.blankState(), ...(v.state || {}), chips: [...(v.chips || [])] };
  const notes = [];
  for (const op of ops) { const r = E.quickTweak(state, op, S.cat); state = r.state; if (r.note) notes.push(r.note); }
  let prompt, lyrics = v.lyrics || "", changeNote, source;
  try {
    if (withClaude) {
      const r = await callAgent("tweaker", { version: { ...v, state: v.state || state }, request: [text, ...notes].filter(Boolean).join("\n") }, { label: "Claude is making the next version…" });
      prompt = r.prompt; lyrics = r.lyrics || lyrics; changeNote = r.changeNote || [text, ...notes].filter(Boolean).join("; ");
      if (r.bpm) state.bpm = r.bpm; if (r.key) state.key = r.key; if (r.length) state.length = r.length; if (r.vocals) state.vocals = r.vocals;
      state.chips = [...new Set([...state.chips, ...r.chips])];
      source = "claude";
    } else {
      if (text) state.notes = [state.notes, text].filter(Boolean).join(". ");
      const b = E.buildPrompt(state, S.cat, S.blend);
      prompt = b.prompt; if (state.vocals === "instrumental") lyrics = "";
      changeNote = [...notes, text].filter(Boolean).join("; ");
      source = "engine";
    }
  } catch (e) { reportError(e); render(); return; }
  const vs = await S.store.listVersions(song.id);
  const prev = vs[vs.length - 1];
  const crit = E.critique(prompt, lyrics, state, S.cat);
  const now = new Date().toISOString();
  const nv = await E.sealVersion({ n: (prev?.n || 0) + 1, createdAt: now, prompt, lyrics, chips: state.chips, settings: { bpm: state.bpm, key: state.key, length: state.length, vocals: E.vocalIntent(state), language: state.language }, state, source, changeNote: `From v${v.n}: ${changeNote}`, score: crit.score, grade: crit.grade, title: song.title }, prev?.hash);
  await S.store.putVersion(song.id, nv);
  await S.store.putSong({ ...fresh(song), updatedAt: now, latestN: nv.n, latestHash: nv.hash, score: crit.score, grade: crit.grade, preview: prompt.slice(0, 160) });
  S.tweakOps = []; S.tweakText = ""; S.selN = nv.n;
  toast(`Saved v${nv.n}`);
  render();
}

function RateIt(song, v) {
  const r = S.rate && S.rate.n === v.n ? S.rate : (S.rate = { n: v.n, stars: v.rating || 0, notes: v.resultNotes || "", link: v.flowLink || "" });
  const notes = h("textarea", { rows: 2, placeholder: "What did Flow give you? What worked, what didn't?", value: r.notes, oninput: (e) => { r.notes = e.target.value; } });
  const link = h("input", { type: "url", placeholder: "Link to the song in Flow (optional)", value: r.link, oninput: (e) => { r.link = e.target.value; } });
  const stars = h("span", { class: "stars", role: "group", "aria-label": "Rating" }, [1, 2, 3, 4, 5].map((i) => h("button", { "aria-pressed": String(i <= r.stars), "aria-label": `${i} star${i > 1 ? "s" : ""}`, onclick: (e) => { r.stars = i; for (const [k, b] of [...e.currentTarget.parentNode.children].entries()) b.setAttribute("aria-pressed", String(k < i)); } }, "★")));
  return h("div", { class: "card", style: "margin-top:12px" },
    h("h3", { text: `How did v${v.n} come out in Flow?` }), stars, notes, h("div", { style: "height:8px" }), link,
    safeUrl(v.flowLink) ? h("p", { class: "small" }, h("a", { href: safeUrl(v.flowLink), target: "_blank", rel: "noopener" }, "Open the saved Flow link")) : null,
    h("div", { class: "row", style: "margin-top:8px" }, h("button", { class: "btn sm primary", onclick: () => saveRating(song, v, r) }, "Save rating")));
}

async function saveRating(song, v, r) {
  const link = r.link.trim();
  if (link && !safeUrl(link)) { toast("Links must start with https://"); return; }
  await S.store.putVersion(song.id, { ...v, rating: r.stars, resultNotes: r.notes.trim(), flowLink: link });
  await S.store.putSong({ ...fresh(song), rating: r.stars });
  toast("Rating saved");
  const b = backendFor();
  if (S.settings.autoLesson && r.notes.trim().length > 12 && (b === "claude" || b === "api")) {
    try {
      const L = await callAgent("librarian", { version: v, rating: r.stars, notes: r.notes }, { label: "Claude is looking for a lesson…" });
      if (L.lesson) { await addLesson({ text: L.lesson, scope: L.scope, evidence: L.evidence, status: "pending", songId: song.id }); toast("Claude suggested a lesson. Review it in Setup → Lessons."); }
    } catch { /* lessons are optional */ }
  }
  render();
}

async function branchSong(song, v) {
  const now = new Date().toISOString();
  const id = newId("s");
  const nv = await E.sealVersion({ ...v, n: 1, createdAt: now, changeNote: `Copied from “${song.title}” v${v.n}`, rating: 0, resultNotes: "", flowLink: "" }, null);
  await S.store.putVersion(id, nv);
  await S.store.putSong({ id, title: `${song.title} (copy)`, createdAt: now, updatedAt: now, latestN: 1, latestHash: nv.hash, score: v.score, grade: v.grade, tags: song.tags || [], preview: v.prompt.slice(0, 160), next: [], rating: 0, parentId: song.id });
  openSong(id); toast("Copied to a new folder"); render();
}

// ======================================================================
// NEXT (additive prompts column)
// ======================================================================
function NextColumn(song) {
  const items = song.next || [];
  const kinds = [["next-song", "Next songs in the series"], ["compose", "Edit in Compose"], ["extend", "Extend"], ["cover", "Cover"], ["remix", "Remix (Lyria 4)"], ["replace", "Replace a section"], ["stems", "Stems"], ["lyrics", "Lyrics"], ["variation", "Variations"]];
  const children = S.songs.filter((s) => s.parentId === song.id);
  return [
    h("h2", { text: "Next" }),
    h("p", { class: "small muted", text: "Follow-up prompts for this song: Flow edit moves, and the next tracks in the same series." }),
    busyBar(),
    h("div", { class: "row" },
      h("button", { class: "btn sm primary", "data-needs-idle": "", disabled: !!S.busy, onclick: () => addNextClaude(song) }, "Ask Claude for next steps"),
      h("button", { class: "btn sm soft", onclick: () => addNextOffline(song) }, "Use templates"),
      h("button", { class: "btn sm soft", onclick: () => atlas.openRemix({ songId: song.id }) }, "Remix with Lyria 4")),
    children.length ? h("div", { class: "card" }, h("b", { text: "Already made from this song" }), h("div", { class: "row", style: "margin-top:6px" }, children.map((c) => h("button", { class: "btn sm soft", onclick: () => { openSong(c.id); location.hash = "#songs"; render(); } }, c.title)))) : null,
    items.length ? null : h("div", { class: "empty" }, "Nothing here yet. Ask Claude, or use the templates."),
    ...kinds.filter(([k]) => items.some((i) => i.kind === k)).flatMap(([k, label]) => [
      h("h3", { style: "margin-top:8px", text: label }),
      ...items.filter((i) => i.kind === k).map((it) => h("div", { class: "nitem" + (it.used ? " used" : "") },
        h("div", {}, h("span", { class: `kind k-${it.kind}`, text: it.kind.replace("-", " ") }), h("b", { text: it.label })),
        h("p", { text: it.prompt }), it.why ? h("p", { class: "small muted", text: it.why }) : null,
        h("div", { class: "row" },
          h("button", { class: "btn sm soft", onclick: () => copy(it.prompt) }, "Copy"),
          it.kind === "stems" ? h("a", { class: "btn sm soft", href: "#stems" }, "Open stem player") : null,
          it.kind === "next-song" ? h("button", { class: "btn sm primary", onclick: () => startNextSong(song, it) }, "Start this song") : h("button", { class: "btn sm soft", onclick: () => updateNext(song, items.map((x) => (x.id === it.id ? { ...x, used: !x.used } : x))) }, it.used ? "Mark unused" : "Mark used"),
          h("button", { class: "btn sm ghost", "aria-label": "Remove", onclick: () => updateNext(song, items.filter((x) => x.id !== it.id)) }, "Remove"))))]),
  ];
}

const fresh = (song) => S.songs.find((s) => s.id === song.id) || song;
async function updateNext(song, items) { await S.store.putSong({ ...fresh(song), next: items.slice(0, 60) }); }

async function addNextClaude(song) {
  const vs = await S.store.listVersions(song.id);
  const v = vs[vs.length - 1]; if (!v) return;
  const history = vs.filter((x) => x.resultNotes).map((x) => `v${x.n} (${x.rating || "?"}★): ${x.resultNotes}`).join("\n");
  try {
    const r = await callAgent("nexter", { song, version: v, history }, { label: "Claude is writing next steps…" });
    const items = r.items.map((x) => ({ ...x, id: newId("n"), createdAt: new Date().toISOString(), source: "claude", fromV: v.n }));
    await updateNext(song, [...items, ...(song.next || [])]);
    toast(`Added ${items.length} next steps`);
  } catch (e) { reportError(e); }
  render();
}

async function addNextOffline(song) {
  const vs = await S.store.listVersions(song.id);
  const v = vs[vs.length - 1]; if (!v) return;
  const have = new Set((song.next || []).map((x) => x.prompt));
  const items = E.offlineNextSteps(v, S.cat, S.recipes).filter((x) => !have.has(x.prompt)).map((x) => ({ ...x, id: newId("n"), createdAt: new Date().toISOString(), source: "template", fromV: v.n }));
  await updateNext(song, [...items, ...(song.next || [])]);
  toast(items.length ? `Added ${items.length} template steps` : "Templates already added");
  render();
}

async function startNextSong(song, it) {
  const vs = await S.store.listVersions(song.id);
  const base = vs[vs.length - 1];
  const now = new Date().toISOString();
  const id = newId("s");
  const state = { ...E.blankState(), ...(base?.state || {}), query: it.label, brief: "" };
  const crit = E.critique(it.prompt, "", state, S.cat);
  const v = await E.sealVersion({ n: 1, createdAt: now, prompt: it.prompt, lyrics: "", chips: [...(base?.chips || [])], settings: base?.settings || {}, state, source: it.source === "claude" ? "claude" : "engine", changeNote: `Started from “${song.title}”: ${it.label}`, score: crit.score, grade: crit.grade, title: it.label }, null);
  await S.store.putVersion(id, v);
  await S.store.putSong({ id, title: it.label.slice(0, 60), createdAt: now, updatedAt: now, latestN: 1, latestHash: v.hash, score: crit.score, grade: crit.grade, tags: song.tags || [], preview: it.prompt.slice(0, 160), next: [], rating: 0, parentId: song.id });
  await updateNext(song, (song.next || []).map((x) => (x.id === it.id ? { ...x, used: true, songId: id } : x)));
  openSong(id); location.hash = "#songs"; toast("New song folder created, linked to the last one"); render();
}

function Next() {
  const songs = sortedSongs();
  if (!S.songsLoaded) return h("p", { class: "hint", text: "Loading your songs…" });
  if (!songs.length) return h("div", {}, h("h1", { text: "Next" }), h("div", { class: "empty", style: "margin-top:12px" }, "Save a song first. Then this column fills with follow-up prompts for it."));
  const id = S.nextSongId && songs.some((s) => s.id === S.nextSongId) ? S.nextSongId : (S.openId || songs[0].id);
  S.nextSongId = id;
  const song = songs.find((s) => s.id === id);
  return h("div", { style: "max-width:820px" },
    h("label", { class: "field", style: "margin-bottom:12px" }, h("span", { text: "Song" }), h("select", { onchange: (e) => { S.nextSongId = e.target.value; render(); } }, songs.map((s) => h("option", { value: s.id, selected: s.id === id }, s.title)))),
    h("div", { class: "nextcol" }, NextColumn(song)));
}

// ======================================================================
// LIBRARY
// ======================================================================
function Library() {
  const L = S.lib;
  const tabs = [["snippets", "Snippets"], ["genres", "Genres"], ["beats", "Beats"], ["stems", "Stem player"], ["recipes", "Recipes"], ["journeys", "Genre journeys"], ["transitions", "Transitions"], ["tunings", "Tunings"], ["moves", "Flow moves"], ["mine", "My snippets"]];
  const body = h("div", { id: "libbody" });
  const fill = () => { put(body, libItems()); };
  const out = h("div", {},
    h("h1", { text: "Library" }),
    h("p", { class: "hint", text: "Copy-paste prompts for every instrument, drum machine, tuning, beat and Flow move. Tap Add to drop one into the Studio." }),
    h("div", { class: "cats", role: "group", "aria-label": "Library sections", style: "margin-top:8px" }, tabs.map(([id, t]) => h("button", { class: "cat", "aria-pressed": String(L.tab === id), onclick: () => { if (id === "stems") { location.hash = "#stems"; return; } L.tab = id; L.limit = 60; render(); } }, t))),
    h("div", { class: "libtop" },
      h("input", { type: "search", placeholder: "Search the library", value: L.q, "aria-label": "Search the library", oninput: (e) => { L.q = e.target.value; L.limit = 60; fill(); } }),
      L.tab === "snippets" ? h("select", { "aria-label": "Category", style: "width:auto", onchange: (e) => { L.cat = e.target.value; L.limit = 60; fill(); } }, h("option", { value: "all" }, "All categories"), E.CATEGORIES.filter((c) => (S.cat.byCat.get(c.id) || []).length).map((c) => h("option", { value: c.id, selected: L.cat === c.id }, c.label))) : null),
    body);
  fill();
  return out;
}

function matches(q, ...fields) { if (!q) return true; const t = fields.join(" ").toLowerCase(); return q.toLowerCase().split(/\s+/).every((w) => t.includes(w)); }
function more(total, rerender) { return total > S.lib.limit ? h("div", { class: "row", style: "justify-content:center;margin-top:12px" }, h("button", { class: "btn soft", onclick: () => { S.lib.limit += 90; rerender(); } }, `Show more (${total - S.lib.limit} left)`)) : null; }

function libItems() {
  const L = S.lib, q = L.q.trim();
  const rerender = () => put($("#libbody"), libItems());
  if (L.tab === "genres") return atlas.libItems(q, rerender);
  if (L.tab === "snippets") {
    const list = S.cat.chips.filter((c) => (L.cat === "all" || c.cat === L.cat) && matches(q, c.label, c.group, c.desc, c.prompt, E.CAT_BY_ID[c.cat]?.label));
    if (!list.length) return [h("div", { class: "empty" }, S.cat.chips.length ? "Nothing matches." : "The snippet library hasn't loaded.")];
    return [h("p", { class: "small muted", text: `${list.length} snippets` }), h("div", { class: "cards" }, list.slice(0, L.limit).map((c) => h("article", { class: "lcard" },
      h("h3", {}, h("span", { class: "dot", style: `background:var(--${toneOf(c)})` }), c.label),
      h("span", { class: "small muted", text: `${E.CAT_BY_ID[c.cat]?.label} · ${c.group}${c.bpm ? ` · ${c.bpm[0]}–${c.bpm[1]} BPM` : ""}` }),
      h("p", { class: "small", text: c.desc }), h("div", { class: "snip", text: c.prompt }),
      h("div", { class: "row" }, h("button", { class: "btn sm soft", onclick: () => copy(c.prompt) }, "Copy"), h("button", { class: "btn sm soft", "aria-pressed": String(S.st.chips.includes(c.id)), onclick: () => { if (!S.st.chips.includes(c.id)) { S.st.chips.push(c.id); studioChanged(); toast(`${c.label} added to the Studio`); } else toast("Already in the Studio"); } }, "Add to Studio"))))), more(list.length, rerender)];
  }
  if (L.tab === "beats") {
    const list = (S.beats.patterns || []).filter((p) => matches(q, p.name, p.genre, p.desc, p.prompt));
    if (!list.length) return [h("div", { class: "empty" }, "No beats match.")];
    return [h("p", { class: "small muted", text: "Press Play to hear a groove. Drag the slider to change the tempo; tap a drum's name to mute it." }),
      h("div", { class: "cards" }, list.map((p) => h("article", { class: "lcard", "data-beat": p.id },
      h("h3", { text: p.name }), h("span", { class: "small muted", text: `${p.genre} · ${p.bpm[0]}–${p.bpm[1]} BPM · ${p.timeSig}${p.swing > 52 ? ` · swing ${p.swing}%` : ""}` }),
      BeatControls(p), StepGrid(p), h("p", { class: "small", text: p.desc }), h("div", { class: "snip", text: p.prompt }),
      h("div", { class: "row" }, h("button", { class: "btn sm soft", onclick: () => copy(p.prompt) }, "Copy"), h("button", { class: "btn sm soft", onclick: () => { S.st.bpm = beatBpm.get(p.id) || defaultBpm(p); S.st.notes = [S.st.notes, p.prompt].filter(Boolean).join(". "); studioChanged(); toast(`${p.name} groove added to the Studio at ${S.st.bpm} BPM`); } }, "Use in Studio")))))];
  }
  if (L.tab === "journeys") {
    const list = (S.blend.journeys || []).filter((jr) => matches(q, jr.title, jr.why, jr.legs.map((l) => S.cat.byId.get(l.genre)?.label || "").join(" ")));
    if (!list.length) return [h("div", { class: "empty" }, "No journeys match.")];
    return [h("p", { class: "small muted", text: "Songs that move through several genres. Tempos are chosen so each switch lands (same, half or double time), with a transition at every boundary." }),
      h("div", { class: "cards" }, list.map((jr) => { const st = journeyState(jr); const b = E.buildPrompt(st, S.cat, S.blend); return h("article", { class: "lcard" },
        h("h3", { text: jr.title }),
        h("span", { class: "small muted", text: `${jr.legs.map((l) => `${S.cat.byId.get(l.genre)?.label} ${l.bpm}`).join(" → ")} · ${jr.key}` }),
        h("div", { class: "snip", style: "white-space:pre-wrap", text: b.prompt }), h("p", { class: "small muted", text: jr.why }),
        h("div", { class: "row" }, h("button", { class: "btn sm soft", onclick: () => copy(b.prompt, "Prompt copied") }, "Copy"), h("button", { class: "btn sm soft", onclick: () => loadJourney(jr) }, "Load in Studio"))); }))];
  }
  if (L.tab === "transitions") {
    const tr = (S.blend.transitions || []).filter((t) => matches(q, t.label, t.desc, t.prompt));
    const gl = (S.blend.glue || []).filter((g) => matches(q, g.label, g.desc, g.prompt));
    const ex = (t) => E.fillTemplate(t.prompt, { from: "lo-fi hip-hop", to: "trap", fromBpm: 80, toBpm: 160, key: "F minor" });
    return [h("p", { class: "small muted", text: "How one genre flows into the next, and what to keep the same so it still sounds like one song." }),
      tr.length ? h("h2", { style: "margin:12px 0 8px", text: "Transitions" }) : null,
      h("div", { class: "cards" }, tr.map((t) => h("article", { class: "lcard" }, h("h3", { text: t.label }), h("span", { class: "small muted", text: `about ${t.bars} bar${t.bars > 1 ? "s" : ""} · best for ${({ any: "any tempo", same: "the same tempo", half: "half-time moves", double: "double-time moves", ramp: "small tempo changes", reset: "big tempo jumps" })[t.best] || t.best}` }), h("p", { class: "small", text: t.desc }), h("div", { class: "snip", text: ex(t) }), h("div", { class: "row" }, h("button", { class: "btn sm soft", onclick: () => copy(ex(t)) }, "Copy"))))),
      gl.length ? h("h2", { style: "margin:16px 0 8px", text: "Glue: keep the same in every section" }) : null,
      h("div", { class: "cards" }, gl.map((g) => h("article", { class: "lcard" }, h("h3", { text: g.label }), h("p", { class: "small", text: g.desc }), h("div", { class: "snip", text: E.fillTemplate(g.prompt, { key: "F minor" }) }), h("div", { class: "row" }, h("button", { class: "btn sm soft", onclick: () => copy(E.fillTemplate(g.prompt, { key: "F minor" })) }, "Copy")))))];
  }
  if (L.tab === "recipes") {
    const list = (S.recipes.recipes || []).filter((r) => matches(q, r.title, r.genre, r.prompt, (r.tags || []).join(" "), r.why));
    if (!list.length) return [h("div", { class: "empty" }, "No recipes match.")];
    return [h("div", { class: "cards" }, list.map((r) => h("article", { class: "lcard" },
      h("h3", { text: r.title }), h("span", { class: "small muted", text: `${r.genre} · ${r.bpm} BPM · ${r.key} · ${r.vocals ? "vocals" : "instrumental"}` }),
      h("div", { class: "snip", text: r.prompt }), h("p", { class: "small muted", text: r.why }),
      h("div", { class: "row" }, h("button", { class: "btn sm soft", onclick: () => copy(r.prompt) }, "Copy"), h("button", { class: "btn sm soft", onclick: () => loadRecipe(r) }, "Load in Studio")))))];
  }
  if (L.tab === "tunings") {
    const list = (S.recipes.tunings || []).filter((t) => matches(q, t.label, t.instrument, t.notes, t.desc, t.prompt));
    return [h("div", { class: "cards" }, list.map((t) => h("article", { class: "lcard" },
      h("h3", { text: t.label }), h("span", { class: "small muted", text: `${t.instrument} · ${t.notes}` }), h("p", { class: "small", text: t.desc }), h("div", { class: "snip", text: t.prompt }),
      h("div", { class: "row" }, h("button", { class: "btn sm soft", onclick: () => copy(t.prompt) }, "Copy"), h("button", { class: "btn sm soft", onclick: () => { S.st.notes = [S.st.notes, t.prompt].filter(Boolean).join(". "); studioChanged(); toast("Added to the Studio notes"); } }, "Add to Studio")))))];
  }
  if (L.tab === "moves") {
    const song = S.songs.find((s) => s.id === S.openId);
    const v = song && S.versions[S.versions.length - 1];
    const st = v?.state || S.st;
    const ctx = { section: "chorus", style: "acoustic", instrument: "piano", bars: 4, mood: "hopeful", bpm: st.bpm || "", key: st.key || "", genre: (st.chips || []).map((id) => S.cat.byId.get(id)).find((c) => c?.cat === "genre")?.label || "" };
    const list = (S.recipes.edits || []).filter((e) => matches(q, e.label, e.mode, e.template, e.example, e.when));
    const modes = ["new", "compose", "extend", "cover", "replace", "stems", "lyrics"];
    return [h("p", { class: "small muted", text: song ? `Placeholders filled from “${song.title}”. Edit the {words} that remain.` : "Open a song in Songs to fill these in from it. Edit the {words} in braces." }),
      ...modes.filter((m) => list.some((e) => e.mode === m)).flatMap((m) => [h("h2", { style: "margin:16px 0 8px", text: m[0].toUpperCase() + m.slice(1) }), h("div", { class: "cards" }, list.filter((e) => e.mode === m).map((e) => { const t = E.fillTemplate(e.template, ctx); return h("article", { class: "lcard" }, h("h3", { text: e.label }), h("p", { class: "small muted", text: e.when }), h("div", { class: "snip", text: t }), h("p", { class: "small" }, "Example: ", h("i", { text: e.example })), h("div", { class: "row" }, h("button", { class: "btn sm soft", onclick: () => copy(t) }, "Copy"), h("button", { class: "btn sm soft", onclick: () => copy(e.example) }, "Copy example"))); }))])];
  }
  // mine
  const items = (S.snippets.items || []).filter((s) => matches(q, s.title, s.text, s.group || ""));
  const folderIn = h("input", { type: "file", id: "promptFolder", webkitdirectory: true, multiple: true, class: "sr", onchange: (e) => importPrompts(e.target.files) });
  const filesIn = h("input", { type: "file", id: "promptFiles", multiple: true, accept: ".zip,.txt,text/plain", class: "sr", onchange: (e) => importPrompts(e.target.files) });
  const importCard = h("div", { class: "card", style: "margin-bottom:12px" }, h("h3", { text: "Import your FLOW MUSIC prompts folder" }),
    h("p", { class: "small muted", text: "Pick the folder itself (each numbered subfolder becomes a group, each .txt a prompt), or a .zip of it, or some .txt files. Your originals are only read, never changed." }),
    folderIn, filesIn,
    h("div", { class: "row" }, h("label", { class: "btn sm primary", for: "promptFolder" }, "Choose the folder"), h("label", { class: "btn sm soft", for: "promptFiles" }, "Choose a .zip or .txt files"),
      h("button", { class: "btn sm soft", type: "button", onclick: exportFlowPrompts }, "Export my songs as a FLOW MUSIC prompts folder")));
  const groups = new Map();
  for (const it of items) { const g = it.group || "My snippets"; if (!groups.has(g)) groups.set(g, []); groups.get(g).push(it); }
  const groupKeys = [...groups.keys()].sort((a, b) => (a === "My snippets" ? -1 : b === "My snippets" ? 1 : a.localeCompare(b, undefined, { numeric: true })));
  const t = h("input", { type: "text", placeholder: "Name (e.g. My signature drums)" });
  const x = h("textarea", { rows: 3, placeholder: "The prompt text you want to reuse" });
  return [h("div", { class: "card", style: "margin-bottom:12px" }, h("h3", { text: "Save a snippet" }), t, h("div", { style: "height:8px" }), x,
    h("div", { class: "row", style: "margin-top:8px" }, h("button", { class: "btn sm primary", onclick: async () => { if (!x.value.trim()) return toast("Write the snippet first"); await addSnippet(t.value.trim() || "Snippet", x.value.trim()); rerender(); } }, "Save snippet"), S.out.prompt ? h("button", { class: "btn sm soft", onclick: async () => { await addSnippet(S.out.title || "Studio prompt", S.out.prompt); rerender(); } }, "Save the current Studio prompt") : null)),
    importCard,
    items.length ? groupKeys.map((g) => [h("h2", { style: "margin:16px 0 8px", text: `${g} (${groups.get(g).length})` }), h("div", { class: "cards" }, groups.get(g).slice(0, S.lib.limit).map((s) => h("article", { class: "lcard" }, h("h3", { text: s.title }), h("div", { class: "snip", style: "white-space:pre-wrap;max-height:220px;overflow:auto", text: s.text }),
      h("div", { class: "row" }, h("button", { class: "btn sm soft", onclick: () => copy(s.text) }, "Copy"), h("button", { class: "btn sm soft", onclick: () => { S.st.notes = [S.st.notes, s.text].filter(Boolean).join(". "); studioChanged(); toast("Added to the Studio notes"); } }, "Add to Studio"),
        h("button", { class: "btn sm ghost", onclick: async () => { S.snippets.items = S.snippets.items.filter((y) => y.id !== s.id); await putList(S.store, "snippets", S.snippets.items); rerender(); } }, "Delete")))))]) : h("div", { class: "empty" }, "Your own reusable snippets land here.")];
}

async function addSnippet(title, text, group = "") {
  await S.storeReady;
  S.snippets.items = [{ id: newId("p"), ...(group ? { group } : {}), title: title.slice(0, 80), text, createdAt: new Date().toISOString() }, ...(S.snippets.items || [])].slice(0, 3000);
  await putList(S.store, "snippets", S.snippets.items); toast("Snippet saved");
}

/** Import Eddie's "FLOW MUSIC prompts" folder (or a .zip / .txt files): read-only, grouped by subfolder. */
async function importPrompts(files) {
  if (!files || !files.length) return;
  try {
    await S.storeReady;
    const found = await readPromptFiles([...files]);
    const have = new Set((S.snippets.items || []).map((x) => `${x.group || ""}|${x.title}|${x.text}`));
    const fresh = found.filter((x) => !have.has(`${x.group}|${x.title}|${x.text}`)).map((x) => ({ id: newId("p"), group: x.group.slice(0, 80), title: x.title.slice(0, 120), text: x.text, source: "flow-prompts", createdAt: new Date().toISOString() }));
    if (!found.length) { toast("No .txt prompts found there"); return; }
    S.snippets.items = [...(S.snippets.items || []), ...fresh].slice(0, 3000);
    await putList(S.store, "snippets", S.snippets.items);
    const groups = new Set(found.map((x) => x.group)).size;
    toast(fresh.length ? `Imported ${fresh.length} prompt${fresh.length > 1 ? "s" : ""} in ${groups} group${groups > 1 ? "s" : ""}` : "Those prompts are already here");
    S.lib.tab = "mine"; render();
  } catch (e) { toast(e.message || "Couldn't read those files"); }
}

/** Save a generated file: a normal download in the app; Claude's save dialog in the artifact. */
async function saveFile(filename, data) {
  const blob = data instanceof Blob ? data : new Blob([data]);
  if (IN_ARTIFACT) {
    if (!S.ai.downloads) { toast("Saving files isn't available in this view. Open the public link (Share button) to download."); return false; }
    try { await S.ai.downloads.save({ filename, data: blob }); toast("Saved"); return true; }
    catch (e) { if (e?.code !== "declined") toast(e?.message || "Couldn't save the file"); return false; }
  }
  const a = h("a", { href: URL.createObjectURL(blob), download: filename });
  document.body.append(a); a.click(); a.remove(); toast(`Downloaded ${filename}`); return true;
}
const briefFor = (title, v, extra = {}) => toSongBrief({ title, prompt: v.prompt, lyrics: v.lyrics || "", state: { ...(v.state || {}), chips: v.chips || v.state?.chips || [] }, ...extra }, S.cat, S.blend);
const fileSafe = (t) => String(t || "song").replace(/[\\/:*?"<>|]+/g, " ").replace(/\s+/g, " ").trim().slice(0, 80) || "song";

async function latestVersions(songs) {
  const out = [];
  for (const s of songs) { const vs = await S.store.listVersions(s.id); const v = vs[vs.length - 1]; if (v) out.push({ song: s, v }); }
  return out;
}
async function exportFlowPrompts() {
  await S.storeReady;
  const rows = await latestVersions(sortedSongs());
  if (!rows.length) { toast("Save a song first"); return; }
  const zip = flowPromptsZip(rows.map(({ song, v }) => ({ group: song.albumTitle || song.tags?.[0] || "Other", title: song.title, text: v.lyrics ? `${v.prompt}\n\n${v.lyrics}` : v.prompt })));
  await saveFile("FLOW MUSIC prompts.zip", zip);
}
async function exportResonaraLibrary() {
  await S.storeReady;
  const rows = await latestVersions(sortedSongs());
  if (!rows.length) { toast("Save a song first"); return; }
  await saveFile("Resonara Library.zip", libraryZip(rows.map(({ song, v }) => ({ folder: song.title, prompt: v.prompt, lyrics: v.lyrics, brief: briefFor(song.title, v, { parentId: song.parentId, songId: song.id }) })), "Resonara Library"));
}

/** Studio state for a ready-made journey (tempos, transitions, glue, key). */
function journeyState(jr) {
  return { ...E.blankState(), query: jr.title, appliedQuery: jr.title, brief: "", mode: "journey", length: "full", key: E.ALL_KEYS.includes(jr.key) ? jr.key : "", glue: [...(jr.glue || [])],
    chips: jr.legs.map((l) => l.genre).filter((id) => S.cat.byId.has(id)),
    journey: jr.legs.map((l, i) => ({ id: l.genre, bpm: l.bpm || null, trans: (jr.transitions || [])[i] || "", mood: "", note: "" })) };
}
function loadJourney(jr) {
  S.busy?.ctl.abort(); // a late answer must not overwrite what is being loaded
  player.stop();
  S.st = journeyState(jr);
  S.out = { title: jr.title, prompt: "", lyrics: "", source: "none", why: jr.why, variations: [], stale: false, critic: null, changeNote: "" };
  S.edit = null; syncBlend(); rebuildIfEngine(); saveDraft(); location.hash = "#studio";
  toast("Journey loaded. Change the genres, tempos or transitions in the Genres panel, or press Write it.");
}

function loadRecipe(r) {
  S.busy?.ctl.abort(); // a late answer must not overwrite what is being loaded
  S.st = { ...E.blankState(), query: r.title, appliedQuery: r.title, brief: r.title, bpm: r.bpm, key: E.ALL_KEYS.includes(r.key) ? r.key : "", vocals: r.vocals ? "vocals" : "instrumental", lyricTheme: r.lyricsHint || "" };
  S.out = { title: r.title, prompt: r.prompt, lyrics: "", source: "manual", why: r.why, variations: [], stale: false, critic: null, changeNote: "" };
  S.edit = null; saveDraft(); location.hash = "#studio"; toast("Recipe loaded. Tap pads to shape it, then Update with Claude or edit by hand.");
}

/** A genre folder's prompt into the Studio (its pad tapped when it has one). */
function loadAtlasPrompt({ title, prompt, bpm, vocals, chip, why }) {
  S.busy?.ctl.abort(); // a late answer must not overwrite what is being loaded
  S.st = { ...E.blankState(), query: title, appliedQuery: title, brief: title, bpm: bpm || null, vocals: vocals || "auto", chips: chip && S.cat.byId.has(chip) ? [chip] : [] };
  S.out = { title, prompt, lyrics: "", source: "manual", why, variations: [], stale: false, critic: null, changeNote: "" };
  S.edit = null; saveDraft(); location.hash = "#studio"; toast(`${title} loaded. Tap pads to shape it, then Update with Claude or edit by hand.`);
}
/** Add a line to the Studio's notes (sparks, snippets). */
function addToStudioNotes(text, msg = "Added to the Studio notes") {
  const t = String(text || "").trim(); if (!t) return;
  S.st.notes = [String(S.st.notes || "").trim().replace(/[.\s]+$/, ""), t].filter(Boolean).join(". ");
  studioChanged(); toast(msg);
}

// ---------- beat player ----------
const player = new BeatPlayer();
const beatBpm = new Map();   // pattern id -> tempo chosen on its slider
const beatMute = new Map();  // pattern id -> Set of muted lane names
const muteSet = (id) => beatMute.get(id) || beatMute.set(id, new Set()).get(id);
document.addEventListener("visibilitychange", () => { if (document.hidden) player.stop(); });

function showBeatStep(id, n) {
  for (const el of document.querySelectorAll(".steps i.now")) el.classList.remove("now");
  if (n >= 0) for (const el of document.querySelectorAll(`[data-beat="${CSS.escape(id)}"] .steps i[data-s="${n}"]`)) el.classList.add("now");
}
function syncPlayButtons() {
  for (const b of document.querySelectorAll("[data-play]")) {
    const on = player.playingId === b.dataset.play;
    b.setAttribute("aria-pressed", String(on)); b.textContent = on ? "■ Stop" : "▶ Play";
  }
}
function togglePlay(p) {
  if (player.playingId === p.id) { player.stop(); return; }
  stems.player.pause();
  try {
    player.muted = muteSet(p.id);
    player.play(p, beatBpm.get(p.id) || defaultBpm(p), { onStep: (n) => showBeatStep(p.id, n), onState: syncPlayButtons });
  } catch (e) { toast(e.message || "Couldn't start the audio"); }
}

function BeatControls(p) {
  const [lo, hi] = bpmRange(p);
  const bpm = beatBpm.get(p.id) || defaultBpm(p);
  const on = player.playingId === p.id;
  const out = h("output", { class: "small nowrap", text: `${bpm} BPM` });
  return h("div", { class: "beatbar" },
    h("button", { class: "btn sm primary", type: "button", "data-play": p.id, "aria-pressed": String(on), "aria-label": `Play ${p.name}`, onclick: () => togglePlay(p) }, on ? "■ Stop" : "▶ Play"),
    h("input", { type: "range", min: lo, max: hi, value: bpm, "aria-label": `${p.name} tempo`, oninput: (e) => { const v = +e.target.value; beatBpm.set(p.id, v); out.textContent = `${v} BPM`; if (player.playingId === p.id) player.setBpm(v); } }),
    out);
}

function StepGrid(p) {
  const per = Math.max(1, Math.round(p.steps / beatsPerBar(p.timeSig)));
  const muted = muteSet(p.id);
  return h("div", { class: "grid16", role: "group", "aria-label": `${p.name} pattern. Tap a drum's name to mute it.` }, p.lanes.map((l) => h("div", { class: "lane" + (muted.has(l.inst) ? " muted" : "") },
    h("button", { class: "lanebtn", type: "button", "aria-pressed": String(muted.has(l.inst)), title: `Mute or unmute ${l.inst}`,
      onclick: (e) => { if (muted.has(l.inst)) muted.delete(l.inst); else muted.add(l.inst); const m = muted.has(l.inst); e.currentTarget.setAttribute("aria-pressed", String(m)); e.currentTarget.closest(".lane").classList.toggle("muted", m); } }, l.inst),
    h("div", { class: "steps", "aria-hidden": "true", style: `grid-template-columns:repeat(${p.steps},minmax(0,1fr))` }, [...l.hits].map((c, i) => h("i", { "data-s": i, class: (c === "." ? "" : c) + (i % per === 0 ? " beat" : "") }))))));
}

// ======================================================================
// LEARN
// ======================================================================
function Learn() {
  const sections = [...(S.flow.sections || []), ...(S.learn.sections || [])];
  const q = S.learnQ.trim().toLowerCase();
  const all = sections.flatMap((s) => (s.articles || []).map((a) => ({ s, a })));
  const hit = (a) => !q || JSON.stringify(a).toLowerCase().includes(q);
  const found = all.find((x) => x.a.id === S.learnId) || all[0];
  const toc = h("nav", { class: "toc", "aria-label": "Lessons" },
    h("input", { type: "search", placeholder: "Search lessons", value: S.learnQ, "aria-label": "Search lessons", oninput: (e) => { S.learnQ = e.target.value; const t = $("#toclist"); if (t) put(t, tocItems()); } }),
    h("div", { id: "toclist" }, tocItems()));
  function tocItems() {
    const qq = S.learnQ.trim().toLowerCase();
    return sections.flatMap((s) => { const arts = (s.articles || []).filter((a) => !qq || JSON.stringify(a).toLowerCase().includes(qq)); return arts.length ? [h("h3", { text: s.title }), ...arts.map((a) => h("button", { "aria-current": String(a.id === found?.a.id), onclick: () => { S.learnId = a.id; render(); } }, a.title))] : []; });
  }
  void hit;
  if (!found) return h("div", {}, h("h1", { text: "Learn" }), h("div", { class: "empty" }, "Lessons haven't loaded."));
  return h("div", { class: "learn" }, toc, Article(found.a, found.s));
}

function Article(a, s) {
  return h("article", { class: "article" },
    h("p", { class: "small muted", text: s.title + (S.flow.updated && s.id === "flow" ? ` · checked ${S.flow.updated}` : "") }),
    h("h2", { text: a.title }), h("p", { class: "muted", text: a.summary }),
    (a.body || []).map((b) => {
      if (b.type === "p") return h("p", {}, linkify(b.text));
      if (b.type === "h") return h("h3", { text: b.text });
      if (b.type === "list") return h("ul", {}, b.items.map((t) => h("li", {}, linkify(t))));
      if (b.type === "tip") return h("div", { class: "tip" }, h("b", { text: "Tip " }), linkify(b.text));
      if (b.type === "prompt") return h("div", {}, h("div", { class: "pblock", text: b.text }), h("div", { class: "row" }, h("button", { class: "btn sm soft", onclick: () => copy(b.text) }, "Copy"), h("button", { class: "btn sm soft", onclick: () => { S.st.notes = [S.st.notes, b.text.replace(/\n/g, " ")].filter(Boolean).join(". "); studioChanged(); toast("Added to the Studio notes"); } }, "Add to Studio")));
      if (b.type === "table") return h("div", { class: "scroll" }, h("table", {}, h("thead", {}, h("tr", {}, b.head.map((t) => h("th", { text: t })))), h("tbody", {}, b.rows.map((r) => h("tr", {}, r.map((c) => h("td", { text: String(c) })))))));
      return null;
    }));
}

// ======================================================================
// STEMS: play the stems Flow downloads, in sync
// ======================================================================
const stems = { player: new StemPlayer(), status: "", failed: [], skipped: [], source: "", raf: 0, dragging: false };
stems.player.onEnd = () => syncStemsUI();
document.addEventListener("keydown", (e) => {
  if (current() !== "stems" || e.code !== "Space" || isTyping() || e.target.closest?.("button,input,select,textarea")) return;
  e.preventDefault(); stemsPlayPause();
});

async function loadStemFiles(files) {
  if (!files || !files.length) return;
  stems.status = "Opening files…"; stems.failed = []; stems.skipped = []; render();
  try {
    player.stop();
    const { audio, skipped } = await collectAudio([...files]);
    stems.skipped = skipped;
    if (!audio.length) { stems.status = ""; stems.failed = [{ name: [...files].map((f) => f.name).join(", "), why: "no audio files found. Pick the stems .zip from Flow, or the .m4a / .wav / .mp3 files." }]; render(); return; }
    stems.source = [...files].map((f) => f.name).join(", ");
    const r = await stems.player.load(audio, (i, n, name) => { stems.status = `Decoding ${i + 1} of ${n}: ${name}`; const el = $("#stemStatus"); if (el) el.textContent = stems.status; });
    stems.failed = r.failed;
    stems.status = r.loaded ? `${r.loaded} stem${r.loaded > 1 ? "s" : ""} ready · ${fmtTime(stems.player.duration)}` : "";
  } catch (e) {
    stems.status = ""; stems.failed = [{ name: [...files].map((f) => f.name).join(", "), why: e.message || "couldn't open it" }];
  }
  render();
}

function stemsPlayPause() {
  const P = stems.player;
  if (!P.tracks.length) return;
  try { P.unlock(); } catch (e) { toast(e.message); return; }
  if (P.playing) P.pause(); else { player.stop(); P.play(); }
  syncStemsUI();
}
function syncStemsUI() {
  const P = stems.player;
  const b = $("#stemPlay"); if (b) { b.textContent = P.playing ? "❚❚ Pause" : "▶ Play"; b.setAttribute("aria-pressed", String(P.playing)); }
  cancelAnimationFrame(stems.raf);
  const tick = () => {
    const pos = P.position();
    const t = $("#stemTime"); if (t) t.textContent = `${fmtTime(pos)} / ${fmtTime(P.duration)}`;
    const sk = $("#stemSeek"); if (sk && !stems.dragging) sk.value = String(pos);
    const pct = P.duration ? (pos / P.duration) * 100 : 0;
    for (const ph of document.querySelectorAll(".wave .ph")) ph.style.left = pct + "%";
    if (P.playing) stems.raf = requestAnimationFrame(tick);
    else { const bb = $("#stemPlay"); if (bb) { bb.textContent = "▶ Play"; bb.setAttribute("aria-pressed", "false"); } }
  };
  tick();
}
function setMix(kind) {
  const P = stems.player;
  for (const t of P.tracks) {
    t.solo = false;
    t.muted = kind === "instrumental" ? t.type === "vocals" : kind === "acapella" ? t.type !== "vocals" : kind === "rhythm" ? !(t.type === "drums" || t.type === "bass") : kind === "nodrums" ? t.type === "drums" : false;
  }
  P.applyGains(); render();
}
async function exportMix() {
  const P = stems.player;
  const base = (stems.source.split(",")[0] || "stems").replace(/\.zip$/i, "").replace(/[^\w .-]+/g, "").trim() || "stems";
  const name = `${base} - mix.wav`;
  toast("Rendering your mix…");
  try {
    const { wav } = await P.mixdown();
    if (IN_ARTIFACT) {
      if (!S.ai.downloads) { toast("Saving files isn't available here. Use the public link to download the mix."); return; }
      await S.ai.downloads.save({ filename: `${base} - mix.zip`, data: zipStore([{ name, data: new Uint8Array(wav) }]) });
      toast("Saved (the .zip holds the WAV)");
    } else {
      const a = h("a", { href: URL.createObjectURL(new Blob([wav], { type: "audio/wav" })), download: name });
      document.body.append(a); a.click(); a.remove();
      toast("Mix downloaded");
    }
  } catch (e) { if (e?.code !== "declined") toast(e?.message || "Couldn't save the mix"); }
}

function drawWave(canvas, pk, tone) {
  const draw = () => {
    const w = canvas.clientWidth, hgt = canvas.clientHeight; if (!w || !hgt) return;
    const dpr = Math.min(2, globalThis.devicePixelRatio || 1);
    canvas.width = Math.round(w * dpr); canvas.height = Math.round(hgt * dpr);
    const g = canvas.getContext("2d"); g.scale(dpr, dpr); g.clearRect(0, 0, w, hgt);
    g.fillStyle = (getComputedStyle(canvas).getPropertyValue(`--${tone}`) || "").trim() || "#d2382b";
    const n = pk.length, bw = w / n;
    for (let i = 0; i < n; i++) { const v = Math.max(0.02, pk[i]) * (hgt - 4); g.fillRect(i * bw, (hgt - v) / 2, Math.max(1, bw - 0.4), v); }
  };
  draw();
  const ro = new ResizeObserver(draw); ro.observe(canvas);
}

function Stems() {
  const P = stems.player;
  const input = h("input", { type: "file", id: "stemFiles", multiple: true, accept: ".zip,.m4a,.mp4,.aac,.mp3,.wav,.flac,.ogg,.opus,.aif,.aiff,audio/*", class: "sr", onchange: (e) => loadStemFiles(e.target.files) });
  const drop = h("label", { class: "drop", for: "stemFiles",
    ondragover: (e) => { e.preventDefault(); e.currentTarget.classList.add("over"); },
    ondragleave: (e) => e.currentTarget.classList.remove("over"),
    ondrop: (e) => { e.preventDefault(); e.currentTarget.classList.remove("over"); loadStemFiles(e.dataTransfer.files); } },
    h("b", { text: "Drop your stems here" }), h("span", { text: "the .zip from Flow (no need to extract it), or the separate .m4a / .wav / .mp3 files" }),
    h("span", { class: "btn sm primary", "aria-hidden": "true", text: "Choose files" }));
  const anySolo = P.tracks.some((t) => t.solo);
  const tracks = P.tracks.map((t, i) => {
    const type = STEM_TYPES.find((x) => x.id === t.type) || STEM_TYPES[3];
    const canvas = h("canvas", { class: "wavec", "aria-hidden": "true" });
    setTimeout(() => drawWave(canvas, t.peaks, type.tone), 0);
    const pct = P.duration ? (P.position() / P.duration) * 100 : 0;
    return h("li", { class: "stem" + (t.muted || (anySolo && !t.solo) ? " silent" : "") },
      h("div", { class: "stemhead" }, h("span", { class: "dot", style: `background:var(--${type.tone})` }), h("b", { text: type.label }), h("span", { class: "small muted", text: t.name })),
      h("div", { class: "wave", title: "Click to jump here", onclick: (e) => { const r = e.currentTarget.getBoundingClientRect(); P.seek(((e.clientX - r.left) / r.width) * P.duration); syncStemsUI(); } }, canvas, h("i", { class: "ph", style: `left:${pct}%` })),
      h("div", { class: "stemctl" },
        h("button", { class: "chipbtn", type: "button", "aria-pressed": String(t.muted), title: `Mute ${type.label}`, onclick: () => { t.muted = !t.muted; P.applyGains(); render(); } }, "Mute"),
        h("button", { class: "chipbtn", type: "button", "aria-pressed": String(t.solo), title: `Solo ${type.label}`, onclick: () => { t.solo = !t.solo; P.applyGains(); render(); } }, "Solo"),
        h("input", { type: "range", min: 0, max: 1.5, step: 0.01, value: t.volume, "aria-label": `${type.label} volume`, oninput: (e) => { t.volume = +e.target.value; P.applyGains(); } })));
  });
  const types = new Set(P.tracks.map((t) => t.type));
  const mixes = [["full", "Full mix"], ...(types.has("vocals") ? [["instrumental", "Instrumental"], ["acapella", "A cappella"]] : []), ...(types.has("drums") && types.has("bass") ? [["rhythm", "Drums + bass"]] : []), ...(types.has("drums") ? [["nodrums", "No drums"]] : [])];
  const canExport = !IN_ARTIFACT || !!S.ai.downloads;
  setTimeout(syncStemsUI, 0);
  return h("div", { class: "stems" },
    h("h1", { text: "Stem player" }),
    h("p", { class: "hint", style: "max-width:70ch", text: "Play the stems you downloaded from Flow Music together, perfectly in sync, and mix them: mute the vocals for an instrumental, solo them for an a cappella, or turn the drums up. Files stay on your device." }),
    input, drop,
    h("p", { class: "small", id: "stemStatus", text: stems.status }),
    stems.failed.length ? h("div", { class: "notice red" }, h("b", { text: "Couldn't play:" }), h("ul", {}, stems.failed.map((f) => h("li", { text: `${f.name}: ${f.why}` })))) : null,
    stems.skipped.length ? h("p", { class: "small muted", text: `Skipped (not audio): ${stems.skipped.map((f) => f.name).join(", ")}` }) : null,
    P.tracks.length ? h("div", { class: "card transport" },
      h("div", { class: "row" },
        h("button", { class: "btn primary", id: "stemPlay", type: "button", "aria-pressed": String(P.playing), onclick: stemsPlayPause }, P.playing ? "❚❚ Pause" : "▶ Play"),
        h("button", { class: "btn soft", type: "button", onclick: () => { P.stop(); syncStemsUI(); } }, "■ Stop"),
        h("button", { class: "chipbtn", type: "button", "aria-pressed": String(P.loop), onclick: (e) => { P.setLoop(!P.loop); e.currentTarget.setAttribute("aria-pressed", String(P.loop)); } }, "Loop"),
        h("span", { class: "nowrap", id: "stemTime", text: `${fmtTime(P.position())} / ${fmtTime(P.duration)}` })),
      h("input", { type: "range", id: "stemSeek", min: 0, max: P.duration, step: 0.01, value: P.position(), "aria-label": "Position",
        onpointerdown: () => { stems.dragging = true; }, onchange: (e) => { stems.dragging = false; P.seek(+e.target.value); syncStemsUI(); } }),
      h("div", { class: "row" }, h("span", { class: "small muted", text: "Quick mix:" }), mixes.map(([k, l]) => h("button", { class: "chipbtn", type: "button", onclick: () => setMix(k) }, l)),
        h("label", { class: "row small", style: "margin-left:auto" }, "Master", h("input", { type: "range", min: 0, max: 1.5, step: 0.01, value: P.master ? P.master.gain.value : 1, "aria-label": "Master volume", style: "width:120px", oninput: (e) => P.setMaster(+e.target.value) }))),
      stems.player.lengthSpread > 0.05 ? h("p", { class: "small muted", text: `The stems differ in length by ${stems.player.lengthSpread.toFixed(2)} s; they're lined up at the start, as Flow exports them.` }) : null) : null,
    P.tracks.length ? h("ul", { class: "stemlist" }, tracks) : null,
    P.tracks.length ? h("div", { class: "row", style: "margin-top:10px" },
      canExport ? h("button", { class: "btn soft", type: "button", onclick: exportMix }, IN_ARTIFACT ? "Download this mix (.zip with a WAV)" : "Download this mix (WAV)") : null,
      h("span", { class: "small muted", text: canExport ? "Saves exactly what you hear: mutes, solos and volumes included." : "Download the mix from the public link (Share button): saving files isn't available in this view." })) : null,
    StemHelp(P.tracks.length === 0));
}

// ======================================================================
// SOLFEGGIO TUNER: measure the songs Flow made, then retune them so the note rings exactly
// ======================================================================
const tune = { items: [], target: "brief", tone: "auto", status: "", dir: null, cache: null, preview: null, busy: false };
let tuneSeq = 0;
const folderOf = (path) => String(path || "").split("/").slice(0, -1).join("/");
const TUNE_ACCEPT = ".mp3,.m4a,.mp4,.aac,.wav,.flac,.ogg,.opus,.zip,.json,.txt,audio/*";

/** Files from a drop, folders included (each with its path inside what was dropped). */
async function filesFromDrop(dt) {
  const entries = [...(dt.items || [])].map((it) => it.webkitGetAsEntry?.()).filter(Boolean);
  if (!entries.length) return [...(dt.files || [])].map((f) => ({ file: f, path: f.name }));
  const out = [];
  const walk = async (entry) => {
    if (entry.isFile) out.push({ file: await new Promise((res, rej) => entry.file(res, rej)), path: entry.fullPath.replace(/^\//, "") });
    else if (entry.isDirectory) { const r = entry.createReader(); let batch; do { batch = await new Promise((res, rej) => r.readEntries(res, rej)); for (const e of batch) await walk(e); } while (batch.length); }
  };
  for (const e of entries) await walk(e);
  return out;
}

/** Add songs: audio files, plus each folder's brief.json or prompt.txt (they say which frequency and note). */
async function tunerAdd(list) {
  if (!list.length) return;
  const briefs = new Map(), audio = [];
  const take = async (path, getBytes) => {
    const name = baseName(path), folder = folderOf(path);
    if (/^brief\.json$/i.test(name)) { try { const b = JSON.parse(new TextDecoder().decode(await getBytes())); const t = U.targetFromBrief(b); briefs.set(folder, { ...(briefs.get(folder) || {}), ...(t || {}), bpm: b.bpm || null, title: b.title || "" }); } catch {} }
    else if (/^prompt\.txt$/i.test(name)) { const text = new TextDecoder().decode(await getBytes()); const t = T.solfeggioFromPrompt(text); const bpm = +((/(\d{2,3})\s*BPM/i.exec(text) || [])[1] || 0) || null; const cur = briefs.get(folder) || {}; briefs.set(folder, { ...(t ? { hz: t.hz, note: t.note, tone: t.tone } : {}), bpm, ...cur }); }
    else if (AUDIO_EXT.test(name)) audio.push({ path, name, bytes: await getBytes() });
  };
  tune.status = "Opening files…"; renderTuner();
  for (const { file, path } of list) {
    if (/\.zip$/i.test(file.name)) {
      const zbytes = new Uint8Array(await file.arrayBuffer());
      const root = folderOf(path) ? `${folderOf(path)}/${file.name.replace(/\.zip$/i, "")}` : file.name.replace(/\.zip$/i, "");
      for (const e of await unzip(zbytes)) await take(`${root}/${e.name}`, async () => e.data);
    } else await take(path, async () => new Uint8Array(await file.arrayBuffer()));
  }
  if (!audio.length) { tune.status = "No audio found. Drop the MP3s Flow made (or a song or album folder)."; renderTuner(); return; }
  for (const a of audio) {
    const b = briefs.get(folderOf(a.path)) || null;
    tune.items.push({ id: `t${++tuneSeq}`, path: a.path, name: a.name, bytes: a.bytes, brief: b && b.hz ? b : b?.bpm ? { bpm: b.bpm } : null, state: "waiting", analysis: null, keyOverride: "", progress: 0, result: null, error: "" });
  }
  tune.status = "";
  renderTuner();
  for (const it of tune.items.filter((x) => x.state === "waiting")) await tunerAnalyse(it);
}

async function decodeSong(bytes) {
  const AC = globalThis.OfflineAudioContext || globalThis.webkitOfflineAudioContext;
  const ctx = new AC(2, 1, 44100);
  const buf = await ctx.decodeAudioData(bytes.slice().buffer);
  const channels = [];
  for (let c = 0; c < Math.min(2, buf.numberOfChannels); c++) channels.push(buf.getChannelData(c).slice());
  return { channels, sr: buf.sampleRate };
}
/** Decoded audio for one song at a time (songs are big: about 60 MB each once decoded). */
async function decodedFor(it) {
  if (tune.cache?.id === it.id) return tune.cache;
  tune.cache = null;
  const d = await decodeSong(it.bytes);
  tune.cache = { id: it.id, ...d };
  return tune.cache;
}
async function tunerAnalyse(it) {
  it.state = "analysing"; renderTuneItem(it);
  try {
    const d = await decodedFor(it);
    await new Promise((r) => setTimeout(r, 0));
    it.analysis = U.analyse(d.channels, d.sr, { bpmHint: it.brief?.bpm || null });
    it.state = "ready";
  } catch (e) { it.state = "error"; it.error = /decod/i.test(e?.message || "") || e?.name === "EncodingError" ? "this browser couldn't decode it (try the MP3 download from Flow)" : e?.message || "couldn't read it"; }
  renderTuneItem(it); renderTunerBar();
}

/** Which frequency and how to get there, for one song. */
function tunePlan(it) {
  const A = it.analysis; if (!A) return null;
  const key = it.keyOverride || A.key.key;
  const song = { aRef: A.tuning.aRef, key };
  const best = () => T.SOLFEGGIO_HZ.map((hz) => U.retunePlan(song, hz)).filter((p) => p.chordTone).sort((a, b) => Math.abs(a.shiftCents) - Math.abs(b.shiftCents))[0] || U.retunePlan(song, 528);
  if (tune.target === "brief" && it.brief?.hz) {
    const prefer = it.brief.note ? T.pcOf(it.brief.note) : null;
    return { ...U.retunePlan(song, it.brief.hz, { prefer }), from: "brief", key };
  }
  if (/^\d+$/.test(tune.target)) return { ...U.retunePlan(song, +tune.target), from: "chosen", key };
  return { ...best(), from: "auto", key };
}
const wantTone = (it) => tune.tone === "on" || (tune.tone === "auto" && !!it.brief?.tone);
const tunedName = (it, plan) => `${it.name.replace(/\.[^.]+$/, "")} (${plan.hz} Hz).wav`;

/** Retune the whole song and save it. */
async function tunerRender(it, { quiet = false } = {}) {
  const plan = tunePlan(it); if (!plan) return;
  it.state = "tuning"; it.progress = 0; renderTuneItem(it);
  try {
    const d = await decodedFor(it);
    const outs = await U.resampleChannels(d.channels, plan.ratio, (p) => { it.progress = p; const bar = $(`#${it.id} .meter i`); if (bar) bar.style.width = `${Math.round(p * 100)}%`; });
    if (wantTone(it)) U.addTone(outs, d.sr, plan.hz); else U.limitPeak(outs);
    const check = U.estimateTuning(U.mono(outs).subarray(0, Math.min(outs[0].length, d.sr * 60)), d.sr);
    const wav = encodeWav(outs, d.sr);
    const name = tunedName(it, plan);
    const saved = await tunerSave(it, name, wav);
    it.result = { name, aRef: check.aRef, plan, saved, tone: wantTone(it) };
    it.state = "done";
    if (!quiet) toast(saved === "folder" ? `Saved ${name} next to the original` : `Saved ${name}`);
  } catch (e) { it.state = "error"; it.error = e?.message || "couldn't retune it"; }
  renderTuneItem(it); renderTunerBar();
}
/** Save: into the folder you picked (next to the originals), else a download (a .zip inside Claude). */
async function tunerSave(it, name, wav) {
  if (tune.dir) {
    try {
      let segs = folderOf(it.path).split("/").filter(Boolean);
      if (segs[0] === tune.dir.name) segs = segs.slice(1);
      let dir = tune.dir;
      for (const seg of segs) dir = await dir.getDirectoryHandle(seg, { create: true });
      const fh = await dir.getFileHandle(name, { create: true });
      const w = await fh.createWritable(); await w.write(new Blob([wav], { type: "audio/wav" })); await w.close();
      return "folder";
    } catch (e) { toast(`Couldn't write into the folder (${e?.message || "no permission"}); downloading instead`); }
  }
  if (IN_ARTIFACT) return (await saveFile(name.replace(/\.wav$/, ".zip"), zipStore([{ name, data: new Uint8Array(wav) }]))) ? "download" : "";
  return (await saveFile(name, new Blob([wav], { type: "audio/wav" }))) ? "download" : "";
}

// before / after: 12 seconds from the middle of the song
function tunerStopPreview() { if (tune.preview) { try { tune.preview.src.stop(); } catch {} tune.preview = null; document.querySelectorAll("[data-prev]").forEach((b) => { b.setAttribute("aria-pressed", "false"); b.textContent = b.dataset.label; }); } }
async function tunerPreview(it, which, btn) {
  const was = tune.preview && tune.preview.id === it.id && tune.preview.which === which;
  tunerStopPreview(); harmony.stop();
  if (was) return;
  const plan = tunePlan(it); if (!plan) return;
  const d = await decodedFor(it);
  const sr = d.sr, at = Math.floor(d.channels[0].length * 0.4), len = Math.min(sr * 12, d.channels[0].length - at);
  let chans = d.channels.map((c) => c.subarray(at, at + len));
  if (which === "after") { chans = chans.map((c) => U.resample(c, plan.ratio)); if (wantTone(it)) U.addTone(chans, sr, plan.hz, { fade: 1 }); else U.limitPeak(chans); }
  const AC = globalThis.AudioContext || globalThis.webkitAudioContext;
  tune.ctx = tune.ctx || new AC();
  const buf = tune.ctx.createBuffer(chans.length, chans[0].length, sr);
  chans.forEach((c, i) => buf.copyToChannel(c instanceof Float32Array ? c : Float32Array.from(c), i));
  const src = tune.ctx.createBufferSource(); src.buffer = buf; src.connect(tune.ctx.destination); src.start();
  src.onended = () => { if (tune.preview?.src === src) tunerStopPreview(); };
  tune.preview = { id: it.id, which, src };
  btn.setAttribute("aria-pressed", "true"); btn.textContent = "■ Stop";
}

function TuneItem(it) {
  const A = it.analysis, plan = tunePlan(it);
  const head = h("div", { class: "row", style: "justify-content:space-between;flex-wrap:nowrap" }, h("b", { class: "tname", text: it.name }), h("span", { class: "small muted", text: folderOf(it.path) || "" }));
  if (it.state === "waiting" || it.state === "analysing") return [head, h("p", { class: "small muted", text: it.state === "analysing" ? "Listening: measuring the tuning, key and tempo…" : "Waiting…" })];
  if (it.state === "error") return [head, h("p", { class: "small", style: "color:var(--bad)", text: `Couldn't use this file: ${it.error}.` })];
  const unsure = A.tuning.confidence < 0.25;
  const s = plan.shiftCents, sign = s >= 0 ? "+" : "−";
  const newBpm = A.tempo.bpm ? Math.round(A.tempo.bpm * plan.ratio * 10) / 10 : null;
  const keySel = h("select", { "aria-label": "Key", class: "keysel", onchange: (e) => { it.keyOverride = e.target.value === A.key.key ? "" : e.target.value; renderTuneItem(it); } },
    E.ALL_KEYS.map((k) => T.keyOf(k)?.name).filter((v, i, a) => v && a.indexOf(v) === i).map((k) => h("option", { value: k, selected: k === (it.keyOverride || A.key.key) }, k === A.key.key ? `${k} (heard)` : k)));
  return [head,
    h("div", { class: "tgrid" },
      h("div", {}, h("span", { class: "small muted", text: "Tuning now" }), h("b", { text: `A4 = ${T.fmtHz(A.tuning.aRef)} Hz` }), h("span", { class: "small muted", text: `${A.tuning.cents >= 0 ? "+" : ""}${A.tuning.cents.toFixed(1)} cents${unsure ? " · unsure" : ""}` })),
      h("div", {}, h("span", { class: "small muted", text: "Key" }), keySel, h("span", { class: "small muted", text: A.key.second ? `or ${A.key.second.key}` : "" })),
      h("div", {}, h("span", { class: "small muted", text: "Tempo" }), h("b", { text: A.tempo.bpm ? `${A.tempo.bpm} BPM` : "–" }), h("span", { class: "small muted", text: fmtTime(A.duration) })),
      h("div", { class: "tgt" }, h("span", { class: "small muted", text: plan.from === "brief" ? "From its brief" : plan.from === "auto" ? "Best fit" : "Your choice" }), h("b", { text: `${plan.hz} Hz${plan.info ? ` · ${plan.info.name}` : ""}` }), h("span", { class: "small muted", text: `${plan.note}${plan.degree ? `, the ${plan.degree}` : ""}` }))),
    h("p", { class: "small", style: "margin:6px 0" }, `Retune ${sign}${Math.abs(s).toFixed(1)} cents to A4 = ${T.fmtHz(plan.aRefTarget)} Hz, so ${plan.note} rings at exactly ${plan.hz} Hz. Like nudging a tape's speed: ${Math.abs(plan.speedPercent).toFixed(2)}% ${s >= 0 ? "faster" : "slower"}${newBpm ? ` (${A.tempo.bpm} → ${newBpm} BPM)` : ""}, ${fmtTime(A.duration / plan.ratio)} long.${wantTone(it) ? ` Adds a soft ${plan.hz} Hz sine tone.` : ""}`),
    !plan.chordTone ? h("p", { class: "small warnline", text: `${plan.hz} Hz isn't close to a note of the home chord in ${plan.key}, so it lands on ${plan.note} (${plan.degree || "a passing note"}) with the smallest shift.` }) : null,
    unsure ? h("p", { class: "small muted", text: "This song is mostly drums or noise, so the tuning reading is less certain." }) : null,
    it.state === "tuning" ? h("div", { class: "meter", role: "progressbar", "aria-label": "Retuning" }, h("i", { style: `width:${Math.round(it.progress * 100)}%` })) : null,
    it.result ? h("p", { class: "small", style: "color:var(--ok)", text: `✓ ${it.result.saved === "folder" ? "Saved next to the original" : it.result.saved ? "Saved" : "Ready"}: ${it.result.name}. Checked: it now measures A4 = ${T.fmtHz(it.result.aRef)} Hz.` }) : null,
    h("div", { class: "row", style: "margin-top:6px" },
      h("button", { class: "btn sm soft", type: "button", "data-prev": "", "data-label": "▶ Before", "aria-pressed": "false", onclick: (e) => tunerPreview(it, "before", e.currentTarget) }, "▶ Before"),
      h("button", { class: "btn sm soft", type: "button", "data-prev": "", "data-label": "▶ After", "aria-pressed": "false", onclick: (e) => tunerPreview(it, "after", e.currentTarget) }, "▶ After"),
      h("button", { class: "btn sm primary", type: "button", disabled: it.state === "tuning" || tune.busy, onclick: () => tunerRender(it) }, it.state === "done" ? "Retune and save again" : `Retune to ${plan.hz} Hz and save`),
      h("button", { class: "btn sm ghost", type: "button", onclick: () => { tune.items = tune.items.filter((x) => x !== it); if (tune.cache?.id === it.id) tune.cache = null; renderTuner(); } }, "Remove"))];
}
function renderTuneItem(it) { const el = $(`#${it.id}`); if (el) put(el, TuneItem(it)); }
function renderTuner() { if (current() === "tuner") render(); }
function renderTunerBar() { const el = $("#tunebar"); if (el) put(el, TunerBar()); }
function TunerBar() {
  const ready = tune.items.filter((x) => x.analysis && x.state !== "tuning");
  if (!tune.items.length) return null;
  return h("div", { class: "row" },
    h("button", { class: "btn primary", type: "button", disabled: !ready.length || tune.busy, onclick: async () => { tune.busy = true; renderTunerBar(); for (const it of ready) await tunerRender(it, { quiet: true }); tune.busy = false; renderTunerBar(); toast(`Retuned ${ready.length} song${ready.length > 1 ? "s" : ""}`); } }, tune.busy ? "Retuning…" : `Retune all ${ready.length} and save`),
    h("button", { class: "btn ghost", type: "button", onclick: () => { tunerStopPreview(); tune.items = []; tune.cache = null; renderTuner(); } }, "Clear"));
}

function Tuner() {
  const input = h("input", { type: "file", id: "tuneFiles", multiple: true, accept: TUNE_ACCEPT, class: "sr", onchange: (e) => tunerAdd([...e.target.files].map((f) => ({ file: f, path: f.webkitRelativePath || f.name }))) });
  const folderIn = h("input", { type: "file", id: "tuneFolder", webkitdirectory: true, class: "sr", onchange: (e) => tunerAdd([...e.target.files].map((f) => ({ file: f, path: f.webkitRelativePath || f.name }))) });
  const drop = h("label", { class: "drop", for: "tuneFiles",
    ondragover: (e) => { e.preventDefault(); e.currentTarget.classList.add("over"); },
    ondragleave: (e) => e.currentTarget.classList.remove("over"),
    ondrop: async (e) => { e.preventDefault(); e.currentTarget.classList.remove("over"); tunerAdd(await filesFromDrop(e.dataTransfer)); } },
    h("b", { text: "Drop the songs Flow made" }), h("span", { text: "MP3s, a song folder or a whole album folder from the Conductor (its brief.json says which frequency each song wants)" }),
    h("span", { class: "btn sm primary", "aria-hidden": "true", text: "Choose files" }));
  const canDir = !IN_ARTIFACT && typeof globalThis.showDirectoryPicker === "function";
  return h("div", { class: "tuner" },
    h("h1", { text: "Solfeggio tuner" }),
    h("p", { class: "hint", style: "max-width:72ch", text: "Flow Music reads the tuning in your prompt as a wish, so a song can land a few cents off. The tuner listens to each song, measures exactly where its notes sit, then retunes it so its solfeggio note rings at exactly the frequency: 528 Hz means 528.0 Hz. Everything happens on this device; your music is never uploaded." }),
    input, folderIn, drop,
    h("div", { class: "row tunectl", style: "margin:10px 0;align-items:flex-end" },
      h("label", { class: "btn sm soft", for: "tuneFolder" }, "Choose a folder"),
      h("label", { class: "field" }, h("span", { text: "Frequency" }),
        h("select", { "aria-label": "Frequency", onchange: (e) => { tune.target = e.target.value; tune.items.forEach(renderTuneItem); } },
          [["brief", "From each song's brief (else best fit)"], ["auto", "Best fit for each song's key"], ...T.SOLFEGGIO.map((x) => [String(x.hz), `${x.hz} Hz · ${x.name}`])].map(([v, t]) => h("option", { value: v, selected: v === tune.target }, t)))),
      h("label", { class: "field" }, h("span", { text: "Soft tone" }),
        h("select", { "aria-label": "Soft sine tone", onchange: (e) => { tune.tone = e.target.value; tune.items.forEach(renderTuneItem); } },
          [["auto", "If its prompt asked for one"], ["on", "Add it to every song"], ["off", "No tone"]].map(([v, t]) => h("option", { value: v, selected: v === tune.tone }, t)))),
      canDir ? h("button", { class: "btn sm soft", type: "button", title: "Pick the folder you chose above (or the album folder): retuned files are saved next to the originals", onclick: async () => { try { tune.dir = await showDirectoryPicker({ id: "flowsmith-tuner", mode: "readwrite" }); toast(`Saving into “${tune.dir.name}”`); render(); } catch {} } }, tune.dir ? `Saving into “${tune.dir.name}”` : "Save next to the originals…") : null),
    h("p", { class: "small", id: "tuneStatus", text: tune.status }),
    h("div", { id: "tunebar" }, TunerBar()),
    tune.items.length ? h("ul", { class: "tunelist" }, tune.items.map((it) => h("li", { class: "card tuneitem", id: it.id }, TuneItem(it)))) : null,
    h("details", { class: "card", style: "margin-top:16px", open: !tune.items.length },
      h("summary", {}, h("b", { text: "How the tuner works" })),
      h("ol", { class: "helplist" },
        h("li", {}, "It finds the sharp peaks in the song's spectrum and measures how far they sit from standard tuning (A4 = 440 Hz), averaged across the whole song, to a fraction of a cent."),
        h("li", {}, "It hears the key (from which notes ring most) and the tempo (from the drum hits)."),
        h("li", {}, "It picks the note for the frequency: the home note, fifth or third of the key, as your prompt planned (or the nearest one), and works out the exact A4 that makes it ring true."),
        h("li", {}, "It retunes by varispeed with a high-quality filter, like nudging a tape's speed: pitch and tempo move together by the same tiny amount, and nothing else in the sound changes."),
        h("li", {}, "It checks its work: the saved file is measured again, and the new A4 is shown."),
        h("li", {}, "Solfeggio frequencies are a creative tuning choice with traditional intentions, not a medical treatment."))));
}

function StemHelp(open) {
  return h("details", { class: "card", style: "margin-top:16px", open },
    h("summary", {}, h("b", { text: "Why downloaded stems might not play right, and how to fix it" })),
    h("ol", { class: "helplist" },
      h("li", {}, h("b", { text: "You're looking inside the .zip. " }), "If Windows Explorer shows an Extract tab or \"Compressed Folder Tools\", the files haven't been unzipped. Opening one there only plays a temporary copy, and music apps can't open files inside a zip. Right-click the .zip, choose Extract All, then use the extracted folder. (This player opens the .zip as it is.)"),
      h("li", {}, h("b", { text: "Each stem is only one part. " }), "Bass, drums, other and vocals are meant to play together. On its own, \"other\" (everything that isn't vocals, drums or bass) can sound thin or odd. That's normal."),
      h("li", {}, h("b", { text: "Double-clicking plays them one at a time. " }), "A media player opens each file separately, so they never line up. Play them here, or put all four on separate tracks in a music app, every one starting at 0:00."),
      h("li", {}, h("b", { text: "Some apps can't open .m4a. " }), "Audacity needs the free FFmpeg library first (Edit > Preferences > Libraries). Windows \"N\" editions need Microsoft's Media Feature Pack to play .m4a. If an app still refuses, download WAV from Flow instead."),
      h("li", {}, h("b", { text: "A little bleed is normal. " }), "Stems are separated by AI, so you may hear a faint ghost of the vocal in \"other\" or a little hi-hat in the vocal."),
      h("li", {}, h("b", { text: "Browser. " }), "Chrome, Edge and Safari play .m4a. If a file won't decode here, try one of those.")),
    h("p", { class: "small muted", text: "In a music app (DAW): make a new project at the song's tempo, drag all four files onto separate tracks at bar 1, and they'll play in sync. Free options include Audacity and BandLab." }));
}

// ======================================================================
// SHARE
// ======================================================================
function ShareBody() {
  const canNative = !IN_ARTIFACT && typeof navigator.share === "function";
  return h("div", { class: "share" },
    h("img", { class: "qr", src: "assets/share/qr.svg", width: 168, height: 168, alt: "QR code that opens FLOWSMITH" }),
    h("div", {},
      h("p", { style: "margin-top:0", text: "Anyone can open this link on a phone or computer, no sign-up needed. They build prompts with the pads, and ask Claude by copy & paste with their own Claude app (or their own API key). Their songs stay on their own device." }),
      h("p", { class: "sharelink" }, h("a", { href: PUBLIC_URL, target: "_blank", rel: "noopener" }, PUBLIC_URL)),
      h("div", { class: "row" },
        h("button", { class: "btn sm primary", type: "button", onclick: () => copy(PUBLIC_URL, "Link copied") }, "Copy link"),
        canNative ? h("button", { class: "btn sm soft", type: "button", onclick: () => navigator.share({ title: "FLOWSMITH", text: "Prompt studio for Google Flow Music: type a few words, tap the pads, get the prompt.", url: PUBLIC_URL }).catch(() => {}) }, "Share…") : null),
      h("p", { class: "small muted", style: "margin-top:12px", text: IN_ARTIFACT
        ? "This page is the Claude version. To share it, use Claude's Share option for this page; people you share it with get their own private folders and use their own Claude plan."
        : "Point a phone camera at the code to open it there. On a phone, use Add to Home Screen to install it like an app." })));
}
function openShare() { dialog({ title: "Share FLOWSMITH", body: ShareBody() }); }
document.getElementById("shareBtn")?.addEventListener("click", openShare);

// ======================================================================
// SETUP
// ======================================================================
async function addLesson(l) {
  await S.storeReady;
  S.lessons.items = [{ id: newId("l"), createdAt: new Date().toISOString(), ...l }, ...(S.lessons.items || [])].slice(0, 200);
  await S.store.putDoc("lessons", S.lessons);
}
async function saveSettings() { await S.storeReady; await S.store.putDoc("settings", S.settings); updateChrome(); }

function Setup() {
  const st = S.settings;
  const b = backendFor();
  const sel = (label, value, opts, on, hint) => h("label", { class: "field" }, h("span", { text: label }), h("select", { onchange: async (e) => { on(e.target.value); await saveSettings(); render(); } }, opts.map(([v, t]) => h("option", { value: v, selected: v === value }, t))), hint ? h("span", { class: "small", text: hint }) : null);
  const modes = [["auto", "Automatic (best available)"], ["claude", "My Claude account (inside Claude)"], ...(IN_ARTIFACT ? [] : [["api", "Anthropic API key"]]), ["bridge", "Copy & paste with the Claude app"], ["offline", "Offline only (no Claude)"]];
  const today = S.traces.days?.[new Date().toISOString().slice(0, 10)] || { calls: 0, ok: 0, fail: 0, ms: 0, costUsd: 0 };
  const L = statusLight(S.traces, st);
  const pending = (S.lessons.items || []).filter((l) => l.status === "pending");
  const approved = (S.lessons.items || []).filter((l) => l.status === "approved");
  const own = h("input", { type: "text", placeholder: "Write your own rule, e.g. Keep intros under 8 bars" });
  return h("div", {},
    h("h1", { style: "margin-bottom:14px", text: "Setup" }),
    h("div", { class: "setup" },
      h("section", { class: "card", style: "grid-column:1/-1" }, h("h2", { text: "Share FLOWSMITH" }), ShareBody()),
      h("section", { class: "card", id: "conductor-setup", style: "grid-column:1/-1" }, h("h2", { text: "Agent orchestration: the Resonara Conductor" }),
        h("p", { class: "small", text: "Studio → Agent orchestration plans a whole album and can make it in Flow Music for you: the Resonara Conductor (a small extension for Microsoft Edge or Google Chrome on your computer) pastes each song's prompt into Flow Music, waits for both takes and downloads them as MP3s." }),
        h("div", { id: "condstatus" }, ConductorLine()),
        h("ol", { class: "small steps" },
          h("li", {}, h("a", { href: CONDUCTOR_ZIP_URL, target: "_blank", rel: "noopener" }, "Download the Conductor (zip)"), ", then right-click it and choose Extract All."),
          h("li", {}, "In Edge open ", h("code", { text: "edge://extensions" }), " (in Chrome ", h("code", { text: "chrome://extensions" }), ") and switch on Developer mode."),
          h("li", {}, "Press Load unpacked and choose the extracted resonara-conductor folder. Pin it from the puzzle-piece menu so you can see it."),
          h("li", {}, "Edge Settings → Downloads: switch off “Ask me what to do with each download”, so every MP3 saves straight into its album folder."),
          h("li", {}, "Open FLOWSMITH's public link → Studio → Agent orchestration. When the Flow Music window opens, log in if it asks. If Edge asks whether Flow Music may download several files, choose Allow.")),
        h("p", { class: "small muted", text: "Where things land: Downloads › Flow Music Albums › <album> › 01 - <song> (take 1 and take 2 as MP3, prompt.txt, brief.json, links.txt), plus album.txt and receipts.jsonl for each album. If the Conductor can't find a button on Flow Music, it asks you to click it once and remembers it." }),
        h("p", { class: "small muted", text: "Fair use: automating clicks on Flow Music may go against its terms. The Conductor works one song at a time at a human pace, only while you watch, with a daily limit (40 prompts), and pauses the moment Flow mentions credits or limits. It never touches your sign-in." })),
      h("section", { class: "card" }, h("h2", { text: "Claude connection" }),
        h("p", { class: "small" }, "Now using: ", h("b", { text: BACKEND_LABEL[b] })),
        IN_ARTIFACT ? h("p", { class: "small muted", text: S.ai.sample && !S.ai.sampleBlocked ? "Inside Claude, FLOWSMITH asks Claude with your own Claude account. The first time, Claude asks you to allow it." : "Claude access isn't available in this view. Copy & paste with the Claude app still works." })
          : h("p", { class: "small muted", text: "Outside Claude, connect with an Anthropic API key (pay per use, from console.anthropic.com) or use copy & paste with your Claude app (free with your plan)." }),
        sel("How to reach Claude", st.aiMode, modes, (v) => { st.aiMode = v; }),
        IN_ARTIFACT ? sel("Quality", st.tier, [["default", "Balanced"], ["complex", "Best (slower)"], ["quick", "Fast"]], (v) => { st.tier = v; }) : null,
        !IN_ARTIFACT ? h("div", { style: "display:grid;gap:10px;margin-top:10px" },
          h("label", { class: "field" }, h("span", { text: "Anthropic API key (stays on this device, never synced or exported)" }), h("input", { type: "password", value: S.apiKey, autocomplete: "off", placeholder: "sk-ant-…", onchange: (e) => { S.apiKey = e.target.value.trim(); ls.set("flowsmith.apiKey", S.apiKey); updateChrome(); toast(S.apiKey ? "Key saved on this device" : "Key removed"); } })),
          sel("Model", st.apiModel, API_MODELS.map((m) => [m.id, m.label]), (v) => { st.apiModel = v; }),
          sel("Effort", st.apiEffort, [["low", "Low"], ["medium", "Medium"], ["high", "High"]], (v) => { st.apiEffort = v; }, "Higher effort thinks longer and costs more.")) : null,
        h("label", { class: "field", style: "margin-top:10px" }, h("span", { text: "Daily limit on Claude calls (0 = no limit)" }), h("input", { type: "number", min: 0, max: 1000, value: st.dailyCap, onchange: async (e) => { st.dailyCap = Math.max(0, parseInt(e.target.value, 10) || 0); await saveSettings(); } })),
        h("label", { class: "row small", style: "margin-top:10px" }, h("input", { type: "checkbox", checked: st.claudeCritic, onchange: async (e) => { st.claudeCritic = e.target.checked; await saveSettings(); } }), "Ask Claude to review every prompt it writes (uses more)"),
        h("label", { class: "row small" }, h("input", { type: "checkbox", checked: st.autoLesson, onchange: async (e) => { st.autoLesson = e.target.checked; await saveSettings(); } }), "Suggest a lesson when I rate a song")),

      h("section", { class: "card" }, h("h2", { text: "Lessons" }),
        h("p", { class: "small muted", text: "Rules added to every prompt Claude writes. New ones from Claude wait here until you approve them." }),
        pending.length ? h("h3", { text: `Waiting for you (${pending.length})` }) : null,
        pending.map((l) => h("div", { class: "lesson" }, h("b", { text: l.text }), h("div", { class: "small muted", text: `For ${l.scope || "all songs"}. ${l.evidence || ""}` }),
          h("div", { class: "row", style: "margin-top:6px" }, h("button", { class: "btn sm primary", onclick: () => setLesson(l.id, "approved") }, "Approve"), h("button", { class: "btn sm soft", onclick: () => setLesson(l.id, "rejected") }, "Reject")))),
        h("h3", { style: "margin-top:10px", text: `In use (${approved.length})` }),
        approved.length ? approved.map((l) => h("div", { class: "lesson row", style: "justify-content:space-between" }, h("span", { text: l.text }), h("button", { class: "btn sm ghost", onclick: () => setLesson(l.id, "rejected") }, "Remove"))) : h("p", { class: "small muted", text: "None yet." }),
        h("div", { class: "row", style: "margin-top:8px" }, own, h("button", { class: "btn sm soft", onclick: async () => { if (own.value.trim()) { await addLesson({ text: own.value.trim(), scope: "all songs", evidence: "Written by you", status: "approved" }); render(); } } }, "Add rule"))),

      h("section", { class: "card" }, h("h2", { text: "Usage and status" }),
        h("p", {}, h("span", { class: "led " + L.color, style: "display:inline-block;margin-right:8px" }), L.text),
        h("table", { class: "tbl" }, h("tbody", {},
          h("tr", {}, h("td", { text: "Claude calls today" }), h("td", { class: "num", text: `${today.calls}${st.dailyCap ? ` of ${st.dailyCap}` : ""}` })),
          h("tr", {}, h("td", { text: "Worked / failed" }), h("td", { class: "num", text: `${today.ok} / ${today.fail}` })),
          h("tr", {}, h("td", { text: "Average wait" }), h("td", { class: "num", text: today.calls ? `${(today.ms / today.calls / 1000).toFixed(1)} s` : "–" })),
          today.costUsd ? h("tr", {}, h("td", { text: "API cost today (estimate)" }), h("td", { class: "num", text: `$${today.costUsd.toFixed(3)}` })) : null)),
        (S.traces.recent || []).length ? h("details", { style: "margin-top:8px" }, h("summary", { class: "small" }, "Recent calls"),
          h("div", { class: "scroll" }, h("table", { class: "tbl" }, h("thead", {}, h("tr", {}, ["When", "Agent", "How", "Result", "Time"].map((t) => h("th", { text: t })))),
            h("tbody", {}, S.traces.recent.slice(0, 20).map((t) => h("tr", {}, h("td", { text: new Date(t.ts).toLocaleTimeString() }), h("td", { text: AGENTS[t.agent]?.label || t.agent }), h("td", { text: t.backend }), h("td", { text: t.ok ? "ok" : t.err || "failed" }), h("td", { class: "num", text: `${(t.ms / 1000).toFixed(1)} s` }))))))) : null),

      h("section", { class: "card" }, h("h2", { text: "Your songs and backup" }),
        h("p", { class: "small", text: S.store ? S.store.label : "Opening storage…" }),
        h("p", { class: "small muted", text: `${S.songs.length} song folders.` }),
        h("div", { class: "row" },
          h("button", { class: "btn sm soft", onclick: async () => copy(JSON.stringify(await exportAll(S.store, S.songs)), "Backup copied") }, "Copy backup"),
          !IN_ARTIFACT ? h("button", { class: "btn sm soft", onclick: downloadBackup }, "Download backup") : null,
          h("button", { class: "btn sm soft", onclick: importDialog }, "Restore / import")),
        h("div", { class: "row", style: "margin-top:8px" },
          h("button", { class: "btn sm soft", onclick: exportFlowPrompts }, "Export as a FLOW MUSIC prompts folder"),
          h("button", { class: "btn sm soft", onclick: exportResonaraLibrary }, "Export for Resonara Studio")),
        h("p", { class: "small muted", text: "Use a backup to move songs between the Claude version and the standalone app. The API key is never included." })),

      h("section", { class: "card" }, h("h2", { text: "Install" }),
        InstallBits(),
        h("p", { class: "small muted", text: "On iPhone or iPad (standalone app): open it in Safari, tap Share, then Add to Home Screen. On Android: Chrome menu, Install app." })),

      h("section", { class: "card" }, h("h2", { text: "About" }),
        h("p", { class: "small", text: `FLOWSMITH ${VERSION}. A prompt studio for Google Flow Music. Not made by or affiliated with Google.` }),
        h("p", { class: "small" }, "Public link: ", h("a", { href: PUBLIC_URL, target: "_blank", rel: "noopener" }, "namastegeitz.github.io/Eddie-G/flowsmith"), " · Claude version: ", h("a", { href: ARTIFACT_URL, target: "_blank", rel: "noopener" }, "open in Claude")),
        h("p", { class: "small muted", text: "No ads, no tracking. Nothing you type leaves your device except what you send to Claude." }),
        h("p", { class: "small muted", text: "Works with Resonara Studio: songs and albums export as its Song Brief JSON and library folders (prompt.txt + brief.json), and your FLOW MUSIC prompts folder imports into Library → My snippets." }),
        h("p", { class: "small" }, "Flow Music: ", h("a", { href: E.FLOW_URL, target: "_blank", rel: "noopener" }, "flowmusic.app"), " · Google Labs: ", h("a", { href: E.LABS_URL, target: "_blank", rel: "noopener" }, "labs.google")),
        h("p", { class: "small muted", text: `${S.cat.chips.length} sound buttons · ${(S.beats.patterns || []).length} beats · ${(S.recipes.recipes || []).length} recipes · ${[...(S.flow.sections || []), ...(S.learn.sections || [])].reduce((n, s) => n + (s.articles || []).length, 0)} lessons` }))));
}

function InstallBits() {
  const out = [];
  const d = S.ai.desk;
  if (d && !d.fs) {
    const btn = h("button", { class: "btn sm primary", hidden: true, onclick: () => d.install.request().then((r) => toast(r === "installed" ? "Installing as a desktop app" : "Not installed")).catch(() => toast("Couldn't install here")) }, "Install as a desktop app");
    d.install.state().then((s) => { btn.hidden = s !== "available"; if (s === "installed") btn.replaceWith(h("p", { class: "small", text: "Installed as a desktop app on this computer." })); }).catch(() => {});
    out.push(btn);
  }
  if (S.installEvt) out.push(h("button", { class: "btn sm primary", onclick: async () => { S.installEvt.prompt(); S.installEvt = null; } }, "Install the app"));
  if (!out.length) out.push(h("p", { class: "small", text: IN_ARTIFACT ? "Open this page in the Claude desktop app to install it as its own app. On phones it opens in the Claude app." : "If your browser offers it, use its Install option." }));
  return out;
}

async function setLesson(id, status) {
  S.lessons.items = S.lessons.items.map((l) => (l.id === id ? { ...l, status } : l));
  await S.store.putDoc("lessons", S.lessons); render();
}

async function downloadBackup() {
  const data = await exportAll(S.store, S.songs);
  const a = h("a", { href: URL.createObjectURL(new Blob([JSON.stringify(data, null, 1)], { type: "application/json" })), download: `flowsmith-backup-${new Date().toISOString().slice(0, 10)}.json` });
  document.body.append(a); a.click(); a.remove();
}

function importDialog() {
  const ta = h("textarea", { rows: 8, placeholder: "Paste a FLOWSMITH backup here, or pick a file" });
  const file = h("input", { type: "file", accept: "application/json,.json", onchange: async (e) => { const f = e.target.files[0]; if (f) ta.value = await f.text(); } });
  dialog({ title: "Restore or import songs", body: h("div", {}, file, h("div", { style: "height:8px" }), ta, h("p", { class: "small muted", text: "Songs already here are kept; matching ones are skipped." })),
    actions: [{ label: "Cancel", value: null }, { label: "Import", primary: true, onClick: async () => {
      try { const r = await importAll(S.store, JSON.parse(ta.value), new Set(S.songs.map((s) => s.id))); S.lessons = await S.store.getDoc("lessons", { items: [] }); S.snippets = await S.store.getDoc("snippets", { items: [] }); prompter.reset(); toast(`Imported ${r.added} songs${r.skipped ? `, skipped ${r.skipped}` : ""}${r.prompter ? `, ${r.prompter} Prompter songs` : ""}${r.crew ? `, ${r.crew} crew rounds` : ""}`); render(); return true; }
      catch (e) { toast(e.message || "That backup couldn't be read"); return false; } } }] });
}

// ======================================================================
// PROMPTER (#prompter): intake → intent → Flow-ready packs, five-album tracker, queue, release, skills
// ======================================================================
/** "Open in Studio": the pack's genre pad, mood, instruments, BPM, key and lyrics, ready to tweak. */
function openPackInStudio(pack, intake = "") {
  S.st = { ...studioStateOf(pack, prompter.P || null, intake), solfeggio: S.st.solfeggio, depth: S.st.depth };
  S.st.appliedQuery = S.st.query;
  S.out = { ...blankOut(), title: pack.title, prompt: pack.prompt, lyrics: pack.lyrics || "", source: "prompter" };
  S.edit = null; S.albumOut = null;
  saveDraft(); location.hash = "#studio";
  toast("Opened in Studio. Save it to keep it with your songs.");
}
const prompter = createPrompter({
  h, put, $, toast, dialog, confirmBox, copy, cleanCopy, getJson, reportError, busyBar, ls, micButton,
  rerender: () => { if (current() === "prompter") render(); },
  storeReady: () => S.storeReady, catalog: () => S.cat,
  callAgent: (agent, payload, o) => callAgent(agent, payload, o),
  openInStudio: (pack, intake) => openPackInStudio(pack, intake),
  addLesson: (text, evidence) => addLesson({ text, evidence, scope: "Prompter", status: "approved", source: "prompter" }),
  usedFolders: () => ls.get("flowsmith.runs", []).map((r) => r.folder),
  conductor: { canRun: () => S.cond.present && !IN_ARTIFACT, run: (job) => runJobInFlow(job), copy: (job) => copyJobText(job) },
  runPanel: () => RunPanel(), saveFile: (name, data) => saveFile(name, data), inArtifact: IN_ARTIFACT,
  recordOps: (list) => recordOps(list),
});

// ======================================================================
// DASHBOARD (#dashboard): the operations log as albums, songs, activity, credits (assets/js/ops-ui.js)
// Sources: Ed's seed report, FLOWSMITH's own events (list "ops-events"), and, once Ed opens his phone link
// (#dashboard&relay=...&view=...), the filer's status and events from the relay (read-only).
// ======================================================================
const dash = { el: null, ui: null, listeners: new Set() };
/** Append events to FLOWSMITH's own operations log (hash-chained), then tell the dashboard. */
async function recordOps(list) {
  try {
    const store = await S.storeReady;
    const items = (await getList(store, "ops-events")).items || [];
    for (const e of list) items.push(await O.seal(items, O.makeEvent(e.type, { source: "flowsmith", ...e })));
    await putList(store, "ops-events", items.slice(-5000));
    for (const fn of dash.listeners) fn();
  } catch (e) { console.warn("ops log", e); }
}
function takeRelayLink() {
  const parts = (location.hash || "").slice(1).split("&");
  if (parts[0] !== "dashboard" || parts.length < 2) return;
  const q = new URLSearchParams(parts.slice(1).join("&"));
  const relay = q.get("relay") || "", view = q.get("view") || "";
  if (/^https:\/\/[a-z0-9.-]+\.supabase\.co\/functions\/v1\/[a-z0-9-]+$/i.test(relay) && /^[A-Za-z0-9_-]{20,}$/.test(view)) {
    ls.set("flowsmith.relayView", { relay, view, at: new Date().toISOString() });
    toast("Linked to your computer's filer (read-only). This phone now shows it live.");
  }
  history.replaceState(null, "", "#dashboard"); // the key doesn't stay in the address bar
}
const dashSource = {
  async load() {
    const [xm, seed] = await Promise.all([getJson("data/christmas-albums.json"), getJson("data/ops-seed.json").catch(() => ({ events: [] }))]);
    await prompter.ensure().catch(() => null);
    const tr = prompter.tracker;
    const extra = new Map((xm.albums || []).map((a) => [a.no, (tr?.tracks || []).filter((t) => t.xmas?.album === a.no && t.title).map((t) => ({ no: t.slot, title: t.title }))]));
    const store = await S.storeReady;
    const mine = (await getList(store, "ops-events")).items || [];
    let filer = null, remote = null, relayEvents = [];
    const link = ls.get("flowsmith.relayView", null);
    if (link) {
      try {
        const get = (p) => fetch(`${link.relay}${p}`, { headers: { authorization: `Bearer ${link.view}` }, cache: "no-store" }).then((r) => (r.ok ? r.json() : Promise.reject(new Error(r.status === 401 ? "the phone link was switched off: make a new one on the computer" : `relay answered ${r.status}`))));
        const [st, ev] = await Promise.all([get("/v1/view/status"), get("/v1/view/events")]);
        const d = st.devices?.[0];
        if (d) {
          const sm = d.summary || {};
          filer = { ...sm, on: d.state === "connected" && sm.on !== false, heartbeatAt: d.lastSync || sm.heartbeatAt, unsorted: [], maybe: [], unsortedCount: (sm.unsorted || 0) + (sm.maybe || 0) };
          remote = { state: d.state, lastSync: d.lastSync };
        }
        relayEvents = ev.events || [];
      } catch (e) { remote = { state: "offline", problem: e.message }; }
    }
    return { catalog: O.catalogFrom(xm, extra), events: O.mergeEvents(O.seedFrom(seed), mine, relayEvents), filer, remote };
  },
  subscribe(fn) {
    dash.listeners.add(fn);
    const t = setInterval(() => { if (current() === "dashboard" && !document.hidden) fn(); }, 20000);
    const vis = () => { if (!document.hidden && current() === "dashboard") fn(); };
    document.addEventListener("visibilitychange", vis);
    return () => { dash.listeners.delete(fn); clearInterval(t); document.removeEventListener("visibilitychange", vis); };
  },
  // FLOWSMITH can't reach the computer directly: these become small message files the filer reads from Downloads
  async message(kind, body) {
    const msg = FL.makeMessage(kind, body);
    return saveFile(FL.messageName(kind), new Blob([JSON.stringify(msg, null, 2)], { type: "application/json" }));
  },
  openRelease: () => { location.hash = "#prompter"; },
};
function Dashboard() {
  takeRelayLink();
  if (!dash.el) {
    dash.el = h("div", { class: "dashwrap" });
    dash.ui = createDashboard({ mount: dash.el, source: dashSource, mode: "flowsmith" });
    dash.ui.start();
  } else dash.ui.refresh();
  return dash.el;
}

const atlas = createAtlas({
  h, put, $, toast, dialog, copy, saveFile, getJson, ls,
  storeReady: () => S.storeReady, catalog: () => S.cat, songs: () => S.songs, sortedSongs: () => sortedSongs(),
  openSongId: () => S.openId, limit: () => S.lib.limit, more: (total, rerender) => more(total, rerender),
  latestVersions: async (songs) => { await S.storeReady; return latestVersions(songs); },
  loadPrompt: (o) => loadAtlasPrompt(o),
  addToStudio: (text) => { addToStudioNotes(text, "Spark added to the Studio notes"); if (current() !== "studio") location.hash = "#studio"; },
  addSnippet: (title, text, group) => addSnippet(title, text, group),
  addNext: async (songId, item) => {
    await S.storeReady;
    const song = S.songs.find((s) => s.id === songId); if (!song) return false;
    await updateNext(song, [{ ...item, id: newId("n"), createdAt: new Date().toISOString(), used: false }, ...(song.next || [])]);
    return true;
  },
  openSong: (id) => { openSong(id); if (current() !== "songs") location.hash = "#songs"; else render(); },
  showLibraryTab: (tab) => { S.lib.tab = tab; S.lib.q = ""; S.lib.limit = 60; if (current() !== "library") location.hash = "#library"; else render(); },
  clearSearch: () => { S.lib.q = ""; S.lib.limit = 60; render(); },
});

// expose a tiny hook for tests
globalThis.__flowsmith = { S, E, buildRequest, player, stems, prompter, atlas };
boot();
