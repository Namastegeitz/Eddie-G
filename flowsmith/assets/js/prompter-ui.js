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

const TABS = [["intake", "Intake"], ["albums", "Albums"], ["queue", "Queue"], ["crew", "Crew"], ["release", "Release"], ["skills", "Skills"]];
const MODES = [["one", "One song"], ["batch", "Album batch"], ["five", "Five decors"]];

export function createPrompter(ctx) {
  const { h, put, $, toast, dialog, confirmBox, copy, cleanCopy, getJson, reportError, busyBar, ls } = ctx;
  const Q = {
    P: null, tracker: null, ready: null, error: "", firstRun: false,
    tab: ls.get("flowsmith.prompter.tab", "intake"),
    text: "", patch: {}, intent: null, mode: "one", seed: 0, forceAlbum: null, forceSlot: null, batchAlbum: null, count: null,
    results: [], built: false,
    open: { album: "folk", track: null, n: null, cmp: false }, feedback: "",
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
      const [pj, sj] = await Promise.all([getJson("data/prompter.json"), getJson("data/prompter-seeds.json")]);
      Q.P = Pm.loadPrompter(pj);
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
    const counts = { albums: T().tracks.length, queue: Pm.queueTracks(T()).length, crew: crew.badge(), skills: pending };
    return h("div", { class: "prompter" },
      h("div", { class: "studiohead" },
        h("div", {}, h("h1", { text: "Prompter" }), h("p", { class: "small muted", style: "margin:4px 0 0", text: "Say it raw. Get a Flow-Music-ready pack: prompt, lyrics, decor, sound, album slot." }))),
      h("div", { class: "seg ptabs", role: "tablist", "aria-label": "Prompter sections" }, TABS.map(([id, label]) =>
        h("button", { type: "button", role: "tab", "aria-selected": String(Q.tab === id), "aria-pressed": String(Q.tab === id), onclick: () => { Q.tab = id; Q.firstRun = false; ls.set("flowsmith.prompter.tab", id); rerender(); } },
          label, counts[id] ? h("span", { class: "count", text: String(counts[id]) }) : null))),
      Q.firstRun && Q.tab === "intake" ? h("div", { class: "notice", style: "margin:12px 0" }, `Your tracker is seeded: ${T().tracks.length} songs across the albums (Seed of Potentiality, The Rising, the wild instrumentals). `, h("button", { class: "btn sm soft", onclick: () => { Q.firstRun = false; Q.tab = "albums"; rerender(); } }, "See the albums")) : null,
      busyBar(),
      (({ intake: Intake, albums: Albums, queue: Queue, crew: () => crew.View(), release: Release, skills: Skills })[Q.tab] || Intake)());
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
    const g = Pm.releaseGate(tr, id, Q.P);
    const setRel = async (patch, again = true) => { tr.release = { ...(tr.release || {}), [id]: { ...(tr.release?.[id] || {}), ...patch } }; await save(); if (again) rerender(); };
    return h("div", {},
      h("div", { class: "notice", style: "margin:14px 0 12px" }, "FLOWSMITH never publishes, uploads, pays or signs up for anything. This is your release checklist: when the gate is green, you publish by hand."),
      h("div", { class: "scroll", style: "margin-bottom:12px" }, AlbumPicker()),
      h("section", { class: `card gatecard ${g.ready ? "ok" : ""}` },
        h("h2", { text: albumName(id) }),
        g.ready ? h("p", { class: "gate ok", text: "✓ Ready for you to publish. Every track is Kept and every term is checked." })
          : h("div", {}, h("p", { class: "gate", text: "Not ready yet:" }), h("ul", {}, g.missing.map((m) => h("li", { text: m })))),
        g.short ? h("p", { class: "small muted", text: `Heads-up: ${g.short}.` }) : null),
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

  return { View, ensure, reset, crew, get P() { return Q.P; }, get tracker() { return Q.tracker; } };
}
