// FLOWSMITH Genres (Library → Genres), the Lyria 4 remix builder and ⚡ Sparks: the screens.
// Logic lives in atlas.js (folders, prompts, remix moves, the zip tree) and sparks.js (the day's three ideas).
// app.js passes its helpers in (createAtlas(ctx)), so nothing here imports app.js.
import * as A from "./atlas.js";
import * as K from "./sparks.js";
import { zipStore } from "./stems.js";

const ALBUM_SHORT = { folk: "Folk & Americana", jazz: "Jazz & Lounge", rock: "Rock & Indie Pop", electronic: "Electronic & Chill", pristine: "Pristine Solo" };
const SECTIONS = ["intro", "first verse", "second verse", "pre-chorus", "chorus", "final chorus", "bridge", "instrumental break", "outro"];
const BUILD_STEMS = ["hummed melody", "drum beat", "guitar loop", "synth line", "bass line", "piano part", "vocal take"];
const EXTRACT_STEMS = ["lead vocal", "backing vocals", "drums", "bass", "guitar", "piano", "strings"];
// Where each move goes in Flow Music (Google's help center names Compose, Extend, Cover, Replace section and Stems).
const WHERE = {
  "genre-flip": "Cover", cover: "Cover", "stem-swap": "Compose", reorchestrate: "Cover", section: "Replace section",
  lyrics: "Compose, or Replace section for one part", translate: "Compose", build: "a new song, with your stem uploaded as the reference", extract: "Stems",
};
const DEFAULTS = {
  "stem-swap": { from: "drums", to: "soft jazz brushes on snare and ride" },
  reorchestrate: { ensemble: "a solo cello" },
  section: { start: "1:15", end: "1:45", section: "bridge", change: "strip back the drums and add a solo cello" },
  lyrics: { section: "second verse", theme: "" },
  translate: { language: "Spanish" },
  build: { stem: "hummed melody" },
  extract: { stem: "lead vocal" },
};

