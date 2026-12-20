// The auto-filer: the pure routing/naming/manifest logic (assets/js/filer.js) and the filer program (filer/agent.mjs)
// run against SIMULATED Desktop and Downloads folders in a temp directory (not Ed's computer). Usage: node tests/filer.test.mjs
import fs from "node:fs";
import zlib from "node:zlib";
import os from "node:os";
import path from "node:path";
import http from "node:http";
import { createHash } from "node:crypto";
import { spawnSync } from "node:child_process";
import { fileURLToPath } from "node:url";
import * as F from "../assets/js/filer.js";
import * as O from "../assets/js/ops.js";
import * as C from "../assets/js/conductor.js";
import * as L from "../conductor/lib.js";
import { Filer } from "../filer/agent.mjs";

const root = path.join(path.dirname(fileURLToPath(import.meta.url)), "..");
let pass = 0, fail = 0;
const ok = (c, name) => { if (c) pass++; else { fail++; console.log("  FAIL", name); } };
const sha = (b) => createHash("sha256").update(b).digest("hex");
const XM = JSON.parse(fs.readFileSync(path.join(root, "data/christmas-albums.json"), "utf8"));
const routes = F.routesFromChristmasData(XM);
const flow = F.originOf(["https://flowmusic.app/song/abc"]);
const other = F.originOf(["https://example.com/podcast.mp3"]);
const none = F.originOf([]);

// ---------- names ----------
const nasty = ["Seed of Potentiality: A Christmas Eve Journey", "a/b\\c", "  ..hidden", "CON", "nul.txt", "x".repeat(80), "Café ​ “quotes” <>|?*", "", "trailing dots...", "Wild Songs, No Words"];
for (const s of nasty) ok(F.safeSegment(s) === C.safeSegment(s) && F.safeSegment(s) === L.safeSegment(s), `safeSegment matches the Conductor for ${JSON.stringify(s).slice(0, 30)}`);
ok(F.songFolder(5, "Mouse Beneath the Snow") === "05 - Mouse Beneath the Snow", "song folder name");
ok(F.keptName(5, "Mouse Beneath the Snow", 2, ".MP3") === "05 - Mouse Beneath the Snow (take 2).mp3", "kept name");
ok(F.reviewName(1, "Wren: Dawn", ".mp4") === "take 1 - Wren Dawn.mp4", "review name keeps the Flow title, safely");
ok(F.normTitle("take 2 - Mouse Beneath the Snow (1).mp3") === "mouse beneath the snow", "normTitle drops take, copy number and extension");
ok(F.normTitle("The Owl’s Long Hour") === F.normTitle("the owls long hour"), "normTitle ignores apostrophes and case");
ok(F.normTitle("Café & Snow") === "cafe and snow", "normTitle folds accents and &");
ok(F.freeName("a.mp3", new Set(["a.mp3", "a (2).mp3"])) === "a (3).mp3", "freeName never reuses a name");
ok(F.nextTake([1, 2, 4]) === 3 && F.nextTake([]) === 1, "next free take");

// ---------- origin ----------
const zone = "[ZoneTransfer]\r\nZoneId=3\r\nReferrerUrl=https://flowmusic.app/library\r\nHostUrl=https://storage.googleapis.com/x/y.mp3\r\n";
ok(F.zoneUrls(zone).length === 2 && F.originOf(F.zoneUrls(zone)).flow, "Zone.Identifier: the referrer says Flow Music");
ok(!F.originOf(["https://evilflowmusic.app.example.com/"]).flow && F.originOf(["https://www.flowmusic.app/"]).flow, "hosts match whole names only");
ok(F.whereFromUrls("bplist00\u00a2\u0001\u0002_\u0010https://flowmusic.app/s/1\u0000_\u0010https://x.y/").includes("https://flowmusic.app/s/1"), "macOS where-from URLs are read");
ok(F.originOf(["blob:https://flowmusic.app/1234"]).flow, "a blob download from Flow counts");

// ---------- routes ----------
ok(routes.albums.length === 5 && routes.albums.every((a) => a.tracks === 15), "five Christmas albums, 15 tracks each");
const a5 = routes.albums.find((a) => a.no === 5), a1 = routes.albums.find((a) => a.no === 1);
ok(a5.songs.length === 15 && a5.songs[4].title === "Mouse Beneath the Snow", "Album 5's titles are in the song list");
ok(a1.songs.some((s) => s.no === 2 && s.title === "Lanterns on the Treeline"), "Album 1 track 2 is in the song list");
ok(a1.folder === "Seed of Potentiality A Christmas Eve Journey", "album folder made safe (no colon)");
const merged = F.mergeRoutes(routes, F.makeRoutes([{ no: 3, title: "Electric Reindeer Heart", tracks: [{ no: 4, title: "Neon Sleigh", aliases: ["Sleigh Ride Neon"] }] }, { title: "Summer Album", tracks: [{ no: 1, title: "Heatwave" }] }]));
ok(merged.albums.length === 6 && merged.albums.find((a) => a.no === 3).songs.find((s) => s.no === 4).aliases[0] === "Sleigh Ride Neon", "merge adds titles and aliases; a future album joins");
ok(F.mergeRoutes(merged, F.makeRoutes([])).albums.length === 6, "merging never loses an album");
const learned = F.addAlias(JSON.parse(JSON.stringify(merged)), "Electric Reindeer Heart", 4, "Chrome Antlers");
ok(F.titleMatches(learned, "Chrome Antlers.mp3")[0]?.song.no === 4, "an assigned Flow title is remembered");

