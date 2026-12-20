// Review & file: open an album folder the Conductor filled (Downloads/Flow Music Albums/<Album>/<NN - Song>/) or a
// song's loose takes, press play, keep or dispose each take, then file only the kept songs into
// Desktop/Flow Music Albums/<Album>/<NN - Song>/ with an album manifest, re-checked on disk after writing.
// Nothing is ever deleted: a disposed take stays where it was (Ed's call). The pure parts are tested in node;
// the browser parts (folder reading, decoding, writing) are small and run in the smoke test with OPFS folders.
import { safeSegment, songFolder } from "./conductor.js";

export const MANIFEST_FORMAT = "flowsmith.album-manifest/1";
export const ROOT = "Flow Music Albums";
// A take is any file with the song's sound: audio, or a video Flow Music downloads (.mp4). Videos are filed as they
// are, and their sound is decoded and checked the same way.
export const VIDEO = /\.(mp4|m4v|mov|webm)$/i;
export const AUDIO = /\.(mp3|wav|m4a|aac|ogg|oga|opus|flac|mp4|m4v|mov|webm)$/i;
const SONG_DIR = /^(\d{1,2})\s*-\s*(.+)$/;
const TAKE = /^take\s*(\d+)\s*-\s*(.+)\.[a-z0-9]+$/i;
const pad2 = (n) => String(n).padStart(2, "0");
const leaf = (p) => String(p || "").split("/").pop();

/**
 * Read a list of files (relative paths, as a folder picker gives them) into an album: one entry per song folder,
 * takes in order, the prompt and links files, and the album manifest if the Conductor wrote one.
 * entries: [{ path: "Wild Songs, No Words/04 - Wren at First Light/take 1 - Wren.mp3", file, size }]
 */
export function scanAlbum(entries, { title = "" } = {}) {
  const rows = (entries || []).map((e) => ({ ...e, parts: String(e.path || e.name || "").replace(/\\/g, "/").split("/").filter(Boolean) })).filter((e) => e.parts.length);
  // a folder picker names the picked folder first; drop it when every path shares it and it is not a song folder
  let albumDir = "";
  const first = new Set(rows.map((r) => r.parts[0]));
  if (first.size === 1 && rows.every((r) => r.parts.length > 1) && !SONG_DIR.test(rows[0].parts[0])) {
    albumDir = rows[0].parts[0];
    for (const r of rows) r.parts = r.parts.slice(1);
  }
  const songs = new Map(), loose = [], warnings = [];
  let manifest = null;
  for (const r of rows) {
    if (r.parts.length === 1) {
      if (/^manifest\.json$/i.test(r.parts[0])) manifest = r;
      else if (AUDIO.test(r.parts[0])) loose.push(r);
      continue;
    }
    const m = r.parts[0].match(SONG_DIR);
    if (!m || r.parts.length > 2) continue;
    const no = +m[1];
    if (!songs.has(no)) songs.set(no, { no, title: m[2].trim(), folder: r.parts[0], takes: [], prompt: null, links: null, brief: null });
    const s = songs.get(no), name = r.parts[1];
    if (AUDIO.test(name)) {
      const t = name.match(TAKE);
      s.takes.push({ k: t ? +t[1] : 0, name, flowTitle: t ? t[2].trim() : name.replace(AUDIO, ""), file: r.file || null, size: r.size ?? r.file?.size ?? 0, path: r.parts.join("/") });
    } else if (/^prompt\.txt$/i.test(name)) s.prompt = r;
    else if (/^links\.txt$/i.test(name)) s.links = r;
    else if (/^brief\.json$/i.test(name)) s.brief = r;
  }
  const list = [...songs.values()].sort((a, b) => a.no - b.no);
  for (const s of list) {
    s.takes.sort((a, b) => (a.k || 99) - (b.k || 99) || a.name.localeCompare(b.name));
    s.takes.forEach((t, i) => { if (!t.k) t.k = i + 1; });
    if (!s.takes.length) warnings.push(`${s.folder} has no audio or video yet.`);
  }
  if (!list.length && !loose.length) warnings.push("No song folders or audio found. Pick the album folder inside Downloads › Flow Music Albums.");
  const name = title || albumDir || "Album";
  return { title: name, folder: safeSegment(name, 50), songs: list, loose, manifest, warnings };
}

/** One song's loose takes (files Ed downloaded by hand), as a one-song album. */
export function looseSong({ albumTitle, no, title, files }) {
  const takes = [...(files || [])].filter((f) => AUDIO.test(f.name || "")).map((f, i) => ({ k: i + 1, name: `take ${i + 1} - ${safeSegment(String(f.name).replace(AUDIO, ""), 60)}${(String(f.name).match(AUDIO) || [".mp3"])[0].toLowerCase()}`, flowTitle: String(f.name).replace(AUDIO, ""), file: f, size: f.size || 0, path: f.name }));
  return { title: albumTitle, folder: safeSegment(albumTitle, 50), songs: [{ no, title, folder: songFolder(no, title), takes, prompt: null, links: null, brief: null }], loose: [], manifest: null, warnings: takes.length ? [] : ["Pick the song's audio or video files (MP3, WAV or MP4)."] };
}

