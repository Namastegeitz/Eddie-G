// Review & file (keep/dispose, the "plays" check, filing plan, manifest) and release production (itinerary, deadlines,
// album complete, Release kit), plus the Christmas lane's run sync and review outcomes. Usage: node tests/release.test.mjs
import { readFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import * as Pm from "../assets/js/prompter.js";
import * as X from "../assets/js/christmas.js";
import * as R from "../assets/js/review.js";
import * as Rl from "../assets/js/release.js";
import * as L from "../conductor/lib.js";
import { releaseMarkdown } from "../scripts/release-md.mjs";

const root = join(dirname(fileURLToPath(import.meta.url)), "..");
const json = (p) => JSON.parse(readFileSync(join(root, p), "utf8"));
let pass = 0, fail = 0;
const ok = (c, name) => { if (c) pass++; else { fail++; console.log("  FAIL", name); } };

const P = Pm.loadPrompter(json("data/prompter.json"));
const XM = X.loadChristmas(json("data/christmas-albums.json"));
const RP = Rl.loadReleasePlan(json("data/release-plan.json"));
const fakeFile = (name, size = 1000) => ({ name, size });

// ---------- scanning an album folder ----------
const A5 = XM.byNo.get(5);
const entries = [
  { path: `${A5.folder}/manifest.json`, file: fakeFile("manifest.json"), size: 300 },
  { path: `${A5.folder}/album.txt`, file: fakeFile("album.txt"), size: 50 },
  { path: `${A5.folder}/04 - Wren at First Light/take 2 - Wren Dawn.mp3`, file: fakeFile("b.mp3", 4000), size: 4000 },
  { path: `${A5.folder}/04 - Wren at First Light/take 1 - Wren Song.mp3`, file: fakeFile("a.mp3", 5000), size: 5000 },
  { path: `${A5.folder}/04 - Wren at First Light/prompt.txt`, file: fakeFile("prompt.txt"), size: 900 },
  { path: `${A5.folder}/04 - Wren at First Light/links.txt`, file: fakeFile("links.txt"), size: 90 },
  { path: `${A5.folder}/05 - Mouse Beneath the Snow/take 1 - Mouse.mp3`, file: fakeFile("c.mp3", 3000), size: 3000 },
  { path: `${A5.folder}/05 - Mouse Beneath the Snow/take 2 - Mouse II.mp3`, file: fakeFile("d.mp3", 3100), size: 3100 },
  { path: `${A5.folder}/stray.mp3`, file: fakeFile("stray.mp3"), size: 10 },
];
const S = R.scanAlbum(entries);
ok(S.title === A5.folder && S.folder === A5.folder, "the picked folder's name becomes the album and its review key");
ok(S.songs.length === 2 && S.songs.map((s) => s.no).join() === "4,5", "one entry per song folder, in order");
ok(S.songs[0].takes.map((t) => t.k).join() === "1,2" && S.songs[0].takes[0].flowTitle === "Wren Song", "takes sorted by their number, Flow titles read from the file names");
ok(S.songs[0].prompt && S.songs[0].links && S.manifest, "prompt.txt, links.txt and the album manifest are found");
ok(S.loose.length === 1, "a loose audio file is reported, not guessed into a song");
ok(R.scanAlbum([]).warnings.length === 1, "an empty pick says what to pick");
const loose = R.looseSong({ albumTitle: "Seed of Potentiality: A Christmas Eve Journey", no: 2, title: "Lanterns on the Treeline", files: [fakeFile("Lanterns on the Treeline.mp3"), fakeFile("Lanterns (1).mp3"), fakeFile("cover.jpg")] });
ok(loose.songs[0].takes.length === 2 && loose.songs[0].takes[0].name === "take 1 - Lanterns on the Treeline.mp3" && loose.songs[0].folder === "02 - Lanterns on the Treeline", "loose takes become take 1 / take 2 of one song folder (pictures ignored)");
// Flow Music can download a song as a video: .mp4 takes count, in a picked folder and as loose files.
const SV = R.scanAlbum([{ path: `${A5.folder}/06 - Owl in the Spruce/take 1 - Owl.mp4`, file: fakeFile("o.mp4", 9000), size: 9000 },
  { path: `${A5.folder}/06 - Owl in the Spruce/take 2 - Owl II.MOV`, file: fakeFile("o2.mov", 9100), size: 9100 }]);
ok(SV.songs.length === 1 && SV.songs[0].takes.map((t) => t.name).join() === "take 1 - Owl.mp4,take 2 - Owl II.MOV" && !SV.warnings.length, "video takes (.mp4, .mov) in an album folder are found, not skipped");
const looseV = R.looseSong({ albumTitle: A5.title, no: 6, title: "Owl in the Spruce", files: [fakeFile("Owl in the Spruce.mp4"), fakeFile("notes.txt")] });
ok(looseV.songs[0].takes.length === 1 && looseV.songs[0].takes[0].name === "take 1 - Owl in the Spruce.mp4", "a loose video file becomes take 1 and keeps its .mp4");
ok(R.VIDEO.test("a.mp4") && !R.VIDEO.test("a.mp3"), "VIDEO tells a video take from an audio one");

// ---------- keep or dispose ----------
const [s4, s5] = S.songs;
let rv = {};
ok(R.songOutcome(rv, S.folder, s4) === "pending", "nothing decided: pending");
rv = R.decide(rv, S.folder, 4, s4.takes[0].name, "keep");
ok(R.songOutcome(rv, S.folder, s4) === "deciding", "one take decided: still deciding");
rv = R.decide(rv, S.folder, 4, s4.takes[1].name, "dispose");
ok(R.songOutcome(rv, S.folder, s4) === "kept", "one kept, one disposed: kept");
rv = R.decide(rv, S.folder, 5, s5.takes[0].name, "dispose");
rv = R.decide(rv, S.folder, 5, s5.takes[1].name, "dispose");
ok(R.songOutcome(rv, S.folder, s5) === "disposed", "every take disposed: disposed");
ok(R.decisionOf(R.decide(rv, S.folder, 5, s5.takes[1].name, null), S.folder, 5, s5.takes[1].name) === null, "a decision can be undone");
let threw = false; try { R.decide(rv, S.folder, 4, "x", "delete"); } catch { threw = true; }
ok(threw, "only keep or dispose (nothing deletes)");

// ---------- plays check ----------
const sr = 8000, tone = new Float32Array(sr * 10).map((_, i) => 0.3 * Math.sin(i / 5));
const st = R.audioStats(tone, sr);
ok(st.plays && st.duration === 10 && st.peak > 0.29, `a 10 s tone plays (${JSON.stringify(st)})`);
ok(!R.audioStats(new Float32Array(sr * 10), sr).plays, "10 s of silence does not count as playing");
ok(!R.audioStats(tone.slice(0, sr * 3), sr).plays, "a 3 s blip does not count as a song");
ok(R.mmss(242) === "4:02" && R.mmss(211.4) === "3:31", "durations read like Flow's (4:02, 3:31)");

// ---------- filing plan and manifest ----------
const plan = R.filePlan(S, rv, {});
ok(plan.songs.length === 1 && plan.songs[0].dir === "04 - Wren at First Light", "only fully decided, kept songs are filed");
ok(plan.songs[0].files.map((f) => f.name).join() === "take 1 - Wren Song.mp3,prompt.txt,links.txt", "the kept take plus prompt.txt and links.txt; the disposed take is not copied");
ok(plan.waiting.length === 1 && plan.waiting[0].outcome === "disposed", "the disposed song waits (to be made again)");
s4.takes[0].check = { plays: true, duration: 201.6 };
const written = [{ path: "04 - Wren at First Light/take 1 - Wren Song.mp3", savedAs: "take 1 - Wren Song.mp3", ok: true, verified: true, plays: true, seconds: 201.6 }, { path: "04 - Wren at First Light/prompt.txt", ok: true, verified: true }];
const m = R.filedManifest(S, rv, { plan, written, project: XM.project.title, albumNo: 5, where: "Desktop/Flow Music Albums/Wild Songs, No Words", now: new Date("2026-12-19T12:00:00Z") });
ok(m.format === L.MANIFEST_FORMAT && m.format === X.MANIFEST_FORMAT, "one manifest format across the Conductor, the Christmas lane and filing");
ok(m.stage === "filed" && m.verified && m.album.no === 5, "the filed manifest is verified only when every kept take was saved and re-checked");
const t4 = m.tracks.find((t) => t.no === 4);
ok(t4.status === "kept" && t4.takes[0].duration === "3:22" && t4.takes[0].verified && t4.takes[1].review === "dispose" && !t4.takes[1].saved, "per take: review, measured length, saved and verified; the disposed take says it stays where it was");
const m2 = R.filedManifest(S, rv, { plan, written: [{ ...written[0], verified: false }], albumNo: 5 });
ok(!m2.verified, "a take that didn't read back leaves the album unverified");
const old = { format: R.MANIFEST_FORMAT, album: { no: 5, title: "x", folder: "y" }, tracks: [{ no: 3, title: "The Hive Keeps Warm", status: "kept", takes: [{ review: "keep", verified: true }] }, { no: 4, title: "old", status: "pending", takes: [] }] };
const merged = R.mergeManifest(old, m);
ok(merged.tracks.map((t) => t.no).join() === "3,4,5" && merged.tracks[1].status === "kept", "a new filing grows the album's manifest; newer songs replace older entries");
const merged2 = R.mergeManifest(merged, { ...m, tracks: [{ no: 3, title: "The Hive Keeps Warm", status: "pending", takes: [] }] });
ok(merged2.tracks.find((t) => t.no === 3).status === "kept", "a filed song is never un-filed by a later review");
ok(/NOT fully verified|every kept take saved/.test(R.manifestText(m)) && R.manifestText(m).includes("04 - Wren at First Light"), "manifest.txt reads plainly");

// ---------- Christmas lane: run sync and review outcomes ----------
const tr = await Pm.seedTracker(P, json("data/prompter-seeds.json"), {});
await X.applyChristmas(tr, XM, P);
const view = { album: { path: `Flow Music Albums/${A5.folder}` }, songs: [{ no: 1, status: "filed", takes: [{ k: 1, title: "Springtails", url: "https://www.flowmusic.app/song/abc", file: "take 1 - Springtails.mp3" }] }, { no: 2, status: "skipped", takes: [] }] };
ok(X.syncFromRun(tr, XM, view) === 1, "a song the Conductor filed becomes made");
const sp = X.xmasTracks(tr, 5).find((t) => t.slot === 1);
ok(sp.status === "generated" && sp.doNotRegenerate && sp.flowTakes[0].url.includes("flowmusic"), "made, never sent again, its Flow link kept");
ok(X.syncFromRun(tr, XM, view) === 0, "syncing twice changes nothing");
ok(X.laneStatus(tr, XM, 5).next.slot === 2, "the next song in order is track 2");
ok(X.applyReview(tr, XM, 5, 1, "deciding").to === "listened", "hearing a take moves it to Listened");
ok(X.applyReview(tr, XM, 5, 1, "kept").to === "kept", "keeping a take keeps the song");
const d = X.applyReview(tr, XM, 5, 1, "disposed");
ok(d.to === "prompted" && !sp.doNotRegenerate && X.laneStatus(tr, XM, 5).next.slot === 1, "disposing every take puts the song back first in line (only Ed's dispose lifts 'do not regenerate')");
ok(X.albumByFolder(XM, `${A5.folder} (2)`)?.no === 5, "a Conductor ' (2)' folder still finds its album");

// ---------- release production ----------
ok(RP.steps.every((s) => RP.phaseById.has(s.phase)), "every step sits in a phase");
ok(RP.steps.filter((s) => s.gate).every((s) => s.who === "ed"), "every permission gate is Ed's");
ok(["flow-rights", "accounts", "distributor", "youtube", "soundcloud", "archive"].every((id) => RP.stepById.get(id)?.gate), "rights, accounts and every upload are Ed's gates");
ok(RP.platforms.find((p) => p.id === "bandcamp").how === "closed" && RP.platforms.find((p) => p.id === "tidal").how === "closed", "Bandcamp and TIDAL are marked closed to fully AI-made albums");
ok(RP.distributors.find((x) => x.id === "cdbaby").fit === "no", "CD Baby is marked as not a fit");
const dt = Rl.releaseDates("2027-11-05");
ok(dt.uploadBy === "2027-10-15" && dt.applePitchBy === "2027-10-26" && dt.spotifyPitchBy === "2027-10-29" && dt.friday, `deadlines from the release date (${JSON.stringify(dt)})`);
ok(Rl.releaseDates("next week") === null, "a bad date gives no deadlines");
let it = Rl.itinerary(RP, { rel: {}, once: {}, lyrical: false });
ok(it.next.id === "flow-rights" && it.total === RP.steps.filter((s) => !s.lyrical).length, "the first step is checking Flow's terms; instrumental albums skip the lyric steps");
it = Rl.itinerary(RP, { rel: { date: "2027-11-05" }, once: { route: "A", steps: { "flow-rights": { ok: true } } }, lyrical: true, today: new Date("2027-10-20T12:00:00Z") });
ok(!it.phases.flatMap((p) => p.steps).some((s) => s.id === "distributor" && !s.hidden), "route A (free channels only) hides the store steps");
it = Rl.itinerary(RP, { rel: { date: "2027-11-05" }, once: { route: "B" }, lyrical: true, today: new Date("2027-10-20T12:00:00Z") });
const up = it.phases.flatMap((p) => p.steps).find((s) => s.id === "distributor");
ok(!up.hidden && up.due === "2027-10-15" && up.late, "route B shows the distributor upload with its deadline, late when past");
ok(it.phases[0].done === 0 && it.done === 0, "nothing is ticked until Ed ticks it");

// album complete → the production prompt
let c = Rl.albumComplete(tr, XM, 5);
ok(!c.complete && c.total === 15, "Album 5 is not complete yet");
for (const t of X.xmasTracks(tr, 5)) { t.status = "kept"; t.filed = { verified: true }; }
c = Rl.albumComplete(tr, XM, 5);
ok(c.complete && c.allFiled && c.kept === 15, "every song kept and filed: complete (FLOWSMITH asks Ed to start release production)");
const kit = Rl.releaseKit(tr, XM, 5, { rel: { date: "2027-11-05" }, once: { artist: "Test Project", licence: "CC0" } });
ok(kit.includes("Primary genre: Holiday") && kit.includes("Secondary genre: Classical") && kit.includes("Instrumental (no lyrics)"), "the kit fills the genre and language fields");
ok(kit.includes("Google Flow Music (AI)") && kit.includes("Untick TIDAL"), "the kit carries the honest AI note and the store list");
ok(kit.includes("upload by 2027-10-15") && kit.includes("15. The Whale Under the Northern Lights"), "the kit has the deadlines and all 15 tracks in order");
ok(!/Lyrics \(for Musixmatch/.test(kit), "an instrumental kit has no lyrics section");
const kit1 = Rl.releaseKit(tr, XM, 1, {});
ok(kit1.includes("[ED: artist name]") && kit1.includes("[not made yet]") && kit1.includes("Language: English"), "unknowns are marked for Ed, never invented");
ok(/Never sign up, log in, upload, publish, pay/.test(Rl.RELEASE_PLAYBOOK), "the agents' playbook starts with what they never do");

// ---------- a decision Ed made in chat is carried onto the takes ----------
{
  const sess = R.looseSong({ albumTitle: "Seed of Potentiality: A Christmas Eve Journey", no: 2, title: "Lanterns on the Treeline", files: [fakeFile("Lanterns a.mp3"), fakeFile("Lanterns b.mp3")] });
  const dec = new Map([[2, { by: "Ed", on: "2026-12-19", keep: [1, 2], dispose: [] }]]);
  const c = R.carryDecisions({}, sess, dec);
  const s2 = sess.songs[0];
  ok(c.carried.length === 1 && c.carried[0].takes.map((t) => `${t.k}${t.d}`).join() === "1keep,2keep" && R.songOutcome(c.reviews, sess.folder, s2) === "kept", "both takes arrive kept: the song can be filed");
  ok(R.decisionOf(c.reviews, sess.folder, 2, s2.takes[0].name) === "keep" && c.reviews[sess.folder]["02"][s2.takes[0].name].at.startsWith("2026-12-19"), "dated the day Ed decided");
  const mine = R.decide({}, sess.folder, 2, s2.takes[1].name, "dispose");
  const c2 = R.carryDecisions(mine, sess, dec);
  ok(!c2.carried.length && R.decisionOf(c2.reviews, sess.folder, 2, s2.takes[1].name) === "dispose", "a choice already made in Review & file wins");
  ok(R.filePlan(sess, c.reviews, {}).songs.length === 1, "the kept song is in the filing plan");
}

// ---------- RELEASE.md (the itinerary and checklist for Ed and the agents) ----------
const md = releaseMarkdown(json("data/release-plan.json"), json("data/christmas-albums.json"));
let onDisk = ""; try { onDisk = readFileSync(join(root, "RELEASE.md"), "utf8"); } catch {}
ok(onDisk === md, "RELEASE.md matches data/release-plan.json (run node scripts/release-md.mjs)");
ok(RP.steps.every((s) => md.includes(`**${s.title}**`)), "RELEASE.md has every step as a checklist item");
ok(["Spotify", "Apple Music and the iTunes Store", "SoundCloud", "YouTube Music", "Amazon Music", "Deezer", "TIDAL", "Bandcamp"].every((n) => md.includes(`**${n}`)), "RELEASE.md covers every platform Ed named and the ones he missed");
ok((md.match(/\]\(https:\/\//g) || []).length >= 40 && !/\]\(http:\/\//.test(md), "RELEASE.md links every step (https only)");
ok(md.includes("Fri, Nov 5, 2027") && md.includes("Fri, Oct 15, 2027"), "the suggested calendar is worked out from the release dates");

console.log(`release: ${pass} passed, ${fail} failed`);
process.exit(fail ? 1 : 0);