// ---------- classify ----------
const A = (n) => routes.albums.find((a) => a.no === n);
for (const n of [1, 2, 3, 4, 5]) {
  const d = F.classify({ rel: `Flow Music Albums/${A(n).folder}/07 - Some Song/take 2 - Flowy Name.mp3`, origin: none, routes });
  ok(d.act === "file" && d.album.no === n && d.song.no === 7 && d.k === 2 && d.flowTitle === "Flowy Name", `Album ${n}: a Conductor download is filed by its folders`);
}
ok(F.classify({ rel: `Flow Music Albums/${A(5).folder}/05 - Mouse Beneath the Snow/prompt.txt`, routes }).act === "text", "the Conductor's prompt.txt travels with the song");
ok(F.classify({ rel: `Flow Music Albums/${A(5).folder}/05 - Mouse Beneath the Snow/cover.png`, routes }).act === "skip", "other files in a song folder are left");
ok(F.classify({ rel: `Flow Music Albums/${A(5).folder}/45 - Too Far/take 1 - x.mp3`, routes }).act === "unsorted", "a track number far past the album goes to Unsorted");
ok(F.classify({ rel: "Flow Music Albums/My New Album/01 - First/take 1 - First.mp3", routes }).album.title === "My New Album", "a new album folder from the Conductor becomes an album");
let d = F.classify({ rel: "Mouse Beneath the Snow.mp3", origin: flow, routes });
ok(d.act === "file" && d.album.no === 5 && d.song.no === 5 && d.how === "title", "a Flow download with an exact title is filed");
ok(F.classify({ rel: "mouse beneath the snow (1).mp4", origin: none, routes }).act === "file", "an exact title with no origin record is filed (a video too)");
ok(F.classify({ rel: "Mouse Beneath the Snow.mp3", origin: other, routes }).act === "skip", "the same title from another site is left alone");
d = F.classify({ rel: "Wren Dawn Remix.mp3", origin: flow, routes });
ok(d.act === "unsorted" && /assign/.test(d.why), "an unknown Flow song goes to Unsorted, saying why");
ok(F.classify({ rel: "Wren Dawn Remix.mp3", origin: other, routes }).act === "skip", "an unknown song from elsewhere is left alone");
ok(F.classify({ rel: "Wren Dawn Remix.mp3", origin: none, routes }).act === "skip", "an unknown song with no origin isn't guessed (the program asks Ed)");
ok(F.classify({ rel: "Wren Dawn Remix.mp3.crdownload", origin: flow, routes }).wait, "a partial download waits");
ok(F.classify({ rel: "notes.pdf", origin: flow, routes }).act === "skip", "non-audio is left alone");
const twice = F.mergeRoutes(routes, F.makeRoutes([{ no: 4, title: A(4).title, tracks: [{ no: 1, title: "Mouse Beneath the Snow" }] }]));
d = F.classify({ rel: "Mouse Beneath the Snow.mp3", origin: flow, routes: twice });
ok(d.act === "unsorted" && /matches 2 songs/.test(d.why), "a title that fits two songs is not guessed");
const nowR = { ...routes, nowMaking: { album: A(4).folder, no: 3, until: "2026-12-20T18:00:00Z" } };
d = F.classify({ rel: "Glacier Glow.mp3", origin: flow, routes: nowR, now: new Date("2026-12-20T16:00:00Z") });
ok(d.act === "file" && d.album.no === 4 && d.song.no === 3 && /you said/.test(d.how), "now-making routes an unknown Flow song");
ok(F.classify({ rel: "Glacier Glow.mp3", origin: flow, routes: nowR, now: new Date("2026-12-20T19:00:00Z") }).act === "unsorted", "now-making expires");
ok(F.classify({ rel: "flowsmith-filer-routes-2026.json", origin: F.originOf(["https://namastegeitz.github.io/Eddie-G/flowsmith/"]), routes }).act === "message", "a FLOWSMITH message is read");
ok(F.classify({ rel: "flowsmith-filer-routes-2026.json", origin: other, routes }).act === "skip", "a message from another site is ignored");

// ---------- manifest and messages ----------
let m = F.noteTake(null, { no: 5, title: "Wild Songs, No Words", folder: "Wild Songs, No Words" }, { no: 5, title: "Mouse Beneath the Snow" }, { k: 1, file: "Review/take 1 - M.mp3", seconds: 211.4, verified: true });
m = F.noteTake(m, m.album, { no: 5, title: "Mouse Beneath the Snow" }, { k: 2, file: "Review/take 2 - M.mp3", seconds: 200 });
ok(m.tracks[0].takes.length === 2 && m.tracks[0].status === "review" && m.tracks[0].takes[0].duration === "3:31", "manifest notes takes with lengths");
F.ruleTake(m, 5, 1, "keep", { file: "05 - Mouse Beneath the Snow (take 1).mp3" });
ok(m.tracks[0].status === "kept" && m.verified, "a keep marks the song kept");
ok(F.manifestText(m).includes("take 1: 05 - Mouse Beneath the Snow (take 1).mp3  3:31  keep"), "manifest.txt reads plainly");
ok(!F.checkMessage(F.makeMessage("rule", { rulings: [{ album: 5, no: 5, k: 1, ruling: "keep" }] })), "a good ruling message passes");
ok(F.checkMessage(F.makeMessage("rule", { rulings: [{ album: 5, no: 5, k: 1, ruling: "delete" }] })), "a ruling can only keep or dispose");
ok(F.checkMessage({ format: "x" }) && F.checkMessage(F.makeMessage("format-disk", {})), "unknown messages are refused");
ok(!F.checkMessage(F.makeMessage("adopt", { files: [{ id: "ab", as: "flow" }] })), "adopt message");
ok(F.filerState({ ...F.blankStatus(new Date("2026-12-20T10:00:00Z")), on: true }, new Date("2026-12-20T10:00:30Z")).on, "a fresh heartbeat means on");
ok(!F.filerState({ ...F.blankStatus(new Date("2026-12-20T10:00:00Z")), on: true }, new Date("2026-12-20T10:05:00Z")).on, "an old heartbeat means off");

// ---------- lengths read from the files ----------
const tmp = fs.mkdtempSync(path.join(os.tmpdir(), "filer-"));
const mp3 = fs.readFileSync(path.join(root, "tests/fixtures/tuner-436.mp3"));
ok(Math.abs(F.mediaSeconds(mp3, "a.mp3") - 12.04) < 0.05, `MP3 length ${F.mediaSeconds(mp3, "a.mp3")}`);
const ff = spawnSync("ffmpeg", ["-version"]).status === 0;
if (ff) {
  for (const [ext, args] of [["wav", []], ["m4a", ["-c:a", "aac"]], ["flac", []], ["mp4", ["-f", "lavfi", "-i", "color=c=black:s=64x64:d=12", "-shortest", "-c:v", "mpeg4", "-c:a", "aac"]]]) {
    const out = path.join(tmp, `t.${ext}`);
    const r = spawnSync("ffmpeg", ["-y", "-loglevel", "error", "-i", path.join(root, "tests/fixtures/tuner-436.mp3"), ...args, out]);
    const s = r.status === 0 ? F.mediaSeconds(fs.readFileSync(out), out) : null;
    ok(s && Math.abs(s - 12) < 0.2, `${ext.toUpperCase()} length ${s}`);
  }
} else console.log("  (ffmpeg missing: WAV/M4A/FLAC/MP4 lengths not checked)");
ok(F.mediaSeconds(new Uint8Array(10), "x.mp3") === null && F.mediaSeconds(Buffer.from("hello world, not audio at all"), "x.ogg") === null, "unknown lengths are null, never invented");

