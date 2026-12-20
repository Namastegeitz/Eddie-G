// FLOWSMITH operations log (pure, no DOM): the record of everything that happens to Ed's songs, as events.
// Every generation, download, filing, keep/dispose, failure and credit spend is one event; the dashboard is built
// from the events (project), so nothing is set by hand and the history can't silently change (each event is
// SHA-256 chained to the one before). Events come from FLOWSMITH (Christmas lane, Review & file), the filer on
// Ed's computer (_filer/events.jsonl), the remote connector, and Ed's own reports (the seed).

export const EVENT_FORMAT = "flowsmith.ops-event/1";
export const TYPES = ["reported", "pack-ready", "generated", "download-failed", "downloaded", "filed", "kept", "disposed", "assigned", "delivered", "credits", "note"];
// the ladder a song climbs; "disposed" sends it back to "pack ready" (it will be made again)
export const LADDER = ["planned", "pack ready", "generated", "downloaded", "filed", "kept"];
const RANK = Object.fromEntries(LADDER.map((s, i) => [s, i]));
const pad2 = (n) => String(n).padStart(2, "0");
export const mmss = (s) => { const t = Math.max(0, Math.round(+s || 0)); return `${Math.floor(t / 60)}:${pad2(t % 60)}`; };
export const hms = (s) => { const t = Math.max(0, Math.round(+s || 0)); const h = Math.floor(t / 3600); return h ? `${h}:${pad2(Math.floor((t % 3600) / 60))}:${pad2(t % 60)}` : mmss(t); };
export const parseLength = (v) => { const m = String(v || "").match(/^(\d+):(\d{2})$/); return m ? +m[1] * 60 + +m[2] : Number.isFinite(+v) && +v > 0 ? +v : null; };

/** A new event (id and time filled in). */
export function makeEvent(type, fields = {}, now = new Date()) {
  if (!TYPES.includes(type)) throw new Error(`unknown event type ${type}`);
  const id = fields.id || `${type}-${now.getTime().toString(36)}-${Math.random().toString(36).slice(2, 8)}`;
  return { format: EVENT_FORMAT, ...fields, id, at: fields.at || now.toISOString(), type };
}

async function sha256Hex(text) {
  const d = await globalThis.crypto.subtle.digest("SHA-256", new TextEncoder().encode(text));
  return [...new Uint8Array(d)].map((b) => b.toString(16).padStart(2, "0")).join("");
}
const body = (e) => JSON.stringify({ ...e, prev: undefined, hash: undefined });
/** Chain an event onto the log: prev = the last event's hash, hash = SHA-256(prev + event). */
export async function seal(log, ev) {
  const prev = log.length ? log[log.length - 1].hash || "" : "";
  return { ...ev, prev, hash: await sha256Hex(prev + body(ev)) };
}
export async function verify(log) {
  let prev = "";
  for (let i = 0; i < log.length; i++) {
    const e = log[i];
    if ((e.prev || "") !== prev || e.hash !== await sha256Hex(prev + body(e))) return { ok: false, at: i, id: e.id };
    prev = e.hash;
  }
  return { ok: true, n: log.length };
}
/** Fold events from several places together: one copy per id, in time order (each source keeps its own chain). */
export function mergeEvents(...lists) {
  const by = new Map();
  for (const l of lists) for (const e of l || []) if (e?.id && !by.has(e.id)) by.set(e.id, e);
  return [...by.values()].sort((a, b) => String(a.at).localeCompare(String(b.at)) || String(a.id).localeCompare(String(b.id)));
}

// ---------- the catalogue: which albums and songs exist ----------
/** From data/christmas-albums.json (+ titles FLOWSMITH knows from Ed's pasted packs: extra = Map(albumNo → [{no,title}])). */
export function catalogFrom(christmasJson, extra = new Map()) {
  return (christmasJson?.albums || []).map((a) => {
    const titles = new Map();
    for (const s of [...(a.songs || []), ...(a.known || []), ...(extra.get(a.no) || [])]) if (s?.no && s.title) titles.set(s.no, s.title);
    return { no: a.no, title: a.title, genre: a.genre || "", size: a.tracks || 15, lyrical: a.lyrical !== false, songs: Array.from({ length: a.tracks || 15 }, (_, i) => ({ no: i + 1, title: titles.get(i + 1) || "" })) };
  });
}

