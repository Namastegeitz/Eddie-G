// FLOWSMITH auto-filer, the pure part (no files, no DOM): shared by the filer program that runs on Ed's computer
// (filer/agent.mjs) and by FLOWSMITH's screens. It decides, for each finished download, whether it is a Flow Music
// song and where it belongs:
//   Desktop/Flow Music Albums/<Album>/<NN - Song>/Review/take K - <Flow title>.<ext>   until Ed rules on it
//   Desktop/Flow Music Albums/<Album>/<NN - Song>/<NN - Song> (take K).<ext>           once Ed keeps it
//   Desktop/Flow Music Albums/<Album>/<NN - Song>/Review/Disposed/...                  once Ed disposes it
//   Desktop/Flow Music Albums/Unsorted/<file>                                          when the song can't be named
// Evidence only, never a guess: the Conductor's own folders, the browser's record of where a file came from
// (Windows Zone.Identifier, macOS "where from"), an exact title or a title Ed has assigned before, or the song Ed
// said he is making now. Anything else from Flow goes to Unsorted with the reason; anything not from Flow is left alone.

export const ROOT = "Flow Music Albums";
export const UNSORTED = "Unsorted";
export const REVIEW = "Review";
export const DISPOSED = "Disposed";
export const HOME = "_filer"; // the filer's own notes inside Flow Music Albums: status, ledger, routes, messages
export const ROUTES_FORMAT = "flowsmith.filer-routes/1";
export const MESSAGE_FORMAT = "flowsmith.filer-message/1";
export const STATUS_FORMAT = "flowsmith.filer-status/1";
export const MANIFEST_FORMAT = "flowsmith.album-manifest/1";
export const MEDIA = /\.(mp3|wav|m4a|aac|flac|ogg|oga|opus|mp4|m4v|mov|webm)$/i;
export const VIDEO = /\.(mp4|m4v|mov|webm)$/i;
export const PARTIAL = /\.(crdownload|part|partial|download|opdownload|tmp)$|^~\$|^\.~|\.flowsmith-tmp$/i;
export const MESSAGE_FILE = /^flowsmith-filer(?:[-_ ][\w .()-]*)?\.json$/i;
export const TEXT_KEEP = /^(prompt\.txt|links\.txt|lyrics\.txt|brief\.json)$/i; // the Conductor's notes that travel with a song
export const FLOW_HOSTS = ["flowmusic.app"];
export const FLOWSMITH_HOSTS = ["namastegeitz.github.io", "claude.ai", "claudeusercontent.com"];
export const NOW_MAKING_HOURS = 3;
export const MAX_TAKES = 8;

const pad2 = (n) => String(n).padStart(2, "0");
const SONG_DIR = /^(\d{1,2})\s*-\s*(.+)$/;
const TAKE_FILE = /^take\s*(\d+)\s*-\s*(.+?)(\.[a-z0-9]+)$/i;