// =====================================================================================================
// The filer program, SIMULATED: temp Desktop + Downloads, a fake clock. Nothing here touches Ed's computer.
// =====================================================================================================
const desk = path.join(tmp, "Desktop"), dl = path.join(tmp, "Downloads"), home = path.join(tmp, "home");
fs.mkdirSync(desk, { recursive: true }); fs.mkdirSync(dl, { recursive: true });
let clock = Date.now();
const logs = [];
const f = new Filer({ home, config: { desktop: desk, downloads: [dl], settleMs: 4000 }, now: () => new Date(clock), log: (...a) => logs.push(a.join(" ")), appDir: root });
await f.start();
const tick = async (n = 2) => { for (let i = 0; i < n; i++) { await f.tick(); clock += 5000; } };
const RT = path.join(desk, "Flow Music Albums");
const take = (i) => Buffer.concat([mp3, Buffer.from(`take-${i}`.padEnd(64, "."))]); // different bytes, same sound
const drop = (name, bytes, zoneUrl = "https://flowmusic.app/library") => {
  const p = path.join(dl, name); fs.mkdirSync(path.dirname(p), { recursive: true }); fs.writeFileSync(p, bytes);
  if (zoneUrl) fs.writeFileSync(`${p}:Zone.Identifier`, `[ZoneTransfer]\r\nZoneId=3\r\nReferrerUrl=${zoneUrl}\r\n`);
  return p;
};
const ls = (p) => { try { return fs.readdirSync(p).sort(); } catch { return []; } };
const DATA = path.join(home, "data"); // behind the scenes: nothing but album folders, song folders and songs on the Desktop
const man = (folder) => JSON.parse(fs.readFileSync(path.join(DATA, "manifests", `${folder}.json`), "utf8"));

// every album: the Conductor's tree in Downloads
const titles = { 1: [2, "Lanterns on the Treeline"], 2: [1, "Velvet Opening"], 3: [8, "Reindeer Neon"], 4: [1, "Aurora Rise"], 5: [5, "Mouse Beneath the Snow"] };
for (const [n, [no, title]] of Object.entries(titles)) {
  const dir = `Flow Music Albums/${A(+n).folder}/${F.songFolder(no, title)}`;
  drop(`${dir}/take 1 - ${title} One.mp3`, take(`${n}-1`), null);
  drop(`${dir}/prompt.txt`, Buffer.from(`prompt for ${title}`), null);
}
await tick(2);
for (const [n, [no, title]] of Object.entries(titles)) {
  const folder = A(+n).folder, song = F.songFolder(no, title);
  const file = path.join(RT, folder, song, "Review", `take 1 - ${title} One.mp3`);
  ok(fs.existsSync(file) && sha(fs.readFileSync(file)) === sha(take(`${n}-1`)), `SIMULATED Album ${n}: the take is in ${folder}/${song}/Review, byte for byte`);
  ok(!fs.existsSync(path.join(RT, folder, song, "prompt.txt")) && fs.existsSync(path.join(DATA, "notes", folder, song, "prompt.txt")), `SIMULATED Album ${n}: prompt.txt kept behind the scenes, not on the Desktop`);
  const t = man(folder).tracks.find((x) => x.no === no);
  ok(t && t.takes[0].review === "pending" && t.takes[0].verified && Math.abs(t.takes[0].seconds - 12.04) < 0.1, `SIMULATED Album ${n}: manifest.json has the take, checked, 0:12`);
  ok(fs.existsSync(path.join(dl, `Flow Music Albums/${folder}/${song}/take 1 - ${title} One.mp3`)), `SIMULATED Album ${n}: the download is still in Downloads (copied, not moved)`);
}
ok(f.status.counts.filed === 5, `five filed (${f.status.counts.filed})`);

// a direct Flow download with an exact title → Album 5 track 5, next take; the same bytes again → duplicate, not filed twice
drop("Mouse Beneath the Snow.mp3", take("5-2"));
await tick(2);
const mouse = path.join(RT, A(5).folder, "05 - Mouse Beneath the Snow");
ok(ls(path.join(mouse, "Review")).includes("take 2 - Mouse Beneath the Snow.mp3"), "SIMULATED a Flow download by title becomes take 2");
drop("Mouse Beneath the Snow (1).mp3", take("5-2"));
await tick(2);
ok(ls(path.join(mouse, "Review")).filter((n) => n.endsWith(".mp3")).length === 2 && f.status.counts.duplicates === 1, "SIMULATED the same take downloaded twice is not filed twice");

// a partial download waits; once renamed and finished it is filed
const owl = "The Owl's Long Hour";
drop(`${owl}.mp3.crdownload`, mp3.subarray(0, 4000), null);
await tick(2);
ok(f.status.counts.waitingDownload === 1 && !fs.existsSync(path.join(RT, A(5).folder, "07 - The Owl's Long Hour")), "SIMULATED a .crdownload is never filed");
fs.renameSync(path.join(dl, `${owl}.mp3.crdownload`), path.join(dl, `${owl}.mp3`));
fs.writeFileSync(path.join(dl, `${owl}.mp3`), take("owl"));
fs.writeFileSync(path.join(dl, `${owl}.mp3:Zone.Identifier`), "[ZoneTransfer]\r\nHostUrl=https://flowmusic.app/x\r\n");
await tick(2);
ok(ls(path.join(RT, A(5).folder, "07 - The Owl's Long Hour", "Review")).includes("take 1 - The Owl's Long Hour.mp3"), "SIMULATED after the download finishes it is filed");

// a file still growing is not touched until it has been still for the settle time
const hare = path.join(dl, "Hare Under the Moon.mp3");
fs.writeFileSync(hare, take("hare").subarray(0, 3000));
await f.tick(); clock += 2000; fs.appendFileSync(hare, take("hare").subarray(3000, 6000));
await f.tick(); clock += 2000; fs.appendFileSync(hare, take("hare").subarray(6000));
await f.tick(); clock += 2000;
ok(!fs.existsSync(path.join(RT, A(5).folder, "08 - Hare Under the Moon")), "SIMULATED a growing file is left alone");
await tick(3);
const hareFiled = path.join(RT, A(5).folder, "08 - Hare Under the Moon", "Review", "take 1 - Hare Under the Moon.mp3");
ok(fs.existsSync(hareFiled) && sha(fs.readFileSync(hareFiled)) === sha(take("hare")), "SIMULATED once still, the whole file is filed");
// Firefox-style: the name exists but a .part sits beside it
drop("Hare Under the Moon (2).mp3", take("hare2")); fs.writeFileSync(path.join(dl, "Hare Under the Moon (2).mp3.part"), "x");
await tick(3);
ok(ls(path.join(RT, A(5).folder, "08 - Hare Under the Moon", "Review")).length === 1, "SIMULATED a file with a .part beside it waits");
fs.rmSync(path.join(dl, "Hare Under the Moon (2).mp3.part"));
await tick(3);
ok(ls(path.join(RT, A(5).folder, "08 - Hare Under the Moon", "Review")).length === 2, "SIMULATED …and is filed when the .part is gone");