// ---------- decisions ----------
/** Ed's keep/dispose per take, kept per album folder and song number: reviews[folder][NN][takeName] = {d, at}. */
export function decide(reviews, folder, no, takeName, d, now = new Date()) {
  if (!["keep", "dispose", null].includes(d)) throw new Error("keep or dispose");
  const R = { ...(reviews || {}) };
  const A = { ...(R[folder] || {}) };
  const S = { ...(A[pad2(no)] || {}) };
  if (d === null) delete S[takeName]; else S[takeName] = { d, at: now.toISOString() };
  A[pad2(no)] = S; R[folder] = A;
  return R;
}
export const decisionOf = (reviews, folder, no, takeName) => reviews?.[folder]?.[pad2(no)]?.[takeName]?.d || null;

/** A song is kept once every take is decided and at least one is kept; disposed when every take is disposed. */
export function songOutcome(reviews, folder, song) {
  const ds = song.takes.map((t) => decisionOf(reviews, folder, song.no, t.name));
  if (!ds.length) return "no audio";
  if (ds.some((d) => !d)) return ds.some(Boolean) ? "deciding" : "pending";
  return ds.includes("keep") ? "kept" : "disposed";
}

// ---------- the "plays" check ----------
/** Duration, peak and loudness from decoded samples. A take plays when it lasts over 5 s and is not silent. */
export function audioStats(samples, sampleRate) {
  const n = samples?.length || 0;
  const duration = sampleRate > 0 ? n / sampleRate : 0;
  let peak = 0, sum = 0, cnt = 0;
  const step = Math.max(1, Math.floor(n / 200000));
  for (let i = 0; i < n; i += step) { const v = Math.abs(samples[i]); if (v > peak) peak = v; sum += v * v; cnt++; }
  const rms = cnt ? Math.sqrt(sum / cnt) : 0;
  return { duration: Math.round(duration * 100) / 100, peak: Math.round(peak * 1000) / 1000, rms: Math.round(rms * 10000) / 10000, plays: duration > 5 && peak > 0.01 };
}
export const mmss = (s) => { const t = Math.max(0, Math.round(+s || 0)); return `${Math.floor(t / 60)}:${pad2(t % 60)}`; };

/** Decode a take on the device (8 kHz mono is plenty to prove it plays) and measure it. Never uploads anything. */
export async function measureAudio(file) {
  try {
    const buf = await file.arrayBuffer();
    const Ctx = globalThis.OfflineAudioContext || globalThis.webkitOfflineAudioContext;
    if (!Ctx) return { plays: null, error: "This browser can't decode audio here." };
    const ctx = new Ctx(1, 1, 8000);
    const audio = await new Promise((res, rej) => { const p = ctx.decodeAudioData(buf, res, rej); if (p?.then) p.then(res, rej); });
    return audioStats(audio.getChannelData(0), audio.sampleRate);
  } catch (e) { return { plays: false, duration: 0, error: `Won't decode: ${e?.message || e}` }; }
}

// ---------- filing ----------
/** What gets written: only kept takes of fully decided songs, plus their prompt and links files. */
/**
 * Carry Ed's decisions made outside this tab (in chat, recorded on the track) onto the takes in a folder: take N is
 * kept when N is in decided.keep, disposed when in decided.dispose. Only songs with no decision here yet; a choice made
 * in this tab always wins. decisions: Map(track number → { keep: [k], dispose: [k], on }).
 */
export function carryDecisions(reviews, session, decisions) {
  let R = reviews || {};
  const carried = [];
  for (const s of session?.songs || []) {
    const d = decisions?.get(s.no);
    if (!d || !s.takes.length || s.takes.some((t) => decisionOf(R, session.folder, s.no, t.name))) continue;
    const at = /^\d{4}-\d{2}-\d{2}$/.test(d.on || "") ? new Date(`${d.on}T12:00:00Z`) : new Date();
    const done = [];
    for (const t of s.takes) {
      const v = (d.keep || []).includes(t.k) ? "keep" : (d.dispose || []).includes(t.k) ? "dispose" : null;
      if (v) { R = decide(R, session.folder, s.no, t.name, v, at); done.push({ k: t.k, d: v }); }
    }
    if (done.length) carried.push({ no: s.no, title: s.title, on: d.on || "", by: d.by || "Ed", takes: done });
  }
  return { reviews: R, carried };
}

