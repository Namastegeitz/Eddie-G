// Album folders for the music platforms: each album folder holds only its own songs; audio from a "Flow Music Albums"
// folder lands in the right album and song (kept takes only when filed; disposed takes and other albums never), with a
// WAV for the stores. Usage: node tests/release-folders.test.mjs
import { mkdtempSync, mkdirSync, copyFileSync, writeFileSync, readFileSync, existsSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import { spawnSync } from "node:child_process";
import * as RF from "../scripts/release-folders.mjs";
import * as X from "../assets/js/christmas.js";

const root = join(dirname(fileURLToPath(import.meta.url)), "..");
let pass = 0, fail = 0;
const ok = (c, name) => { if (c) pass++; else { fail++; console.log("  FAIL", name); } };

const { XM, tracker } = await RF.buildTracker();
const R = RF.ROOT_NAME;
const tree = RF.releaseTree({ tracker, XM, now: new Date("2026-12-19T12:00:00Z") });
const names = tree.files.map((f) => f.name);
const songDirs = (folder) => [...new Set(names.filter((n) => n.startsWith(`${R}/${folder}/`)).map((n) => n.split("/")[2]).filter((d) => /^\d\d - /.test(d)))];

// ---------- the tree without audio ----------
ok(names.includes(`${R}/README.txt`), "README.txt at the top");
ok(tree.albums.length === 5 && tree.albums.map((a) => a.no).join() === "1,2,3,4,5", "five album folders, in order");
for (const A of XM.albums) {
  ok(names.includes(`${R}/${A.folder}/release-kit.txt`) && names.includes(`${R}/${A.folder}/tracklist.csv`), `album ${A.no} has its release kit and track list`);
  const csv = tree.files.find((f) => f.name === `${R}/${A.folder}/tracklist.csv`).text.trim().split("\r\n");
  ok(csv.length === A.tracks + 1 && csv[0].startsWith("Track,Title,Length"), `album ${A.no}: the track list has one row per track (${csv.length - 1})`);
  // only this album's songs: every song folder is one of this album's tracks, under its own number
  const own = new Map(X.xmasTracks(tracker, A.no).map((t) => [t.slot, t.title]));
  const dirs = songDirs(A.folder);
  ok(dirs.every((d) => own.get(Number(d.slice(0, 2))) && d === `${d.slice(0, 2)} - ${own.get(Number(d.slice(0, 2)))}`), `album ${A.no}: every song folder is one of its own tracks`);
  ok(dirs.length === own.size, `album ${A.no}: every known song has a folder (${dirs.length}/${own.size})`);
}
const allDirs = XM.albums.flatMap((A) => songDirs(A.folder).map((d) => d.slice(5)));
ok(new Set(allDirs).size === allDirs.length, "no song appears in two albums");
const a5 = XM.byNo.get(5), a1 = XM.byNo.get(1);
ok(songDirs(a5.folder).length === 15 && songDirs(a5.folder).every((d) => names.includes(`${R}/${a5.folder}/${d}/prompt.txt`)), "Album 5: 15 song folders, each with its Flow prompt");
ok(!names.some((n) => n.startsWith(`${R}/${a5.folder}/`) && n.endsWith("/lyrics.txt")), "Album 5 is instrumental: no lyrics files");
ok(songDirs(a1.folder).join() === "02 - Lanterns on the Treeline", "Album 1: only Lanterns on the Treeline so far, as track 02");
const lan = tree.files.find((f) => f.name === `${R}/${a1.folder}/02 - Lanterns on the Treeline/song.txt`).text;
ok(/made in Flow Music/.test(lan) && /4:02/.test(lan) && /3:31/.test(lan) && /not in this folder yet/.test(lan), "Lanterns says it's made, with both takes' lengths, and that its audio isn't here yet");
ok(XM.byNo.get(1).known[0].status !== "kept" || /kept: you chose takes 1 \(4:02\) and 2 \(3:31\)/.test(lan), "when Ed kept both takes, its folder says which");
ok([1, 2, 3, 4].every((n) => names.includes(`${R}/${XM.byNo.get(n).folder}/WAITING.txt`)) && !names.includes(`${R}/${a5.folder}/WAITING.txt`), "albums still missing songs say so (WAITING.txt); Album 5 is complete");
ok(tree.off.length >= 1 && !allDirs.some((d) => tree.off.some((t) => t.title === d)), `songs not on any album are left out (${tree.off.map((t) => t.title).join(", ")})`);
const readme = tree.files[0].text;
ok(XM.albums.every((A) => readme.includes(A.title)) && /never upload, publish, sign up or pay/.test(readme), "the README lists every album and says nothing is uploaded");
ok(tree.files.filter((f) => f.text != null).every((f) => !/\b(?:undefined|null|NaN)\b/.test(f.text)), "no undefined, null or NaN in any text file");

// ---------- audio from a "Flow Music Albums" folder ----------
const tmp = mkdtempSync(join(tmpdir(), "flowsmith-release-"));
const src = join(tmp, "Flow Music Albums"), mp3 = join(root, "tests/fixtures/tuner-436.mp3");
const put = (rel) => { const p = join(src, rel); mkdirSync(dirname(p), { recursive: true }); copyFileSync(mp3, p); return p; };
put(`${a1.folder}/02 - Lanterns on the Treeline/take 1 - Lanterns on the Treeline.mp3`);
put(`${a1.folder}/02 - Lanterns on the Treeline/take 2 - Lanterns (alt).mp3`);
writeFileSync(join(src, a1.folder, "manifest.json"), JSON.stringify({ format: X.MANIFEST_FORMAT, stage: "filed", tracks: [{ no: 2, takes: [
  { k: 1, file: "take 1 - Lanterns on the Treeline.mp3", review: "keep" }, { k: 2, file: "take 2 - Lanterns (alt).mp3", review: "dispose" }] }] }));
const a2 = XM.byNo.get(2);
put(`${a2.folder}/01 - Snow on Brass/take 1 - Snow on Brass.mp3`);
put(`${a2.folder}/16 - Too Far/take 1.mp3`);
put(`Some Other Album/01 - Stray/take 1 - Stray.mp3`);
put(`${a5.folder} (2)/04 - Wren at First Light/take 1 - Wren.mp3`);
// Flow Music can download a song as a video (.mp4): it is a take like any other, and its WAV is the sound alone.
const hasFfmpeg = spawnSync("ffmpeg", ["-version"], { stdio: "ignore" }).status === 0;
const mouseRel = `${a5.folder}/05 - Mouse Beneath the Snow/take 1 - Mouse.mp4`;
mkdirSync(dirname(join(src, mouseRel)), { recursive: true });
if (hasFfmpeg) spawnSync("ffmpeg", ["-y", "-v", "error", "-f", "lavfi", "-i", "color=c=black:s=160x120:d=8", "-i", mp3, "-shortest", "-c:v", "mpeg4", "-c:a", "aac", join(src, mouseRel)]);
else copyFileSync(mp3, join(src, mouseRel));
const audio = RF.readAudioFolder(src, XM);
ok(audio.get(1)?.get(2)?.files.map((f) => f.name).join() === "take 1 - Lanterns on the Treeline.mp3", "filed album: only the kept take is taken, the disposed one never");
ok(audio.get(1).get(2).files[0].kept, "the kept take is marked kept");
ok(audio.get(2)?.get(1)?.title === "Snow on Brass" && !audio.get(2).get(1).files[0].reviewed, "a song made but not yet in the data still lands in its own album, marked not reviewed");
ok(!audio.get(2).has(16), "a song numbered past the album's 15 tracks is ignored");
ok(![...audio.values()].some((m) => [...m.values()].some((s) => s.title === "Stray")), "a folder that isn't one of the five albums is never mixed in");
ok(audio.get(5)?.get(4)?.files.length === 1, "an album folder renamed with \" (2)\" still matches its album");
ok(audio.get(5)?.get(5)?.files.map((f) => f.name).join() === "take 1 - Mouse.mp4", "a video download (.mp4) is picked up as a take, not skipped");

const wavOf = RF.wavNamer(hasFfmpeg);
const t2 = RF.releaseTree({ tracker, XM, audio, wavOf });
const n2 = t2.files.map((f) => f.name);
const lanDir = `${R}/${a1.folder}/02 - Lanterns on the Treeline`;
ok(n2.includes(`${lanDir}/take 1 - Lanterns on the Treeline.mp3`) && !n2.some((n) => n.includes("Lanterns (alt)")), "Lanterns' folder gets the kept take only");
ok(n2.some((n) => n.startsWith(`${R}/${a2.folder}/01 - Snow on Brass/`)) && !n2.some((n) => n.includes("Stray") || n.includes("Too Far")), "Snow on Brass goes to Velvet Snowfall; Stray and Too Far go nowhere");
ok(t2.albums.find((a) => a.no === 1).kept === 1 && t2.albums.find((a) => a.no === 2).made === 1, "the summary counts the kept and made songs");
const csv1 = t2.files.find((f) => f.name === `${R}/${a1.folder}/tracklist.csv`).text;
const out = join(tmp, "out"), zip = join(tmp, "albums.zip");
const count = await RF.writeTree(t2, { out, zip });
ok(count === t2.files.length && existsSync(join(out, lanDir, "take 1 - Lanterns on the Treeline.mp3")), "the tree is written to disk, audio copied");
ok(readFileSync(join(out, lanDir, "take 1 - Lanterns on the Treeline.mp3")).equals(readFileSync(mp3)), "the copied audio is byte-for-byte the original");
ok(existsSync(join(src, a1.folder, "02 - Lanterns on the Treeline/take 2 - Lanterns (alt).mp3")), "nothing in the source folder is moved or deleted");
if (hasFfmpeg) {
  const wav = readFileSync(join(out, lanDir, "take 1 - Lanterns on the Treeline (WAV 44.1k).wav"));
  let p = 12, fmt = null;
  while (p + 8 <= wav.length) { const id = wav.toString("ascii", p, p + 4), size = wav.readUInt32LE(p + 4); if (id === "fmt ") { fmt = { format: wav.readUInt16LE(p + 8), ch: wav.readUInt16LE(p + 10), rate: wav.readUInt32LE(p + 12), bits: wav.readUInt16LE(p + 22) }; break; } p += 8 + size + (size % 2); }
  ok(wav.toString("ascii", 0, 4) === "RIFF" && fmt && fmt.format === 1 && fmt.ch === 2 && fmt.rate === 44100 && fmt.bits === 16, `the WAV for the stores is PCM 16-bit, 44.1 kHz, stereo (${JSON.stringify(fmt)})`);
  ok(csv1.includes(`02 - Lanterns on the Treeline/take 1 - Lanterns on the Treeline (WAV 44.1k).wav`), "the track list points the upload at the WAV");
  const mouseDir = `${R}/${a5.folder}/05 - Mouse Beneath the Snow`;
  ok(existsSync(join(out, mouseDir, "take 1 - Mouse.mp4")), "the video take is copied into its song's folder as it is");
  const mw = readFileSync(join(out, mouseDir, "take 1 - Mouse (WAV 44.1k).wav"));
  const dataAt = mw.indexOf("data"), dataBytes = dataAt > 0 ? mw.readUInt32LE(dataAt + 4) : 0;
  ok(mw.toString("ascii", 0, 4) === "RIFF" && dataBytes > 44100 * 4 * 5, `the video's sound becomes a WAV for the stores (${(dataBytes / 44100 / 4).toFixed(1)} s)`);
  const csv5 = t2.files.find((f) => f.name === `${R}/${a5.folder}/tracklist.csv`).text;
  ok(csv5.includes("05 - Mouse Beneath the Snow/take 1 - Mouse (WAV 44.1k).wav"), "the track list points the upload at the WAV, not the video");
} else {
  console.log("  (ffmpeg not installed: WAV checks skipped)");
  const csv5 = t2.files.find((f) => f.name === `${R}/${a5.folder}/tracklist.csv`).text;
  ok(/take 1 - Mouse\.mp4 \[video: make a WAV first/.test(csv5), "without a WAV, the track list warns that a video can't be uploaded as it is");
}
const csvNoWav = RF.releaseTree({ tracker, XM, audio }).files.find((f) => f.name === `${R}/${a5.folder}/tracklist.csv`).text;
ok(/take 1 - Mouse\.mp4 \[video: make a WAV first, run with --wav\]/.test(csvNoWav), "without --wav, the track list says a video take needs a WAV before upload");
const zb = readFileSync(zip);
ok(zb.readUInt32LE(0) === 0x04034b50 && zb.readUInt16LE(zb.length - 22 + 10) === t2.files.length, "the .zip holds every file");
rmSync(tmp, { recursive: true, force: true });

console.log(`release folders: ${pass} passed, ${fail} failed`);
process.exit(fail ? 1 : 0);