// an unknown Flow song → Unsorted, then Ed assigns it; the Flow title is learned
drop("Wren Dawn Remix.mp3", take("wren1"));
await tick(2);
ok(ls(path.join(DATA, "unsorted")).includes("Wren Dawn Remix.mp3") && !fs.existsSync(path.join(RT, "Unsorted")) && f.summary().unsorted[0]?.why.includes("assign"), "SIMULATED an unknown Flow song waits behind the scenes (not on the Desktop) with the reason");
await f.message(F.makeMessage("assign", { assign: [{ file: "Wren Dawn Remix.mp3", album: 3, no: 4 }] }));
const wrenDir = path.join(RT, A(3).folder, "04 - Track 4", "Review");
ok(ls(wrenDir).includes("take 1 - Wren Dawn Remix.mp3") && sha(fs.readFileSync(path.join(wrenDir, "take 1 - Wren Dawn Remix.mp3"))) === sha(take("wren1")), "SIMULATED assigned: it moves into Album 3, track 4, Review");
ok(!ls(path.join(DATA, "unsorted")).includes("Wren Dawn Remix.mp3") && ls(path.join(DATA, "assigned")).includes("Wren Dawn Remix.mp3") && f.summary().unsorted.length === 0, "SIMULATED the Unsorted copy is kept aside behind the scenes, not deleted");
drop("Wren Dawn Remix (1).mp3", take("wren2"));
await tick(2);
ok(ls(wrenDir).includes("take 2 - Wren Dawn Remix.mp3"), "SIMULATED next time that Flow title arrives it goes there by itself");

// not from Flow: left alone. New with no origin: Ed is asked. Old with no origin: left alone.
drop("podcast episode.mp3", take("pod"), "https://example.com/feed");
drop("Mystery Tune.mp3", take("myst"), null);
const old = drop("old song from 2024.mp3", take("old"), null); fs.utimesSync(old, new Date("2024-05-01"), new Date("2024-05-01"));
await tick(2);
const all = (dir) => fs.readdirSync(dir, { recursive: true }).map(String);
ok(!all(RT).some((n) => /podcast|old song|Mystery/.test(n)), "SIMULATED other sites' files, old files and unknown-origin files are never filed on their own");
ok(f.summary().maybe.length === 1 && f.summary().maybe[0].file === "Mystery Tune.mp3", "SIMULATED a new song file with no origin is put to Ed");
await f.message(F.makeMessage("adopt", { files: [{ id: f.summary().maybe[0].id, as: "flow" }] }));
ok(ls(path.join(DATA, "unsorted")).includes("Mystery Tune.mp3") && f.summary().maybe.length === 0, "SIMULATED Ed says it's from Flow: it goes to Unsorted to be named");

// Ed's rulings: keep take 1, dispose take 2 (from chat, as a message); a name already there is never overwritten
const squat = path.join(mouse, "05 - Mouse Beneath the Snow (take 1).mp3");
fs.writeFileSync(squat, "Ed's own file, must survive");
await f.message(F.makeMessage("rule", { rulings: [{ album: 5, no: 5, k: 1, ruling: "keep" }, { album: "Wild Songs, No Words", no: 5, k: 2, ruling: "dispose" }] }));
ok(fs.readFileSync(squat, "utf8") === "Ed's own file, must survive", "SIMULATED a file already in the song folder is never overwritten");
const keptFile = path.join(mouse, "05 - Mouse Beneath the Snow (take 1) (2).mp3");
ok(fs.existsSync(keptFile) && sha(fs.readFileSync(keptFile)) === sha(take("5-1")), "SIMULATED kept: into the song folder under the song's name, checked");
ok(ls(path.join(DATA, "disposed", A(5).folder, "05 - Mouse Beneath the Snow")).includes("take 2 - Mouse Beneath the Snow.mp3") && !fs.existsSync(path.join(mouse, "Review")), "SIMULATED disposed: off the Desktop into the filer's folder (nothing deleted); the empty Review folder goes");
const mt = man(A(5).folder).tracks.find((t) => t.no === 5);
ok(mt.status === "kept" && mt.takes.find((k) => k.k === 1).review === "keep" && mt.takes.find((k) => k.k === 2).review === "dispose", "SIMULATED manifest.json records both rulings");
// a ruling that arrives before its file
await f.message(F.makeMessage("rule", { rulings: [{ album: 1, no: 2, k: 3, ruling: "keep" }] }));
ok(f.state.rulings.length === 1, "SIMULATED a ruling for a take not here yet is remembered");
drop(`Flow Music Albums/${A(1).folder}/02 - Lanterns on the Treeline/take 3 - Lanterns Alt.mp3`, take("lant3"), null);
await tick(2);
ok(fs.existsSync(path.join(RT, A(1).folder, "02 - Lanterns on the Treeline", "02 - Lanterns on the Treeline (take 3).mp3")) && f.state.rulings.length === 0, "SIMULATED …and applied the moment the file is filed");

// messages from FLOWSMITH as downloads: the song list (a future album) and now-making
const msg = F.makeMessage("routes", { routes: F.makeRoutes([{ title: "Summer Sessions", tracks: [{ no: 1, title: "Heatwave Overture" }] }]) });
drop(F.messageName("routes", new Date(clock)), Buffer.from(JSON.stringify(msg)), "https://namastegeitz.github.io/Eddie-G/flowsmith/");
drop("flowsmith-filer-routes-evil.json", Buffer.from(JSON.stringify(F.makeMessage("routes", { routes: F.makeRoutes([{ title: "Evil", tracks: [] }]) }))), "https://example.com/");
await tick(2);
ok(f.routes.albums.some((a) => a.title === "Summer Sessions") && !f.routes.albums.some((a) => a.title === "Evil"), "SIMULATED FLOWSMITH's song list is read; another site's is ignored");
ok(ls(path.join(DATA, "messages")).length === 1, "SIMULATED the message file is tidied away behind the scenes");
drop("Heatwave Overture.mp3", take("heat"));
await tick(2);
ok(ls(path.join(RT, "Summer Sessions", "01 - Heatwave Overture", "Review")).length === 1, "SIMULATED a future album Ed names gets its own folder");
await f.message(F.makeMessage("now-making", { nowMaking: { album: A(4).folder, no: 3, title: "" } }));
drop("Glacier Glow.mp3", take("glacier"));
await tick(2);
ok(ls(path.join(RT, A(4).folder, "03 - Track 3", "Review")).includes("take 1 - Glacier Glow.mp3"), "SIMULATED now-making: the next unknown Flow song goes to the song Ed is making");

