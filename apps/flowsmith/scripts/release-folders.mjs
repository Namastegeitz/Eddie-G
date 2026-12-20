#!/usr/bin/env node
// Album folders for the music platforms (npm run release-folders): one folder per album, holding only that album's
// songs, each song in its own "NN - Title" folder (the same names Review & file and the Conductor use), plus the
// album's release kit and a track list for the upload forms. Audio: pass --audio <a "Flow Music Albums" folder> and
// each song's takes are copied into its folder (only the takes Ed kept, when the album was filed by Review & file);
// --wav also writes a 16-bit 44.1 kHz WAV of each (ffmpeg), the format the stores prefer.
// Nothing is uploaded, published or deleted: it only reads the data (and the audio folder) and writes the new tree.
//
// Usage: node scripts/release-folders.mjs [--out DIR] [--zip FILE] [--audio DIR] [--wav]
import { readFileSync, writeFileSync, mkdirSync, readdirSync, statSync, existsSync, copyFileSync } from "node:fs";
import { dirname, join, extname, basename } from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";
import { spawnSync } from "node:child_process";
import * as Pm from "../assets/js/prompter.js";
import * as X from "../assets/js/christmas.js";
import * as R from "../assets/js/release.js";
import { songFolder, safeSegment } from "../assets/js/conductor.js";
import { zipStore } from "../assets/js/stems.js";

