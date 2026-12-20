// FLOWSMITH Prompter screen (#prompter): Intake → one-line intent → one question at most → Flow-ready packs;
// the five-album tracker (slots, statuses, versions, refine), the generation queue (copy blocks, Conductor),
// the Crew (crew-ui.js: focus-group rounds, agents tasking agents, standards, the daily practice),
// the free-release checklist and the skills ledger. Logic lives in prompter.js; this file is the UI.
// The app passes its helpers in (createPrompter(ctx)), so nothing here imports app.js.
import * as E from "./engine.js";
import * as Pm from "./prompter.js";
import * as C from "./conductor.js";
import { putList, getList } from "./store.js";
import { createCrew } from "./crew-ui.js";
import * as X_ from "./christmas.js";
import * as R from "./review.js";
import * as Rl from "./release.js";
import { zipStore } from "./stems.js";

const TABS = [["intake", "Intake"], ["christmas", "Christmas"], ["albums", "Albums"], ["queue", "Queue"], ["review", "Review"], ["crew", "Crew"], ["release", "Release"], ["skills", "Skills"]];
const MODES = [["one", "One song"], ["batch", "Album batch"], ["five", "Five decors"]];

export function createPrompter(ctx) {
  const { h, put, $, toast, dialog, confirmBox, copy, cleanCopy, getJson, reportError, busyBar, ls } = ctx;
  const Q = {
    P: null, tracker: null, ready: null, error: "", firstRun: false,
    tab: ls.get("flowsmith.prompter.tab", "intake"),
    text: "", patch: {}, intent: null, mode: "one", seed: 0, forceAlbum: null, forceSlot: null, batchAlbum: null, count: null,
    results: [], built: false,
    open: { album: "folk", track: null, n: null, cmp: false }, feedback: "",
    X: null, RP: null, xError: "", xmas: +ls.get("flowsmith.prompter.xmas", 0) || 0, paste: "", parsed: null,
    review: null, filed: null, filing: false,
  };
  const rerender = () => ctx.rerender();
  const P = () => Q.P;
  const T = () => Q.tracker;
  const settings = () => ({ ...Pm.DEFAULT_SETTINGS, ...(Q.tracker?.settings || {}) });
  const opts = () => ({ catalog: ctx.catalog(), settings: settings() });
  const albumName = (id) => Q.tracker?.albumNames?.[id] || Q.P.albumById.get(id)?.title || id;
  const shortName = (id) => Q.tracker?.albumNames?.[id] || Q.P.albumById.get(id)?.short || id;
  const statusLabel = (id) => Q.P.statusById.get(id)?.label || id;

  // ---------- load + save ----------
  function ensure() {
    if (Q.ready) return Q.ready;
    Q.ready = (async () => {
      const [pj, sj, xj, rj] = await Promise.all([getJson("data/prompter.json"), getJson("data/prompter-seeds.json"), getJson("data/christmas-albums.json").catch((e) => { Q.xError = `The Christmas albums didn't load: ${e.message}`; return null; }), getJson("data/release-plan.json").catch(() => null)]);
      Q.P = Pm.loadPrompter(pj);
      if (xj) Q.X = X_.loadChristmas(xj);
      if (rj) Q.RP = Rl.loadReleasePlan(rj);
      const store = await ctx.storeReady();
      const doc = await store.getDoc("prompter", null);
      if (doc && doc.kind === "flowsmith.prompter") {
        Q.tracker = { ...Pm.blankTracker(Q.P), ...doc, tracks: (await getList(store, "prompter-tracks")).items };
      } else {
        Q.tracker = await Pm.seedTracker(Q.P, sj, opts());
        Q.firstRun = true;
        await save();
      }
      restoreDraft();
    })().catch((e) => { Q.error = `Couldn't open the Prompter: ${e.message}`; Q.ready = null; });
    return Q.ready;
  }
  let saving = Promise.resolve();
  function save() {
    const tr = Q.tracker; if (!tr) return saving;
    tr.updatedAt = new Date().toISOString();
    const { tracks, ...meta } = JSON.parse(JSON.stringify(tr));
    saving = saving.then(async () => { const store = await ctx.storeReady(); await putList(store, "prompter-tracks", tracks); await store.putDoc("prompter", meta); })
      .catch((e) => toast(`Couldn't save the Prompter: ${e.message}`));
    return saving;
  }
  function saveDraft() { ls.set("flowsmith.prompter.draft", { text: Q.text, patch: Q.patch, mode: Q.mode, seed: Q.seed, forceAlbum: Q.forceAlbum, forceSlot: Q.forceSlot, batchAlbum: Q.batchAlbum, count: Q.count, built: Q.built }); }
  function restoreDraft() {
    const d = ls.get("flowsmith.prompter.draft", null);
    if (d) Object.assign(Q, { text: d.text || "", patch: d.patch || {}, mode: d.mode || "one", seed: d.seed || 0, forceAlbum: d.forceAlbum || null, forceSlot: d.forceSlot || null, batchAlbum: d.batchAlbum || null, count: d.count || null });
    reread();
    if (d?.built && Q.text.trim()) build({ quiet: true });
  }
  /** Reset after an import (the data changed under us). */
  function reset() { Q.ready = null; Q.tracker = null; Q.results = []; crew.reset(); }
  /** From the Crew: put the next song's words in the Intake box. */
  function startIntake(text) {
    Object.assign(Q, { text: String(text || ""), patch: {}, results: [], forceAlbum: null, forceSlot: null, built: false, tab: "intake" });
    ls.set("flowsmith.prompter.tab", "intake");
    reread(); saveDraft(); rerender();
    setTimeout(() => { const el = $("#intake"); if (el) { el.focus(); el.scrollIntoView({ behavior: "smooth", block: "center" }); } }, 40);
    toast("The next song's words are in the Intake. Edit them, then build.");
  }

  // ---------- intake ----------
  function reread() {
    if (!Q.P) return;
    let it = Pm.comprehend(Q.text, Q.P, { settings: settings(), album: Q.forceAlbum });
    if (Object.keys(Q.patch).length) it = Pm.correct(it, Q.patch, Q.P, settings());
    Q.intent = it;
  }
  function applyPatch(patch) {
    Q.patch = { ...Q.patch, ...patch };
    if ("album" in patch) Q.forceAlbum = null;
    reread();
    if (Q.results.length) build({ quiet: true }); else saveDraft();
    rerender();
  }
  function build({ quiet = false } = {}) {
    reread();
    const it = Q.intent, P_ = Q.P, o = opts();
    const used = Pm.titlesInUse(T());
    if (Q.mode === "one") {
      const continues = Pm.continuityFor(T(), P_, { album: it.album });
      Q.results = [{ pack: Pm.buildPack(it, P_, { ...o, continues, used, seed: Q.seed }), seed: Q.seed }];
    } else if (Q.mode === "five") {
      const continues = Pm.continuityFor(T(), P_);
      Q.results = Pm.fiveDecors(it, P_, { ...o, continues, used, seed: Q.seed }).map((pack) => ({ pack, seed: Q.seed }));
    } else {
      const album = Q.batchAlbum || it.album;
      const free = Pm.slotsOf(T(), album) - Pm.albumTracks(T(), album).length;
      const count = Q.count || Math.max(1, Math.min(free > 0 ? free : Pm.SLOT_RANGE[0], 20));
      const b = Pm.batchAlbum(it, P_, { ...o, album, count, continues: Pm.continuityFor(T(), P_, { album }), used, seed: Q.seed });
      Q.results = b.tracks.map((t) => ({ pack: t.pack, n: t.n, role: t.roleLabel }));
    }
    Q.built = true;
    saveDraft();
    if (!quiet) { rerender(); setTimeout(() => $("#packs")?.scrollIntoView({ behavior: "smooth", block: "start" }), 30); }
  }
  async function place(r) {
    try {
      const t = Pm.placeTrack(T(), { album: r.pack.album, slot: Q.forceSlot && Q.forceAlbum === r.pack.album ? Q.forceSlot : null, title: r.pack.title, intake: Q.text, status: "seed" });
      await Pm.addVersion(t, r.pack, { source: r.pack.source || "engine", changeNote: r.pack.source === "claude" ? "First pack, polished by Claude" : "First pack from the intake" });
      Pm.enqueue(T(), t.id);
      r.placed = t.id;
      if (Q.forceSlot) { Q.forceSlot = null; Q.forceAlbum = null; }
      await save();
      return t;
    } catch (e) { if (e.code === "full") toast(`${shortName(r.pack.album)} is full (20 songs). Free a slot in Albums first.`); else reportError(e); return null; }
  }
  async function placeOne(r) {
    const t = await place(r); if (!t) return;
    rerender();
    toast(`Added to ${shortName(t.album)} #${t.slot} and queued`, { label: "Open", run: () => openTrack(t.id) });
  }
  async function placeAll() {
    let n = 0;
    for (const r of Q.results) { if (r.placed) continue; const t = await place(r); if (!t) break; n++; }
    rerender();
    if (n) toast(`${n} song${n > 1 ? "s" : ""} added to ${shortName(Q.results[0].pack.album)} and queued`);
  }
  function anotherTake(r, i) {
    if (Q.mode === "one" || Q.mode === "batch") { Q.seed++; build(); return; }
    // five decors: a new take of just this album's pack
    const it = Pm.correct(Q.intent, { album: r.pack.album }, Q.P, settings());
    if (r.pack.album !== settings().bibleAlbum && !Q.intent.sacred) it.sacred = false;
    const seed = (r.seed || 0) + 1;
    Q.results[i] = { pack: Pm.buildPack(it, Q.P, { ...opts(), continues: Pm.continuityFor(T(), Q.P), used: Pm.titlesInUse(T()), seed }), seed };
    rerender();
  }
  async function polish(r) {
    try {
      const out = await ctx.callAgent("packer", { draft: r.pack, intent: Q.intent, P: Q.P, intake: Q.text }, { label: "Pack writer is polishing the pack…" });
      r.pack = out; r.polished = true; rerender(); toast("Claude polished the pack. The checks ran again.");
    } catch (e) { reportError(e); }
  }

  // ---------- tracker actions ----------
  const trackById = (id) => T().tracks.find((t) => t.id === id);
  function openTrack(id) {
    const t = trackById(id); if (!t) return;
    Q.tab = "albums"; ls.set("flowsmith.prompter.tab", "albums");
    Q.open = { album: t.album, track: t.id, n: null, cmp: false };
    if (location.hash !== "#prompter") location.hash = "#prompter"; else rerender();
    setTimeout(() => $("#trackpanel")?.scrollIntoView({ behavior: "smooth", block: "start" }), 40);
  }
  async function writeSeed(t) {
    const it = Pm.comprehend(t.intake || t.title, Q.P, { settings: settings(), album: t.album, title: /^Song \d+$/.test(t.title) ? null : t.title });
    const pack = Pm.buildPack(it, Q.P, { ...opts(), continues: Pm.continuityFor(T(), Q.P, { album: t.album, excludeId: t.id }), used: Pm.titlesInUse(T(), t.id) });
    await Pm.addVersion(t, pack, { changeNote: "First pack from the seed's words" });
    Pm.enqueue(T(), t.id);
    save(); rerender(); toast(`v1 written for “${t.title}” and queued`);
  }
  async function refineTrack(t, text, withClaude) {
    text = String(text || "").trim();
    if (!text) { toast("Say what you heard first: more wild, lift the chorus, slower…"); return; }
    const cur = Pm.packOf(t);
    const lyricalAlbum = settings().bibleAlbum !== "folk" ? "folk" : "electronic";
    const r = Pm.refine(cur, text, Q.P, { ...opts(), used: Pm.titlesInUse(T(), t.id), lyricalAlbum });
    let pack = r.pack, changeNote = r.changeNote, skill = r.skill, source = "engine";
    if (r.needsClaude && !withClaude) { toast(r.changeNote); return; }
    if (withClaude) {
      try {
        const out = await ctx.callAgent("refiner", { draft: r.needsClaude ? cur : r.pack, current: cur, feedback: text, P: Q.P }, { label: "Refiner is rewriting from your notes…" });
        pack = out; changeNote = out.changeNote || changeNote; skill = out.skill || skill; source = "claude";
      } catch (e) { reportError(e); return; }
    }
    if (pack.album !== t.album) {
      const slot = Pm.freeSlot(T(), pack.album);
      if (!slot) { toast(`${shortName(pack.album)} is full, so this change can't move the song there.`); return; }
      const ok = await confirmBox("Move this song?", `“${text}” makes it ${Q.P.albumById.get(pack.album).lyrical ? "a song with words" : "an instrumental"}, so it moves from ${shortName(t.album)} #${t.slot} to ${shortName(pack.album)} #${slot}. Its versions come with it.`, "Move it");
      if (!ok) return;
      t.album = pack.album; t.slot = slot; Q.open.album = pack.album;
    }
    const v = await Pm.addVersion(t, pack, { source, changeNote, feedback: text, learned: skill });
    if (skill) Pm.proposeSkill(T(), { name: skill, evidence: `${t.title} v${v.n}: “${text}”`, trackId: t.id, n: v.n });
    if (Pm.STATUS_IDS.indexOf(t.status) >= 2) t.status = "prompted"; // a new prompt needs a new generation
    Pm.enqueue(T(), t.id);
    Q.open.n = null; Q.feedback = "";
    save(); rerender();
    toast(`v${v.n} saved and queued: ${changeNote}`);
  }
  async function pasteOriginal(t) {
    const A = Q.P.albumById.get(t.album);
    const title = h("input", { type: "text", value: t.title, "aria-label": "Title" });
    const pr = h("textarea", { rows: 7, placeholder: "Your original Flow Music prompt", "aria-label": "Your original prompt" });
    const ly = A.lyrical ? h("textarea", { rows: 7, placeholder: "Lyrics:\n[Verse 1]\n…", "aria-label": "Your original lyrics" }) : null;
    const v = await dialog({ title: "Paste your original", body: h("div", { class: "form" },
      h("p", { class: "small", text: "Your own words, saved exactly as a new version. Refining it later keeps your words and changes only tempo, key and notes." }),
      h("label", { class: "field" }, h("span", { text: "Title" }), title), h("label", { class: "field" }, h("span", { text: "Prompt" }), pr), ly ? h("label", { class: "field" }, h("span", { text: "Lyrics" }), ly) : null),
    actions: [{ label: "Cancel", value: null }, { label: "Save as a new version", primary: true, onClick: () => (pr.value.trim() ? { title: title.value.trim() || t.title, prompt: pr.value.trim(), lyrics: ly ? ly.value.trim() : "" } : false) }] });
    if (!v) return;
    const it = Pm.comprehend(v.prompt, Q.P, { settings: settings(), album: t.album });
    const spec = Pm.makeSpec(it, Q.P, { settings: settings(), title: v.title });
    const pack = { title: v.title, prompt: v.prompt, lyrics: v.lyrics ? E.formatLyrics(v.lyrics) : "", spec, album: t.album, instrumental: !A.lyrical, manual: true, source: "original" };
    await Pm.addVersion(t, pack, { source: "original", changeNote: "Your original pasted in" });
    Pm.enqueue(T(), t.id);
    save(); rerender(); toast("Saved your original as a new version");
  }
  async function setStatus(t, s) { Pm.setStatus(T(), t, s); if (s === "prompted" && t.versions.length) Pm.enqueue(T(), t.id); save(); rerender(); }
  async function deleteTrack(t) {
    if (!(await confirmBox(`Delete “${t.title}”?`, `Slot ${t.slot} on ${shortName(t.album)} becomes empty and its ${t.versions.length} version${t.versions.length === 1 ? "" : "s"} are removed. This can't be undone.`, "Delete", true))) return;
    T().tracks = T().tracks.filter((x) => x.id !== t.id); T().queue = T().queue.filter((id) => id !== t.id);
    Q.open.track = null; save(); rerender();
  }

  // ---------- small pieces ----------
  const pill = (text, cls = "") => h("span", { class: `pill ${cls}`, text });
  function CopyBlock(label, text, btn) {
    return h("div", { class: "pblock" },
      h("div", { class: "row pbhead" }, h("b", { text: label }), h("button", { class: "btn sm soft", type: "button", onclick: () => copy(cleanCopy(text), `${label} copied`) }, btn)),
      h("div", { class: "prompttext", text }));
  }
  function Checks(ch) {
    return h("ul", { class: "checks" },
      h("li", {}, h("span", { class: ch.score >= 75 ? "y" : "n", text: ch.score >= 75 ? "✓" : "✗" }), h("span", { text: `Google's prompt rubric: ${ch.score}/100` })),
      ch.checks.map((c) => h("li", {}, h("span", { class: c.ok ? "y" : "n", text: c.ok ? "✓" : "✗" }), h("span", {}, c.label, c.detail ? h("span", { class: "muted", text: ` (${c.detail})` }) : null))));
  }
  function threadLine(pack) {
    const m = pack.prompt.match(/It (?:continues|begins)[^\n]*?\.(?=\s|$)/);
    return m ? h("p", { class: "small thread", text: `🌱 ${m[0]}` }) : null;
  }

  // ---------- views ----------
  function View() {
    if (!Q.tracker) {
      ensure().then(() => { if (Q.tracker) rerender(); });
      return h("div", {}, h("h1", { text: "Prompter" }), h("p", { class: Q.error ? "notice red" : "muted", text: Q.error || "Opening the Prompter…" }));
    }
    const pending = T().skills.filter((s) => s.status === "pending").length;
    if (!crew.crew) crew.ensure().then(() => { if (crew.crew) rerender(); });
    const toReview = Q.X && T().christmas?.on ? Q.X.albums.reduce((n, A) => n + X_.laneStatus(T(), Q.X, A.no).review.length, 0) : 0;
    const counts = { albums: T().tracks.length, queue: Pm.queueTracks(T()).length, crew: crew.badge(), skills: pending, review: toReview };
    const tabs = h("div", { class: "seg ptabs", role: "tablist", "aria-label": "Prompter sections" }, TABS.map(([id, label]) =>
      h("button", { type: "button", role: "tab", "aria-selected": String(Q.tab === id), "aria-pressed": String(Q.tab === id), onclick: () => { Q.tab = id; Q.firstRun = false; ls.set("flowsmith.prompter.tab", id); rerender(); } },
        label, counts[id] ? h("span", { class: "count", text: String(counts[id]) }) : null)));
    // eight tabs scroll sideways on a phone: keep the open one in view
    requestAnimationFrame(() => {
      const b = tabs.querySelector('[aria-selected="true"]');
      if (!b || !tabs.isConnected || tabs.scrollWidth <= tabs.clientWidth) return;
      tabs.scrollLeft += b.getBoundingClientRect().left - tabs.getBoundingClientRect().left - (tabs.clientWidth - b.offsetWidth) / 2;
    });
    return h("div", { class: "prompter" },
      h("div", { class: "studiohead" },
        h("div", {}, h("h1", { text: "Prompter" }), h("p", { class: "small muted", style: "margin:4px 0 0", text: "Say it raw. Get a Flow-Music-ready pack: prompt, lyrics, decor, sound, album slot." }))),
      tabs,
      Q.firstRun && Q.tab === "intake" ? h("div", { class: "notice", style: "margin:12px 0" }, `Your tracker is seeded: ${T().tracks.length} songs across the albums (Seed of Potentiality, The Rising, the wild instrumentals). `, h("button", { class: "btn sm soft", onclick: () => { Q.firstRun = false; Q.tab = "albums"; rerender(); } }, "See the albums")) : null,
      busyBar(),
      (({ intake: Intake, christmas: Christmas, albums: Albums, queue: Queue, review: Review, crew: () => crew.View(), release: Release, skills: Skills })[Q.tab] || Intake)());
  }

  // ---------- Intake ----------
  let typeTimer;
  function Intake() {
    const it = Q.intent;
    const inp = h("input", { id: "intake", type: "search", value: Q.text, placeholder: "Say it raw: bird, seeds, whispering trees", "aria-label": "Your intake: images, feelings, instruments", autocomplete: "off", enterkeyhint: "go",
      oninput: (e) => { Q.text = e.target.value; Q.patch = {}; clearTimeout(typeTimer); typeTimer = setTimeout(() => { reread(); saveDraft(); const el = $("#intent"); if (el) put(el, IntentBlock()); }, 140); },
      onkeydown: (e) => { if (e.key === "Enter") { e.preventDefault(); Q.text = e.target.value; build(); } } });
    const lyricalAlbums = Q.P.albums;
    const batchAlbum = Q.batchAlbum || it?.album || "folk";
    return h("div", { class: "pintake" },
      h("div", { class: "seg modes", role: "group", "aria-label": "How many packs", style: "margin:14px 0 12px" }, MODES.map(([v, t]) => h("button", { type: "button", "aria-pressed": String(Q.mode === v), onclick: () => { Q.mode = v; saveDraft(); if (Q.results.length) build({ quiet: true }); rerender(); } }, t))),
      Q.forceAlbum && Q.forceSlot ? h("div", { class: "notice", style: "margin-bottom:10px" }, `Writing for ${shortName(Q.forceAlbum)} slot ${Q.forceSlot}. `, h("button", { class: "btn sm soft", onclick: () => { Q.forceAlbum = null; Q.forceSlot = null; reread(); saveDraft(); rerender(); } }, "Any album")) : null,
      h("div", { class: "ask" },
        h("div", { class: "askbox" }, inp, ctx.micButton()),
        h("div", { class: "askbtns" },
          h("button", { class: "btn primary", onclick: () => { Q.text = $("#intake")?.value ?? Q.text; build(); } }, Q.mode === "batch" ? "Make the album" : Q.mode === "five" ? "Make five" : "Make the pack"))),
      Q.mode === "batch" ? h("div", { class: "row", style: "margin-top:10px" },
        h("label", { class: "field" }, h("span", { text: "Album" }), h("select", { onchange: (e) => { Q.batchAlbum = e.target.value; saveDraft(); if (Q.results.length) build(); } }, lyricalAlbums.map((a) => h("option", { value: a.id, selected: a.id === batchAlbum }, albumName(a.id))))),
        h("label", { class: "field" }, h("span", { text: "Songs" }), h("select", { onchange: (e) => { Q.count = +e.target.value || null; saveDraft(); if (Q.results.length) build(); } },
          h("option", { value: "", selected: !Q.count }, "Fill the free slots"), Array.from({ length: 20 }, (_, i) => i + 1).map((n) => h("option", { value: n, selected: Q.count === n }, String(n)))))) : null,
      h("div", { id: "intent" }, IntentBlock()),
      Q.results.length ? Results() : h("div", { class: "empty", style: "margin-top:16px" },
        h("p", { text: "Speak or type the way it comes: an image, a feeling, an instrument. Then press Enter." }),
        h("div", { class: "row", style: "justify-content:center" }, ["bird, seeds, whispering trees", "uproaring cheerful, rising of Christ", "violin, wild, no words"].map((x) =>
          h("button", { class: "btn sm soft", type: "button", onclick: () => { Q.text = x; Q.patch = {}; build(); } }, x)))),
      Decisions());
  }

  function IntentBlock() {
    const it = Q.intent;
    if (!it || !Q.text.trim()) return h("p", { class: "found", text: "The Prompter reads your words into an album, words or instrumental, images, feeling, energy and sacred or secular. Tap any part to correct it." });
    const P_ = Q.P;
    const choose = async (title, options) => dialog({ title, body: h("p", { class: "small muted", text: "One tap changes it." }), actions: [{ label: "Cancel", value: null }, ...options] });
    const tap = {
      album: async () => { const v = await choose("Which album?", P_.albums.map((a) => ({ label: albumName(a.id), value: a.id, primary: a.id === it.album }))); if (v) applyPatch({ album: v }); },
      words: () => applyPatch({ instrumental: !it.instrumental }),
      emotion: async () => { const v = await choose("What feeling?", P_.emotions.map((e) => ({ label: e.label, value: e.id, primary: e.id === it.emotion }))); if (v) applyPatch({ emotion: v }); },
      energy: async () => { const v = await choose("How much energy?", P_.energy.map((e) => ({ label: `${e.level} ${e.label}`, value: String(e.level), primary: e.level === it.energy }))); if (v) applyPatch({ energy: +v }); },
      sacred: () => { if (it.album === settings().bibleAlbum && it.sacred) { toast(`${shortName(it.album)} is the Bible-rooted album. Tap the album to move this song elsewhere.`); return; } applyPatch({ sacred: !it.sacred }); },
    };
    const parts = Pm.intentParts(it, P_);
    return h("div", { class: "intent" },
      h("div", { class: "intentline", "aria-label": "What the Prompter heard" },
        h("span", { class: "small muted", text: "Heard: " }),
        parts.map((p, i) => [i ? h("span", { class: "dot", "aria-hidden": "true", text: "·" }) : null,
          tap[p.key] ? h("button", { type: "button", class: `ipart k-${p.key}`, title: "Tap to correct", onclick: tap[p.key] }, p.text) : h("span", { class: `ipart static k-${p.key}`, text: p.text })]),
        h("span", { class: "small muted conf", text: ` ${Math.round(it.confidence * 100)}% sure` })),
      it.question ? h("div", { class: "notice question", role: "group", "aria-label": "One question" },
        h("b", { text: it.question.text }), " ",
        h("span", { class: "row", style: "margin-top:8px" }, it.question.options.map((o) => h("button", { class: "btn sm soft", type: "button", onclick: () => applyPatch({ ...o.patch, answered: true }) }, o.label)))) : null,
      it.fragments.length ? h("p", { class: "small muted", style: "margin:6px 0 0", text: `Your images, kept in your words: ${it.fragments.join(", ")}` }) : null);
  }

  function Results() {
    const batch = Q.mode === "batch";
    const allPlaced = Q.results.every((r) => r.placed);
    return h("section", { id: "packs", class: "packs", "aria-label": "Your packs" },
      batch ? h("div", { class: "card", style: "margin-top:14px" },
        h("div", { class: "row", style: "justify-content:space-between" },
          h("b", { text: `${Q.results.length} songs for ${albumName(Q.results[0].pack.album)}` }),
          h("div", { class: "row" },
            h("button", { class: "btn sm primary", disabled: allPlaced, onclick: placeAll }, allPlaced ? "All in the album ✓" : `Add all ${Q.results.filter((r) => !r.placed).length} to the album`),
            h("button", { class: "btn sm soft", onclick: () => copy(Q.results.map((r, i) => `${String(i + 1).padStart(2, "0")}. ${r.pack.title}\n${Pm.packText(r.pack)}`).join("\n\n----------\n\n"), "All packs copied") }, "Copy all"),
            h("button", { class: "btn sm soft", onclick: () => { Q.seed++; build(); } }, "Another take"))),
        h("p", { class: "small muted", text: "Each song continues the one before it on the Seed of Potentiality thread; keys walk, energy follows the album's arc." })) : null,
      Q.results.map((r, i) => batch ? h("details", { class: "card packrow" },
        h("summary", {}, h("b", { text: `${r.n}. ${r.pack.title}` }), h("span", { class: "small muted", text: ` · ${r.role} · ${r.pack.spec.bpm} BPM ${r.pack.spec.key}${r.placed ? " · in the album ✓" : ""}` })),
        PackCard(r, i, { inner: true })) : PackCard(r, i)),
      !batch && Q.text.trim() ? h("p", { class: "small", style: "margin-top:12px" },
        h("button", { class: "btn sm soft", onclick: () => { Q.tab = "crew"; ls.set("flowsmith.prompter.tab", "crew"); crew.fromIntake(Q.text); } }, "Run it past the crew"),
        " Every agent gives its take on this song, then they hand the work to each other.") : null);
  }

  function PackCard(r, i, { inner = false } = {}) {
    const pk = r.pack;
    const ch = Pm.packChecks(pk, Q.P, opts());
    const A = Q.P.albumById.get(pk.album);
    const placed = r.placed && trackById(r.placed);
    const body = [
      !inner ? h("div", { class: "packhead" },
        h("span", { class: "grade sm", text: ch.grade }),
        h("div", {}, h("h2", { text: pk.title }), h("p", { class: "small muted", style: "margin:2px 0 0", text: [albumName(pk.album), A.lyrical ? (pk.spec?.sacred ? "Bible-rooted lyrics" : "lyrics") : "instrumental", `${pk.words} words`, pk.source === "claude" ? "polished by Claude" : "built instantly"].join(" · ") }))) : null,
      threadLine(pk),
      h("div", { class: "row small pparts" }, pk.parts?.tempo ? pill(pk.parts.tempo) : null, pk.parts?.mood ? pill(pk.parts.mood) : null, pk.parts?.instrumentation ? pill(pk.parts.instrumentation.split("; ").slice(0, 3).join(", ")) : null),
      CopyBlock("Prompt", pk.prompt, "Copy prompt"),
      pk.lyrics ? CopyBlock("Lyrics", pk.lyrics, "Copy lyrics") : h("p", { class: "small muted", text: "Instrumental: no lyrics. Paste the prompt alone." }),
      h("div", { class: "row acts" },
        pk.lyrics ? h("button", { class: "btn sm soft", onclick: () => copy(Pm.packText(pk), "Prompt and lyrics copied") }, "Copy both") : null,
        placed ? h("button", { class: "btn sm soft", onclick: () => openTrack(placed.id) }, `In ${shortName(placed.album)} #${placed.slot} ✓ Open`)
          : h("button", { class: "btn sm primary", onclick: () => placeOne(r) }, Q.forceSlot && Q.forceAlbum === pk.album ? `Put in slot ${Q.forceSlot}` : `Add to ${shortName(pk.album)}`),
        Q.mode !== "batch" ? h("button", { class: "btn sm soft", onclick: () => anotherTake(r, i) }, "Another take") : null,
        h("button", { class: "btn sm soft", "data-needs-idle": "", onclick: () => polish(r), title: "Claude rewrites it, held to the same rules" }, "Polish with Claude"),
        h("button", { class: "btn sm soft", onclick: () => ctx.openInStudio(pk, Q.text) }, "Open in Studio")),
      h("details", { class: "small" }, h("summary", { text: "Checks" }), Checks(ch)),
    ];
    return inner ? h("div", { class: "packbody" }, body) : h("article", { class: "card pack", style: `--album:${A.color}` }, body);
  }

  /** The decisions only Ed can make, each with where to make it. */
  function Decisions() {
    const tr = T(), S_ = settings();
    const originals = tr.tracks.filter((t) => t.versions.some((v) => v.source === "original")).length;
    const named = Object.keys(tr.albumNames || {}).length;
    const rel = tr.release || {};
    const licence = Object.values(rel).some((r) => r.licence);
    const items = [
      [!!S_.bibleConfirmed, `Which album carries the uproaring Bible-rooted lyrics? Now: ${albumName(S_.bibleAlbum)} (my default).`, h("span", { class: "row" },
        h("select", { "aria-label": "Bible-rooted album", onchange: async (e) => { tr.settings = { ...S_, bibleAlbum: e.target.value, bibleConfirmed: true }; reread(); save(); rerender(); } }, Q.P.albums.filter((a) => a.lyrical).map((a) => h("option", { value: a.id, selected: a.id === S_.bibleAlbum }, albumName(a.id)))),
        S_.bibleConfirmed ? null : h("button", { class: "btn sm soft", onclick: async () => { tr.settings = { ...S_, bibleConfirmed: true }; save(); rerender(); } }, "Keep it"))],
      [named > 0, "Album titles: the working titles are the genre names. Name them in Albums.", h("button", { class: "btn sm soft", onclick: () => { Q.tab = "albums"; rerender(); } }, "Albums")],
      [!!S_.slotsConfirmed, `Songs per album: ${S_.slots} now (15 to 20).`, h("select", { "aria-label": "Songs per album", onchange: async (e) => { tr.settings = { ...S_, slots: +e.target.value, slotsConfirmed: true }; save(); rerender(); } }, [15, 16, 17, 18, 19, 20].map((n) => h("option", { value: n, selected: n === S_.slots }, String(n))))],
      [originals > 0, "Your original prompts for Seed of Potentiality, The Rising of Christ and the wild instrumentals aren't in the project, so those tracks were seeded from your words. Paste the originals: Albums → the track → Paste my original.", null],
      [licence, "The licence for giving the music away and where the free download page lives.", h("button", { class: "btn sm soft", onclick: () => { Q.tab = "release"; rerender(); } }, "Release")],
      [false, "Verifying Flow Music, YouTube and TikTok terms before anything goes out is yours: FLOWSMITH never publishes, uploads or signs you up for anything.", null],
    ];
    const open = items.filter(([done]) => !done).length;
    return h("details", { class: "card decisions", open: Q.firstRun || undefined, style: "margin-top:18px" },
      h("summary", {}, h("b", { text: `Questions only you can answer (${open} open)` })),
      h("ol", { class: "qlist" }, items.map(([done, text, ctl]) => h("li", { class: done ? "done" : "" }, h("span", { text: done ? "✓ " : "" }), h("span", { text }), ctl ? h("div", { style: "margin-top:6px" }, ctl) : null))));
  }

  // ---------- Albums ----------
  function AlbumPicker() {
    return h("div", { class: "seg albumseg", role: "group", "aria-label": "Album" }, Q.P.albums.map((a) => {
      const s = Pm.albumSummary(T(), a.id);
      return h("button", { type: "button", "aria-pressed": String(Q.open.album === a.id), style: `--album:${a.color}`, onclick: () => { Q.open = { album: a.id, track: null, n: null, cmp: false }; rerender(); } },
        h("span", { class: "sw", "aria-hidden": "true" }), shortName(a.id), h("span", { class: "count", text: `${s.filled}/${s.slots}` }));
    }));
  }
  function Albums() {
    const id = Q.open.album, A = Q.P.albumById.get(id), tr = T();
    const s = Pm.albumSummary(tr, id);
    const ts = Pm.albumTracks(tr, id);
    const bySlot = new Map(ts.map((t) => [t.slot, t]));
    const nSlots = Math.max(s.slots, ...ts.map((t) => t.slot));
    const open = Q.open.track && trackById(Q.open.track);
    const nameIn = h("input", { type: "text", value: tr.albumNames?.[id] || "", placeholder: A.title, "aria-label": "Album title",
      onchange: async (e) => { const v = e.target.value.trim().slice(0, 80); tr.albumNames = { ...(tr.albumNames || {}) }; if (v) tr.albumNames[id] = v; else delete tr.albumNames[id]; save(); rerender(); } });
    return h("div", {},
      h("div", { style: "margin:14px 0 12px", class: "scroll" }, AlbumPicker()),
      h("section", { class: "card", style: `--album:${A.color}` },
        h("div", { class: "row", style: "justify-content:space-between;align-items:flex-start" },
          h("div", {}, h("h2", { text: albumName(id) }), h("p", { class: "small muted", style: "margin:2px 0 0", text: `${A.title} · ${A.lyrical ? "lyrics with verse, pre-chorus, chorus and bridge" : "the only instrumental album: one instrument alone"}${id === settings().bibleAlbum ? " · the uproaring Bible-rooted album" : ""}` })),
          h("div", { class: "row" }, Pm.STATUS_IDS.map((st) => pill(`${statusLabel(st)} ${s.by[st] || 0}`, `st-${st}`)))),
        h("div", { class: "row", style: "margin-top:10px" },
          h("label", { class: "field", style: "flex:1 1 220px" }, h("span", { text: "Album title (yours to choose)" }), nameIn),
          h("label", { class: "field" }, h("span", { text: "Songs" }), h("select", { onchange: async (e) => { tr.albumSlots = { ...(tr.albumSlots || {}), [id]: +e.target.value }; save(); rerender(); } },
            [15, 16, 17, 18, 19, 20].map((n) => h("option", { value: n, selected: n === s.slots, disabled: n < ts.reduce((m, t) => Math.max(m, t.slot), 0) }, String(n))))))),
      h("ol", { class: "slots", "aria-label": `${albumName(id)} track list` }, Array.from({ length: nSlots }, (_, i) => i + 1).map((slot) => {
        const t = bySlot.get(slot);
        if (!t) return h("li", { class: "slot empty-slot" }, h("button", { type: "button", onclick: () => { Q.tab = "intake"; Q.forceAlbum = id; Q.forceSlot = slot; Q.patch = {}; Q.results = []; reread(); saveDraft(); rerender(); setTimeout(() => $("#intake")?.focus(), 30); } },
          h("span", { class: "sno", text: String(slot).padStart(2, "0") }), h("span", { class: "muted", text: "＋ Write a song for this slot" })));
        return h("li", { class: `slot st-${t.status}${open?.id === t.id ? " sel" : ""}` }, h("button", { type: "button", "aria-pressed": String(open?.id === t.id), onclick: () => { Q.open = { ...Q.open, track: t.id, n: null, cmp: false }; rerender(); setTimeout(() => $("#trackpanel")?.scrollIntoView({ behavior: "smooth", block: "start" }), 30); } },
          h("span", { class: "sno", text: String(slot).padStart(2, "0") }),
          h("span", { class: "stitle" }, h("b", { text: t.title }), t.suggested ? h("span", { class: "small muted", text: " (suggested)" }) : null),
          h("span", { class: `pill st-${t.status}`, text: statusLabel(t.status) }),
          h("span", { class: "small muted", text: t.versions.length ? `v${t.versions.length}` : "" })));
      })),
      open ? TrackPanel(open) : h("p", { class: "small muted", style: "margin-top:10px", text: "Tap a song to see its versions, refine it, or change its status." }),
      SettingsCard());
  }

  function TrackPanel(t) {
    const vs = t.versions;
    const sel = vs.find((v) => v.n === Q.open.n) || vs[vs.length - 1];
    const prev = sel && vs.find((v) => v.n === sel.n - 1);
    const queued = T().queue.includes(t.id);
    const titleIn = h("input", { type: "text", value: t.title, "aria-label": "Song title", onchange: async (e) => { t.title = e.target.value.trim().slice(0, 60) || t.title; save(); rerender(); } });
    const fb = h("input", { id: "refine", type: "text", value: Q.feedback, placeholder: "What did you hear? more wild, lift the chorus, slower, add cello…", "aria-label": "Your listening notes",
      oninput: (e) => { Q.feedback = e.target.value; }, onkeydown: (e) => { if (e.key === "Enter") { e.preventDefault(); refineTrack(t, e.target.value, false); } } });
    const ch = sel ? Pm.packChecks(Pm.packOf(t, sel.n), Q.P, opts()) : null;
    return h("section", { class: "card trackpanel", id: "trackpanel", "aria-label": `Track ${t.slot}: ${t.title}` },
      h("div", { class: "row", style: "justify-content:space-between" },
        h("label", { class: "field", style: "flex:1 1 240px" }, h("span", { text: `${shortName(t.album)} #${t.slot}` }), titleIn),
        h("button", { class: "btn sm ghost", onclick: () => { Q.open.track = null; rerender(); }, "aria-label": "Close the song" }, "Close")),
      h("div", { class: "seg stepper", role: "group", "aria-label": "Status" }, Pm.STATUS_IDS.map((st) => h("button", { type: "button", "aria-pressed": String(t.status === st), title: Q.P.statusById.get(st).desc, disabled: st !== "seed" && !vs.length, onclick: () => setStatus(t, st) }, statusLabel(st)))),
      t.intake ? h("p", { class: "small muted", text: `Intake: “${t.intake}”${t.pack ? ` · from the ${t.pack}` : ""}` }) : null,
      !vs.length ? h("div", { class: "notice" }, "A seed: words saved, no prompt yet. ",
        h("div", { class: "row", style: "margin-top:8px" }, h("button", { class: "btn sm primary", onclick: () => writeSeed(t) }, "Write the pack"), h("button", { class: "btn sm soft", onclick: () => pasteOriginal(t) }, "Paste my original"))) : [
        h("div", { class: "row", style: "margin:10px 0 6px" },
          h("div", { class: "seg vseg", role: "group", "aria-label": "Versions" }, vs.map((v) => h("button", { type: "button", "aria-pressed": String(v.n === sel.n), onclick: () => { Q.open.n = v.n; rerender(); } }, `v${v.n}`))),
          prev ? h("button", { class: "btn sm soft", "aria-pressed": String(!!Q.open.cmp), onclick: () => { Q.open.cmp = !Q.open.cmp; rerender(); } }, Q.open.cmp ? "Hide changes" : `Compare with v${prev.n}`) : null),
        h("p", { class: "small", style: "margin:0" }, h("b", { text: `v${sel.n}` }), ` · ${new Date(sel.createdAt).toLocaleDateString()} · ${{ engine: "built instantly", claude: "by Claude", original: "your original", seed: "seeded" }[sel.source] || sel.source}`, sel.changeNote ? ` · ${sel.changeNote}` : ""),
        sel.feedback ? h("p", { class: "small", text: `You heard: “${sel.feedback}”` }) : null,
        sel.learned ? h("p", { class: "small learned", text: `Skill gained: ${sel.learned}` }) : null,
        threadLine(sel),
        Q.open.cmp && prev ? h("div", { class: "pblock" }, h("b", { text: `What changed from v${prev.n}` }), h("div", { class: "prompttext diff" }, E.diffWords(prev.prompt + (prev.lyrics ? "\n\n" + prev.lyrics : ""), sel.prompt + (sel.lyrics ? "\n\n" + sel.lyrics : "")).map((d) => d.t === "same" ? d.s : h(d.t === "add" ? "ins" : "del", { class: d.t === "add" ? "add" : "del", text: d.s })))) : null,
        CopyBlock("Prompt", sel.prompt, "Copy prompt"),
        sel.lyrics ? CopyBlock("Lyrics", sel.lyrics, "Copy lyrics") : null,
        h("div", { class: "row acts" },
          h("button", { class: `btn sm ${queued ? "soft" : "primary"}`, onclick: async () => { if (queued) T().queue = T().queue.filter((id) => id !== t.id); else Pm.enqueue(T(), t.id); save(); rerender(); } }, queued ? "In the queue ✓" : "Add to the queue"),
          h("button", { class: "btn sm soft", onclick: () => ctx.openInStudio(Pm.packOf(t, sel.n), t.intake) }, "Open in Studio"),
          h("button", { class: "btn sm soft", onclick: () => pasteOriginal(t) }, "Paste my original"),
          h("button", { class: "btn sm soft", onclick: async () => { const r = await Pm.verifyTrack(t); toast(r.ok ? `History intact: ${vs.length} version${vs.length > 1 ? "s" : ""}, every link checks out` : `History broken at v${r.brokenAt}`); } }, "Check history")),
        ch ? h("details", { class: "small" }, h("summary", { text: `Checks: ${ch.score}/100${ch.ok ? "" : ", something to fix"}` }), Checks(ch)) : null,
        h("div", { class: "refine" },
          h("h3", { text: "Refine from what you heard" }),
          h("div", { class: "row moves", role: "group", "aria-label": "Quick notes" }, Q.P.refine.map((m) => h("button", { type: "button", class: "btn sm soft", onclick: () => { const cur = ($("#refine")?.value || "").trim(); Q.feedback = cur ? `${cur}, ${m.label.toLowerCase()}` : m.label.toLowerCase(); const el = $("#refine"); if (el) { el.value = Q.feedback; el.focus(); } } }, m.label))),
          h("div", { class: "row", style: "margin-top:8px" }, h("div", { style: "flex:1 1 260px" }, fb),
            h("button", { class: "btn sm primary", onclick: () => refineTrack(t, $("#refine")?.value, false) }, `Make v${vs.length + 1}`),
            h("button", { class: "btn sm soft", "data-needs-idle": "", onclick: () => refineTrack(t, $("#refine")?.value, true) }, "Refine with Claude")),
          h("p", { class: "small muted", text: "Each refine is a new sealed version with what changed, what you heard and the skill it teaches (the skill waits in Skills for your approval)." }))],
      h("div", { class: "row", style: "margin-top:12px;justify-content:flex-end" }, h("button", { class: "btn sm danger", onclick: () => deleteTrack(t) }, "Delete song")));
  }

  function SettingsCard() {
    const tr = T(), S_ = settings();
    const set = async (patch) => { tr.settings = { ...S_, ...patch }; reread(); save(); rerender(); };
    return h("details", { class: "card", style: "margin-top:16px" }, h("summary", {}, h("b", { text: "Prompter settings" })),
      h("div", { class: "row", style: "margin-top:10px;align-items:flex-end" },
        h("label", { class: "field" }, h("span", { text: "Bible-rooted album" }), h("select", { onchange: (e) => set({ bibleAlbum: e.target.value, bibleConfirmed: true }) }, Q.P.albums.filter((a) => a.lyrical).map((a) => h("option", { value: a.id, selected: a.id === S_.bibleAlbum }, albumName(a.id))))),
        h("label", { class: "field" }, h("span", { text: "Songs per album" }), h("select", { onchange: (e) => set({ slots: +e.target.value, slotsConfirmed: true }) }, [15, 16, 17, 18, 19, 20].map((n) => h("option", { value: n, selected: n === S_.slots }, String(n))))),
        h("label", { class: "field" }, h("span", { text: "Solfeggio tuning sentence" }), h("select", { onchange: (e) => set({ solfeggio: e.target.value }) }, [["auto", "Auto (from the mood)"], ["off", "Off"], ...["396", "417", "432", "528", "639", "741", "852"].map((x) => [x, `${x} Hz`])].map(([v, l]) => h("option", { value: v, selected: v === String(S_.solfeggio) }, l)))),
        h("label", { class: "field" }, h("span", { text: "Chords sentence" }), h("select", { onchange: (e) => set({ harmony: e.target.value === "on" }) }, [["on", "On"], ["off", "Off"]].map(([v, l]) => h("option", { value: v, selected: (S_.harmony !== false) === (v === "on") }, l))))),
      h("p", { class: "small muted", text: "Solfeggio frequencies are traditional labels and a creative choice; FLOWSMITH makes no health claims about them." }));
  }

  // ---------- Queue ----------
  function Queue() {
    const tr = T();
    const qs = Pm.queueTracks(tr);
    const ticks = tr.ticks?.conductor || {};
    const n = qs.length;
    const job = () => C.buildJob(Pm.queueAlbum(tr, Q.P, `Prompter ${new Date().toISOString().slice(0, 10)}`), { usedFolders: ctx.usedFolders() });
    return h("div", {},
      h("div", { class: "row", style: "margin:14px 0 10px;justify-content:space-between" },
        h("p", { class: "small", style: "margin:0", text: n ? `${n} song${n > 1 ? "s" : ""} waiting, in generation order. Flow makes two takes per prompt.` : "" }),
        n ? h("div", { class: "row" },
          h("button", { class: "btn sm primary", onclick: () => copy(Pm.queueText(tr, Q.P), `${n} packs copied`) }, "Copy everything"),
          ctx.conductor.canRun() ? h("button", { class: "btn sm soft", onclick: () => ctx.conductor.run(job()) }, "Send to the Conductor") : null,
          h("button", { class: "btn sm soft", onclick: () => ctx.conductor.copy(job()), title: "For the Resonara Conductor's menu (puzzle icon)" }, "Copy Conductor job")) : null),
      !n ? h("div", { class: "empty" }, "The queue is empty. Packs you add to an album land here, ready to paste into Flow Music.") :
        h("ol", { class: "queue" }, qs.map((t, i) => {
          const v = t.versions[t.versions.length - 1];
          return h("li", { class: "card qitem" },
            h("div", {}, h("b", { text: `${String(i + 1).padStart(2, "0")}. ${t.title}` }), h("span", { class: "small muted", text: ` · ${shortName(t.album)} #${t.slot} · v${v.n}${v.lyrics ? " · with lyrics" : " · instrumental"}` })),
            h("div", { class: "row acts" },
              h("button", { class: "btn sm soft", "aria-label": `Move ${t.title} up`, disabled: i === 0, onclick: () => { Pm.moveInQueue(tr, t.id, -1); save(); rerender(); } }, "↑"),
              h("button", { class: "btn sm soft", "aria-label": `Move ${t.title} down`, disabled: i === n - 1, onclick: () => { Pm.moveInQueue(tr, t.id, 1); save(); rerender(); } }, "↓"),
              h("button", { class: "btn sm primary", onclick: () => copy(cleanCopy(v.prompt), "Prompt copied") }, "Copy prompt"),
              v.lyrics ? h("button", { class: "btn sm soft", onclick: () => copy(cleanCopy(v.lyrics), "Lyrics copied") }, "Copy lyrics") : null,
              h("button", { class: "btn sm soft", onclick: () => setStatus(t, "generated") }, "Made in Flow ✓"),
              h("button", { class: "btn sm ghost", onclick: () => openTrack(t.id) }, "Open"),
              h("button", { class: "btn sm ghost", onclick: async () => { tr.queue = tr.queue.filter((id) => id !== t.id); save(); rerender(); } }, "Remove")));
        })),
      n ? h("details", { class: "card", style: "margin-top:14px", open: true },
        h("summary", {}, h("b", { text: "Before a Conductor run" })),
        h("ul", { class: "ticks" }, Q.P.conductor.map((c) => h("li", {}, h("label", {}, h("input", { type: "checkbox", checked: !!ticks[c.id], onchange: async (e) => { tr.ticks = { ...(tr.ticks || {}), conductor: { ...ticks, [c.id]: e.target.checked } }; await save(); } }), " ", c.label.replace(/\{n\}/g, String(n)))))),
        h("p", { class: "small muted", text: "Sending uses your Flow Music credits, so the Conductor asks first. Nothing runs until you press Start." }),
        h("button", { class: "btn sm ghost", onclick: async () => { tr.ticks = { ...(tr.ticks || {}), conductor: {} }; save(); rerender(); } }, "Clear the ticks")) : null);
  }

  // ---------- Release ----------
  function Release() {
    const id = Q.open.album, tr = T();
    const rel = tr.release?.[id] || {};
    const XB = Q.X && tr.christmas?.on ? Q.X.albums.find((x) => x.lane === id) : null;
    const g = Pm.releaseGate(tr, id, Q.P, XB ? { tracks: X_.xmasTracks(tr, XB.no).filter((t) => t.slot <= XB.tracks), expected: XB.tracks } : {});
    const setRel = async (patch, again = true) => { tr.release = { ...(tr.release || {}), [id]: { ...(tr.release?.[id] || {}), ...patch } }; await save(); if (again) rerender(); };
    return h("div", {},
      h("div", { class: "notice", style: "margin:14px 0 12px" }, "FLOWSMITH never publishes, uploads, pays or signs up for anything. This is your release checklist: when the gate is green, you publish by hand."),
      h("div", { class: "scroll", style: "margin-bottom:12px" }, AlbumPicker()),
      h("section", { class: `card gatecard ${g.ready ? "ok" : ""}` },
        h("h2", { text: albumName(id) }),
        g.ready ? h("p", { class: "gate ok", text: "✓ Ready for you to publish. Every track is Kept and every term is checked." })
          : h("div", {}, h("p", { class: "gate", text: "Not ready yet:" }), h("ul", {}, g.missing.map((m) => h("li", { text: m })))),
        g.short ? h("p", { class: "small muted", text: `Heads-up: ${g.short}.` }) : null),
      ReleaseProduction(id),
      h("section", { class: "card", style: "margin-top:12px" }, h("h3", { text: "Where it goes" }),
        h("div", { class: "channels" }, Q.P.release.channels.map((c) => {
          const cur = rel.channels?.[c.id] || {};
          return h("div", { class: "channel" },
            h("div", {}, h("b", { text: c.label }), h("p", { class: "small muted", style: "margin:2px 0", text: c.hint })),
            h("div", { class: "row" },
              h("select", { "aria-label": `${c.label} status`, onchange: (e) => setRel({ channels: { ...(rel.channels || {}), [c.id]: { ...cur, state: e.target.value } } }) },
                Q.P.release.states.map((s) => h("option", { value: s.id, selected: (cur.state || "planned") === s.id, disabled: s.id === "published" && !g.ready && cur.state !== "published" }, s.label))),
              h("input", { type: "url", value: cur.url || "", placeholder: "Link, once it's live (optional)", "aria-label": `${c.label} link`, onchange: (e) => setRel({ channels: { ...(rel.channels || {}), [c.id]: { ...cur, url: e.target.value.trim() } } }, false) })));
        })),
        h("label", { class: "field", style: "margin-top:10px" }, h("span", { text: "Licence for giving it away (your choice, e.g. a Creative Commons licence)" }),
          h("input", { type: "text", value: rel.licence || "", placeholder: "Not chosen yet", onchange: (e) => setRel({ licence: e.target.value.trim() }) }))),
      h("section", { class: "card", style: "margin-top:12px" }, h("h3", { text: "Terms you verify (only you can)" }),
        h("ul", { class: "ticks" }, Q.P.release.terms.map((t) => h("li", {}, h("label", {},
          h("input", { type: "checkbox", checked: !!rel.terms?.[t.id]?.ok, onchange: (e) => setRel({ terms: { ...(rel.terms || {}), [t.id]: { ok: e.target.checked, at: new Date().toISOString() } } }) }),
          h("span", {}, t.label, h("span", { class: "small muted", text: ` · ${t.where}` }))))))));
  }

  // ---------- Christmas: five albums, one song at a time, in order ----------
  const pad2 = (n) => String(n).padStart(2, "0");
  const xmasAlbum = () => Q.X.byNo.get(Q.xmas) || Q.X.byNo.get(X_.nextAlbumNo(T(), Q.X)) || Q.X.albums[0];
  async function useChristmas() {
    const rep = await X_.applyChristmas(T(), Q.X, Q.P);
    T().christmasReport = { at: new Date().toISOString(), moved: rep.moved, kept: rep.kept, placed: rep.placed, versions: rep.versions.length };
    await save(); rerender();
    toast(`Christmas albums on: ${rep.versions.length} prompts in place${rep.moved.length ? `, ${rep.moved.length} earlier songs moved to slots 16-20 (kept)` : ""}`);
  }
  /** Live Conductor updates: a filed song becomes "made" (never sent again unless Ed disposes it); the run panel redraws in place. */
  function onConductor(view) {
    if (!Q.tracker || !Q.X || !T().christmas?.on) return;
    const n = X_.syncFromRun(T(), Q.X, view);
    if (n) { save(); toast(`${n} song${n > 1 ? "s" : ""} made in Flow Music: press play in Review`); }
    const el = $("#xmasrun"); if (el) put(el, ctx.runPanel());
    if (n && Q.tab === "christmas") rerender();
  }
  async function madeByHand(t) {
    if (!(await confirmBox(`Mark “${t.title}” as made?`, "Use this when you made the song in Flow Music yourself. It won't be sent to Flow again unless you dispose every take in Review.", "Mark as made"))) return;
    t.status = "generated"; t.doNotRegenerate = true; t.madeAt = new Date().toISOString();
    T().queue = T().queue.filter((id) => id !== t.id);
    await save(); rerender();
  }
  function pickTakes(A, t) {
    const inp = h("input", { type: "file", accept: "audio/*,video/*,.mp3,.wav,.m4a,.mp4,.m4v,.mov,.webm", multiple: true, hidden: true, onchange: async (e) => {
      const files = [...e.target.files]; inp.remove(); if (!files.length) return;
      const v = t.versions[t.versions.length - 1];
      const sess = R.looseSong({ albumTitle: A.title, no: t.slot, title: t.title, files });
      sess.albumNo = A.no; sess.folder = A.folder; sess.project = Q.X.project.title;
      if (v) sess.songs[0].promptText = v.lyrics ? `${v.prompt}\n\n${v.lyrics}` : v.prompt;
      openSession(sess);
    } });
    document.body.append(inp); inp.click();
  }
  function startProduction(B) {
    const tr = T(), rel = tr.release?.[B.lane] || {};
    const at = new Date().toISOString();
    tr.release = { ...(tr.release || {}), [B.lane]: { ...rel, production: { startedAt: at, album: B.no }, steps: { ...(rel.steps || {}), start: { ok: true, at } } } };
    Q.open = { ...Q.open, album: B.lane, track: null }; Q.tab = "release"; ls.set("flowsmith.prompter.tab", "release");
    save(); rerender();
    toast(`Release production for Album ${B.no} started. The itinerary is open.`);
  }
  async function maybeAskProduction(no) {
    const B = Q.X?.byNo.get(no); if (!B) return;
    const c = Rl.albumComplete(T(), Q.X, no);
    if (!c.complete || T().release?.[B.lane]?.production?.startedAt) return;
    const ok = await confirmBox(`Album ${no} is complete`, `All ${c.total} songs of ${B.title} are kept${c.allFiled ? " and filed on your Desktop" : ` (${c.filed} filed on the Desktop so far: file the rest in Review)`}. Start its release production now? The itinerary walks you through Spotify, Apple Music and iTunes, YouTube, SoundCloud and the free download, one step at a time. Song making carries on with the next album.`, "Start release production");
    if (ok) startProduction(B);
  }
  function CompletePrompts() {
    const tr = T(), today = new Date().toISOString().slice(0, 10);
    return Q.X.albums.map((B) => {
      const c = Rl.albumComplete(tr, Q.X, B.no), prod = tr.release?.[B.lane]?.production || {};
      if (!c.complete || prod.startedAt || (prod.later && prod.later.slice(0, 10) >= today)) return null;
      return h("div", { class: "notice complete", role: "alert", style: "margin:14px 0 0" },
        h("b", { text: `Album ${B.no}, ${B.title}, is complete: all ${c.total} songs kept${c.allFiled ? " and filed on your Desktop" : ` (${c.filed} filed so far)`}.` }),
        " Start its release production now? You get the itinerary for Spotify, Apple Music and iTunes, YouTube, SoundCloud and the free download, step by step.",
        h("div", { class: "row", style: "margin-top:8px" },
          h("button", { class: "btn sm primary", onclick: () => startProduction(B) }, "Start release production"),
          h("button", { class: "btn sm ghost", onclick: async () => { const rel = tr.release?.[B.lane] || {}; tr.release = { ...(tr.release || {}), [B.lane]: { ...rel, production: { ...(rel.production || {}), later: new Date().toISOString() } } }; await save(); rerender(); } }, "Ask me tomorrow")));
    });
  }
  function Christmas() {
    const X = Q.X, tr = T();
    if (!X) return h("p", { class: "notice red", style: "margin-top:14px", text: Q.xError || "The Christmas albums didn't load." });
    if (!tr.christmas?.on) return h("section", { class: "card", style: "margin-top:14px" },
      h("h2", { text: X.project.title }), h("p", { text: X.project.promise }),
      h("ol", {}, X.albums.map((A) => h("li", { text: `${A.title} · ${A.genre} · ${A.tracks} songs` }))),
      h("p", { class: "small muted", text: "Turning this on names the five albums, gives each 15 slots, puts Album 5's 15 creature prompts in order (the wild seeds keep their versions and move to their creature's slot) and records Album 1 track 2, Lanterns on the Treeline, as made. Earlier songs in slots 1-15 move to 16-20; nothing is deleted." }),
      h("button", { class: "btn primary", onclick: useChristmas }, "Use the Christmas albums"));
    const nextNo = X_.nextAlbumNo(tr, X), shown = xmasAlbum();
    return h("div", { class: "xmas" },
      CompletePrompts(),
      h("div", { id: "xmasrun" }, ctx.runPanel()),
      h("ol", { class: "lanes", "aria-label": "The five albums, made in this order" }, X.albums.map((B) => LaneRow(B, nextNo, shown.no))),
      AlbumLane(shown),
      XmasQuestions());
  }
  function LaneRow(B, nextNo, selNo) {
    const st = X_.laneStatus(T(), Q.X, B.no);
    const line = st.done ? (st.kept === st.total ? "complete: every song kept" : `every song made · ${st.review.length} to review`)
      : st.next ? `next: ${pad2(st.next.slot)} ${st.next.title}` : st.blockedBy ? `track ${st.blockedBy} needs its prompt (paste Album ${B.no}'s pack)` : "";
    return h("li", { class: `lane${selNo === B.no ? " sel" : ""}` }, h("button", { type: "button", "aria-pressed": String(selNo === B.no), onclick: () => { Q.xmas = B.no; ls.set("flowsmith.prompter.xmas", B.no); Q.parsed = null; rerender(); } },
      h("span", { class: "sno", text: String(B.no) }),
      h("span", { class: "stitle" }, h("b", { text: B.title }), h("span", { class: "small muted", text: ` · ${B.genre}` }), h("br"), h("span", { class: "small", text: line })),
      h("span", { class: "small muted", text: `${st.made}/${st.total} made · ${st.kept} kept` }),
      B.no === nextNo ? pill("now", "st-prompted") : null));
  }
  function AlbumLane(A) {
    const tr = T(), st = X_.laneStatus(tr, Q.X, A.no);
    const at = new Map(X_.xmasTracks(tr, A.no).map((t) => [t.slot, t]));
    const job = (only) => { const j = X_.albumJob(tr, Q.X, A.no, { only }); return C.buildJob(j.album, { confirmEach: true, project: j.project, usedFolders: ctx.usedFolders() }); };
    const nx = st.next, v = nx?.versions[nx.versions.length - 1];
    const ch = nx ? X_.packChecksFor(nx, Q.P) : null;
    return h("section", { class: "card xalbum", style: `margin-top:14px;--album:${Q.P.albumById.get(A.lane)?.color || "var(--accent)"}` },
      h("h2", { text: `Album ${A.no}: ${A.title}` }),
      h("p", { class: "small muted", text: `${A.genre} · ${A.tracks} songs · ${A.lyrical ? "with lyrics" : "instrumental"} · kept songs go to ${Q.X.project.desktop}/${A.folder}/<NN - Song>/` }),
      A.packNote ? h("p", { class: "small", text: A.packNote }) : null,
      nx ? h("div", { class: "nextsong", id: "nextsong" },
        h("h3", { text: `Next: ${pad2(nx.slot)} - ${nx.title}` }),
        h("p", { class: "small muted", text: "This is the exact prompt that goes to Flow Music. With the Conductor nothing is sent until you press Generate this one on the Flow page; Flow makes two takes, both saved to Downloads › Flow Music Albums." }),
        CopyBlock("Prompt", v.prompt, "Copy prompt"),
        v.lyrics ? CopyBlock("Lyrics", v.lyrics, "Copy lyrics") : null,
        ch ? h("p", { class: "small", text: `Checks: ${ch.score}/100${ch.ok ? "" : " · something to fix (Open)"}` }) : null,
        h("div", { class: "row acts" },
          ctx.conductor.canRun() ? h("button", { class: "btn sm primary", onclick: () => ctx.conductor.run(job("next")) }, "Make this song in Flow Music") : null,
          h("button", { class: "btn sm soft", onclick: () => ctx.conductor.copy(job("next")), title: "For the Resonara Conductor's menu (puzzle icon)" }, "Copy Conductor job"),
          st.ready.length > 1 && ctx.conductor.canRun() ? h("button", { class: "btn sm soft", onclick: () => ctx.conductor.run(job()) }, `Make the rest in order (${st.ready.length}, asks before each)`) : null,
          h("button", { class: "btn sm soft", onclick: () => madeByHand(nx) }, "I made it in Flow myself"),
          h("button", { class: "btn sm ghost", onclick: () => openTrack(nx.id) }, "Open"))) :
        h("div", { class: "notice", style: "margin:10px 0" }, st.blockedBy
          ? `Track ${st.blockedBy} has no prompt in FLOWSMITH yet. Paste Album ${A.no}'s pack from the original thread below: the songs are made in order, so the album waits here.`
          : st.kept === st.total ? "Every song is made and kept." : `Every song is made. ${st.review.length} waiting for your keep or dispose (Review the takes).`),
      h("ol", { class: "slots xslots", "aria-label": `Album ${A.no} track list` }, Array.from({ length: A.tracks }, (_, i) => i + 1).map((n) => {
        const t = at.get(n), made = t && X_.MADE.includes(t.status);
        return h("li", { class: `slot ${t ? `st-${t.status}` : "empty-slot"}${nx?.slot === n ? " sel" : ""}` },
          h("button", { type: "button", disabled: !t, onclick: () => t && openTrack(t.id) },
            h("span", { class: "sno", text: pad2(n) }),
            h("span", { class: "stitle" }, h("b", { text: t ? t.title : "needs its prompt" }),
              made && t.status !== "kept" && t.doNotRegenerate ? h("span", { class: "small muted", text: " · made: never sent again unless you dispose it" }) : null,
              t?.takesKnown ? h("span", { class: "small muted", text: ` · takes ${t.takesKnown.map((k) => k.duration).join(", ")}` }) : null,
              t?.filed?.verified ? h("span", { class: "small", text: " · filed ✓" }) : null),
            t ? h("span", { class: `pill st-${t.status}`, text: statusLabel(t.status) }) : null),
          made && t.status !== "kept" ? h("button", { class: "btn sm soft", onclick: () => pickTakes(A, t), title: "Pick this song's downloaded takes (MP3, WAV or MP4 video) and press play" }, "Review the takes")
            : t?.status === "kept" && !t.filed?.verified ? h("button", { class: "btn sm soft", onclick: () => pickTakes(A, t), title: "Pick this song's downloaded takes in take order (take 1 first), check they play, and file them on the Desktop" }, "File the kept takes") : null);
      })),
      PastePack(A),
      h("div", { class: "row", style: "margin-top:12px" },
        h("button", { class: "btn sm soft", onclick: () => copy(X_.handoffText(tr, Q.X, A.no), `Album ${A.no} handoff copied`) }, `Copy Album ${A.no} handoff`),
        h("button", { class: "btn sm soft", onclick: () => copy(JSON.stringify(X_.plannedManifest(tr, Q.X, A.no), null, 2), "Planned manifest copied") }, "Copy planned manifest")),
      A.design ? h("details", { class: "small", style: "margin-top:8px" }, h("summary", { text: "How this album is built" }), h("ul", {}, A.design.map((d) => h("li", { text: d })))) : null);
  }
  function PastePack(A) {
    const P_ = Q.parsed?.no === A.no ? Q.parsed : null;
    const at = new Map(X_.xmasTracks(T(), A.no).map((t) => [t.slot, t]));
    return h("details", { class: "card", style: "margin-top:12px", open: !!P_ || undefined },
      h("summary", {}, h("b", { text: `Paste Album ${A.no}'s pack${A.pack === "original" ? " (from the original thread)" : ""}` })),
      h("p", { class: "small muted", text: "Paste the whole pack as it is: each song starts with its number and title (“1. Title” or “Track 1 - Title”), then its prompt, then “Lyrics:”. Songs already made keep their status; only their prompt is recorded. Nothing is generated." }),
      h("textarea", { id: "packpaste", rows: 8, value: Q.paste, "aria-label": `Album ${A.no} pack`, oninput: (e) => { Q.paste = e.target.value; } }),
      h("div", { class: "row", style: "margin-top:8px" }, h("button", { class: "btn sm primary", onclick: () => { Q.paste = $("#packpaste")?.value ?? Q.paste; Q.parsed = { no: A.no, ...X_.parsePack(Q.paste) }; rerender(); } }, "Read it")),
      P_ ? h("div", { style: "margin-top:8px" },
        P_.warnings.length ? h("ul", { class: "small" }, P_.warnings.map((w) => h("li", { text: `⚠ ${w}` }))) : null,
        h("ol", { class: "small parsed" }, P_.tracks.map((s) => {
          const t = at.get(s.no);
          const note = s.no > A.tracks ? " · beyond this album's tracks: skipped" : t && X_.MADE.includes(t.status) ? " · already made: prompt recorded, status kept" : t ? " · a new version of this slot (earlier versions stay)" : "";
          return h("li", { value: s.no, text: `${s.title} · ${s.prompt.split(/\s+/).filter(Boolean).length} words${s.lyrics ? " + lyrics" : ""}${note}` });
        })),
        h("button", { class: "btn sm primary", disabled: !P_.tracks.length, onclick: async () => {
          const rep = await X_.placePack(T(), Q.X, Q.P, A.no, P_.tracks);
          Q.parsed = null; Q.paste = ""; await save(); rerender();
          toast(`${rep.versions.length} prompt${rep.versions.length === 1 ? "" : "s"} in Album ${A.no}${rep.skipped.length ? `, ${rep.skipped.length} skipped` : ""}`);
        } }, `Put ${P_.tracks.length} songs in Album ${A.no}`)) : null);
  }
  function XmasQuestions() {
    const X = Q.X;
    return [
      h("details", { class: "card decisions", style: "margin-top:14px" }, h("summary", {}, h("b", { text: `Questions only you can answer (${X.reconcile.filter((r) => r.askEd).length})` })),
        h("ol", { class: "qlist" }, X.reconcile.filter((r) => r.askEd).map((r) => h("li", {}, h("b", { text: r.askEd }), h("p", { class: "small muted", text: `${r.decision}${r.conflict ? ` Conflict: ${r.conflict}` : ""}` }))))),
      h("details", { class: "card", style: "margin-top:12px" }, h("summary", {}, h("b", { text: "Permission gates: only you pass these" })),
        h("ul", { class: "small" }, X.gates.map((g) => h("li", { text: g.what }))))];
  }

  // ---------- Review & file: press play, keep or dispose, file the kept songs ----------
  const OUT_LABEL = { pending: ["not heard yet", "st-generated"], deciding: ["deciding", "st-listened"], kept: ["kept ✓", "st-kept"], disposed: ["disposed: back in line", "st-seed"], "no audio": ["no audio", "st-seed"] };
  const OutcomePill = (out) => pill(OUT_LABEL[out][0], OUT_LABEL[out][1]);
  function MeasureLine(t) {
    const c = t.check;
    if (c === undefined) return h("span", { class: "muted", text: "checking it plays…" });
    if (c.plays === true) return h("span", { text: `✓ plays · ${R.mmss(c.duration)}` });
    if (c.plays === false) return h("span", { class: "red", text: `✗ ${c.error || "silent or too short"}` });
    return h("span", { class: "muted", text: c.error || "couldn't check here" });
  }
  async function pickAlbumFolder() {
    if (typeof window.showDirectoryPicker === "function") {
      let dir;
      try { dir = await window.showDirectoryPicker({ id: "flow-albums", startIn: "downloads" }); } catch (e) { if (e?.name !== "AbortError") toast(`Couldn't open the folder: ${e.message}`); return; }
      openSession(R.scanAlbum(await R.readDirHandle(dir, { prefix: `${dir.name}/` })));
    } else $("#rvdir")?.click();
  }
  async function openSession(sess) {
    if (Q.review) for (const s of Q.review.songs) for (const t of s.takes) if (t.url) URL.revokeObjectURL(t.url);
    if (sess.manifest?.file) { try { const m = JSON.parse(await sess.manifest.file.text()); if (m?.album?.title) sess.title = m.album.title; if (Number.isInteger(m?.album?.no)) sess.albumNo = m.album.no; if (m?.project) sess.project = m.project; } catch { /* a broken manifest is ignored */ } }
    const A = Q.X && T().christmas?.on ? (sess.albumNo ? Q.X.byNo.get(sess.albumNo) : X_.albumByFolder(Q.X, sess.folder)) : null;
    if (A && (!sess.project || sess.project === Q.X.project.title) && (sess.albumNo || A.folder === sess.folder.replace(/ \(\d+\)$/, ""))) { sess.albumNo = A.no; sess.title = A.title; sess.folder = A.folder; sess.project = Q.X.project.title; }
    for (const s of sess.songs) {
      const xt = sess.albumNo ? X_.xmasTracks(T(), sess.albumNo).find((x) => x.slot === s.no) : null;
      const v = xt?.versions[xt.versions.length - 1];
      if (!s.prompt && !s.promptText && v) s.promptText = v.lyrics ? `${v.prompt}\n\n${v.lyrics}` : v.prompt;
      for (const t of s.takes) { t.url = t.file ? URL.createObjectURL(t.file) : ""; t.check = undefined; }
    }
    // decisions Ed made in chat (recorded on the track) are carried onto the takes; anything decided here wins
    let carriedXt = [];
    if (sess.albumNo && Q.X) {
      const c = R.carryDecisions(T().reviews, sess, X_.chatDecisions(T(), sess.albumNo));
      if (c.carried.length) {
        T().reviews = c.reviews; sess.carried = c.carried;
        for (const x of c.carried) {
          const s = sess.songs.find((y) => y.no === x.no), xt = X_.xmasTracks(T(), sess.albumNo).find((y) => y.slot === x.no);
          if (!s || !xt) continue;
          const out = R.songOutcome(c.reviews, sess.folder, s);
          if (!(out === "kept" && xt.status === "kept")) X_.applyReview(T(), Q.X, sess.albumNo, x.no, out);
          carriedXt.push([s, xt]);
        }
        await save();
        toast(`From your chat decision: ${c.carried.map((x) => `${pad2(x.no)} ${x.title}, ${x.takes.map((t) => `take ${t.k} ${t.d === "keep" ? "kept" : "disposed"}`).join(", ")}`).join("; ")}`);
      }
    }
    const keptOf = (s) => s.takes.filter((k) => R.decisionOf(T().reviews, sess.folder, s.no, k.name) === "keep").map((k) => ({ file: k.name, seconds: k.check?.duration || null, plays: k.check?.plays ?? null }));
    for (const [s, xt] of carriedXt) xt.keptTakes = keptOf(s);
    Q.review = sess; Q.filed = null; Q.tab = "review"; ls.set("flowsmith.prompter.tab", "review");
    if (location.hash !== "#prompter") location.hash = "#prompter"; else rerender();
    for (const s of sess.songs) for (const t of s.takes) {
      if (Q.review !== sess) return;
      t.check = t.file ? await R.measureAudio(t.file) : { plays: null, error: "no file" };
      const el = $(`#rvm-${s.no}-${t.k}`); if (el) put(el, MeasureLine(t));
    }
    if (carriedXt.length) { for (const [s, xt] of carriedXt) xt.keptTakes = keptOf(s); await save(); }
    if (carriedXt.some(([, xt]) => xt.status === "kept")) maybeAskProduction(sess.albumNo);
    const fb = $("#rvfile"); if (fb) put(fb, FileBar());
  }
  function DecideButtons(s, t) {
    const d = R.decisionOf(T().reviews, Q.review.folder, s.no, t.name);
    return [
      h("button", { class: `btn sm ${d === "keep" ? "primary" : "soft"}`, "aria-pressed": String(d === "keep"), "aria-label": `Keep take ${t.k} of ${s.title}`, onclick: () => setDecision(s, t, d === "keep" ? null : "keep") }, d === "keep" ? "Kept ✓" : "Keep"),
      h("button", { class: `btn sm ${d === "dispose" ? "danger" : "soft"}`, "aria-pressed": String(d === "dispose"), "aria-label": `Dispose take ${t.k} of ${s.title}`, onclick: () => setDecision(s, t, d === "dispose" ? null : "dispose") }, d === "dispose" ? "Disposed" : "Dispose")];
  }
  async function setDecision(s, t, d) {
    const S = Q.review, tr = T();
    const next = R.decide(tr.reviews, S.folder, s.no, t.name, d);
    const out = R.songOutcome(next, S.folder, s);
    if (out === "disposed" && !(await confirmBox(`Dispose every take of “${s.title}”?`, "The song goes back in line to be made again (that uses Flow credits when you press Generate). The files stay where they are; nothing is deleted.", "Dispose", true))) return;
    tr.reviews = next;
    let change = null;
    if (S.albumNo && Q.X) {
      change = X_.applyReview(tr, Q.X, S.albumNo, s.no, out);
      const xt = X_.xmasTracks(tr, S.albumNo).find((x) => x.slot === s.no);
      if (xt) xt.keptTakes = s.takes.filter((k) => R.decisionOf(tr.reviews, S.folder, s.no, k.name) === "keep").map((k) => ({ file: k.name, seconds: k.check?.duration || null, plays: k.check?.plays ?? null }));
    }
    await save();
    for (const [sel, node] of [[`#rvd-${s.no}-${t.k}`, DecideButtons(s, t)], [`#rvo-${s.no}`, OutcomePill(out)], ["#rvfile", FileBar()]]) { const el = $(sel); if (el) put(el, node); }
    if (change) toast(`${pad2(s.no)} ${s.title}: ${statusLabel(change.to)}${change.to === "prompted" ? ", in line to be made again" : ""}`);
    if (change?.to === "kept") maybeAskProduction(S.albumNo);
  }
  function SongReview(s) {
    const S = Q.review;
    const out = R.songOutcome(T().reviews, S.folder, s);
    return h("section", { class: "card rvsong", id: `rv-${s.no}` },
      h("div", { class: "row", style: "justify-content:space-between" }, h("b", { text: `${pad2(s.no)} - ${s.title}` }), h("span", { id: `rvo-${s.no}` }, OutcomePill(out))),
      ((c) => c ? h("p", { class: "small muted rvcarried", text: `You decided in chat on ${c.on}: ${c.takes.map((t) => `take ${t.k} ${t.d === "keep" ? "kept" : "disposed"}`).join(", ")}. Change it here if you want.` }) : null)((S.carried || []).find((c) => c.no === s.no)),
      s.takes.length ? s.takes.map((t) => h("div", { class: "rvtake" },
        h("div", { class: "small" }, h("b", { text: `Take ${t.k}` }), ` · ${t.flowTitle}`),
        h("audio", { controls: true, preload: "metadata", src: t.url || null, "aria-label": `Take ${t.k} of ${s.title}` }),
        h("span", { id: `rvm-${s.no}-${t.k}`, class: "small rvm" }, MeasureLine(t)),
        h("span", { id: `rvd-${s.no}-${t.k}`, class: "row" }, DecideButtons(s, t)))) : h("p", { class: "small muted", text: "No audio in this folder yet." }));
  }
  function FileBar() {
    const S = Q.review; if (!S) return null;
    const plan = R.filePlan(S, T().reviews, { albumTitle: S.title });
    const n = plan.songs.length;
    const canWrite = typeof window.showDirectoryPicker === "function" && !ctx.inArtifact;
    return h("section", { class: "card", style: "margin-top:14px" },
      h("h3", { text: "File the kept songs" }),
      h("p", { class: "small", text: n ? `${n} song${n > 1 ? "s" : ""} ready: ${plan.songs.map((s) => s.dir).join(", ")}. They go to Desktop › ${R.ROOT} › ${plan.album} › one folder per song (kept takes, prompt.txt, links.txt), with the album's manifest.json and manifest.txt.` : "Keep at least one take of a song, and decide every take, to file it." }),
      plan.waiting.length ? h("p", { class: "small muted", text: `Waiting for you: ${plan.waiting.map((w) => `${pad2(w.no)} ${w.title} (${OUT_LABEL[w.outcome]?.[0] || w.outcome})`).join(", ")}` }) : null,
      h("div", { class: "row" },
        canWrite ? h("button", { class: "btn sm primary", disabled: !n || Q.filing, onclick: fileToFolder }, Q.filing ? "Filing…" : "File them on my Desktop") : null,
        h("button", { class: `btn sm ${canWrite ? "soft" : "primary"}`, disabled: !n || Q.filing, onclick: fileAsZip }, "Download them as a zip (unverified)")),
      h("p", { class: "small muted", text: canWrite ? "When asked, pick your Desktop (or the Flow Music Albums folder on it) and allow saving there: that permission is yours to give. FLOWSMITH writes only inside Flow Music Albums, never overwrites a different file, and reads every file back to check it." : "This browser can't save into a folder, so the kept songs come as a zip: unzip it into your Desktop. FLOWSMITH can't check the Desktop from here, so the zip's manifest says unverified." }),
      Q.filed ? FiledResult(Q.filed) : null);
  }
  function FiledResult(f) {
    if (f.zip) return h("p", { class: "small", text: `Zip made with ${f.files} files. Unzip it into your Desktop. Unverified: FLOWSMITH can't see where it lands.` });
    return h("div", { class: "small filed" },
      h("p", { text: f.verified ? `✓ Saved and re-checked on disk in ${f.where}: every kept take is there and plays.` : `Saved in ${f.where}. Some files need a look:` }),
      h("ul", { class: "filedlist" }, f.written.map((w) => h("li", { text: `${w.ok && w.verified ? "✓" : "✗"} ${w.path}${w.savedAs && w.savedAs !== R.leaf(w.path) ? ` (saved as ${w.savedAs})` : ""}${w.seconds ? ` · ${R.mmss(w.seconds)}` : ""}${w.note ? ` · ${w.note}` : ""}` }))));
  }
  async function fileToFolder() {
    let dir;
    try { dir = await window.showDirectoryPicker({ id: "flow-desktop", mode: "readwrite", startIn: "desktop" }); } catch (e) { if (e?.name !== "AbortError") toast(`Couldn't open the folder: ${e.message}`); return; }
    const S = Q.review, tr = T();
    Q.filing = true; { const el = $("#rvfile"); if (el) put(el, FileBar()); }
    try {
      const plan = R.filePlan(S, tr.reviews, { albumTitle: S.title });
      const r = await R.writeFiled(dir, plan, { manifestFor: (written, where) => R.filedManifest(S, tr.reviews, { plan, written, project: S.project || "", albumNo: S.albumNo ?? null, where }) });
      Q.filed = { at: new Date().toISOString(), where: r.where, written: r.written, verified: !!r.manifest?.verified, zip: false };
      if (S.albumNo) for (const s of plan.songs) {
        const xt = X_.xmasTracks(tr, S.albumNo).find((x) => x.slot === s.no);
        const ws = r.written.filter((w) => w.path.startsWith(`${s.dir}/`));
        if (xt) xt.filed = { at: Q.filed.at, where: `${r.where}/${s.dir}`, verified: ws.length > 0 && ws.every((w) => w.ok && w.verified) };
      }
      tr.filings = [{ album: S.title, where: r.where, at: Q.filed.at, songs: plan.songs.length, verified: Q.filed.verified }, ...(tr.filings || [])].slice(0, 40);
      // the operations log (Dashboard): one "kept" event per kept take written, with its Desktop path when checked
      const rootAt = r.where.indexOf(R.ROOT), whereRel = rootAt >= 0 ? r.where.slice(rootAt) : r.where; // "Flow Music Albums/<album>", as the filer writes paths
      ctx.recordOps?.(plan.songs.flatMap((p) => p.files.filter((f) => f.take).map((f) => {
        const w = r.written.find((x) => x.path === `${p.dir}/${f.name}`) || {};
        return { type: "kept", album: { no: S.albumNo ?? null, title: S.title }, track: { no: p.no, title: p.title }, take: { k: f.take.k, flowTitle: f.take.flowTitle || "", seconds: w.seconds || null, file: w.savedAs || f.name }, path: w.ok ? `${whereRel}/${p.dir}/${w.savedAs || f.name}` : "", verified: !!(w.ok && w.verified), how: "Review & file" };
      })));
      await save();
      toast(Q.filed.verified ? `Filed and re-checked: ${plan.songs.length} song${plan.songs.length > 1 ? "s" : ""} in ${r.where}` : "Filed, but some files need a look (see the list)");
      if (S.albumNo) maybeAskProduction(S.albumNo);
    } catch (e) { reportError(e); }
    finally { Q.filing = false; const el = $("#rvfile"); if (el) put(el, FileBar()); }
  }
  async function fileAsZip() {
    const S = Q.review, tr = T();
    const plan = R.filePlan(S, tr.reviews, { albumTitle: S.title });
    Q.filing = true; { const el = $("#rvfile"); if (el) put(el, FileBar()); }
    try {
      const manifest = R.filedManifest(S, tr.reviews, { plan, written: [], project: S.project || "", albumNo: S.albumNo ?? null });
      const entries = await R.zipEntries(plan, manifest);
      if (await ctx.saveFile(`${plan.album}.zip`, zipStore(entries))) Q.filed = { at: new Date().toISOString(), zip: true, files: entries.length };
    } catch (e) { reportError(e); }
    finally { Q.filing = false; const el = $("#rvfile"); if (el) put(el, FileBar()); }
  }
  function Review() {
    const S = Q.review;
    const dirInput = h("input", { type: "file", id: "rvdir", webkitdirectory: true, multiple: true, hidden: true,
      onchange: (e) => { const files = [...e.target.files]; if (files.length) openSession(R.scanAlbum(files.map((f) => ({ path: f.webkitRelativePath || f.name, file: f, size: f.size })))); } });
    return h("div", { class: "review" },
      h("div", { class: "notice", style: "margin:14px 0 12px" }, "Press play, keep or dispose each take, then file the kept songs into Desktop › Flow Music Albums › the album › one folder per song. Nothing is deleted: disposed takes stay where they are. Audio never leaves this device."),
      h("p", { class: "small muted", style: "margin:0 0 12px" }, "With the FLOWSMITH Filer installed on your computer, new Flow downloads file themselves into each song's Review folder and you keep or dispose them on the ", h("a", { href: "#dashboard" }, "Dashboard"), ". This screen still works without it."),
      h("div", { class: "row" },
        h("button", { class: "btn sm primary", onclick: pickAlbumFolder }, "Open an album folder"), dirInput,
        h("span", { class: "small muted", text: "Pick Downloads › Flow Music Albums › the album (where the Conductor saves). Songs you downloaded yourself: Christmas → the song → Review the takes." })),
      !S ? h("div", { class: "empty", style: "margin-top:14px" }, "No album open yet.") : [
        h("h2", { style: "margin-top:16px", text: S.title }),
        S.warnings.length ? h("ul", { class: "small" }, S.warnings.map((w) => h("li", { text: w }))) : null,
        S.loose.length ? h("p", { class: "small muted", text: `${S.loose.length} audio file${S.loose.length > 1 ? "s" : ""} sit loose in the album folder; review them from Christmas → Review the takes.` }) : null,
        S.songs.map(SongReview),
        h("div", { id: "rvfile" }, FileBar())]);
  }

  // ---------- Release production: the itinerary (data/release-plan.json) ----------
  const WHO = { ed: "you", agent: "the agents", both: "you + the agents" };
  function itineraryText(it, title) {
    const out = [`RELEASE ITINERARY · ${title}`, `Checked ${Q.RP.checkedOn}. ${Q.RP.summary}`, "", `Timing: ${Q.RP.timing.note}`, Q.RP.timing.plan, ""];
    if (it.dates) out.push(`Store release ${it.dates.release} · upload by ${it.dates.uploadBy} · Apple pitch by ${it.dates.applePitchBy} · Spotify pitch by ${it.dates.spotifyPitchBy}`, "");
    for (const p of it.phases) {
      out.push(`== ${p.title} (${p.done}/${p.total}) ==`);
      for (const s of p.steps.filter((x) => !x.hidden)) {
        out.push(`[${s.done ? "x" : " "}] ${s.title} · ${WHO[s.who]}${s.gate ? " · your permission" : ""}${s.due ? ` · by ${s.due}` : ""}`, `    ${s.simple}`);
        for (const x of s.how || []) out.push(`    - ${x}`);
        for (const l of s.links || []) out.push(`    ${l.label}: ${l.url}`);
      }
      out.push("");
    }
    return out.join("\n").trim();
  }
  function StepItem(s, tick) {
    return h("li", { class: `step${s.done ? " done" : ""}${s.late ? " late" : ""}` },
      h("div", { class: "row", style: "gap:6px" },
        h("label", {}, h("input", { type: "checkbox", checked: s.done, onchange: (e) => tick(s, e.target.checked) }), " ", h("b", { text: s.title })),
        pill(WHO[s.who], `who-${s.who}`), s.gate ? pill("your permission", "gate") : null,
        s.due ? h("span", { class: `small ${s.late ? "red" : "muted"}`, text: `by ${s.due}${s.late ? " (late)" : ""}` }) : null),
      h("p", { class: "small", style: "margin:4px 0", text: s.simple }),
      s.how?.length ? h("ol", { class: "small how" }, s.how.map((x) => h("li", { text: x }))) : null,
      s.links?.length ? h("p", { class: "small links" }, s.links.map((l, i) => [i ? " · " : "", h("a", { href: l.url, target: "_blank", rel: "noopener" }, l.label)])) : null);
  }
  function PlatformsCard() {
    const RP = Q.RP;
    const how = { direct: "you upload", distributor: "through the distributor", closed: "closed to these albums" };
    return h("details", { class: "card", style: "margin-top:12px" },
      h("summary", {}, h("b", { text: `Where the music can go (checked ${RP.checkedOn})` })),
      h("ul", { class: "platforms" }, RP.platforms.map((p) => h("li", { class: `plat ${p.how}` },
        h("b", { text: p.name }), h("span", { class: "small muted", text: ` · ${how[p.how]}${p.listeners ? ` · listeners: ${p.listeners}` : ""}` }),
        h("p", { class: "small", style: "margin:2px 0", text: `AI rule: ${p.ai}${p.cost ? ` Cost: ${p.cost}` : ""}` }),
        h("p", { class: "small links", style: "margin:0" }, [p.artists, ...(p.links || [])].filter(Boolean).map((l, i) => [i ? " · " : "", h("a", { href: l.url, target: "_blank", rel: "noopener" }, l.label)]))))),
      h("h3", { text: "Distributors (they deliver to the stores)" }),
      h("ul", { class: "platforms" }, RP.distributors.map((d) => h("li", { class: `plat ${d.fit === "no" ? "closed" : ""}` },
        h("b", { text: d.name }), h("span", { class: "small muted", text: ` · fits: ${d.fit}${d.cost ? ` · ${d.cost}` : ""}` }),
        h("p", { class: "small", style: "margin:2px 0", text: d.ai }),
        h("p", { class: "small links", style: "margin:0" }, [{ label: d.name, url: d.url }, ...(d.links || [])].map((l, i) => [i ? " · " : "", h("a", { href: l.url, target: "_blank", rel: "noopener" }, l.label)]))))),
      h("p", { class: "small muted", text: "Not legal advice. AI rules change often: each link is the page to re-check before you upload." }));
  }
  function ReleaseProduction(id) {
    const RP = Q.RP; if (!RP) return null;
    const tr = T(), rel = tr.release?.[id] || {}, once = tr.releaseOnce || {};
    const A = Q.P.albumById.get(id);
    const B = Q.X && tr.christmas?.on ? Q.X.albums.find((x) => x.lane === id) : null;
    const it = Rl.itinerary(RP, { rel, once, lyrical: A.lyrical });
    const setRel = async (patch) => { tr.release = { ...(tr.release || {}), [id]: { ...(tr.release?.[id] || {}), ...patch } }; await save(); rerender(); };
    const setOnce = async (patch) => { tr.releaseOnce = { ...(tr.releaseOnce || {}), ...patch }; await save(); rerender(); };
    const tick = (s, ok) => { const at = new Date().toISOString(); return s.phase === "once" ? setOnce({ steps: { ...(once.steps || {}), [s.id]: { ok, at } } }) : setRel({ steps: { ...(rel.steps || {}), [s.id]: { ok, at } } }); };
    const c = B ? Rl.albumComplete(tr, Q.X, B.no) : null;
    const title = B ? `Album ${B.no}: ${B.title}` : albumName(id);
    return [
      h("section", { class: "card itinerary", style: "margin-top:12px" },
        h("h3", { text: "Release production: the itinerary" }),
        c ? h("p", { class: "small", text: rel.production?.startedAt ? `Started ${rel.production.startedAt.slice(0, 10)}. ${c.kept}/${c.total} songs kept, ${c.filed} filed on the Desktop.` : c.complete ? "The album is complete. Press Start release production in Christmas, or tick the first step below." : `Starts when the album is complete: ${c.kept}/${c.total} songs kept. FLOWSMITH asks you the moment the last one is kept.` }) : null,
        h("p", { class: "small", text: `${it.done} of ${it.total} steps done${it.next ? ` · next: ${it.next.title} (${WHO[it.next.who]})` : " · all done"}.` }),
        h("p", { class: "small muted", text: RP.timing.note }), h("p", { class: "small", text: RP.timing.plan }),
        h("div", { class: "row", style: "align-items:flex-end" },
          h("label", { class: "field" }, h("span", { text: "Artist name (yours to choose)" }), h("input", { type: "text", value: once.artist || "", placeholder: "Not chosen yet", onchange: (e) => setOnce({ artist: e.target.value.trim().slice(0, 80) }) })),
          h("label", { class: "field" }, h("span", { text: "Route" }), h("select", { onchange: (e) => setOnce({ route: e.target.value || null }) },
            h("option", { value: "", selected: !once.route }, "Not chosen yet"), Rl.ROUTES.map((r) => h("option", { value: r.id, selected: once.route === r.id }, r.label)))),
          h("label", { class: "field" }, h("span", { text: "Store release date" }), h("input", { type: "date", value: rel.date || "", onchange: (e) => setRel({ date: e.target.value }) })),
          h("label", { class: "field" }, h("span", { text: "Licence" }), h("input", { type: "text", value: once.licence || "", placeholder: "e.g. CC0", onchange: (e) => setOnce({ licence: e.target.value.trim().slice(0, 80) }) }))),
        it.dates ? h("p", { class: "small", text: `Upload by ${it.dates.uploadBy} · Apple pitch by ${it.dates.applePitchBy} · Spotify pitch by ${it.dates.spotifyPitchBy}${it.dates.friday ? "" : " · tip: stores usually release on a Friday"}` }) : null,
        it.phases.map((p) => h("details", { class: "phase", open: (it.next && it.next.phase === p.id) || undefined },
          h("summary", {}, h("b", { text: p.title }), h("span", { class: "small muted", text: ` ${p.done}/${p.total}${p.when === "once" ? " · once, for all five albums" : ""}` })),
          h("ol", { class: "itin" }, p.steps.filter((s) => !s.hidden).map((s) => StepItem(s, tick))))),
        h("div", { class: "row", style: "margin-top:10px" },
          B ? h("button", { class: "btn sm primary", onclick: () => copy(Rl.releaseKit(tr, Q.X, B.no, { rel, once }), "Release kit copied") }, "Copy release kit") : null,
          h("button", { class: "btn sm soft", onclick: () => copy(itineraryText(it, title), "Itinerary copied") }, "Copy the itinerary"))),
      PlatformsCard()];
  }

  // ---------- Skills ----------
  function Skills() {
    const tr = T();
    const pending = tr.skills.filter((s) => s.status === "pending");
    const approved = tr.skills.filter((s) => s.status === "approved");
    const decide = async (s, status, name) => {
      s.status = status; s.decidedAt = new Date().toISOString(); if (name) s.name = name.slice(0, 200);
      if (status === "approved") await ctx.addLesson(s.name, s.evidence);
      save(); rerender(); toast(status === "approved" ? "Approved: Claude follows it from now on" : "Rejected");
    };
    return h("div", {},
      h("section", { class: "card", style: "margin-top:14px" }, h("h2", { text: "Skills waiting for you" }),
        h("p", { class: "small muted", text: "Every refine names the skill it used. Name it your way, then approve it into the ledger (Claude's agents follow approved skills) or reject it." }),
        pending.length ? h("ul", { class: "skills" }, pending.map((s) => {
          const nm = h("input", { type: "text", value: s.name, "aria-label": "Name the skill" });
          return h("li", { class: "lesson" }, nm, h("p", { class: "small muted", text: s.evidence }),
            h("div", { class: "row" }, h("button", { class: "btn sm primary", onclick: () => decide(s, "approved", nm.value.trim() || s.name) }, "Approve"), h("button", { class: "btn sm soft", onclick: () => decide(s, "rejected") }, "Reject")));
        })) : h("p", { class: "small", text: "Nothing waiting. Refine a song and the skill it teaches shows up here." })),
      h("section", { class: "card", style: "margin-top:12px" }, h("h2", { text: `Skills ledger (${approved.length})` }),
        approved.length ? h("ol", { class: "skills" }, approved.map((s) => h("li", {}, h("b", { text: s.name }), h("span", { class: "small muted", text: ` · ${s.evidence}` })))) : h("p", { class: "small muted", text: "Approved skills appear here." })),
      h("section", { class: "card", style: "margin-top:12px" }, h("h2", { text: "The Prompter crew" }),
        h("ul", { class: "crewlist" }, [
          ["Intake reader", "Reads your raw words into album, words or instrumental, images, feeling, energy and sacred or secular; asks one question at most.", "built in, instant"],
          ["Pack writer", "Builds the sound-first prompt and original lyrics; Polish with Claude rewrites it under the same rules.", "built in · Claude on your click"],
          ["Batch & decor producer", "One intake → a whole album (15-20 songs along the thread) or five genre decors of one seed.", "built in, instant"],
          ["Refiner", "Turns what you heard into the next version and names the skill.", "built in · Claude on your click"],
          ["Skill librarian", "Holds each new skill in quarantine until you approve it.", "you approve"],
          ["Release clerk", "Keeps the release gate shut until every track is Kept and every term is ticked. Never publishes.", "you publish"],
          ["Moderator", "Runs each song's focus group in Crew and hands tasks from agent to agent.", "built in · Claude on your click"],
          ["Coach", "Runs the daily practice in Crew: a look back, one better way, three questions for you.", "built in · Claude on your click"],
        ].map(([n, job, who]) => h("li", {}, h("b", { text: n }), ` ${job} `, h("span", { class: "small muted", text: `(${who})` }))))));
  }

  const crew = createCrew({
    h, put, $, toast, dialog, confirmBox, copy, getJson, reportError, busyBar, ls,
    storeReady: ctx.storeReady, callAgent: ctx.callAgent, addLesson: ctx.addLesson, catalog: ctx.catalog, rerender,
    P: () => Q.P, tracker: () => Q.tracker, saveTracker: () => save(), settings, opts, openTrack, startIntake, intakeText: () => Q.text,
  });

  return { View, ensure, reset, crew, onConductor, get P() { return Q.P; }, get tracker() { return Q.tracker; }, get X() { return Q.X; }, get review() { return Q.review; } };
}