// scope: nothing outside Flow Music Albums
let refused = false; try { f.inside(path.join(RT, "..", "elsewhere")); } catch { refused = true; }
let refused2 = false; try { f.inside(path.join(home, "config.json")); } catch { refused2 = true; }
ok(refused && refused2 && f.inside(path.join(DATA, "x")), "the filer refuses any path outside Flow Music Albums and its own data folder");
ok(F.classify({ rel: "Flow Music Albums/../../Windows/01 - x/take 1 - y.mp3", origin: flow, routes }).act === "unsorted", "a hostile path isn't read as an album folder");
ok(F.classify({ rel: "Flow Music Albums/../01 - x/take 1 - y.mp3", origin: flow, routes }).album.folder === "Untitled", "an album folder named .. becomes Untitled");
const evil = await f.fileBytes(take("evil"), { act: "file", album: { no: null, title: "../../../Windows", folder: F.safeSegment("../../../Windows") }, song: { no: 1, title: "../x" }, k: null, flowTitle: "../../y", ext: ".mp3", how: "test" }, { source: "remote", original: "y.mp3" });
ok(evil.rel.startsWith("Flow Music Albums/") && !evil.rel.includes(".."), `SIMULATED a hostile album title stays inside (${evil.rel})`);

// the logs: every write in the ledger, every event chained, the status file
const ledger = fs.readFileSync(path.join(DATA, "ledger.jsonl"), "utf8").trim().split("\n").map((l) => JSON.parse(l));
let chain = true, prev = ""; for (const e of ledger) { if (e.prev !== prev || e.hash !== sha(e.prev + JSON.stringify({ ...e, hash: undefined }))) chain = false; prev = e.hash; }
ok(chain && ledger.filter((e) => e.action === "write").length >= 14 && ledger.some((e) => e.action === "move"), `ledger: ${ledger.length} entries, hash-chained`);
const evs = fs.readFileSync(path.join(DATA, "events.jsonl"), "utf8").trim().split("\n").map((l) => JSON.parse(l));
ok((await O.verify(evs)).ok, `events.jsonl: ${evs.length} events, chain intact`);
const tampered = evs.map((e) => ({ ...e })); tampered[2].path = "Flow Music Albums/elsewhere.mp3";
ok(!(await O.verify(tampered)).ok, "a changed event breaks the chain");
const st = JSON.parse(fs.readFileSync(path.join(DATA, "status.json"), "utf8"));
// the Desktop: Flow Music Albums › album folders › song folders (› Review) › songs, and nothing else
const deskFiles = fs.readdirSync(RT, { recursive: true }).map(String).filter((n) => fs.statSync(path.join(RT, n)).isFile());
ok(deskFiles.length > 10 && deskFiles.every((n) => F.MEDIA.test(n) && n.split(path.sep).length >= 3), `SIMULATED the Desktop holds only songs in album/song folders (${deskFiles.length} files; no manifests, notes or logs)`);
ok(st.format === F.STATUS_FORMAT && st.lastFiled && st.counts.filed >= 12 && F.filerState(st, new Date(clock)).on, `status.json: on, ${st.counts.filed} filed, last ${st.lastFiled?.title}`);

// the operations log, projected: Ed's seed + the filer's events
const seed = JSON.parse(fs.readFileSync(path.join(root, "data/ops-seed.json"), "utf8"));
const P = O.project(O.catalogFrom(XM), O.mergeEvents(O.seedFrom(seed), evs));
const p5 = P.albums.find((a) => a.no === 5).songs.find((s) => s.no === 5);
ok(p5.status === "kept" && Math.abs(p5.seconds - 12.04) < 0.1 && p5.path.endsWith("(take 1) (2).mp3") && p5.verified, "dashboard: Album 5 track 5 kept, 0:12, its Desktop path");
ok(P.albums.find((a) => a.no === 3).songs.find((s) => s.no === 4).status === "filed", "dashboard: the assigned song shows as on the Desktop, waiting for a ruling");
ok(P.albums.some((a) => a.title === "Summer Sessions"), "dashboard: a future album appears");

// a restart: nothing is filed twice
const f2 = new Filer({ home, config: { desktop: desk, downloads: [dl], settleMs: 0 }, now: () => new Date(clock), log: () => {}, appDir: root });
await f2.start();
const before = all(RT).length;
for (let i = 0; i < 3; i++) await f2.tick();
ok(all(RT).length === before && f2.status.counts.filed === 0, "SIMULATED after a restart nothing is filed again");

// ---------- the desktop dashboard (127.0.0.1 only, key → cookie) ----------
const dash = await f.serveDashboard(0);
const port = f.port;
const req = (p, { method = "GET", headers = {}, body } = {}) => new Promise((res) => {
  const r = http.request({ host: "127.0.0.1", port, path: p, method, headers: { host: `127.0.0.1:${port}`, ...headers } }, (x) => { let b = ""; x.on("data", (c) => (b += c)); x.on("end", () => res({ status: x.statusCode, headers: x.headers, body: b })); });
  if (body) r.write(body); r.end();
});
ok((await req("/")).status === 401, "dashboard: no key, no page");
ok((await req("/", { headers: { host: `evil.example:${port}` } })).status === 421, "dashboard: another host name is refused (DNS rebinding)");
ok((await req("/?key=wrong")).status === 403, "dashboard: a wrong key is refused");
const login = await req(`/?key=${new URL(dash).searchParams.get("key")}`);
const cookie = String(login.headers["set-cookie"]).split(";")[0];
ok(login.status === 302 && /HttpOnly/.test(login.headers["set-cookie"]) && /SameSite=Strict/.test(login.headers["set-cookie"]), "dashboard: the shortcut's key logs in once (cookie)");
const page = await req("/", { headers: { cookie } });
ok(page.status === 200 && page.body.includes("createDashboard"), "dashboard: the page loads");
const state = JSON.parse((await req("/api/state", { headers: { cookie } })).body);
ok(state.events.length === evs.length + (f.events.length - evs.length) && state.status.format === F.STATUS_FORMAT, "dashboard: /api/state has the log and the status");
for (const p of ["/assets/js/ops.js", "/assets/js/ops-ui.js", "/data/christmas-albums.json", "/data/ops-seed.json"]) ok((await req(p, { headers: { cookie } })).status === 200, `dashboard serves ${p}`);
ok((await req("/api/media?path=../../home/x.mp3", { headers: { cookie } })).status === 404, "dashboard: media outside Flow Music Albums is refused");
const media = await req(`/api/media?path=${encodeURIComponent(path.relative(RT, keptFile).split(path.sep).join("/"))}`, { headers: { cookie } });
ok(media.status === 200 && Number(media.headers["content-length"]) === take("5-1").length, "dashboard: a kept take plays");
ok((await req("/api/act", { method: "POST", headers: { cookie, "content-type": "application/json" }, body: "{}" })).status === 403, "dashboard: a POST without this page's origin is refused");
// live: an SSE listener sees the next filing
const seen = [];
const sse = http.request({ host: "127.0.0.1", port, path: "/api/stream", headers: { host: `127.0.0.1:${port}`, cookie } }, (x) => x.on("data", (c) => seen.push(String(c))));
sse.end();
await new Promise((r) => setTimeout(r, 100));
const act = await req("/api/act", { method: "POST", headers: { cookie, origin: `http://127.0.0.1:${port}`, "content-type": "application/json" }, body: JSON.stringify({ kind: "rule", body: { rulings: [{ album: 3, no: 4, k: 1, ruling: "keep" }] } }) });
await new Promise((r) => setTimeout(r, 150));
ok(act.status === 200 && JSON.parse(act.body).ok, "dashboard: Keep from the page is accepted");
ok(seen.join("").includes("event: event") && seen.join("").includes('"type":"kept"'), "dashboard: the page hears the keep live (SSE)");
ok(ls(path.join(RT, A(3).folder, "04 - Track 4")).some((n) => n.startsWith("04 - Track 4 (take 1)")), "SIMULATED Keep from the dashboard moved the take");
sse.destroy(); f.server.close();