const root = join(dirname(fileURLToPath(import.meta.url)), "..");
const json = (p) => JSON.parse(readFileSync(join(root, p), "utf8"));
export const ROOT_NAME = "FLOWSMITH Albums for release";
export const VIDEO = /\.(mp4|m4v|mov|webm)$/i;
export const AUDIO = /\.(mp3|wav|m4a|aac|flac|aiff?|ogg|opus|mp4|m4v|mov|webm)$/i; // Flow's video downloads count: they carry the song
const pad2 = (n) => String(n).padStart(2, "0");
const csv = (v) => (/[",\n]/.test(String(v)) ? `"${String(v).replace(/"/g, '""')}"` : String(v));
const latest = (t) => (t?.versions?.length ? t.versions[t.versions.length - 1] : null);

/** The tracker exactly as the app builds it: the Prompter's seeds, then the Christmas lane on top. */
export async function buildTracker() {
  const P = Pm.loadPrompter(json("data/prompter.json"));
  const XM = X.loadChristmas(json("data/christmas-albums.json"));
  const tracker = await Pm.seedTracker(P, json("data/prompter-seeds.json"));
  await X.applyChristmas(tracker, XM, P);
  return { P, XM, tracker };
}

/**
 * Read a "Flow Music Albums" folder: album folder → song folders ("NN - Title") → audio files. When the album was filed
 * by Review & file (manifest.json, stage "filed"), only the takes marked keep count; otherwise every take is listed as
 * not reviewed. Returns Map(albumNo → Map(songNo → { title, dir, files: [{ path, name, kept, reviewed }] })).
 */
export function readAudioFolder(dir, XM) {
  const out = new Map();
  if (!dir || !existsSync(dir)) return out;
  for (const albumDir of readdirSync(dir)) {
    const ap = join(dir, albumDir);
    if (!statSync(ap).isDirectory()) continue;
    const A = X.albumByFolder(XM, albumDir);
    if (!A) continue; // not one of the five albums: never mixed in
    let man = null;
    try { man = JSON.parse(readFileSync(join(ap, "manifest.json"), "utf8")); } catch { man = null; }
    const filed = man?.stage === "filed";
    const songs = out.get(A.no) || new Map();
    for (const songDir of readdirSync(ap)) {
      const sp = join(ap, songDir);
      const m = songDir.match(/^(\d{1,2}) - (.+)$/);
      if (!m || !statSync(sp).isDirectory()) continue;
      const no = Number(m[1]);
      if (no < 1 || no > A.tracks) continue;
      const mt = (man?.tracks || []).find((t) => t.no === no);
      const files = [];
      for (const f of readdirSync(sp).sort()) {
        if (!AUDIO.test(f) || !statSync(join(sp, f)).isFile()) continue;
        const take = (mt?.takes || []).find((k) => k.file === f || basename(k.file || "") === f);
        const review = take?.review || null;
        if (filed && review === "dispose") continue; // Ed disposed it: never goes to the stores
        files.push({ path: join(sp, f), name: f, kept: filed ? review === "keep" : false, reviewed: filed && !!review && review !== "pending" });
      }
      if (!files.length) continue;
      const prev = songs.get(no);
      if (prev) prev.files.push(...files.filter((f) => !prev.files.some((p) => p.name === f.name)));
      else songs.set(no, { title: m[2], dir: songDir, files });
    }
    if (songs.size) out.set(A.no, songs);
  }
  return out;
}

function statusLine(t, audio) {
  const kept = audio?.files.filter((f) => f.kept) || [];
  if (kept.length) return `kept (${kept.length} take${kept.length > 1 ? "s" : ""} in this folder)`;
  if (audio?.files.length) return `made: ${audio.files.length} take${audio.files.length > 1 ? "s" : ""} in this folder, not reviewed yet`;
  if (!t) return "not written yet";
  const known = t.takesKnown || [];
  const takes = known.map((k) => k.duration).filter(Boolean);
  const keep = t.decided?.keep?.length ? t.decided.keep : known.filter((k) => k.review === "keep").map((k) => k.k);
  const len = (k) => known.find((x) => x.k === k)?.duration;
  const where = "the audio is on your computer, not in this folder yet";
  if (t.status === "kept") {
    const which = keep.length ? ` take${keep.length > 1 ? "s" : ""} ${keep.map((k) => (len(k) ? `${k} (${len(k)})` : k)).join(" and ")}` : "";
    return `made in Flow Music and kept: you chose${which || " it"}; ${where}`;
  }
  if (X.MADE.includes(t.status)) return `made in Flow Music${takes.length ? ` (${takes.length} takes: ${takes.join(", ")})` : ""}, waiting for your keep or dispose; ${where}`;
  return latest(t)?.prompt ? "written, not made yet (the prompt is ready)" : "not written yet";
}

/** One album's files: release-kit.txt, tracklist.csv, WAITING.txt when songs are missing, and a folder per known song. */
export function albumFiles({ tracker, XM, A, audio = new Map(), wavOf = () => null }) {
  const base = A.folder;
  const files = [];
  const add = (name, text) => files.push({ name: `${base}/${name}`, text });
  const ts = new Map(X.xmasTracks(tracker, A.no).map((t) => [t.slot, t]));
  const spec = new Map((A.songs || []).map((s) => [s.no, s]));
  const rows = [["Track", "Title", "Length", "Status", "Audio to upload", "Explicit", "Language", "ISRC (the distributor gives it)", "Lyrics file"]];
  let written = 0, made = 0, kept = 0;
  for (let n = 1; n <= A.tracks; n++) {
    const t = ts.get(n) || null, au = audio.get(n) || null, s = spec.get(n) || null;
    const title = t?.title || au?.title || "";
    if (!title) { rows.push([pad2(n), "[not written yet]", "", "not written yet", "", "No", A.lyrical ? "English" : "Instrumental", "", ""]); continue; }
    written++;
    if (au?.files.length || (t && X.MADE.includes(t.status))) made++;
    const dir = songFolder(n, title);
    const v = latest(t);
    const status = statusLine(t, au);
    const keptFiles = (au?.files || []).filter((f) => f.kept);
    if (keptFiles.length || t?.status === "kept") kept++;
    const pick = keptFiles.length ? keptFiles : (au?.files || []);
    // Stores take audio, not video: a video take with no WAV beside it is flagged (run with --wav to make one).
    const uploads = pick.map((f) => wavOf(f) || (VIDEO.test(f.name) ? `${f.name} [video: make a WAV first, run with --wav]` : f.name));
    const upload = uploads.length === 1 ? `${dir}/${uploads[0]}` : uploads.length > 1 ? `choose one: ${uploads.map((u) => `${dir}/${u}`).join(" or ")}` : "[audio not in this folder yet]";
    const length = R.songLength(t || {}) || "";
    const lyricsFile = A.lyrical && v?.lyrics ? `${dir}/lyrics.txt` : "";
    rows.push([pad2(n), title, length, status, upload, "No", A.lyrical ? "English" : "Instrumental", "", lyricsFile]);
    const info = [
      `Album ${A.no}: ${A.title} · track ${pad2(n)}`,
      `Title: ${title}`,
      `Status: ${status}`,
      length ? `Length: ${length}` : "",
      s?.creature ? `Creature: ${s.creature}` : "",
      s?.instrument ? `Instrument: ${s.instrument}` : "",
      s?.bpm ? `Tempo: ${s.bpm} BPM` : "",
      s?.key ? `Key: ${s.key}` : "",
      s?.story ? `Story: ${s.story}` : "",
      t?.note ? `Note: ${t.note}` : "",
      "",
      "Audio for the stores goes in this folder: the take you keep, as WAV (16-bit, 44.1 kHz) if Flow Music offers it, else",
      `the MP3 (DistroKid accepts it). One take per track: if you keep two, release the other as a bonus or alternate version.`,
      v?.prompt ? "The Flow Music prompt is in prompt.txt, in case the song needs to be made or remade." : "",
    ].filter((l, i, a) => l !== "" || (i > 0 && a[i - 1] !== ""));
    files.push({ name: `${base}/${dir}/song.txt`, text: info.join("\n").trim() + "\n" });
    if (v?.prompt) files.push({ name: `${base}/${dir}/prompt.txt`, text: v.prompt.trim() + "\n" });
    if (A.lyrical && v?.lyrics) files.push({ name: `${base}/${dir}/lyrics.txt`, text: v.lyrics.trim() + "\n" });
    for (const f of au?.files || []) {
      files.push({ name: `${base}/${dir}/${f.name}`, path: f.path });
      const w = wavOf(f);
      if (w && w !== f.name) files.push({ name: `${base}/${dir}/${w}`, wavFrom: f.path });
    }
  }
  add("release-kit.txt", R.releaseKit(tracker, XM, A.no) + "\n");
  add("tracklist.csv", rows.map((r) => r.map(csv).join(",")).join("\r\n") + "\r\n");
  if (written < A.tracks) {
    const missing = A.tracks - written;
    add("WAITING.txt", [
      `Album ${A.no}: ${A.title} has ${written} of ${A.tracks} songs written here; ${missing} ${missing === 1 ? "is" : "are"} still missing.`,
      "",
      A.packNote || "",
      "",
      "Then make the songs one at a time (Prompter → Christmas → Make the next song), keep the takes you like",
      "(Prompter → Review & file), and run this again: every song lands in this album's folder.",
    ].join("\n").trim() + "\n");
  }
  return { files, summary: { no: A.no, title: A.title, folder: base, tracks: A.tracks, written, made, kept } };
}

/** The whole tree: README.txt and one folder per album, in album order. */
export function releaseTree({ tracker, XM, audio = new Map(), wavOf = () => null, now = new Date() }) {
  const files = [], albums = [];
  for (const A of XM.albums) {
    const r = albumFiles({ tracker, XM, A, audio: audio.get(A.no) || new Map(), wavOf });
    files.push(...r.files.map((f) => ({ ...f, name: `${ROOT_NAME}/${f.name}` })));
    albums.push(r.summary);
  }
  const off = (tracker.tracks || []).filter((t) => !t.xmas && (t.versions?.length || t.status !== "seed"));
  const readme = [
    `${ROOT_NAME} · made ${now.toISOString().slice(0, 10)}`,
    "",
    "One folder per album. Each album folder holds only that album's songs, each in its own \"NN - Title\" folder,",
    "plus release-kit.txt (everything the upload forms ask, in order) and tracklist.csv (one row per track).",
    "",
    ...albums.map((a) => `Album ${a.no}: ${a.title} (folder "${a.folder}"): ${a.written} of ${a.tracks} songs written, ${a.made} made, ${a.kept} kept.`),
    "",
    "Before uploading an album to a distributor (DistroKid, for example):",
    "1. Every track needs its audio in its song folder: the take you kept, WAV 16-bit 44.1 kHz if you have it.",
    "2. A cover: 3000 x 3000 px JPG, with only the artist name and album title as text (see release-kit.txt).",
    "3. Fill in the [ED: ...] parts of release-kit.txt: your artist name, your name for the songwriter field, the licence.",
    "4. Tick the AI questions on every form and paste the AI note from release-kit.txt.",
    "The full plan, with dates and every store, is in FLOWSMITH: Prompter → Release (and RELEASE.md).",
    "",
    "FLOWSMITH and Claude never upload, publish, sign up or pay: every one of those is your click.",
    off.length ? "" : null,
    off.length ? `Not on any of the five albums (kept in FLOWSMITH, left out of these folders): ${off.map((t) => t.title || t.id).join(", ")}.` : null,
  ].filter((l) => l !== null);
  files.unshift({ name: `${ROOT_NAME}/README.txt`, text: readme.join("\n") + "\n" });
  return { files, albums, off };
}

/** WAV for the stores: 16-bit, 44.1 kHz, stereo. Returns the file name, or null when ffmpeg isn't there. */
export function wavNamer(enabled) {
  if (!enabled) return () => null;
  const has = spawnSync("ffmpeg", ["-version"], { stdio: "ignore" }).status === 0;
  if (!has) { console.log("ffmpeg isn't installed, so no WAV copies were made (the original audio is still copied)."); return () => null; }
  return (f) => (/\.wav$/i.test(f.name) ? f.name : f.name.replace(extname(f.name), "") + " (WAV 44.1k).wav");
}

function toWav(src, dst) {
  const r = spawnSync("ffmpeg", ["-y", "-v", "error", "-i", src, "-vn", "-ar", "44100", "-ac", "2", "-c:a", "pcm_s16le", dst], { encoding: "utf8" });
  if (r.status !== 0) throw new Error(`ffmpeg couldn't convert ${basename(src)}: ${(r.stderr || "").trim().slice(0, 200)}`);
}

/** Write the tree to a folder (and optionally a .zip beside it). Audio is copied, never moved. */
export async function writeTree(tree, { out, zip }) {
  const zipFiles = [];
  for (const f of tree.files) {
    const p = join(out, f.name);
    mkdirSync(dirname(p), { recursive: true });
    if (f.text != null) writeFileSync(p, f.text);
    else if (f.path) copyFileSync(f.path, p);
    else if (f.wavFrom) toWav(f.wavFrom, p);
    if (zip) zipFiles.push({ name: f.name, data: readFileSync(p) });
  }
  if (zip) writeFileSync(zip, Buffer.from(await zipStore(zipFiles).arrayBuffer()));
  return tree.files.length;
}

async function main() {
  const args = process.argv.slice(2);
  const opt = (k) => { const i = args.indexOf(k); return i >= 0 ? args[i + 1] : null; };
  const out = opt("--out") || process.cwd();
  const zip = opt("--zip");
  const audioDir = opt("--audio");
  const { XM, tracker } = await buildTracker();
  const audio = readAudioFolder(audioDir, XM);
  if (audioDir && !audio.size) console.log(`No album songs with audio were found in ${audioDir} (it should hold the album folders).`);
  const tree = releaseTree({ tracker, XM, audio, wavOf: wavNamer(args.includes("--wav")) });
  const n = await writeTree(tree, { out, zip });
  console.log(`Wrote ${n} files to ${join(out, ROOT_NAME)}${zip ? ` and ${zip}` : ""}.`);
  for (const a of tree.albums) console.log(`  Album ${a.no}: ${a.title}: ${a.written}/${a.tracks} written, ${a.made} made, ${a.kept} kept`);
  if (tree.off.length) console.log(`  Not on any album (left out): ${tree.off.map((t) => t.title || t.id).join(", ")}`);
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  main().catch((e) => { console.error(e.message || e); process.exit(1); });
}