const cap = (s) => (s ? s[0].toUpperCase() + s.slice(1) : "");
const two = (n) => String(n).padStart(2, "0");
const safe = (s) => String(s || "Untitled").replace(/[\\/:*?"<>|\u0000-\u001f]+/g, " ").replace(/\s+/g, " ").trim().slice(0, 80) || "Untitled";
const stripNo = (t) => String(t || "").replace(/^\d{1,2} · /, "");

/** Saved albums (from the Studio's Save album), songs in track order. */
export function albumsOf(songs) {
  const m = new Map();
  for (const s of songs || []) {
    if (!s.albumTitle) continue;
    const k = s.albumId || s.albumTitle;
    if (!m.has(k)) m.set(k, { key: k, title: s.albumTitle, songs: [] });
    m.get(k).songs.push(s);
  }
  return [...m.values()].map((a) => ({ ...a, songs: a.songs.sort((x, y) => (x.trackNo || 0) - (y.trackNo || 0)) }));
}

export function createAtlas(ctx) {
  const { h, put, $, toast, dialog, copy, saveFile, getJson, ls } = ctx;
  const X = { idx: null, ready: null, error: "", genre: null, focus: null, scrollTo: null, filed: new Map(), filedFor: null };
  const SP = { data: null, state: K.blankSparks(), ready: null };

  // ---------- the atlas ----------
  function ensure() {
    if (X.ready) return X.ready;
    X.ready = getJson("data/genres.json").then((d) => { X.idx = A.indexAtlas(d); X.error = ""; })
      .catch((e) => { X.error = `Couldn't open the genre folders: ${e.message}`; X.ready = null; });
    return X.ready;
  }
  function filed() {
    const songs = ctx.songs();
    if (X.filedFor !== songs) { X.filed = A.fileSongs(songs, X.idx, ctx.catalog()); X.filedFor = songs; }
    return X.filed;
  }
  const padLabel = (id) => (id && ctx.catalog().byId.get(id)?.label) || "";
  const feeds = (g) => ((g.albums || []).length ? h("span", { class: "feeds", title: "This genre feeds one of the Prompter's five albums", text: `→ ${g.albums.map((a) => ALBUM_SHORT[a] || a).join(" + ")} album` }) : null);

  /** The Library's Genres tab. */
  function libItems(q, rerender) {
    if (!X.idx) {
      if (X.error) return [h("div", { class: "empty" }, X.error, " ", h("button", { class: "btn sm soft", onclick: () => ensure().then(rerender) }, "Try again"))];
      ensure().then(rerender);
      return [h("p", { class: "hint", text: "Opening the genre folders…" })];
    }
    const idx = X.idx;
    const top = h("div", { class: "card atlastop" },
      h("p", { style: "margin:0 0 8px" }, h("b", { text: `${idx.genres.length} genres, ${idx.count} subgenres.` }),
        " Each folder holds a ready Flow prompt in Google's order, a Lyria 4 remix sheet and the saved songs that belong there."),
      h("div", { class: "row" },
        h("button", { class: "btn sm primary", onclick: downloadAll }, "Download all as folders (.zip)"),
        h("button", { class: "btn sm soft", onclick: () => openRemix({}) }, "Remix with Lyria 4"),
        albumsOf(ctx.songs()).length ? h("button", { class: "btn sm soft", onclick: () => openRemix({ scope: "album" }) }, "Remix a whole album") : null));
    if (q) {
      const hits = A.searchAtlas(idx, q);
      return [top, h("p", { class: "small muted", text: `${hits.length} subgenre${hits.length === 1 ? "" : "s"} match “${q}”` }),
        hits.length ? h("div", { class: "cards subs" }, hits.slice(0, ctx.limit()).map((s) => SubCard(s, rerender, { search: true }))) : h("div", { class: "empty" }, "No subgenre matches. Try a mood, an instrument or a country."),
        ctx.more(hits.length, rerender)];
    }
    const g = X.genre && idx.genres.find((x) => x.id === X.genre);
    if (g) {
      if (X.scrollTo) { const id = X.scrollTo; X.scrollTo = null; setTimeout(() => document.getElementById(`sub-${id}`)?.scrollIntoView({ block: "center" }), 30); }
      return [
        h("div", { class: "row", style: "justify-content:space-between;margin-bottom:8px" },
          h("button", { class: "btn sm ghost", onclick: () => { X.genre = null; X.focus = null; rerender(); } }, "← All genres"),
          h("span", { class: "small muted", text: `${g.subs.length} subgenres` })),
        h("h2", { class: "gtitle", text: `📁 ${g.label}` }), h("p", { class: "hint", style: "margin:4px 0 8px", text: g.about }), feeds(g),
        h("div", { class: "cards subs", style: "margin-top:12px" }, g.subs.map((s) => SubCard(s, rerender))),
      ];
    }
    const f = filed();
    return [top, h("div", { class: "gfolders" }, idx.genres.map((x) => {
      const mine = A.genreSongs(x, f).length;
      return h("button", { class: "gfolder", type: "button", "data-genre": x.id, onclick: () => { X.genre = x.id; X.focus = null; rerender(); window.scrollTo(0, 0); } },
        h("h3", { text: x.label }), h("span", { class: "small about", text: x.about }), feeds(x),
        h("span", { class: "meta", text: `${x.subs.length} subgenres${mine ? ` · ${mine} of your songs` : ""}` }));
    }))];
  }

  function SubCard(s, rerender, { search = false } = {}) {
    const idx = X.idx, prompt = A.subPrompt(s), to = idx.subs.get(s.flip?.to), mine = filed().get(s.id) || [], pad = padLabel(s.pad);
    return h("article", { class: "lcard subcard" + (X.focus === s.id ? " focus" : ""), id: `sub-${s.id}`, "data-sub": s.id },
      h("h3", { text: s.label }),
      h("span", { class: "small muted", text: `${search ? `${s.genreLabel} · ` : ""}${s.bpm[0]}–${s.bpm[1]} BPM${pad ? ` · pad: ${pad}` : ""}` }),
      h("p", { class: "small", style: "margin:0", text: cap(s.feel) }),
      h("div", { class: "snip", text: prompt }),
      h("div", { class: "row" },
        h("button", { class: "btn sm primary", onclick: () => copy(prompt, "Prompt copied") }, "Copy prompt"),
        h("button", { class: "btn sm soft", onclick: () => openInStudio(s) }, "Open in Studio"),
        h("button", { class: "btn sm soft", onclick: () => openRemix({ move: "genre-flip", target: s.id }) }, "Remix into this"),
        to ? h("button", { class: "btn sm soft", title: `Copy the Lyria 4 edit that turns a ${s.label} song into ${to.label}`, onclick: () => copy(A.flipText(s, idx), `Flip into ${to.label} copied`) }, `Flip → ${to.label}`) : null,
        search ? h("button", { class: "btn sm ghost", onclick: () => { X.genre = s.genre; X.focus = s.id; X.scrollTo = s.id; ctx.clearSearch(); } }, "Open its folder") : null),
      mine.length ? h("div", { class: "mine" }, h("span", { class: "small muted", text: "Your songs:" }),
        mine.slice(0, 8).map((song) => h("button", { class: "btn sm ghost", onclick: () => ctx.openSong(song.id) }, song.title)),
        mine.length > 8 ? h("span", { class: "small muted", text: `+${mine.length - 8} more` }) : null) : null,
      h("details", {}, h("summary", { class: "small" }, "Remix sheet (Lyria 4)"),
        h("div", { class: "snip", style: "white-space:pre-wrap;margin-top:6px", text: A.remixSheet(s, idx) }),
        h("div", { class: "row", style: "margin-top:6px" }, h("button", { class: "btn sm soft", onclick: () => copy(A.remixSheet(s, idx), "Remix sheet copied") }, "Copy remix sheet"))));
  }

  function openInStudio(s) {
    ctx.loadPrompt({
      title: s.label, prompt: A.subPrompt(s), bpm: A.midBpm(s), vocals: /^instrumental/i.test(s.vocals) ? "instrumental" : "vocals",
      chip: s.pad || "", why: `${s.label} (${s.genreLabel}) from Library → Genres: ${s.feel}.`,
    });
  }

  function openGenresAt(subId) {
    return ensure().then(() => {
      const s = X.idx?.subs.get(subId); if (!s) return;
      X.genre = s.genre; X.focus = s.id; X.scrollTo = s.id;
      ctx.showLibraryTab("genres");
    });
  }

  async function downloadAll() {
    await ensure(); if (!X.idx) return;
    const f = filed(), ids = new Set([...f.values()].flat().map((s) => s.id));
    let songText = new Map();
    try {
      const rows = await ctx.latestVersions(ctx.songs().filter((s) => ids.has(s.id)));
      songText = new Map(rows.map(({ song, v }) => [song.id, v.lyrics ? `${v.prompt}\n\n${v.lyrics}` : v.prompt]));
    } catch (e) { console.warn("FLOWSMITH: genre zip without your songs", e); }
    const enc = new TextEncoder();
    const files = A.atlasFiles(X.idx, { filed: f, songText, padLabel });
    await saveFile("FLOWSMITH Genres.zip", zipStore(files.map((x) => ({ name: x.name, data: enc.encode(x.text) }))));
  }

  // ---------- the remix builder ----------
  function openRemix(pre = {}) {
    return ensure().then(() => { if (!X.idx) { toast(X.error || "Couldn't open the remix moves"); return null; } return remixDialog(pre); });
  }

  function remixDialog(pre) {
    const idx = X.idx, songs = ctx.sortedSongs(), albums = albumsOf(songs);
    const start = pre.target && idx.subs.has(pre.target) ? pre.target : null;
    const R = {
      scope: pre.scope === "album" && albums.length ? "album" : "song",
      songId: pre.songId || ctx.openSongId() || songs[0]?.id || "",
      move: idx.moves.has(pre.move) ? pre.move : "genre-flip",
      album: albums[0]?.key || "", albumTarget: null, vals: {},
    };
    const songSub = (id) => { for (const [subId, list] of filed()) if (list.some((s) => s.id === id)) return idx.subs.get(subId); return null; };
    const defaultTarget = () => start || songSub(R.songId)?.flip?.to || (idx.subs.has("bossa-nova") ? "bossa-nova" : idx.subs.keys().next().value);
    const vals = (id) => {
      if (!R.vals[id]) R.vals[id] = { ...(DEFAULTS[id] || {}), ...((idx.moves.get(id)?.needs || []).includes("target") ? { target: defaultTarget() } : {}) };
      return R.vals[id];
    };
    const head = h("div", {}), fields = h("div", { class: "rfields" }), out = h("div", { class: "rout" });
    const body = h("div", { class: "remix" }, head, fields, out);
    const draw = () => { put(head, Head()); put(fields, Fields()); show(); };
    const show = () => put(out, R.scope === "album" ? AlbumOut() : SongOut());

    function targetSelect(cur, set, label) {
      return h("label", { class: "field" }, h("span", { text: label }), h("select", { "aria-label": label, onchange: (e) => set(e.target.value) },
        idx.genres.map((g) => h("optgroup", { label: g.label }, g.subs.map((s) => h("option", { value: s.id, selected: s.id === cur }, s.label))))));
    }
    function Head() {
      const seg = albums.length ? h("div", { class: "seg", role: "group", "aria-label": "Remix one song or a whole album", style: "margin-bottom:10px" },
        [["song", "One song"], ["album", "Whole album"]].map(([id, t]) => h("button", { type: "button", "aria-pressed": String(R.scope === id), onclick: () => { R.scope = id; draw(); } }, t))) : null;
      if (R.scope === "album") {
        return [seg, h("label", { class: "field" }, h("span", { text: "Album" }), h("select", { "aria-label": "Album", onchange: (e) => { R.album = e.target.value; show(); } },
          albums.map((a) => h("option", { value: a.key, selected: a.key === R.album }, `${a.title} (${a.songs.length} songs)`)))),
        h("p", { class: "small muted", style: "margin:8px 0", text: "Every song gets the same genre flip: the same melodies and voice, a brand new record." })];
      }
      const m = idx.moves.get(R.move);
      return [seg,
        h("div", { class: "grid2" },
          h("label", { class: "field" }, h("span", { text: "Song" }), h("select", { "aria-label": "Song", onchange: (e) => { R.songId = e.target.value; show(); } },
            h("option", { value: "" }, songs.length ? "No song: just the text" : "No saved songs yet: just the text"),
            songs.map((s) => h("option", { value: s.id, selected: s.id === R.songId }, s.title)))),
          h("label", { class: "field" }, h("span", { text: "Move" }), h("select", { "aria-label": "Remix move", onchange: (e) => { R.move = e.target.value; draw(); } },
            [...idx.moves.values()].map((x) => h("option", { value: x.id, selected: x.id === R.move }, x.label))))),
        h("p", { class: "small", style: "margin:8px 0 0", text: m.what }),
        h("p", { class: "small muted", style: "margin:2px 0 8px", text: `Tip: ${m.tip}` })];
    }
    function Fields() {
      if (R.scope === "album") return targetSelect(R.albumTarget || defaultTarget(), (v) => { R.albumTarget = v; show(); }, "Into");
      const m = idx.moves.get(R.move), v = vals(R.move);
      return h("div", { class: "grid2" }, (m.needs || []).map((k) => FieldInput(k, m, v)));
    }
    function FieldInput(k, m, v) {
      const set = (x) => { v[k] = x; show(); };
      const sel = (label, opts) => h("label", { class: "field" }, h("span", { text: label }), h("select", { "aria-label": label, onchange: (e) => set(e.target.value) }, opts.map((o) => h("option", { value: o, selected: o === v[k] }, o))));
      const txt = (label, ph) => h("label", { class: "field" }, h("span", { text: label }), h("input", { type: "text", value: v[k] || "", placeholder: ph, "aria-label": label, oninput: (e) => set(e.target.value) }));
      switch (k) {
        case "target": return targetSelect(v.target, set, m.id === "build" ? "Build it as" : "Into");
        case "section": return sel("Section", SECTIONS);
        case "language": return sel("Language", A.LANGUAGES);
        case "stem": return sel(m.id === "build" ? "Your upload" : "Stem", m.id === "build" ? BUILD_STEMS : EXTRACT_STEMS);
        case "start": return txt("From (m:ss)", "1:15");
        case "end": return txt("To (m:ss)", "1:45");
        case "from": return txt("Replace the", "drums");
        case "to": return txt("With", "soft jazz brushes on snare and ride");
        case "ensemble": return txt("New ensemble", "a solo cello");
        case "change": return txt("What changes", "strip back the drums and add a solo cello");
        case "theme": return txt("New words about", "gratitude for quiet mornings");
        default: return txt(k, "");
      }
    }
    function SongOut() {
      const m = idx.moves.get(R.move), v = vals(R.move);
      const r = A.remixText(m, m.id === "section" && v.section ? { ...v, section: `the ${v.section}` } : v, idx);
      const song = songs.find((s) => s.id === R.songId), target = (m.needs || []).includes("target") && idx.subs.get(v.target);
      return [
        h("div", { class: "snip remixout", "aria-live": "polite", text: r.text }),
        r.problems.length ? h("ul", { class: "problems" }, r.problems.map((p) => h("li", { text: p }))) : null,
        h("p", { class: "small muted", text: `In Flow Music: ${WHERE[m.id] || "Compose"}. Paste it, then Generate.` }),
        h("div", { class: "row" },
          h("button", { class: "btn sm primary", onclick: () => copy(r.text, "Remix prompt copied") }, "Copy"),
          song ? h("button", { class: "btn sm soft", onclick: async () => {
            if (await ctx.addNext(song.id, { kind: "remix", label: `${m.label}${target ? ` → ${target.label}` : ""}`, prompt: r.text, why: m.tip, source: "remix" })) toast(`Added to “${song.title}” → Next`);
          } }, "Add to this song's Next") : null),
      ];
    }
    function AlbumOut() {
      const a = albums.find((x) => x.key === R.album) || albums[0], sub = idx.subs.get(R.albumTarget || defaultTarget());
      if (!a || !sub) return h("p", { class: "hint", text: "Save an album from the Studio first (Album, then Save album)." });
      const list = a.songs.map((s) => ({ ...s, title: stripNo(s.title) }));
      const rows = A.albumRemix(list, sub, idx), text = A.albumRemixText(a.title, rows, sub);
      const dir = safe(`${a.title} into ${sub.label}`), enc = new TextEncoder();
      return [
        h("div", { class: "snip remixout", style: "max-height:240px;overflow:auto", text }),
        h("p", { class: "small muted", text: "In Flow Music: open each song, choose Cover, paste its line, then Generate." }),
        h("div", { class: "row" },
          h("button", { class: "btn sm primary", onclick: () => copy(text, "Album remix copied") }, "Copy all"),
          h("button", { class: "btn sm soft", onclick: () => saveFile(`${dir}.zip`, zipStore([{ name: `${dir}/ALL.txt`, data: enc.encode(text) },
            ...rows.map((r) => ({ name: `${dir}/${two(r.n)} - ${safe(r.title)}.txt`, data: enc.encode(r.text + "\n") }))])) }, "Download (.zip)"),
          h("button", { class: "btn sm soft", onclick: async () => {
            let n = 0;
            for (const s of a.songs) if (await ctx.addNext(s.id, { kind: "remix", label: `Album flip → ${sub.label}`, prompt: rows[0].text, why: `Remixing “${a.title}” into ${sub.label}.`, source: "remix" })) n++;
            toast(`Added to the Next column of ${n} song${n === 1 ? "" : "s"}`);
          } }, "Add to every song's Next")),
      ];
    }
    draw();
    return dialog({ title: "Remix with Lyria 4", body, actions: [{ label: "Close", value: null }] });
  }

  // ---------- ⚡ Sparks ----------
  const today = () => K.localDay();
  function ensureSparks() {
    if (SP.ready) return SP.ready;
    SP.ready = (async () => {
      SP.data = await getJson("data/sparks.json");
      const store = await ctx.storeReady();
      const doc = store ? await store.getDoc("sparks", null) : null;
      if (doc && doc.kind === "flowsmith.sparks") SP.state = { ...K.blankSparks(), ...doc };
    })().catch((e) => { SP.ready = null; console.warn("FLOWSMITH: sparks", e); });
    return SP.ready;
  }
  let saving = Promise.resolve();
  function saveSparks() {
    const doc = JSON.parse(JSON.stringify(SP.state));
    saving = saving.then(async () => { const store = await ctx.storeReady(); await store.putDoc("sparks", doc); }).catch((e) => console.warn("FLOWSMITH: couldn't save sparks", e));
    return saving;
  }
  const picks = () => (SP.data ? K.sparksForDay(SP.data.sparks, today(), SP.state) : []);
  const unseenCount = () => (SP.data ? K.unseen(SP.state, today(), picks()).length : 0);
  function badge() {
    const n = unseenCount(), el = $("#sparkN"), b = $("#sparkBtn");
    if (el) { el.textContent = n ? String(n) : ""; el.hidden = !n; }
    if (b) { b.setAttribute("aria-label", n ? `Today's sparks: ${n} new` : "Today's sparks"); b.classList.toggle("fresh", !!n); }
  }
  /** Wire the ⚡ button; on the first open of the day, say there are new sparks. */
  async function startSparks() {
    $("#sparkBtn")?.addEventListener("click", () => openSparks());
    document.addEventListener("visibilitychange", () => { if (!document.hidden) badge(); });
    await ensureSparks(); badge();
    const day = today(), n = unseenCount();
    if (n && ls.get("flowsmith.sparks.toast", "") !== day) {
      ls.set("flowsmith.sparks.toast", day);
      setTimeout(() => { if (!document.querySelector(".dlg")) toast(`⚡ ${n} new spark${n > 1 ? "s" : ""} today`, { label: "Open", run: () => openSparks() }); }, 1200);
    }
  }
  const closeDialog = () => document.dispatchEvent(new KeyboardEvent("keydown", { key: "Escape" }));

  async function openSparks() {
    await ensureSparks();
    if (!SP.data) { toast("Couldn't load today's sparks"); return; }
    for (const t of document.querySelectorAll(".toast")) if (t.textContent.startsWith("⚡")) t.remove();
    const body = h("div", { class: "sparks" });
    const draw = () => put(body, SparksBody(draw));
    draw();
    await dialog({ title: "⚡ Today's sparks", body, actions: [{ label: "Close", value: null }] });
  }

  function SparksBody(draw) {
    const day = today(), ps = picks(), fresh = K.unseen(SP.state, day, ps);
    if (fresh.length) { SP.state = K.markSeen(SP.state, day, fresh.map((p) => p.id)); saveSparks(); badge(); }
    const lanes = SP.data.lanes || [], hidden = SP.data.sparks.filter((s) => SP.state.nope[s.id]);
    return [
      h("p", { class: "small muted", style: "margin-top:0", text: "Three a day: something to add, a way to remix, and a Lyria 4 move. New ones tomorrow, and none comes back within a week." }),
      h("div", { class: "sparkgrid" }, ps.map((p) => SparkCard(p, draw, lanes))),
      h("details", { style: "margin-top:12px" }, h("summary", {}, `All ${SP.data.sparks.length - hidden.length} sparks`),
        lanes.map((l) => [h("h3", { style: "margin:10px 0 6px", text: l.label }),
          SP.data.sparks.filter((s) => s.lane === l.id && !SP.state.nope[s.id]).map((s) => h("div", { class: "sparkline" },
            h("div", {}, h("b", { text: s.title }), h("span", { class: "small muted", text: ` ${s.text}` })),
            h("button", { class: "btn sm soft", onclick: () => copy(s.prompt, "Spark copied") }, "Copy")))])),
      hidden.length ? h("details", {}, h("summary", {}, `Hidden (${hidden.length})`),
        hidden.map((s) => h("div", { class: "sparkline" }, h("span", { text: s.title }),
          h("button", { class: "btn sm ghost", onclick: () => { SP.state = K.undoNope(SP.state, s); saveSparks(); draw(); } }, "Bring back")))) : null,
    ];
  }

  function SparkCard(p, draw, lanes) {
    const lane = lanes.find((l) => l.id === p.lane)?.label || p.lane;
    const saved = SP.state.saved.includes(p.id), used = !!SP.state.used[p.id], tags = p.tags || [];
    const mark = () => { if (!SP.state.used[p.id]) { SP.state = K.useSpark(SP.state, p.id, today()); saveSparks(); } };
    return h("article", { class: `lcard spark l-${p.lane}`, "data-spark": p.id },
      h("span", { class: "lane", text: lane }),
      h("h3", { text: p.title }),
      h("p", { class: "small", style: "margin:0", text: p.text }),
      h("div", { class: "snip", text: p.prompt }),
      h("div", { class: "row" },
        h("button", { class: "btn sm primary", onclick: () => { copy(p.prompt, "Spark copied"); mark(); draw(); } }, "Copy"),
        p.move ? h("button", { class: "btn sm soft", onclick: () => { mark(); closeDialog(); openRemix({ move: p.move, target: p.to || null, scope: tags.includes("album") ? "album" : "song" }); } }, "Remix a song") : null,
        !p.move && !tags.includes("release") ? h("button", { class: "btn sm soft", onclick: () => { mark(); closeDialog(); ctx.addToStudio(p.prompt); } }, "Add to Studio") : null,
        p.to ? h("button", { class: "btn sm soft", onclick: () => { mark(); closeDialog(); openGenresAt(p.to); } }, "Open in Genres") : null,
        h("button", { class: "btn sm soft", "aria-pressed": String(saved), onclick: async () => {
          if (saved) return;
          SP.state = K.saveSpark(SP.state, p.id); saveSparks(); await ctx.addSnippet(p.title, p.prompt, "Sparks"); draw();
        } }, saved ? "Saved ✓" : "Save"),
        h("button", { class: "btn sm ghost", onclick: () => {
          SP.state = K.sayNope(SP.state, p, today()); saveSparks(); draw();
          toast("Hidden. Sparks like it will come up less.", { label: "Undo", run: () => { SP.state = K.undoNope(SP.state, p); saveSparks(); draw(); badge(); } });
        } }, "Not for me")),
      used ? h("span", { class: "small muted", text: "Used ✓" }) : null);
  }

  return { ensure, libItems, openRemix, openGenresAt, startSparks, openSparks, badge, state: () => X, sparks: () => SP };
}