// ---------- album zips and album packs in Downloads (SIMULATED) ----------
/** A real zip file: stored or deflated entries, UTF-8 names, CRC-32s. */
function makeZip(files) {
  const locals = [], cds = []; let off = 0;
  for (const f of files) {
    const name = Buffer.from(f.name), raw = f.data || Buffer.alloc(0), comp = f.deflate ? zlib.deflateRawSync(raw) : raw, crc = zlib.crc32(raw);
    const h = Buffer.alloc(30); h.writeUInt32LE(0x04034b50, 0); h.writeUInt16LE(20, 4); h.writeUInt16LE(0x800, 6); h.writeUInt16LE(f.deflate ? 8 : 0, 8);
    h.writeUInt32LE(crc, 14); h.writeUInt32LE(comp.length, 18); h.writeUInt32LE(raw.length, 22); h.writeUInt16LE(name.length, 26);
    const c = Buffer.alloc(46); c.writeUInt32LE(0x02014b50, 0); c.writeUInt16LE(20, 4); c.writeUInt16LE(20, 6); c.writeUInt16LE(0x800, 8); c.writeUInt16LE(f.deflate ? 8 : 0, 10);
    c.writeUInt32LE(crc, 16); c.writeUInt32LE(comp.length, 20); c.writeUInt32LE(raw.length, 24); c.writeUInt16LE(name.length, 28); c.writeUInt32LE(off, 42);
    locals.push(h, name, comp); cds.push(c, name); off += 30 + name.length + comp.length;
  }
  const cd = Buffer.concat(cds), e = Buffer.alloc(22);
  e.writeUInt32LE(0x06054b50, 0); e.writeUInt16LE(files.length, 8); e.writeUInt16LE(files.length, 10); e.writeUInt32LE(cd.length, 12); e.writeUInt32LE(off, 16);
  return Buffer.concat([...locals, cd, e]);
}
const pack3 = ["# Album 3 — Electric Reindeer Heart (15 tracks, v2 producer-grade)", "", "Continues: v1 pack. 1. not a track", "## Album sound blueprint — how the full album should sound",
  "## Track 1 — Electric Reindeer Heart (title track, album opener)", "**Flow Music prompt:** An original ...", "## Track 8 — Runaway Sleigh (No Brakes)", "## Track 9 — Letters to the North",
  "## Track 13 — The Bird over the Freeway (emotional center)", "## Track 15 — Christmas Morning Voltage (finale)"].join("\n");
const pk3 = F.parsePack(pack3, "christmas-album3-electric-reindeer-heart-15-v2-producer.md");
ok(pk3?.album.no === 3 && pk3.album.title === "Electric Reindeer Heart" && pk3.tracks.length === 5, "an album pack is read: its album and its Track headings");
ok(pk3.tracks[0].title === "Electric Reindeer Heart" && pk3.tracks[1].title === "Runaway Sleigh (No Brakes)" && pk3.tracks[3].title === "The Bird over the Freeway" && pk3.tracks[4].title === "Christmas Morning Voltage", "role notes drop off a title; a real bracket in a title stays");
ok(F.parsePack("# Notes\n1. buy milk\n2. call\n3. sleep", "todo-album.md") === null, "a numbered list that isn't headings is not an album");
const pkNum = F.parsePack("### 1. First Light\n### 2. Second Snow\n### 3. Third Star", "christmas-album1-complete-15-v2.md");
ok(pkNum?.album.no === 1 && pkNum.tracks[2].title === "Third Star", "numbered headings work too; the album number can come from the file name");
ok(F.albumForZip("Album 1 - Seed of Potentiality.zip", routes)?.no === 1 && F.albumForZip("Velvet Snowfall (2).zip", routes)?.no === 2 && F.albumForZip("holiday photos.zip", routes) === null, "which album a zip holds, from its name");
let zr = F.routeZipEntry({ zipName: "Album 1 - Seed of Potentiality.zip", entry: "Album 1 - Seed of Potentiality/02 - Lanterns on the Treeline/take 2 - Lanterns.mp3", routes });
ok(zr.act === "file" && zr.album.no === 1 && zr.song.no === 2 && zr.song.title === "Lanterns on the Treeline" && zr.k === 2, "a zip's song folder and take number are read");
zr = F.routeZipEntry({ zipName: "Flow Music Albums.zip", entry: `Flow Music Albums/${A(2).folder}/05 Holly Waltz (take 1).m4a`, routes });
ok(zr.act === "file" && zr.album.no === 2 && zr.song.no === 5 && zr.song.title === "Holly Waltz" && zr.k === 1, "the whole-folder zip: the album comes from the folder inside");
ok(F.routeZipEntry({ zipName: "Album 2 - Velvet Snowfall.zip", entry: "Mystery Bells.mp3", routes }).act === "unsorted", "an unnumbered, unknown song in an album zip waits for a name");
ok(F.routeZipEntry({ zipName: "Album 2 - Velvet Snowfall.zip", entry: "__MACOSX/._01 - x.mp3", routes }).act === "skip", "Mac zip clutter is skipped");

