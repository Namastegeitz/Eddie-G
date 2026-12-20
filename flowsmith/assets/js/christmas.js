// FLOWSMITH Christmas lane (pure, no DOM): Ed's five Christmas albums on top of the Prompter's tracker.
// Albums are made one song at a time, in order (Album 1 first, track 1 first), each prompt shown to Ed before it is
// generated, and only kept takes are filed on his Desktop. This module never generates, spends or files anything:
// it places tracks, reads pasted packs, says what comes next and builds the Conductor job for Ed to start.
import * as Pm from "./prompter.js";
import * as E from "./engine.js";
import { safeSegment, songFolder } from "./conductor.js";

export const MANIFEST_FORMAT = "flowsmith.album-manifest/1";
export const MADE = ["generated", "listened", "kept"];
const pad2 = (n) => String(n).padStart(2, "0");

export function loadChristmas(json) {
  const X = { ...json, albums: json.albums.map((a) => ({ ...a, folder: safeSegment(a.title, 50) })) };
  X.byNo = new Map(X.albums.map((a) => [a.no, a]));
  X.byLane = new Map(X.albums.map((a) => [a.lane, a]));
  return X;
}

export const xmasTracks = (tracker, albumNo) => (tracker?.tracks || []).filter((t) => t.xmas?.album === albumNo).sort((a, b) => a.slot - b.slot);
export const trackAt = (tracker, lane, slot) => (tracker?.tracks || []).find((t) => t.album === lane && t.slot === slot) || null;

/** Move a track that isn't one of the Christmas songs out of the album's Christmas slots (to 16-20), never deleting it. */
function displace(tracker, t, A, report) {
  const taken = new Set(Pm.albumTracks(tracker, t.album).map((x) => x.slot));
  for (let s = A.tracks + 1; s <= Pm.SLOT_RANGE[1]; s++) {
    if (taken.has(s)) continue;
    report.moved.push({ title: t.title, lane: t.album, from: t.slot, to: s, why: "outside the Christmas albums, kept" });
    t.slot = s;
    tracker.albumSlots = { ...(tracker.albumSlots || {}), [t.album]: Math.max(Pm.slotsOf(tracker, t.album), s) };
    return;
  }
  throw new Error(`No free slot to keep “${t.title}” (the ${t.album} album is full).`);
}

function packFor(tracker, P, A, { title, prompt, lyrics = "" }) {
  const lane = A.lane;
  const S = { ...Pm.DEFAULT_SETTINGS, ...(tracker.settings || {}) };
  const it = Pm.comprehend(prompt, P, { settings: S, album: lane });
  const spec = Pm.makeSpec(it, P, { settings: S, title });
  let ly = String(lyrics || "").trim();
  if (ly && !/^lyrics\s*:/i.test(ly)) ly = `Lyrics:\n${ly}`;
  return { title, prompt: String(prompt).trim(), lyrics: A.lyrical ? ly : "", spec, album: lane, instrumental: !A.lyrical, manual: true, source: "christmas" };
}

async function putSong(tracker, P, A, song, report, { source, changeNote }) {
  let t = (tracker.tracks || []).find((x) => x.xmas?.album === A.no && x.xmas?.no === song.no);
  const occupant = trackAt(tracker, A.lane, song.no);
  if (occupant && occupant !== t && !occupant.xmas) displace(tracker, occupant, A, report);
  if (!t) {
    t = Pm.placeTrack(tracker, { album: A.lane, slot: song.no, title: song.title, intake: `Christmas album ${A.no}, track ${song.no}`, status: "seed", id: `xmas-${A.no}-${pad2(song.no)}` });
    t.xmas = { album: A.no, no: song.no };
    report.placed.push({ album: A.no, no: song.no, title: song.title });
  }
  if (song.title && t.title !== song.title && !MADE.includes(t.status)) t.title = song.title; // Ed's own title wins until a song is made
  const last = t.versions[t.versions.length - 1];
  if (song.prompt && (!last || last.prompt !== song.prompt.trim() || (last.lyrics || "") !== (packFor(tracker, P, A, song).lyrics || ""))) {
    const made = MADE.includes(t.status);
    const status = t.status;
    await Pm.addVersion(t, packFor(tracker, P, A, song), { source, changeNote });
    if (made) t.status = status; // a made song keeps its status: recording the prompt never re-opens it
    report.versions.push({ album: A.no, no: song.no, title: song.title, n: t.versions.length });
  }
  return t;
}

