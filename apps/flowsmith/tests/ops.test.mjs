// The operations log (assets/js/ops.js): Ed's seed report, the projection the dashboard shows (albums, songs, takes,
// runtimes, totals), the hash chain, plain words. Usage: node tests/ops.test.mjs
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
import * as O from "../assets/js/ops.js";

const root = path.join(path.dirname(fileURLToPath(import.meta.url)), "..");
let pass = 0, fail = 0;
const ok = (c, name) => { if (c) pass++; else { fail++; console.log("  FAIL", name); } };
const XM = JSON.parse(fs.readFileSync(path.join(root, "data/christmas-albums.json"), "utf8"));
const seed = JSON.parse(fs.readFileSync(path.join(root, "data/ops-seed.json"), "utf8"));
const catalog = O.catalogFrom(XM);

// ---------- the seed: Ed's count on 2026-12-20 ----------
ok(seed.format === "flowsmith.ops-seed/1" && seed.events.every((e) => O.TYPES.includes(e.type) && e.id && e.at), "seed events are well formed");
const P = O.project(catalog, O.seedFrom(seed));
const T = P.totals;
ok(T.made === 39 && T.of === 75, `39 of 75 made (${T.made} of ${T.of})`);
ok(T.complete === 2 && T.albums === 5, "Albums 1-2 complete, five albums");
const [a1, a2, a3, a4, a5] = P.albums;
ok(a1.made === 15 && a2.made === 15 && a3.made === 9 && a4.made === 0 && a5.made === 0, "per album: 15, 15, 9, 0, 0");
ok(a3.problems === 1 && a3.songs[8].problem.includes("download failed") && a3.songs[8].status === "generated", "Album 3 track 9: made, its download failed");
ok(a4.packReady && a5.packReady && a4.songs.every((s) => s.status === "pack ready"), "Albums 4-5: prompts ready, nothing made");
ok(a5.songs[4].title === "Mouse Beneath the Snow" && a1.songs[1].title === "Lanterns on the Treeline", "titles FLOWSMITH knows are shown");
ok(O.songName(a2.songs[0]) === "Track 1 (title not in FLOWSMITH yet)", "a title FLOWSMITH doesn't have yet says so");
const lant = a1.songs[1];
ok(lant.status === "kept" && lant.takes.length === 2 && lant.seconds === 242 && !lant.path, "Lanterns: kept, takes 4:02 and 3:31, not on the Desktop yet");
ok(a1.runtime === 242 && a1.runtimeKnown === 1 && T.filed === 0, "runtime counts only lengths that are known; nothing is called filed without a path");
ok(O.nextStep(P).text === "Album 3, track 9: download failed: download it again from Flow Music" && O.nextStep(P).album === 3 && O.nextStep(P).song === 9, "Next: fix Album 3 track 9");