// ---------- the projection: albums, songs, takes, runtimes, totals ----------
const findAlbum = (albums, ref) => albums.find((a) => (ref?.no && a.no === ref.no) || (ref?.title && a.title === ref.title) || (ref?.folder && a.folder === ref.folder)) || null;
function songOf(A, no) {
  let s = A.songs.find((x) => x.no === no);
  if (!s) { s = blankSong(no, ""); A.songs.push(s); A.songs.sort((x, y) => x.no - y.no); A.size = Math.max(A.size, no); }
  return s;
}
const blankSong = (no, title) => ({ no, title, status: "planned", problem: "", takes: [], credits: 0, path: "", verified: false, reported: false, updatedAt: "", events: [] });
const raise = (s, status) => { if ((RANK[status] ?? -1) > (RANK[s.status] ?? -1)) s.status = status; };
function takeOf(s, k) {
  let t = s.takes.find((x) => x.k === k);
  if (!t) { t = { k, flowTitle: "", seconds: null, review: "pending", file: "", path: "", verified: false }; s.takes.push(t); s.takes.sort((a, b) => a.k - b.k); }
  return t;
}

/**
 * Build the dashboard state from the catalogue and the events.
 * → { albums: [{ no, title, size, songs: [...], made, kept, filed, problems, runtime, runtimeKnown, credits, complete }], totals }
 */
export function project(catalog, events) {
  const albums = (catalog || []).map((a) => ({ no: a.no, title: a.title, folder: a.folder || "", genre: a.genre || "", size: a.size || 15, lyrical: a.lyrical !== false, packReady: false, packReported: false, songs: (a.songs || []).map((s) => blankSong(s.no, s.title || "")) }));
  let credits = 0, last = null;
  for (const e of mergeEvents(events)) {
    let A = findAlbum(albums, e.album);
    if (!A && e.album?.title) { A = { no: e.album.no || null, title: e.album.title, folder: e.album.folder || "", genre: "", size: 15, lyrical: true, packReady: false, packReported: false, songs: Array.from({ length: 15 }, (_, i) => blankSong(i + 1, "")) }; albums.push(A); }
    if (e.type === "credits" || e.credits) credits += Number(e.credits) || 0;
    if (!A) continue;
    last = e;
    if (e.type === "pack-ready" && !e.track) { A.packReady = true; A.packReported = e.source === "ed"; for (const s of A.songs) raise(s, "pack ready"); continue; }
    if (e.type === "reported") {
      // Ed's own count ("Album 3: 9 of 15 made, track 9's download failed"): the songs climb, titles and lengths come later
      if (e.packReady) { A.packReady = true; A.packReported = true; for (const s of A.songs) raise(s, "pack ready"); }
      for (const no of e.made || []) { const s = songOf(A, no); raise(s, "generated"); s.reported = true; s.updatedAt = e.at; s.events.push(e.id); }
      for (const no of e.downloaded || []) { const s = songOf(A, no); raise(s, "downloaded"); s.reported = true; }
      for (const no of e.failed || []) { const s = songOf(A, no); s.problem = "download failed: download it again from Flow Music"; s.events.push(e.id); }
      continue;
    }
    if (!e.track?.no) continue;
    const s = songOf(A, e.track.no);
    if (e.track.title && (!s.title || e.type === "assigned")) s.title = e.track.title;
    s.updatedAt = e.at; s.events.push(e.id);
    if (e.credits) s.credits += Number(e.credits) || 0;
    const t = Number.isInteger(e.take?.k) ? takeOf(s, e.take.k) : null;
    if (t) {
      if (e.take.flowTitle) t.flowTitle = e.take.flowTitle;
      if (e.take.seconds) t.seconds = e.take.seconds;
      if (e.take.file) t.file = e.take.file;
    }
    switch (e.type) {
      case "pack-ready": raise(s, "pack ready"); break;
      case "generated": raise(s, "generated"); s.problem = ""; break;
      case "download-failed": raise(s, "generated"); s.problem = e.note || "download failed: download it again from Flow Music"; break;
      case "downloaded": raise(s, "downloaded"); s.problem = ""; break;
      case "filed": case "delivered": case "assigned":
        raise(s, "filed"); s.problem = "";
        if (t) { if (e.path) t.path = e.path; t.verified = !!e.verified; }
        break;
      case "kept":
        s.status = "kept"; s.problem = "";
        if (t) { t.review = "keep"; if (e.path) t.path = e.path; if (e.verified != null) t.verified = !!e.verified; }
        break;
      case "disposed":
        if (t) t.review = "dispose";
        if (s.takes.length && s.takes.every((x) => x.review === "dispose")) { s.status = "pack ready"; s.problem = "every take disposed: make it again"; }
        break;
      default: break;
    }
    const kept = s.takes.find((x) => x.review === "keep");
    s.path = kept?.path || s.takes.find((x) => x.path)?.path || s.path;
    s.verified = !!(kept ? kept.verified : s.takes.some((x) => x.verified));
  }
  for (const A of albums) {
    for (const s of A.songs) s.seconds = songSeconds(s);
    A.made = A.songs.filter((s) => (RANK[s.status] ?? 0) >= RANK.generated).length;
    A.kept = A.songs.filter((s) => s.status === "kept").length;
    A.filed = A.songs.filter((s) => s.path).length; // on the Desktop (the filer or Review & file put it there)
    A.problems = A.songs.filter((s) => s.problem).length;
    A.runtime = A.songs.reduce((n, s) => n + (s.seconds || 0), 0);
    A.runtimeKnown = A.songs.filter((s) => s.seconds).length;
    A.credits = A.songs.reduce((n, s) => n + s.credits, 0);
    A.complete = A.made >= A.size;
  }
  const sum = (k) => albums.reduce((n, a) => n + a[k], 0);
  return {
    albums,
    totals: { made: sum("made"), of: sum("size"), kept: sum("kept"), filed: sum("filed"), problems: sum("problems"), runtime: sum("runtime"), runtimeKnown: sum("runtimeKnown"), credits, albums: albums.length, complete: albums.filter((a) => a.complete).length },
    lastEvent: last,
  };
}
/** A song's length: its kept take, else its first take that has a length. */
export function songSeconds(s) {
  const k = s.takes.find((t) => t.review === "keep" && t.seconds) || s.takes.find((t) => t.seconds);
  return k ? k.seconds : null;
}