/**
 * Turn the Christmas lane on: album titles and 15 slots on the five lanes, Album 5's pack in its slots (the wild seeds
 * keep their versions and move to their creature's slot), Album 1 track 2 recorded as made. Safe to run again.
 */
export async function applyChristmas(tracker, X, P) {
  const report = { moved: [], placed: [], versions: [], kept: [] };
  tracker.albumNames = { ...(tracker.albumNames || {}) };
  for (const A of X.albums) {
    tracker.albumNames[A.lane] = A.title;
    tracker.albumSlots = { ...(tracker.albumSlots || {}), [A.lane]: Math.max(A.tracks, ...Pm.albumTracks(tracker, A.lane).map((t) => t.slot)) };
  }
  // the earlier seed tracks that are not Christmas songs step out of slots 1-15 (kept, never deleted)
  for (const A of X.albums) for (const t of Pm.albumTracks(tracker, A.lane)) {
    if (t.xmas || t.slot > A.tracks) continue;
    const song = (A.songs || []).find((s) => s.seedId === t.id);
    if (song) continue; // a wild seed: it becomes its creature's track below
    displace(tracker, t, A, report);
  }
  for (const A of X.albums) {
    // seeds first: they move to their creature's slot and keep every earlier version
    for (const song of (A.songs || []).filter((s) => s.seedId)) {
      const t = tracker.tracks.find((x) => x.id === song.seedId);
      if (!t || t.xmas) continue;
      const occupant = trackAt(tracker, A.lane, song.no);
      if (occupant && occupant !== t && !occupant.xmas) displace(tracker, occupant, A, report);
      if (t.slot !== song.no) report.moved.push({ title: t.title, lane: A.lane, from: t.slot, to: song.no, why: `becomes track ${song.no}, ${song.creature}` });
      t.album = A.lane; t.slot = song.no; t.xmas = { album: A.no, no: song.no }; t.suggested = false;
      report.kept.push({ id: t.id, versions: t.versions.length });
    }
    for (const song of A.songs || []) await putSong(tracker, P, A, song, report, { source: "christmas", changeNote: `Album ${A.no} pack: ${song.creature || song.title}` });
    for (const k of A.known || []) {
      let t = tracker.tracks.find((x) => x.xmas?.album === A.no && x.xmas?.no === k.no);
      if (!t) {
        const occupant = trackAt(tracker, A.lane, k.no);
        if (occupant && !occupant.xmas) displace(tracker, occupant, A, report);
        t = Pm.placeTrack(tracker, { album: A.lane, slot: k.no, title: k.title, intake: `Christmas album ${A.no}, track ${k.no}`, status: k.status || "generated", id: `xmas-${A.no}-${pad2(k.no)}` });
        t.xmas = { album: A.no, no: k.no };
        report.placed.push({ album: A.no, no: k.no, title: k.title });
      }
      // Ed's decision made in chat is applied, but a dispose he made in the app that day or later wins over the data
      const d = k.decided, later = !!(t.disposedAt && (!d || t.disposedAt.slice(0, 10) >= d.on));
      if (k.doNotRegenerate && !later) t.doNotRegenerate = true;
      if (k.takes) t.takesKnown = k.takes.map((x) => ({ ...x }));
      if (k.note && !later) t.note = k.note;
      if (d && !later) {
        t.decided = { ...d, keep: [...(d.keep || [])], dispose: [...(d.dispose || [])] };
        if (k.status === "kept") { t.status = "kept"; t.keptAt = t.keptAt || `${d.on}T12:00:00.000Z`; }
      }
      if (!MADE.includes(t.status) && !later) t.status = k.status || "generated";
      tracker.queue = (tracker.queue || []).filter((id) => id !== t.id);
    }
  }
  tracker.christmas = { on: true, v: X.version, appliedAt: new Date().toISOString() };
  return report;
}