// ---------- events move songs up the ladder ----------
const t0 = new Date("2026-12-20T16:00:00Z");
const ev = [
  O.makeEvent("downloaded", { album: { no: 3 }, track: { no: 9 }, take: { k: 1 } }, t0),
  O.makeEvent("filed", { album: { no: 3, title: "Electric Reindeer Heart" }, track: { no: 9, title: "Neon Chimney" }, take: { k: 1, seconds: 187.5, flowTitle: "Neon" }, path: "Flow Music Albums/Electric Reindeer Heart/09 - Neon Chimney/Review/take 1 - Neon.mp3", verified: true }, new Date(t0.getTime() + 1000)),
  O.makeEvent("filed", { album: { no: 3 }, track: { no: 9 }, take: { k: 2, seconds: 201 }, path: "Flow Music Albums/Electric Reindeer Heart/09 - Neon Chimney/Review/take 2 - Neon.mp3", verified: true }, new Date(t0.getTime() + 2000)),
  O.makeEvent("kept", { album: { no: 3 }, track: { no: 9 }, take: { k: 2, seconds: 201 }, path: "Flow Music Albums/Electric Reindeer Heart/09 - Neon Chimney/09 - Neon Chimney (take 2).mp3", verified: true }, new Date(t0.getTime() + 3000)),
  O.makeEvent("disposed", { album: { no: 3 }, track: { no: 9 }, take: { k: 1 } }, new Date(t0.getTime() + 4000)),
  O.makeEvent("generated", { album: { no: 4 }, track: { no: 1 }, credits: 40 }, new Date(t0.getTime() + 5000)),
  O.makeEvent("filed", { album: { no: null, title: "Summer Sessions", folder: "Summer Sessions" }, track: { no: 1, title: "Heatwave" }, take: { k: 1, seconds: 150 }, path: "Flow Music Albums/Summer Sessions/01 - Heatwave/Review/take 1 - Heatwave.mp3" }, new Date(t0.getTime() + 6000)),
];
const Q = O.project(catalog, O.mergeEvents(O.seedFrom(seed), ev));
const n9 = Q.albums[2].songs[8];
ok(n9.status === "kept" && !n9.problem && n9.title === "Neon Chimney", "Album 3 track 9: downloaded again, filed, kept: the problem clears");
ok(n9.seconds === 201 && n9.path.endsWith("(take 2).mp3") && n9.verified, "its length and Desktop path come from the kept take");
ok(n9.takes.find((t) => t.k === 1).review === "dispose" && n9.takes.find((t) => t.k === 2).review === "keep", "take rulings");
ok(Q.albums[2].kept === 1 && Q.albums[2].filed === 1 && Q.albums[2].runtime === 201, "album counts and runtime update");
ok(Q.albums[3].made === 1 && Q.albums[3].credits === 40 && Q.totals.credits === 40, "a generation with credits counts for the album and the total");
ok(Q.totals.made === 41 && Q.albums.length === 6 && Q.albums[5].title === "Summer Sessions" && Q.albums[5].songs[0].status === "filed", "a future album joins the dashboard");
ok(O.nextStep(Q).text.includes("Summer Sessions") || O.nextStep(Q).text.includes("Album 1"), `Next moves on (${O.nextStep(Q).text})`);
// disposing every take sends the song back
const D = O.project(catalog, [O.makeEvent("filed", { album: { no: 5 }, track: { no: 1 }, take: { k: 1 } }, t0), O.makeEvent("disposed", { album: { no: 5 }, track: { no: 1 }, take: { k: 1 } }, new Date(t0.getTime() + 1))]);
ok(D.albums[4].songs[0].status === "pack ready" && /make it again/.test(D.albums[4].songs[0].problem), "every take disposed: the song is to be made again");
// duplicates across sources count once
ok(O.mergeEvents(ev, ev, [ev[0]]).length === ev.length, "the same event from two places counts once");

// ---------- the chain ----------
let log = [];
for (const e of ev) log.push(await O.seal(log, e));
ok((await O.verify(log)).ok && log[1].prev === log[0].hash, "events chain by SHA-256");
const t = log.map((e) => ({ ...e })); t[3].path = "elsewhere.mp3";
ok(!(await O.verify(t)).ok && (await O.verify(t)).at === 3, "a changed event is caught, and where");
ok(!(await O.verify(log.slice(1))).ok, "a removed event is caught");

// ---------- plain words ----------
ok(O.mmss(242) === "4:02" && O.hms(3725) === "1:02:05" && O.hms(59) === "0:59", "times read plainly");
ok(O.parseLength("4:02") === 242 && O.parseLength("x") === null, "4:02 is 242 seconds");
ok(O.activityLine(ev[1]) === "Neon Chimney (Album 3, track 9): put on your Desktop for review, take 1, 3:08 ✓ checked", `activity line (${O.activityLine(ev[1])})`);
ok(O.activityLine(seed.events[2]).startsWith("Album 3: you reported 9 made, track 9 download failed"), "seed activity line");
ok(O.statusWord({ status: "filed" }).includes("keep or dispose"), "status words say what to do");
let threw = false; try { O.makeEvent("format-disk", {}); } catch { threw = true; }
ok(threw, "unknown event types are refused");

console.log(`ops: ${pass} passed, ${fail} failed`);
if (fail) process.exit(1);