// Keep identical to conductor.js and conductor/lib.js (tests/filer.test.mjs checks they match).
const RESERVED = /^(con|prn|aux|nul|com[0-9]|lpt[0-9])$/i;
export function safeSegment(s, max = 50) {
  let t = String(s ?? "").normalize("NFC")
    .replace(/[\u0000-\u001f\u007f<>:"/\\|?*]+/g, " ")
    .replace(/[​-‏‪-‮⁦-⁩﻿]/g, "")
    .replace(/\s+/g, " ").trim()
    .replace(/^[.\s]+/, "");
  if (t.length > max) t = t.slice(0, max);
  t = t.replace(/[.\s]+$/, "");
  if (!t) t = "Untitled";
  if (RESERVED.test(t.split(".")[0])) t = `_${t}`;
  return t;
}
export const songFolder = (no, title) => `${pad2(no)} - ${safeSegment(title, 50)}`;
export const extOf = (name) => (String(name).match(/\.[a-z0-9]+$/i)?.[0] || "").toLowerCase();
export const stem = (name) => String(name).replace(/\.[a-z0-9]+$/i, "");
/** The name a kept take gets in its song folder: "05 - Mouse Beneath the Snow (take 1).mp3". */
export const keptName = (no, title, k, ext) => `${songFolder(no, title)} (take ${k})${String(ext).toLowerCase()}`;
/** The name a take waits under in Review: "take 2 - Wren Dawn.mp3" (the Flow title kept, so Ed recognises it). */
export const reviewName = (k, flowTitle, ext) => `take ${k} - ${safeSegment(flowTitle, 60)}${String(ext).toLowerCase()}`;

/** A title reduced to its words, for matching: accents, case, "take 1 -", copy numbers and punctuation don't count. */
export function normTitle(s) {
  return String(s || "").normalize("NFKD").replace(/[\u0300-\u036f]/g, "").toLowerCase()
    .replace(/\.[a-z0-9]{2,4}$/, "")
    .replace(/^take\s*\d+\s*[-–—:]\s*/, "")
    .replace(/\s*[([]\s*(\d{1,2}|copy|alt|take\s*\d+)\s*[)\]]\s*$/g, "")
    .replace(/\s*[-_ ]\s*(copy|\d{1,2})$/g, "")
    .replace(/&/g, " and ").replace(/['’`]/g, "")
    .replace(/[^a-z0-9]+/g, " ").trim();
}

// ---------- where a download came from ----------
/** The URLs in a Windows Zone.Identifier stream (HostUrl, ReferrerUrl). */
export function zoneUrls(text) {
  return String(text || "").split(/\r?\n/).map((l) => l.match(/^\s*(?:HostUrl|ReferrerUrl)\s*=\s*(.+?)\s*$/i)?.[1]).filter(Boolean);
}
/** The URLs in a macOS kMDItemWhereFroms value (a binary plist: its strings are stored as plain text). */
export function whereFromUrls(raw) {
  const s = typeof raw === "string" ? raw : new TextDecoder("latin1").decode(raw || new Uint8Array());
  return [...s.matchAll(/(?:https?|blob:https?):\/\/[\x21-\x7e]+/g)].map((m) => m[0].replace(/[\x00-\x20]+$/, ""));
}
const hostOf = (u) => { try { return new URL(String(u).replace(/^blob:/, "")).hostname.toLowerCase(); } catch { return ""; } };
const onHost = (u, hosts) => { const h = hostOf(u); return !!h && hosts.some((x) => h === x || h.endsWith(`.${x}`)); };
/** { known, urls, flow, flowsmith }: known = the system recorded an origin at all. */
export function originOf(urls, { flowHosts = FLOW_HOSTS, flowsmithHosts = FLOWSMITH_HOSTS } = {}) {
  const list = (urls || []).filter(Boolean);
  return { known: list.length > 0, urls: list, flow: list.some((u) => onHost(u, flowHosts)), flowsmith: list.some((u) => onHost(u, flowsmithHosts)) };
}

// ---------- the song list (routes) ----------
/**
 * The filer's song list: every album FLOWSMITH knows with its tracks, and the titles Flow gave each song (aliases).
 * albums: [{ no?, title, folder?, tracks: [{ no, title, aliases? }] }]
 */
export function makeRoutes(albums, { nowMaking = null, updatedAt = new Date().toISOString(), from = "flowsmith" } = {}) {
  return {
    format: ROUTES_FORMAT, updatedAt, from,
    albums: (albums || []).filter((a) => a && a.title).map((a) => ({
      no: Number.isInteger(a.no) ? a.no : null, title: String(a.title), folder: a.folder || safeSegment(a.title, 50), tracks: Math.max(Number(a.size) || 15, ...(a.tracks || []).map((t) => t.no || 0)),
      songs: (a.tracks || []).filter((t) => Number.isInteger(t.no) && t.no > 0).map((t) => ({ no: t.no, title: String(t.title || ""), aliases: [...new Set((t.aliases || []).map(String).filter(Boolean))] })),
    })),
    nowMaking,
  };
}
/** The routes FLOWSMITH ships with, from data/christmas-albums.json (Album 5's titles, Album 1 track 2). */
export function routesFromChristmasData(json, opts = {}) {
  return makeRoutes((json?.albums || []).map((a) => ({
    no: a.no, title: a.title, size: a.tracks,
    tracks: [...(a.songs || []), ...(a.known || [])].map((s) => ({ no: s.no, title: s.title, aliases: (s.takes || []).map((k) => k.title).filter(Boolean) })),
  })), { from: "flowsmith data", ...opts });
}
/** Merge a newer song list into the one the filer holds: titles update, aliases are never lost, albums never vanish. */
export function mergeRoutes(old, fresh) {
  if (!old?.albums) return fresh;
  if (!fresh?.albums) return old;
  const albums = old.albums.map((a) => ({ ...a, songs: a.songs.map((s) => ({ ...s, aliases: [...s.aliases] })) }));
  for (const fa of fresh.albums) {
    let a = albums.find((x) => (fa.no && x.no === fa.no) || x.folder === fa.folder);
    if (!a) { albums.push({ ...fa, songs: fa.songs.map((s) => ({ ...s })) }); continue; }
    Object.assign(a, { title: fa.title, folder: a.folder || fa.folder, no: a.no ?? fa.no, tracks: Math.max(a.tracks || 15, fa.tracks || 15) });
    for (const fs of fa.songs) {
      const s = a.songs.find((x) => x.no === fs.no);
      if (!s) a.songs.push({ ...fs });
      else { if (fs.title) s.title = fs.title; s.aliases = [...new Set([...s.aliases, ...fs.aliases])]; }
    }
    a.songs.sort((x, y) => x.no - y.no);
  }
  return { ...old, ...fresh, albums, nowMaking: fresh.nowMaking !== undefined ? fresh.nowMaking : old.nowMaking };
}
export const albumByFolder = (routes, folder) => {
  const f = String(folder || ""), base = f.replace(/ \(\d+\)$/, "");
  return (routes?.albums || []).find((a) => a.folder === f || a.folder === base) || null;
};
/** Teach the song list a Flow title (Ed assigned an Unsorted file, or the Conductor recorded it). */
export function addAlias(routes, albumFolder, no, flowTitle, title = "") {
  const r = routes?.albums ? routes : makeRoutes([]);
  let a = albumByFolder(r, albumFolder);
  if (!a) { a = { no: null, title: albumFolder, folder: albumFolder, tracks: 15, songs: [] }; r.albums.push(a); }
  let s = a.songs.find((x) => x.no === no);
  if (!s) { s = { no, title: title || "", aliases: [] }; a.songs.push(s); a.songs.sort((x, y) => x.no - y.no); }
  if (title && !s.title) s.title = title;
  const t = String(flowTitle || "").trim();
  if (t && normTitle(t) !== normTitle(s.title) && !s.aliases.some((x) => normTitle(x) === normTitle(t))) s.aliases.push(t);
  return r;
}
/** Every song whose title or Flow title is the same words as this one. */
export function titleMatches(routes, title) {
  const n = normTitle(title);
  if (!n) return [];
  const out = [];
  for (const a of routes?.albums || []) for (const s of a.songs) {
    if (s.title && normTitle(s.title) === n) out.push({ album: a, song: s, how: "title" });
    else if (s.aliases.some((x) => normTitle(x) === n)) out.push({ album: a, song: s, how: "Flow title Ed assigned before" });
  }
  return out;
}
export const nowMakingActive = (routes, now = new Date()) => {
  const m = routes?.nowMaking;
  return m && m.album && Number.isInteger(m.no) && new Date(m.until || 0) > now ? m : null;
};

/**
 * What to do with one finished file. rel: its path under the watched folder ("Flow Music Albums/<Album>/<NN - Song>/
 * take 1 - X.mp3" when the Conductor filed it, else just the name). origin: originOf(...).
 * → { act: "file" | "text" | "unsorted" | "message" | "skip", ... , why } (never a guess: "unsorted" says why).
 */
export function classify({ rel, origin = originOf([]), routes, now = new Date() }) {
  const parts = String(rel || "").replace(/\\/g, "/").split("/").filter(Boolean);
  const name = parts[parts.length - 1] || "";
  if (!name) return { act: "skip", why: "no name" };
  if (PARTIAL.test(name)) return { act: "skip", why: "still downloading", wait: true };
  if (MESSAGE_FILE.test(name) && parts.length === 1) {
    if (origin.known && !origin.flowsmith) return { act: "skip", why: "a filer message that didn't come from FLOWSMITH" };
    return { act: "message" };
  }
  const ext = extOf(name);
  const media = MEDIA.test(name);
  // 1. the Conductor's own folders: Flow Music Albums/<Album>/<NN - Song>/...
  const r = parts.indexOf(ROOT);
  if (r >= 0 && parts.length - r >= 4) {
    const albumDir = parts[r + 1], songDir = parts[r + 2], m = songDir.match(SONG_DIR);
    if (m && parts.length - r === 4) {
      const no = Number(m[1]);
      const A = albumByFolder(routes, albumDir);
      const known = A?.songs.find((s) => s.no === no);
      const album = A ? { no: A.no, title: A.title, folder: A.folder } : { no: null, title: albumDir.replace(/ \(\d+\)$/, ""), folder: safeSegment(albumDir.replace(/ \(\d+\)$/, ""), 50) };
      const song = { no, title: known?.title || m[2].trim() };
      if (no < 1 || (A && no > (A.tracks || 15) + 5)) return { act: "unsorted", name, ext, flowTitle: stem(name), why: `track number ${no} isn't on ${album.title}` };
      if (TEXT_KEEP.test(name)) return { act: "text", album, song, name, how: "the Conductor's song folder" };
      if (!media) return { act: "skip", why: "not audio or video" };
      const t = name.match(TAKE_FILE);
      return { act: "file", album, song, k: t ? Number(t[1]) : null, flowTitle: t ? t[2].trim() : stem(name), ext, how: "the Conductor's song folder" };
    }
  }
  if (!media) return { act: "skip", why: "not audio or video" };
  const flowTitle = stem(name).replace(/^take\s*\d+\s*-\s*/i, "").replace(/\s*\(\d{1,2}\)$/, "").trim(); // "Song (1).mp3" is the browser's copy number
  // 2. exact title (or a Flow title Ed assigned before)
  const hits = titleMatches(routes, flowTitle);
  if (hits.length === 1 && (origin.flow || !origin.known)) {
    const { album: A, song: s, how } = hits[0];
    return { act: "file", album: { no: A.no, title: A.title, folder: A.folder }, song: { no: s.no, title: s.title || flowTitle }, k: null, flowTitle, ext, how };
  }
  if (!origin.flow) return { act: "skip", why: origin.known ? "not from Flow Music" : "no record of where it came from, and no song has this title" };
  if (hits.length > 1) return { act: "unsorted", name, ext, flowTitle, why: `the title matches ${hits.length} songs (${hits.map((h) => `${h.album.title} ${pad2(h.song.no)}`).join(", ")})` };
  // 3. the song Ed said he is making now
  const nm = nowMakingActive(routes, now);
  if (nm) {
    const A = albumByFolder(routes, nm.album) || (routes?.albums || []).find((a) => a.no && a.no === nm.albumNo);
    if (A) {
      const s = A.songs.find((x) => x.no === nm.no);
      return { act: "file", album: { no: A.no, title: A.title, folder: A.folder }, song: { no: nm.no, title: s?.title || nm.title || "" }, k: null, flowTitle, ext, how: `you said you were making ${A.title} ${pad2(nm.no)}` };
    }
  }
  return { act: "unsorted", name, ext, flowTitle, why: "a Flow Music song FLOWSMITH can't name yet: assign it to an album and track" };
}

// ---------- album packs (.md) and album zips that land in Downloads ----------
export const PACK_FILE = /album.*\.md$/i;
export const ZIP_FILE = /\.zip$/i;
const ROLE_NOTE = /\s*\((?=[^()]*\b(?:title track|opener|closer|finale|emotional cent(?:er|re)|centerpiece|centrepiece|lead single|single|interlude|bonus|reprise|hidden track|outro|intro)\b)[^()]*\)\s*$/i;
/** A song title as Ed wrote it in a pack heading, minus a role note like "(title track, album opener)". */
export const packTitle = (s) => String(s || "").replace(/\*\*/g, "").replace(ROLE_NOTE, "").replace(/\s+/g, " ").trim();
/**
 * Ed's album pack (the markdown his Christmas threads write): "# Album 3 — Electric Reindeer Heart (15 tracks...)" and
 * "## Track 9 — Letters to the North". → { album: { no, title }, tracks: [{ no, title }] } or null when it isn't a pack.
 * Only headings (or bold lines) that say "Track N" count, so a numbered list of steps is never read as songs.
 */
export function parsePack(text, fileName = "") {
  const lines = String(text || "").split(/\r?\n/);
  let no = null, title = "";
  for (const l of lines.slice(0, 12)) {
    const m = l.match(/^#\s*Album\s*(\d{1,2})\s*[—–:\-]\s*(.+?)\s*$/i);
    if (m) { no = Number(m[1]); title = m[2].replace(/\s*\([^()]*\btracks?\b[^()]*\)\s*$/i, "").replace(/\s*\(v\d[^()]*\)\s*$/i, "").trim(); break; }
  }
  if (!no) { const m = String(fileName).match(/album\s*-?\s*(\d{1,2})/i); if (m) no = Number(m[1]); }
  const read = (re) => {
    const out = [];
    for (const l of lines) {
      const m = l.match(re);
      if (!m) continue;
      const n = Number(m[1]), t = packTitle(m[2]).replace(/^["“]|["”]$/g, "").trim();
      if (n >= 1 && n <= 20 && t && !out.some((x) => x.no === n)) out.push({ no: n, title: t });
    }
    return out;
  };
  // "## Track 9 — Letters to the North" (or **Track 9: ...**); else numbered headings "### 9. Letters to the North"
  let tracks = read(/^\s*(?:#{2,4}\s*|\*\*)\s*Track\s*(\d{1,2})\s*[—–:.)\-]\s*(.+?)\s*(?:\*\*)?\s*$/i);
  if (tracks.length < 3) tracks = read(/^\s*(?:#{2,4}\s*(?:\*\*)?|\*\*)\s*(\d{1,2})\s*[—–:.)\-]\s*(.+?)\s*(?:\*\*)?\s*$/);
  if (!no || tracks.length < 3) return null;
  tracks.sort((a, b) => a.no - b.no);
  return { album: { no, title }, tracks };
}
/** The song list a pack teaches the filer (its album keeps the folder name it already has). */
export function routesFromPack(pack, routes = null, opts = {}) {
  const old = (routes?.albums || []).find((a) => a.no === pack.album.no);
  const title = old?.title || pack.album.title;
  return makeRoutes([{ no: pack.album.no, title, folder: old?.folder || safeSegment(title, 50), size: Math.max(old?.tracks || 15, pack.tracks.length), tracks: pack.tracks }], { from: "album pack", ...opts });
}
/** Which album a zip holds, from its name: "Album 1 - Seed of Potentiality.zip", or an album's title. null = not ours. */
export function albumForZip(zipName, routes) {
  const s = stem(String(zipName).replace(/\s*\(\d{1,2}\)(?=\.zip$)/i, ""));
  const albums = routes?.albums || [];
  const m = s.match(/^\s*album\s*-?\s*(\d{1,2})\b/i);
  if (m) return albums.find((a) => a.no === Number(m[1])) || null;
  const n = normTitle(s);
  const hit = albums.filter((a) => n && (n === normTitle(a.title) || n.includes(normTitle(a.title))));
  return hit.length === 1 ? hit[0] : null;
}
/** Is this zip the whole "Flow Music Albums" folder (every album inside, in their own folders)? */
export const isAllAlbumsZip = (zipName) => normTitle(stem(zipName)).includes(normTitle(ROOT));
/**
 * Where one file inside an album zip goes. entry: its path in the zip ("Album 1/02 - Lanterns on the Treeline/take 1 -
 * Lanterns.mp3", "02 Lanterns on the Treeline.mp3", "Flow Music Albums/Velvet Snowfall/03 - .../x.mp4").
 * The album comes from a folder in the path that names an album, else from the zip. The track from an "NN - Title"
 * folder or file name, else an exact title. Never a guess: anything else in an album zip is "unsorted" with the reason.
 */
export function routeZipEntry({ zipName, entry, routes }) {
  const parts = String(entry || "").replace(/\\/g, "/").split("/").filter(Boolean);
  const name = parts[parts.length - 1] || "";
  if (!name || name.startsWith(".") || parts.includes("__MACOSX")) return { act: "skip", why: "system file" };
  if (!MEDIA.test(name)) return { act: "skip", why: "not audio or video" };
  const ext = extOf(name);
  const albums = routes?.albums || [];
  const byName = (p) => albums.find((a) => a.folder === p || normTitle(a.title) === normTitle(p) || a.folder === safeSegment(p, 50));
  let A = null;
  for (const p of parts.slice(0, -1)) { const a = byName(p.replace(/ \(\d+\)$/, "")) || (p.match(/^album\s*-?\s*(\d{1,2})\b/i) ? albums.find((x) => x.no === Number(p.match(/^album\s*-?\s*(\d{1,2})\b/i)[1])) : null); if (a) A = a; }
  A ||= albumForZip(zipName, routes);
  const flowTitle = stem(name).replace(/^take\s*\d+\s*-\s*/i, "").replace(/\s*\((?:take\s*)?\d{1,2}\)$/i, "").trim();
  if (!A) return { act: "unsorted", name, ext, flowTitle, why: `${zipName}: FLOWSMITH can't tell which album this is` };
  const album = { no: A.no, title: A.title, folder: A.folder };
  const k = (name.match(/^take\s*(\d+)\s*-/i) || name.match(/\(\s*take\s*(\d+)\s*\)\.[a-z0-9]+$/i) || name.match(/\btake\s*(\d+)\b/i) || [])[1];
  // the track: an "NN - Title" (or "NN Title") folder, then the file name itself
  let no = null, named = "";
  for (const p of [...parts.slice(0, -1)].reverse()) { const m = p.match(/^(\d{1,2})\s*[-–.]?\s+(.+)$/); if (m) { no = Number(m[1]); named = m[2].trim(); break; } }
  if (!no) { const m = stem(name).replace(/^take\s*\d+\s*-\s*/i, "").match(/^(\d{1,2})\s*[-–.]?\s+(.+?)(?:\s*\((?:take\s*)?\d{1,2}\))?$/i); if (m) { no = Number(m[1]); named = m[2].trim(); } }
  if (!no) {
    const t = normTitle(flowTitle);
    const hits = (A.songs || []).filter((s) => s.title && (normTitle(s.title) === t || (s.aliases || []).some((x) => normTitle(x) === t)));
    if (hits.length === 1) { no = hits[0].no; named = hits[0].title; }
  }
  if (!no || no < 1 || no > (A.tracks || 15) + 5) return { act: "unsorted", name, ext, flowTitle, album, why: `${zipName}: no track number or known title for ${name}` };
  const known = (A.songs || []).find((s) => s.no === no);
  return { act: "file", album, song: { no, title: known?.title || named }, k: k ? Number(k) : null, flowTitle: flowTitle.replace(/^(\d{1,2})\s*[-–.]?\s+/, ""), ext, how: `from ${zipName}` };
}

/** The next free take number in a song, given the take numbers already there. */
export const nextTake = (ks) => { let k = 1; const used = new Set((ks || []).filter(Number.isInteger)); while (used.has(k)) k++; return k; };
/** A name not already in the folder: "x.mp3", then "x (2).mp3", "x (3).mp3"... Nothing is ever overwritten. */
export function freeName(name, taken) {
  const has = (n) => (taken instanceof Set ? taken.has(n.toLowerCase()) : (taken || []).some((x) => String(x).toLowerCase() === n.toLowerCase()));
  if (!has(name)) return name;
  const e = extOf(name), b = name.slice(0, name.length - e.length);
  for (let i = 2; i < 1000; i++) { const n = `${b} (${i})${e}`; if (!has(n)) return n; }
  throw new Error(`No free name for ${name}`);
}

// ---------- the album manifest (flowsmith.album-manifest/1, the same file Review & file writes) ----------
export function blankManifest(album, now = new Date()) {
  return { format: MANIFEST_FORMAT, stage: "filed", filer: true, project: "", album: { no: album.no ?? null, title: album.title, folder: album.folder }, where: `${ROOT}/${album.folder}`, verified: false, filedAt: now.toISOString(), tracks: [] };
}
function trackIn(m, song) {
  let t = m.tracks.find((x) => x.no === song.no);
  if (!t) { t = { no: song.no, title: song.title, folder: songFolder(song.no, song.title), status: "review", takes: [] }; m.tracks.push(t); m.tracks.sort((a, b) => a.no - b.no); }
  if (song.title && !t.title) t.title = song.title;
  return t;
}
const trackStatus = (t) => {
  const r = t.takes.map((k) => k.review);
  return r.some((x) => x === "keep") ? "kept" : r.length && r.every((x) => x === "dispose") ? "disposed" : r.some((x) => x === "dispose" || x === "keep") ? "deciding" : "review";
};
/** Record a take the filer just put in a song's Review folder. take: { k, file, path, flowTitle, bytes, sha256, seconds, source, how, original, verified } */
export function noteTake(manifest, album, song, take, now = new Date()) {
  const m = manifest?.format === MANIFEST_FORMAT ? manifest : blankManifest(album, now);
  const t = trackIn(m, song);
  const prev = t.takes.find((k) => k.k === take.k);
  const row = { k: take.k, file: take.file, path: take.path, flowTitle: take.flowTitle || "", review: "pending", bytes: take.bytes || 0, sha256: take.sha256 || "", seconds: take.seconds ?? null, duration: take.seconds ? mmss(take.seconds) : null, plays: null, saved: true, verified: !!take.verified, source: take.source || "download", how: take.how || "", original: take.original || "", filedAt: now.toISOString() };
  if (prev) Object.assign(prev, row); else t.takes.push(row);
  t.takes.sort((a, b) => a.k - b.k);
  t.status = trackStatus(t);
  return touch(m, now);
}
/** Ed's ruling on a take; file/path say where it now lives (the filer moves it first). */
export function ruleTake(manifest, no, k, ruling, { file, path, by = "Ed", now = new Date() } = {}) {
  const t = manifest?.tracks?.find((x) => x.no === no), take = t?.takes.find((x) => x.k === k);
  if (!take) return false;
  take.review = ruling; take.ruledAt = now.toISOString(); take.ruledBy = by;
  if (file) take.file = file;
  if (path) take.path = path;
  t.status = trackStatus(t);
  touch(manifest, now);
  return true;
}
function touch(m, now) {
  m.filedAt = now.toISOString();
  const kept = m.tracks.flatMap((t) => t.takes.filter((k) => k.review === "keep"));
  m.verified = kept.length > 0 && kept.every((k) => k.verified);
  return m;
}
export function manifestText(m) {
  const out = [`${m.album.no ? `ALBUM ${m.album.no}: ` : ""}${m.album.title}`, `Where: ${m.where}`, `Updated: ${m.filedAt}`, "Takes wait in each song's Review folder until you keep or dispose them.", ""];
  for (const t of m.tracks) {
    out.push(`${pad2(t.no)} - ${t.title}  [${t.status}]`);
    for (const k of t.takes) out.push(`   take ${k.k}: ${k.file}  ${k.duration || "?:??"}  ${k.review === "pending" ? "waiting for your ruling" : k.review}${k.verified ? "  ✓ checked on disk" : ""}`);
  }
  return out.join("\n");
}

// ---------- messages from FLOWSMITH (a small JSON download, or written into the folder) ----------
/** kinds: routes (the song list), now-making, rule (keep/dispose a take), assign (an Unsorted file to a song),
 * adopt (a download with no record of where it came from: Ed says it is a Flow song, or not). */
export function makeMessage(kind, body, now = new Date()) {
  return { format: MESSAGE_FORMAT, kind, at: now.toISOString(), ...body };
}
export function checkMessage(msg) {
  if (!msg || msg.format !== MESSAGE_FORMAT) return "not a FLOWSMITH filer message";
  const k = msg.kind;
  if (k === "routes") return msg.routes?.format === ROUTES_FORMAT ? "" : "the song list is missing";
  if (k === "now-making") return msg.nowMaking === null || (msg.nowMaking?.album && Number.isInteger(msg.nowMaking.no)) ? "" : "now-making needs an album and a track";
  if (k === "rule") return (msg.rulings || []).every((r) => r.album && Number.isInteger(r.no) && Number.isInteger(r.k) && ["keep", "dispose"].includes(r.ruling)) && (msg.rulings || []).length ? "" : "each ruling needs album, track, take and keep/dispose";
  if (k === "assign") return (msg.assign || []).every((a) => a.file && a.album && Number.isInteger(a.no)) && (msg.assign || []).length ? "" : "each assignment needs the file, an album and a track";
  if (k === "adopt") return (msg.files || []).every((f) => f.id && ["flow", "ignore"].includes(f.as)) && (msg.files || []).length ? "" : "each file needs its id and flow or ignore";
  return `unknown message kind “${k}”`;
}
export const messageName = (kind, now = new Date()) => `flowsmith-filer-${kind}-${now.toISOString().replace(/[:.]/g, "-")}.json`;

// ---------- how long a take is (read from the file itself; no decoder needed) ----------
const u32 = (b, o) => ((b[o] << 24) | (b[o + 1] << 16) | (b[o + 2] << 8) | b[o + 3]) >>> 0;
const u32le = (b, o) => (b[o] | (b[o + 1] << 8) | (b[o + 2] << 16) | (b[o + 3] << 24)) >>> 0;
const ascii = (b, o, n) => String.fromCharCode(...b.subarray(o, o + n));
const MP3_BR = { 1: [0, 32, 40, 48, 56, 64, 80, 96, 112, 128, 160, 192, 224, 256, 320], 2: [0, 8, 16, 24, 32, 40, 48, 56, 64, 80, 96, 112, 128, 144, 160] };
const MP3_SR = { 3: [44100, 48000, 32000], 2: [22050, 24000, 16000], 0: [11025, 12000, 8000] };
function mp3Seconds(b) {
  let o = 0;
  if (ascii(b, 0, 3) === "ID3") o = 10 + (((b[6] & 0x7f) << 21) | ((b[7] & 0x7f) << 14) | ((b[8] & 0x7f) << 7) | (b[9] & 0x7f));
  for (let n = 0; o + 4 < b.length && n < 65536; o++, n++) {
    if (b[o] !== 0xff || (b[o + 1] & 0xe0) !== 0xe0) continue;
    const ver = (b[o + 1] >> 3) & 3, layer = (b[o + 1] >> 1) & 3, bri = b[o + 2] >> 4, sri = (b[o + 2] >> 2) & 3, mono = (b[o + 3] >> 6) === 3;
    if (ver === 1 || layer !== 1 || bri === 0 || bri === 15 || sri === 3) continue; // Layer III only
    const sr = MP3_SR[ver][sri], kbps = MP3_BR[ver === 3 ? 1 : 2][bri], spf = ver === 3 ? 1152 : 576;
    const side = ver === 3 ? (mono ? 17 : 32) : (mono ? 9 : 17);
    const x = o + 4 + side, tag = ascii(b, x, 4);
    if ((tag === "Xing" || tag === "Info") && (b[x + 7] & 1)) return (u32(b, x + 8) * spf) / sr;
    if (ascii(b, o + 36, 4) === "VBRI") return (u32(b, o + 36 + 14) * spf) / sr;
    let end = b.length;
    if (end > 128 && ascii(b, end - 128, 3) === "TAG") end -= 128;
    return ((end - o) * 8) / (kbps * 1000);
  }
  return null;
}
function wavSeconds(b) {
  let o = 12, rate = 0;
  while (o + 8 <= b.length) {
    const id = ascii(b, o, 4), size = u32le(b, o + 4);
    if (id === "fmt ") rate = u32le(b, o + 16);
    if (id === "data") return rate ? Math.min(size, b.length - o - 8) / rate : null;
    o += 8 + size + (size % 2);
  }
  return null;
}
function mp4Seconds(b) {
  const walk = (s, e) => {
    for (let o = s; o + 8 <= e;) {
      let size = u32(b, o); const type = ascii(b, o + 4, 4); let h = 8;
      if (size === 1) { size = u32(b, o + 8) * 4294967296 + u32(b, o + 12); h = 16; }
      if (size === 0) size = e - o;
      if (size < h) return null;
      if (type === "moov") return walk(o + h, Math.min(e, o + size));
      if (type === "mvhd") {
        const v = b[o + h];
        const ts = v === 1 ? u32(b, o + h + 20) : u32(b, o + h + 12);
        const du = v === 1 ? u32(b, o + h + 24) * 4294967296 + u32(b, o + h + 28) : u32(b, o + h + 16);
        return ts ? du / ts : null;
      }
      o += size;
    }
    return null;
  };
  return walk(0, b.length);
}
function flacSeconds(b) {
  if (ascii(b, 0, 4) !== "fLaC") return null;
  const o = 8; // STREAMINFO body
  const sr = (b[o + 10] << 12) | (b[o + 11] << 4) | (b[o + 12] >> 4);
  const total = (b[o + 13] & 0x0f) * 4294967296 + u32(b, o + 14);
  return sr ? total / sr : null;
}
/** Seconds of audio in a file's bytes (MP3, WAV, MP4/M4A/MOV, FLAC); null when it can't tell (OGG, WebM). */
export function mediaSeconds(bytes, name = "") {
  const b = bytes instanceof Uint8Array ? bytes : new Uint8Array(bytes || []);
  if (b.length < 16) return null;
  try {
    const e = extOf(name);
    const s = ascii(b, 0, 4) === "RIFF" ? wavSeconds(b) : ascii(b, 0, 4) === "fLaC" ? flacSeconds(b) : ascii(b, 4, 4) === "ftyp" || /\.(mp4|m4a|m4v|mov)$/.test(e) ? mp4Seconds(b) : /\.(ogg|oga|opus|webm)$/.test(e) ? null : mp3Seconds(b);
    return s && isFinite(s) && s > 0 ? Math.round(s * 100) / 100 : null;
  } catch { return null; }
}
export const mmss = (s) => { const t = Math.max(0, Math.round(+s || 0)); return `${Math.floor(t / 60)}:${pad2(t % 60)}`; };

// ---------- the filer's status, as FLOWSMITH shows it ----------
export function blankStatus(now = new Date()) {
  return { format: STATUS_FORMAT, version: "", on: false, startedAt: now.toISOString(), heartbeatAt: now.toISOString(), watching: [], lastFiled: null, albums: [], waiting: [], unsorted: [], maybe: [], errors: [], counts: { filed: 0, duplicates: 0, skipped: 0, waitingDownload: 0 }, remote: { state: "off" } };
}
/** Is the filer running? It writes a heartbeat every few seconds; older than 90 s means it stopped. */
export function filerState(status, now = new Date()) {
  if (!status || status.format !== STATUS_FORMAT) return { on: false, text: "No filer has reported yet." };
  const age = (now - new Date(status.heartbeatAt || 0)) / 1000;
  if (status.on === false) return { on: false, text: `The filer was turned off ${ago(age)}.` };
  if (age > 90) return { on: false, text: `The filer last checked in ${ago(age)}: your computer may be off or asleep.` };
  return { on: true, text: "The filer is on and watching your downloads." };
}
export function ago(seconds) {
  const s = Math.max(0, Math.round(seconds));
  if (s < 60) return "just now";
  if (s < 3600) return `${Math.round(s / 60)} min ago`;
  if (s < 86400) return `${Math.round(s / 3600)} h ago`;
  return `${Math.round(s / 86400)} days ago`;
}
/** Plain words for an error the filer hit. */
export function plainError(e, what = "") {
  const c = e?.code || "";
  const head = what ? `${what}: ` : "";
  if (c === "ENOSPC") return `${head}the disk is full.`;
  if (c === "EACCES" || c === "EPERM") return `${head}Windows or macOS didn't allow it (the file may be open in another program).`;
  if (c === "EBUSY") return `${head}the file is still in use; the filer tries again.`;
  if (c === "ENOENT") return `${head}the file was moved or deleted before the filer got to it.`;
  return `${head}${e?.message || e}`;
}