const tz = path.join(tmp, "zips"), deskZ = path.join(tz, "Desktop"), dlZ = path.join(tz, "Downloads");
fs.mkdirSync(deskZ, { recursive: true }); fs.mkdirSync(dlZ, { recursive: true });
const fz = new Filer({ home: path.join(tz, "home"), config: { desktop: deskZ, downloads: [dlZ], settleMs: 0 }, now: () => new Date(clock), log: () => {}, appDir: root });
await fz.start();
fz.routes.nowMaking = { album: A(4).folder, no: 2, until: new Date(clock + 3600e3).toISOString() };
const RZ = path.join(deskZ, "Flow Music Albums"), A1 = path.join(RZ, A(1).folder), A2 = path.join(RZ, A(2).folder);
const z1 = "Album 1 - Seed of Potentiality";
fs.writeFileSync(path.join(dlZ, `${z1}.zip`), makeZip([
  { name: `${z1}/` },
  { name: `${z1}/01 - First Light Over Bethlehem/take 1 - First Light.mp3`, data: take("z1-1"), deflate: true },
  { name: `${z1}/01 - First Light Over Bethlehem/take 2 - First Light.mp3`, data: take("z1-2") },
  { name: `${z1}/01 - First Light Over Bethlehem/prompt.txt`, data: Buffer.from("An original folk carol ...") },
  { name: `${z1}/02 - Lanterns on the Treeline/Lanterns on the Treeline.mp3`, data: take("z1-3"), deflate: true },
  { name: `${z1}/03 - Quiet Star.mp3`, data: take("z1-4") },
  { name: `${z1}/Snow Angel Hymn.mp3`, data: take("z1-5") },
  { name: `${z1}/06 - Candle in the Window/lyrics.txt`, data: Buffer.from("[Verse 1] ...") },
  { name: "__MACOSX/._Quiet Star.mp3", data: Buffer.from("junk") },
]));
fs.writeFileSync(path.join(dlZ, "holiday photos.zip"), makeZip([{ name: "IMG_1.mp3", data: take("not-ours") }]));
await fz.tick(); await fz.tick();
const t1 = (song, n) => path.join(A1, song, "Review", n);
ok(fs.existsSync(t1("01 - First Light Over Bethlehem", "take 1 - First Light.mp3")) && fs.existsSync(t1("01 - First Light Over Bethlehem", "take 2 - First Light.mp3")), "SIMULATED an album zip is filed: song folder, both takes (deflated and stored)");
ok(sha(fs.readFileSync(t1("01 - First Light Over Bethlehem", "take 1 - First Light.mp3"))) === sha(take("z1-1")), "SIMULATED the take on the Desktop is byte for byte the one in the zip");
ok(fs.existsSync(t1("02 - Lanterns on the Treeline", "take 1 - Lanterns on the Treeline.mp3")) && fs.existsSync(t1("03 - Quiet Star", "take 1 - Quiet Star.mp3")), "SIMULATED songs named by folder or by file name are filed");
ok(Object.keys(fz.state.unsorted).includes("Snow Angel Hymn.mp3") && fz.state.unsorted["Snow Angel Hymn.mp3"].album?.no === 1, "SIMULATED an unknown song in the zip waits in Unsorted, remembering its album");
ok(fz.routes.albums.find((a) => a.no === 1).songs.find((s) => s.no === 6)?.title === "Candle in the Window", "SIMULATED a song folder holding only text still teaches its title");
ok(!fs.existsSync(path.join(RZ, "IMG_1")) && /not an album zip/.test(fz.state.done[path.join(dlZ, "holiday photos.zip")]?.outcome || ""), "SIMULATED a zip that isn't an album is left alone");
const zlog = fz.state.zips?.[`${z1}.zip`];
ok(zlog && zlog.songFiles === 5 && zlog.filed === 4 && zlog.unsorted === 1 && zlog.skipped === 0, `SIMULATED the zip's counts are kept for the report (${JSON.stringify(zlog)})`);
const m1 = JSON.parse(fs.readFileSync(path.join(tz, "home", "data", "manifests", `${A(1).folder}.json`), "utf8"));
ok(m1.tracks.length === 3 && m1.tracks.flatMap((t) => t.takes).every((k) => k.verified && k.sha256 && Math.abs(k.seconds - 12.04) < 0.1), "SIMULATED the album manifest: 3 songs, every take verified with its length");
// the pack arrives: its titles name the songs and the waiting Unsorted song is filed
fs.writeFileSync(path.join(dlZ, "christmas-album1-complete-15-v2.md"), ["# Album 1 — Seed of Potentiality: A Christmas Eve Journey (15 tracks)", "## Track 1 — First Light Over Bethlehem (album opener)", "## Track 2 — Lanterns on the Treeline", "## Track 3 — Quiet Star", "## Track 4 — Snow Angel Hymn"].join("\n"));
await fz.tick(); await fz.tick();
ok(fs.existsSync(t1("04 - Snow Angel Hymn", "take 1 - Snow Angel Hymn.mp3")) && !fz.state.unsorted["Snow Angel Hymn.mp3"], "SIMULATED a pack names the Unsorted song and it is filed in its song folder");
ok(fz.routes.nowMaking?.no === 2, "SIMULATED learning titles never clears 'now making'");
// the same zip again (a second download): nothing new
fs.copyFileSync(path.join(dlZ, `${z1}.zip`), path.join(dlZ, `${z1} (1).zip`));
const beforeZ = all(RZ).length;
await fz.tick(); await fz.tick();
ok(all(RZ).length === beforeZ && fz.state.zips[`${z1} (1).zip`]?.duplicate === 5, "SIMULATED the same zip twice files nothing twice");
// Album 2: a placeholder folder, then the pack and the zip land together (the pack is read first)
await fz.fileBytes(take("ph"), { act: "file", album: { no: 2, title: A(2).title, folder: A(2).folder }, song: { no: 9, title: "" }, k: null, flowTitle: "Flowy", ext: ".mp3", how: "test" }, { original: "Flowy.mp3" });
ok(fs.existsSync(path.join(A2, "09 - Track 9", "Review", "take 1 - Flowy.mp3")), "SIMULATED a song with no title yet gets a placeholder folder");
fs.writeFileSync(path.join(dlZ, "Album 2 - Velvet Snowfall.zip"), makeZip([{ name: "Velvet One.mp3", data: take("v1a") }, { name: "Velvet One (1).mp3", data: take("v1b"), deflate: true }, { name: "Mystery Bells.mp3", data: take("v-m") }]));
fs.writeFileSync(path.join(dlZ, "christmas-album2-velvet-snowfall-15-v2-producer.md"), ["# Album 2 — Velvet Snowfall (15 tracks)", "## Track 1 — Velvet One", "## Track 2 — Two by the Fire", "## Track 9 — Silver Bells Waltz (closer)"].join("\n"));
await fz.tick(); await fz.tick();
ok(ls(path.join(A2, "01 - Velvet One", "Review")).join("|") === "take 1 - Velvet One.mp3|take 2 - Velvet One.mp3", "SIMULATED pack first: the zip's unnumbered Flow titles file by name, both takes");
ok(!fs.existsSync(path.join(A2, "09 - Track 9")) && fs.existsSync(path.join(A2, "09 - Silver Bells Waltz", "Review", "take 1 - Flowy.mp3")), "SIMULATED the placeholder folder takes the song's real title");
const m2 = JSON.parse(fs.readFileSync(path.join(tz, "home", "data", "manifests", `${A(2).folder}.json`), "utf8"));
ok(m2.tracks.find((t) => t.no === 9)?.folder === "09 - Silver Bells Waltz" && m2.tracks.find((t) => t.no === 9).takes[0].path.includes("/09 - Silver Bells Waltz/"), "SIMULATED the manifest follows the rename");
ok(Object.keys(fz.state.unsorted).includes("Mystery Bells.mp3"), "SIMULATED a song the pack doesn't name still waits for Ed");
// a whole Flow Music Albums zip (every album in its folder)
fs.writeFileSync(path.join(dlZ, "Flow Music Albums.zip"), makeZip([{ name: `Flow Music Albums/${A(2).folder}/02 - Two by the Fire/take 1 - Fireside.mp3`, data: take("all-1") }, { name: `Flow Music Albums/${A(1).folder}/05 - Bells at Midnight/take 2 - Bells.mp3`, data: take("all-2"), deflate: true }]));
await fz.tick(); await fz.tick();
ok(fs.existsSync(path.join(A2, "02 - Two by the Fire", "Review", "take 1 - Fireside.mp3")) && fs.existsSync(path.join(A1, "05 - Bells at Midnight", "Review", "take 2 - Bells.mp3")), "SIMULATED a whole Flow Music Albums zip files every album");
const deskZFiles = all(RZ).filter((n) => fs.statSync(path.join(RZ, n)).isFile());
ok(deskZFiles.length === 10 && deskZFiles.every((n) => F.MEDIA.test(n) && n.split(path.sep).length >= 3), `SIMULATED after the zips the Desktop holds only songs in album/song folders (${deskZFiles.length})`);
const recs = fz.records();
ok(recs.some((r) => r.kind === "pack" && r.id === "album-2" && r.data.tracks.length === 3) && recs.some((r) => r.kind === "manifest" && r.id === A(1).folder) && recs.find((r) => r.kind === "intake")?.data.zips[`${z1}.zip`], "SIMULATED packs, manifests and the zip log are ready for the backend");
ok(recs.find((r) => r.kind === "routes")?.data.albums.find((a) => a.no === 2).songs.find((s) => s.no === 9)?.title === "Silver Bells Waltz", "SIMULATED the song list sent to the backend has the pack's titles");