// ---------- pasted packs ----------
const HEAD = /^\s*(?:#{1,6}\s*)?(?:\*\*)?\s*(?:track|song|no\.?|#)?\s*(\d{1,2})\s*(?:[.):]|\s[-–—]\s|[-–—])\s*(.{1,120}?)\s*(?:\*\*)?\s*$/i;
const titleOf = (rest) => {
  const q = rest.match(/[“"'‘]([^“”"'’]{2,80})[”"'’]/);
  const t = (q ? q[1] : rest).replace(/^\s*(?:title\s*:)?\s*/i, "").replace(/\s*\((?:[^)]*)\)\s*$/, "").replace(/\*+/g, "").trim();
  return t.replace(/^[-–—:\s]+|[-–—:\s]+$/g, "");
};

/**
 * Read a pasted album pack: "1. Title" / "Track 2 — Title" / "### 3 - 174 Hz - 'Title'" headers, each followed by the
 * prompt and an optional "Lyrics:" block. Numbers must rise, so a lyric line that starts with a number stays a lyric.
 */
export function parsePack(text) {
  const lines = String(text || "").replace(/\r\n?/g, "\n").split("\n").filter((l) => !/^\s*```/.test(l));
  const out = [], warnings = [];
  let cur = null;
  for (const line of lines) {
    const m = line.match(HEAD);
    const no = m ? +m[1] : 0;
    if (m && no >= 1 && no <= Pm.SLOT_RANGE[1] && (!cur || no > cur.no) && titleOf(m[2])) {
      cur = { no, title: titleOf(m[2]), body: [] };
      out.push(cur);
      continue;
    }
    if (cur) cur.body.push(line);
  }
  const tracks = out.map((t) => {
    const body = t.body.join("\n").trim().replace(/^\s*prompt\s*:\s*/i, "");
    let i = body.search(/^\s*lyrics\s*:/im);
    if (i < 0) i = body.search(/^\s*\[(verse|intro|chorus|pre-chorus|bridge|hook|outro)[^\]]*\]/im);
    const prompt = (i < 0 ? body : body.slice(0, i)).trim();
    const lyrics = i < 0 ? "" : body.slice(i).trim();
    if (!prompt) warnings.push(`Track ${t.no} (“${t.title}”) has no prompt text.`);
    return { no: t.no, title: t.title, prompt, lyrics };
  }).filter((t) => t.prompt);
  const nos = tracks.map((t) => t.no);
  for (let k = 1; k <= (nos.length ? Math.max(...nos) : 0); k++) if (!nos.includes(k)) warnings.push(`Track ${k} is missing from the paste.`);
  if (!tracks.length) warnings.push("No numbered tracks found. Start each song with its number and title, like “1. Title”.");
  return { tracks, warnings };
}

/** Put a pasted pack into its album's slots. Made songs keep their status; their prompt is only recorded. */
export async function placePack(tracker, X, P, albumNo, tracks) {
  const A = X.byNo.get(albumNo);
  if (!A) throw new Error(`There is no Album ${albumNo}.`);
  const report = { moved: [], placed: [], versions: [], kept: [], skipped: [] };
  for (const s of tracks) {
    if (s.no > A.tracks) { report.skipped.push({ no: s.no, title: s.title, why: `Album ${albumNo} has ${A.tracks} tracks` }); continue; }
    await putSong(tracker, P, A, s, report, { source: "original", changeNote: `Album ${albumNo} pack pasted in` });
  }
  return report;
}

// ---------- status, order, jobs ----------
/** Where an album stands, and the next song to make in order (a missing prompt blocks the songs after it). */
export function laneStatus(tracker, X, albumNo) {
  const A = X.byNo.get(albumNo);
  const ts = xmasTracks(tracker, albumNo).filter((t) => t.slot <= A.tracks);
  const at = new Map(ts.map((t) => [t.slot, t]));
  const made = ts.filter((t) => MADE.includes(t.status)), kept = ts.filter((t) => t.status === "kept");
  const review = ts.filter((t) => t.status === "generated" || t.status === "listened");
  const missing = [];
  for (let n = 1; n <= A.tracks; n++) { const t = at.get(n); if (!t || (!t.versions.length && !MADE.includes(t.status))) missing.push(n); }
  let next = null, blockedBy = null;
  for (let n = 1; n <= A.tracks; n++) {
    const t = at.get(n);
    if (t && MADE.includes(t.status)) continue;
    if (!t || !t.versions.length) { blockedBy = n; break; }
    next = t; break;
  }
  const ready = [];
  if (next) for (let n = next.slot; n <= A.tracks; n++) { const t = at.get(n); if (!t) break; if (MADE.includes(t.status)) continue; if (!t.versions.length) break; ready.push(t); }
  return { album: A, total: A.tracks, made: made.length, kept: kept.length, review, missing, next, blockedBy, ready, done: made.length === A.tracks && !blockedBy && !next };
}
/** Album 1 first: the first album with a song ready to make. An album waiting for its pack doesn't hold up the others
 * (Ed, 2026-12-20: "Start Album 5 now" while Album 1 waits for its pack); when none is ready, the first unfinished one. */
export function nextAlbumNo(tracker, X) {
  const st = X.albums.map((A) => [A.no, laneStatus(tracker, X, A.no)]);
  return (st.find(([, s]) => s.next) || st.find(([, s]) => !s.done) || [null])[0];
}

/** The job for the Conductor: songs keep their own numbers and folders, the album keeps one folder, Ed approves each song. */
export function albumJob(tracker, X, albumNo, { only = null } = {}) {
  const st = laneStatus(tracker, X, albumNo);
  const A = st.album;
  const songs = (only === "next" ? st.ready.slice(0, 1) : st.ready).map((t) => {
    const v = t.versions[t.versions.length - 1];
    return { no: t.slot, title: t.title, prompt: v.lyrics ? `${v.prompt}\n\n${v.lyrics}` : v.prompt, trackId: t.id };
  });
  return { album: { title: A.title, no: A.no, folder: A.folder, concept: `${X.project.title}: Album ${A.no}, ${A.genre}. ${X.project.promise}`, tracks: songs.map((x) => ({ n: x.no, ...x })) },
    project: X.project.title, confirmEach: true, status: st };
}

/** Copy-ready handoff for Ed (or anyone helping him): every prompt in order, the folders, and what is not verified. */
export function handoffText(tracker, X, albumNo) {
  const st = laneStatus(tracker, X, albumNo), A = st.album;
  const at = new Map(xmasTracks(tracker, albumNo).map((t) => [t.slot, t]));
  const out = [`ALBUM ${A.no}: ${A.title} (${A.genre}, ${A.tracks} tracks)`, `Folder: ${X.project.desktop}/${A.folder}/<NN - Song>/`,
    `Status: ${st.made} of ${A.tracks} made, ${st.kept} kept. UNVERIFIED: this list makes and saves nothing; each song is made only when Ed presses Generate, and filed only when he keeps it.`, ""];
  for (let n = 1; n <= A.tracks; n++) {
    const t = at.get(n);
    const head = `${pad2(n)}. ${t ? t.title : "(not in FLOWSMITH yet)"}  →  ${X.project.desktop}/${A.folder}/${t ? songFolder(n, t.title) : `${pad2(n)} - …`}/`;
    if (!t) { out.push(head, `   Needs its prompt: paste Album ${A.no}'s pack.`, ""); continue; }
    if (MADE.includes(t.status)) {
      const kept = t.status === "kept", how = kept && t.decided ? ` by ${t.decided.by} on ${t.decided.on} (${t.decided.how || "in FLOWSMITH"})` : "";
      const takes = t.takesKnown ? ` Takes: ${t.takesKnown.map((k) => `take ${k.k} ${k.duration}${k.review && k.review !== "pending" ? ` (${k.review === "keep" ? "kept" : "disposed"})` : ""}`).join(", ")}.` : "";
      const filed = kept ? (t.filed?.verified ? " Filed on the Desktop and verified." : " Not filed on the Desktop yet (Review & file).") : "";
      out.push(head, `   ${kept ? `Kept${how}` : "Made, waiting for Ed's keep or dispose"}${t.doNotRegenerate ? ". Do not make it again unless Ed says dispose." : "."}${takes}${filed}`, "");
      continue;
    }
    if (!t.versions.length) { out.push(head, `   Needs its prompt: paste Album ${A.no}'s pack.`, ""); continue; }
    const v = t.versions[t.versions.length - 1];
    out.push(head, v.prompt, ...(v.lyrics ? ["", v.lyrics] : []), "");
  }
  return out.join("\n").trim();
}