export function filePlan(session, reviews, { albumTitle } = {}) {
  const album = safeSegment(albumTitle || session.title, 50);
  const songs = [], waiting = [];
  for (const s of session.songs) {
    const out = songOutcome(reviews, session.folder, s);
    if (out !== "kept") { waiting.push({ no: s.no, title: s.title, outcome: out }); continue; }
    const kept = s.takes.filter((t) => decisionOf(reviews, session.folder, s.no, t.name) === "keep");
    const files = kept.map((t) => ({ name: t.name, take: t }));
    if (s.prompt) files.push({ name: "prompt.txt", entry: s.prompt });
    else if (s.promptText) files.push({ name: "prompt.txt", text: s.promptText });
    if (s.links) files.push({ name: "links.txt", entry: s.links });
    songs.push({ no: s.no, title: s.title, dir: songFolder(s.no, s.title), files, kept: kept.map((t) => t.name), disposed: s.takes.filter((t) => t.name && !kept.includes(t)).map((t) => t.name) });
  }
  return { root: ROOT, album, songs, waiting };
}

/** The album manifest after filing. Each take says whether it was saved and re-checked on disk. */
export function filedManifest(session, reviews, { plan, written = [], checks = {}, project = "", albumNo = null, where = "", now = new Date() } = {}) {
  const byPath = new Map(written.map((w) => [w.path, w]));
  const tracks = session.songs.map((s) => {
    const outcome = songOutcome(reviews, session.folder, s);
    const p = plan.songs.find((x) => x.no === s.no);
    return {
      no: s.no, title: s.title, folder: songFolder(s.no, s.title), status: outcome,
      takes: s.takes.map((t) => {
        const review = decisionOf(reviews, session.folder, s.no, t.name) || "pending";
        const w = p && review === "keep" ? byPath.get(`${p.dir}/${t.name}`) : null;
        const c = t.check || checks[t.path] || checks[t.name] || {};
        const secs = w?.seconds || c.duration || null;
        return { k: t.k, file: w?.savedAs || t.name, flowTitle: t.flowTitle, review, bytes: t.size || 0, duration: secs ? mmss(secs) : null, seconds: secs, plays: w ? (w.plays ?? null) : (c.plays ?? null),
          saved: !!w?.ok, verified: !!(w?.ok && w.verified), note: w?.note || (review === "dispose" ? "not filed (disposed; the original stays where it was)" : "") };
      }),
    };
  });
  const keptTakes = tracks.flatMap((t) => t.takes.filter((k) => k.review === "keep"));
  return {
    format: MANIFEST_FORMAT, stage: "filed", project, album: { no: albumNo, title: session.title, folder: plan.album }, where: where || `${ROOT}/${plan.album}`,
    verified: keptTakes.length > 0 && keptTakes.every((k) => k.verified), filedAt: now.toISOString(), tracks,
  };
}

/** Fold a new filing into the manifest already on disk: songs are filed one by one, so the album grows. */
export function mergeManifest(old, fresh) {
  if (!old || old.format !== MANIFEST_FORMAT) return fresh;
  const by = new Map((old.tracks || []).map((t) => [t.no, t]));
  for (const t of fresh.tracks) {
    const prev = by.get(t.no);
    if (prev && prev.status === "kept" && t.status !== "kept") continue; // a filed song is never un-filed by a later review
    by.set(t.no, t);
  }
  const tracks = [...by.values()].sort((a, b) => a.no - b.no);
  const keptTakes = tracks.flatMap((t) => (t.takes || []).filter((k) => k.review === "keep"));
  return { ...old, ...fresh, album: { ...(old.album || {}), ...Object.fromEntries(Object.entries(fresh.album).filter(([, v]) => v !== null && v !== "")) }, tracks, verified: keptTakes.length > 0 && keptTakes.every((k) => k.verified) };
}

export function manifestText(m) {
  const out = [`${m.album.no ? `ALBUM ${m.album.no}: ` : ""}${m.album.title}`, `Where: ${m.where}`, `Stage: ${m.stage}${m.verified ? " · every kept take saved and re-checked on disk" : " · NOT fully verified"}`, `Updated: ${m.filedAt || m.updatedAt || ""}`, ""];
  for (const t of m.tracks) {
    out.push(`${pad2(t.no)} - ${t.title}  [${t.status}]`);
    for (const k of t.takes || []) out.push(`   take ${k.k}: ${k.file}  ${k.duration || "?:??"}  ${k.review}${k.review === "keep" ? (k.verified ? "  saved ✓ plays ✓" : k.saved ? "  saved, plays not confirmed" : "  NOT saved") : ""}`);
  }
  return out.join("\n");
}