// ---------- plain words ----------
export const STATUS_WORDS = {
  planned: "Not written yet", "pack ready": "Prompt ready", generated: "Made in Flow", downloaded: "Downloaded",
  filed: "On your Desktop, waiting for keep or dispose", kept: "Kept",
};
export const statusWord = (s) => STATUS_WORDS[s.status] || s.status;
export const songName = (s) => s.title || `Track ${s.no} (title not in FLOWSMITH yet)`;
/** One line of the activity feed. */
export function activityLine(e) {
  const where = e.track?.no ? `${e.track.title || `track ${e.track.no}`} (${albumShort(e.album)}, track ${e.track.no})` : albumShort(e.album);
  const take = e.take?.k ? ` take ${e.take.k}${e.take.seconds ? `, ${mmss(e.take.seconds)}` : ""}` : "";
  switch (e.type) {
    case "reported": return `${albumShort(e.album)}: you reported ${e.made?.length || 0} made${e.failed?.length ? `, track ${e.failed.join(", ")} download failed` : ""}${e.packReady ? ", prompts ready" : ""}`;
    case "pack-ready": return `${where}: prompt ready`;
    case "generated": return `${where}: made in Flow Music${e.credits ? ` (${e.credits} credits)` : ""}`;
    case "download-failed": return `${where}: the download failed`;
    case "downloaded": return `${where}: downloaded${take}`;
    case "filed": return `${where}: put on your Desktop for review,${take}${e.verified ? " ✓ checked" : ""}`;
    case "delivered": return `${where}: sent to your computer from the cloud,${take}${e.verified ? " ✓ checked" : ""}`;
    case "assigned": return `${where}: moved out of Unsorted${take}`;
    case "kept": return `${where}: you kept${take}`;
    case "disposed": return `${where}: you disposed${take}`;
    case "credits": return `${e.credits} Flow credits used${e.note ? `: ${e.note}` : ""}`;
    default: return e.note || e.type;
  }
}
const albumShort = (a) => (a?.no ? `Album ${a.no}` : a?.title || "an album");

/** The one thing to do next, from the projection. */
export function nextStep(P) {
  for (const A of P.albums) for (const s of A.songs) if (s.problem) return { text: `${albumShort(A)}, track ${s.no}: ${s.problem}`, album: A.no, song: s.no };
  for (const A of P.albums) { const w = A.songs.find((s) => s.status === "filed"); if (w) return { text: `${albumShort(A)}, ${songName(w)}: listen, then keep or dispose`, album: A.no, song: w.no }; }
  for (const A of P.albums) if (A.made < A.size && A.packReady) { const s = A.songs.find((x) => (RANK[x.status] ?? 0) < RANK.generated); if (s) return { text: `${albumShort(A)}: make track ${s.no}${s.title ? `, ${s.title}` : ""}`, album: A.no, song: s.no }; }
  for (const A of P.albums) if (!A.packReady && A.made < A.size) return { text: `${albumShort(A)}: paste its pack in FLOWSMITH`, album: A.no };
  return { text: "Every album is made. Next: release production." };
}

/** Ed's report of 2026-12-20, as seed events (data/ops-seed.json holds the same). */
export function seedFrom(report) {
  return (report?.events || []).map((e) => ({ format: EVENT_FORMAT, source: "ed", ...e }));
}