// ---------- 0.1's Desktop is tidied: notes, manifests, Unsorted and disposed takes move behind the scenes ----------
const t4 = path.join(tmp, "tidy"), desk4 = path.join(t4, "Desktop"), R4 = path.join(desk4, "Flow Music Albums"), A5d = path.join(R4, A(5).folder), S1 = "01 - Springtails on the Snow";
fs.mkdirSync(path.join(R4, "_filer", "messages"), { recursive: true }); fs.mkdirSync(path.join(R4, "Unsorted"), { recursive: true });
fs.mkdirSync(path.join(A5d, S1, "Review", "Disposed"), { recursive: true });
fs.writeFileSync(path.join(R4, "_filer", "state.json"), JSON.stringify({ done: {}, hashes: {}, unsorted: { "old song.mp3": { flowTitle: "old song", why: "test" } }, rulings: [], cursor: 0, retries: {}, installedAt: new Date(clock).toISOString() }));
fs.writeFileSync(path.join(R4, "_filer", "ledger.jsonl"), '{"n":1}\n');
fs.writeFileSync(path.join(R4, "_filer", "status.json"), "{}");
fs.writeFileSync(path.join(R4, "Unsorted", "old song.mp3"), take("old"));
fs.writeFileSync(path.join(A5d, S1, "Review", "take 1 - Springtails.mp3"), take("sp1"));
fs.writeFileSync(path.join(A5d, S1, "Review", "Disposed", "take 2 - Springtails.mp3"), take("sp2"));
fs.writeFileSync(path.join(A5d, S1, "prompt.txt"), "A tiny world under the snow ...");
fs.writeFileSync(path.join(A5d, "manifest.txt"), "Wild Songs, No Words");
fs.writeFileSync(path.join(A5d, "manifest.json"), JSON.stringify({ format: F.MANIFEST_FORMAT, album: { no: 5, title: A(5).title, folder: A(5).folder }, tracks: [{ no: 1, title: "Springtails on the Snow", folder: S1, status: "deciding", takes: [{ k: 1, file: "Review/take 1 - Springtails.mp3", review: null }, { k: 2, file: "Review/Disposed/take 2 - Springtails.mp3", review: "dispose" }] }] }));
const f4 = new Filer({ home: path.join(t4, "home"), config: { desktop: desk4, downloads: [path.join(t4, "dl")], settleMs: 0 }, now: () => new Date(clock), log: () => {}, appDir: root });
await f4.start();
const D4 = path.join(t4, "home", "data");
ok(ls(R4).join("|") === A(5).folder && ls(A5d).join("|") === S1 && ls(path.join(A5d, S1)).join("|") === "Review" && ls(path.join(A5d, S1, "Review")).join("|") === "take 1 - Springtails.mp3", "SIMULATED 0.1's Desktop is tidied: only the album, the song and its take stay");
ok(fs.existsSync(path.join(D4, "unsorted", "old song.mp3")) && fs.existsSync(path.join(D4, "disposed", A(5).folder, S1, "take 2 - Springtails.mp3")) && fs.existsSync(path.join(D4, "notes", A(5).folder, S1, "prompt.txt")) && fs.existsSync(path.join(D4, "manifests", `${A(5).folder}.txt`)), "SIMULATED Unsorted, disposed takes, notes and manifest.txt move behind the scenes");
const m4 = JSON.parse(fs.readFileSync(path.join(D4, "manifests", `${A(5).folder}.json`), "utf8"));
const k2 = m4.tracks[0].takes.find((k) => k.k === 2);
ok(k2.file === `@data/disposed/${A(5).folder}/${S1}/take 2 - Springtails.mp3` && fs.existsSync(f4.takePath(A(5).folder, S1, k2.file)), "SIMULATED the moved manifest still finds the disposed take");
ok(f4.state.unsorted["old song.mp3"] && fs.readFileSync(path.join(D4, "ledger.jsonl"), "utf8").startsWith('{"n":1}') && fs.existsSync(path.join(D4, "tidy.log")), "SIMULATED 0.1's state and ledger carry over; every move is logged");
ok((await f4.tidyDesktop()) === 0, "SIMULATED a second start moves nothing");

// ---------- the command line: one pass ----------
const dl2 = path.join(tmp, "dl2"), desk2 = path.join(tmp, "desk2");
fs.mkdirSync(dl2); fs.mkdirSync(desk2);
fs.writeFileSync(path.join(dl2, "Springtails on the Snow.mp3"), take("cli"));
const cli = spawnSync(process.execPath, [path.join(root, "filer/agent.mjs"), "once", "--home", path.join(tmp, "home2"), "--desktop", desk2, "--downloads", dl2], { encoding: "utf8" });
ok(cli.status === 0 && fs.existsSync(path.join(desk2, "Flow Music Albums", A(5).folder, "01 - Springtails on the Snow", "Review", "take 1 - Springtails on the Snow.mp3")), `CLI "once" files a download (${cli.stderr.trim().slice(0, 80)})`);

fs.rmSync(tmp, { recursive: true, force: true });
console.log(`filer: ${pass} passed, ${fail} failed (the Desktop and Downloads here are SIMULATED temp folders)`);
if (fail) process.exit(1);