// ---------- browser: reading and writing folders ----------
/** Every file under a picked folder handle, as {path, file, size}, at most three levels deep. */
export async function readDirHandle(dir, { prefix = "", depth = 0, max = 2000 } = {}) {
  const out = [];
  for await (const [name, hnd] of dir.entries()) {
    if (out.length >= max) break;
    if (hnd.kind === "file") { const file = await hnd.getFile(); out.push({ path: `${prefix}${name}`, file, size: file.size }); }
    else if (depth < 2) out.push(...await readDirHandle(hnd, { prefix: `${prefix}${name}/`, depth: depth + 1, max: max - out.length }));
  }
  return out;
}
async function fileIn(dir, name) { try { return await (await dir.getFileHandle(name)).getFile(); } catch { return null; } }
async function writeBlob(dir, name, blob) {
  const fh = await dir.getFileHandle(name, { create: true });
  const w = await fh.createWritable();
  await w.write(blob); await w.close();
  return await fh.getFile();
}
const bytesOf = async (f) => (f.entry?.file ? f.entry.file : f.take?.file ? f.take.file : new Blob([f.text || ""], { type: "text/plain" }));

/**
 * Write the plan under the picked folder: <picked>/Flow Music Albums/<Album>/<NN - Song>/ (or straight into the
 * picked folder when it already is "Flow Music Albums"). A file already there with the same size counts as saved;
 * a different file with the same name is never overwritten: the new one gets " (2)". Each file is read back (audio is
 * decoded again from the saved copy). manifestFor(written, where) builds the manifest, merged into the one on disk.
 */
export async function writeFiled(picked, plan, { manifestFor = null } = {}) {
  const root = picked.name === ROOT ? picked : await picked.getDirectoryHandle(ROOT, { create: true });
  const albumDir = await root.getDirectoryHandle(plan.album, { create: true });
  const written = [];
  for (const s of plan.songs) {
    const sd = await albumDir.getDirectoryHandle(s.dir, { create: true });
    for (const f of s.files) {
      const blob = await bytesOf(f);
      let name = f.name, note = "";
      const there = await fileIn(sd, name);
      const audio = AUDIO.test(f.name);
      // read back from disk; audio is decoded again from the saved copy, so "verified" means it is there and it plays
      const check = async (back) => { const m = audio ? await measureAudio(back) : { plays: null }; return { verified: back.size === blob.size && (!audio || m.plays === true), plays: m.plays, seconds: m.duration || null }; };
      if (there && there.size === blob.size) { written.push({ path: `${s.dir}/${f.name}`, savedAs: name, ok: true, bytes: there.size, note: "already there", ...await check(there) }); continue; }
      if (there) { const dot = name.lastIndexOf("."); name = `${name.slice(0, dot)} (2)${name.slice(dot)}`; note = "a different file had this name; saved beside it"; }
      try {
        const back = await writeBlob(sd, name, blob);
        written.push({ path: `${s.dir}/${f.name}`, savedAs: name, ok: true, bytes: back.size, note, ...await check(back) });
      } catch (e) { written.push({ path: `${s.dir}/${f.name}`, ok: false, verified: false, note: e.message }); }
    }
  }
  const where = `${root === picked ? picked.name : `${picked.name}/${ROOT}`}/${plan.album}`;
  let finalManifest = null;
  if (manifestFor) {
    const manifest = manifestFor(written, where);
    let old = null;
    const prev = await fileIn(albumDir, "manifest.json");
    if (prev) try { old = JSON.parse(await prev.text()); } catch { old = null; }
    finalManifest = mergeManifest(old, manifest);
    await writeBlob(albumDir, "manifest.json", new Blob([JSON.stringify(finalManifest, null, 2)], { type: "application/json" }));
    await writeBlob(albumDir, "manifest.txt", new Blob([manifestText(finalManifest)], { type: "text/plain" }));
  }
  return { written, manifest: finalManifest, where };
}

/** The same files as a zip (for browsers that can't write to a folder). Unverified: nothing checks where it lands. */
export async function zipEntries(plan, manifest) {
  const out = [];
  for (const s of plan.songs) for (const f of s.files) out.push({ name: `${ROOT}/${plan.album}/${s.dir}/${f.name}`, data: new Uint8Array(await (await bytesOf(f)).arrayBuffer()) });
  if (manifest) {
    const enc = new TextEncoder();
    out.push({ name: `${ROOT}/${plan.album}/manifest.json`, data: enc.encode(JSON.stringify({ ...manifest, verified: false, note: "Downloaded as a zip: unzip into Desktop › Flow Music Albums. Not checked on disk." }, null, 2)) });
    out.push({ name: `${ROOT}/${plan.album}/manifest.txt`, data: enc.encode(manifestText({ ...manifest, verified: false })) });
  }
  return out;
}
export { leaf };