/** The album manifest before review: what is planned and made, nothing claimed as saved or verified. */
export function plannedManifest(tracker, X, albumNo, now = new Date()) {
  const st = laneStatus(tracker, X, albumNo), A = st.album;
  const at = new Map(xmasTracks(tracker, albumNo).map((t) => [t.slot, t]));
  return {
    format: MANIFEST_FORMAT, stage: "planned", verified: false, project: X.project.title,
    album: { no: A.no, title: A.title, folder: A.folder, genre: A.genre }, where: `${X.project.desktop}/${A.folder}`, updatedAt: now.toISOString(),
    tracks: Array.from({ length: A.tracks }, (_, i) => {
      const n = i + 1, t = at.get(n);
      return { no: n, title: t?.title || "", folder: t ? songFolder(n, t.title) : "", status: t ? (MADE.includes(t.status) ? t.status : t.versions.length ? "ready" : "needs prompt") : "needs prompt",
        doNotRegenerate: !!t?.doNotRegenerate, flowLinks: [], takes: (t?.takesKnown || []).map((k) => ({ k: k.k, duration: k.duration, file: "", review: k.review || "pending", plays: null })), ...(t?.decided ? { decided: t.decided } : {}) };
    }),
  };
}

export const packChecksFor = (t, P) => { const v = t.versions[t.versions.length - 1]; return v ? Pm.packChecks({ album: t.album, prompt: v.prompt, lyrics: v.lyrics, spec: v.spec }, P) : null; };
export { E };

// ---------- after Flow Music: the Conductor's run and Ed's review ----------
export const albumByFolder = (X, folder) => X.albums.find((a) => a.folder === folder || a.folder === String(folder || "").replace(/ \(\d+\)$/, "")) || null;

/** A song the Conductor filed becomes "generated" (made, waiting for Ed's review) and is never sent again unless Ed disposes it. */
export function syncFromRun(tracker, X, view) {
  const A = view?.album?.path ? albumByFolder(X, String(view.album.path).split("/").pop()) : null;
  if (!A) return 0;
  let n = 0;
  for (const s of view.songs || []) {
    if (s.status !== "filed" || !Number.isInteger(s.no)) continue;
    const t = xmasTracks(tracker, A.no).find((x) => x.slot === s.no);
    if (!t || MADE.includes(t.status)) continue;
    t.status = "generated"; t.doNotRegenerate = true; t.madeAt = new Date().toISOString();
    t.flowTakes = (s.takes || []).map((k) => ({ k: k.k, title: k.title || "", url: k.url || "", file: k.file || "" }));
    n++;
  }
  return n;
}

/**
 * Ed's review of one song, from the Review tab: kept → "kept"; some takes heard → "listened"; every take disposed →
 * back to "prompted", so it is made again in order (only Ed's dispose lifts "do not regenerate").
 */
export function applyReview(tracker, X, albumNo, no, outcome, now = new Date()) {
  const t = xmasTracks(tracker, albumNo).find((x) => x.slot === no);
  if (!t) return null;
  const before = t.status;
  if (outcome === "kept") { t.status = "kept"; t.keptAt = now.toISOString(); }
  else if (outcome === "disposed") {
    t.status = t.versions.length ? "prompted" : "seed"; t.doNotRegenerate = false; t.disposedAt = now.toISOString();
    t.note = `Ed disposed every take on ${now.toISOString().slice(0, 10)}: ready to make again.`;
  } else if (outcome === "deciding" && t.status === "generated") t.status = "listened";
  return before === t.status ? null : { no, title: t.title, from: before, to: t.status };
}

/** Decisions Ed made outside the Review tab (in chat), per track number, for Review & file to carry over. */
export function chatDecisions(tracker, albumNo) {
  const out = new Map();
  for (const t of xmasTracks(tracker, albumNo)) if (t.decided && (t.decided.keep?.length || t.decided.dispose?.length)) out.set(t.slot, t.decided);
  return out;
}
