// Christmas lane: Ed's five albums on the Prompter tracker, Album 5's creature pack, pasted packs, the in-order
// job for the Conductor, and the handoff. Usage: node tests/christmas.test.mjs
import { readFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import * as Pm from "../assets/js/prompter.js";
import * as X from "../assets/js/christmas.js";
import * as C from "../assets/js/conductor.js";
import * as E from "../assets/js/engine.js";
import * as L from "../conductor/lib.js";
import { christmasMarkdown } from "../scripts/christmas-md.mjs";

const root = join(dirname(fileURLToPath(import.meta.url)), "..");
const json = (p) => JSON.parse(readFileSync(join(root, p), "utf8"));
let pass = 0, fail = 0;
const ok = (c, name) => { if (c) pass++; else { fail++; console.log("  FAIL", name); } };

const P = Pm.loadPrompter(json("data/prompter.json"));
const XM = X.loadChristmas(json("data/christmas-albums.json"));
const A5 = XM.byNo.get(5);

// ---------- the data ----------
ok(XM.albums.length === 5 && XM.albums.map((a) => a.no).join() === "1,2,3,4,5", "five albums, numbered 1 to 5");
ok(XM.albums.map((a) => a.lane).join() === "folk,jazz,rock,electronic,pristine", "each album rides one Prompter lane");
ok(XM.albums.every((a) => P.albumById.has(a.lane)), "every lane is a Prompter album");
ok(XM.albums.every((a) => a.tracks === 15), "15 tracks per album");
ok(XM.byNo.get(1).folder === "Seed of Potentiality A Christmas Eve Journey", `album folders are Windows-safe (${XM.byNo.get(1).folder})`);
const lan = XM.byNo.get(1).known[0];
ok(lan.no === 2 && lan.title === "Lanterns on the Treeline" && lan.doNotRegenerate && lan.takes.map((t) => t.duration).join() === "4:02,3:31", "Album 1 track 2 is recorded as made, two takes, never to be made again unasked");
ok(A5.songs.length === 15 && A5.songs.map((s) => s.no).join() === Array.from({ length: 15 }, (_, i) => i + 1).join(), "Album 5 has 15 songs, numbered in order");
const bpms = A5.songs.map((s) => s.bpm);
ok(bpms.every((b, i) => i === 0 || b <= bpms[i - 1]), "the tempo slows as the creatures grow");
ok(new Set(A5.songs.map((s) => s.instrument)).size === 15, "every creature has its own instrument");
ok(new Set(A5.songs.map((s) => s.title.toLowerCase())).size === 15, "every title is different");
ok(A5.songs[0].creature.startsWith("springtails") && A5.songs[14].creature.includes("whale"), "smallest first (springtails), largest last (the whale)");
const seeds = Object.fromEntries(A5.songs.filter((s) => s.seedId).map((s) => [s.seedId, s.no]));
ok(seeds["wild-flute"] === 4 && seeds["wild-violin"] === 9 && seeds["wild-cello"] === 10, "the three wild seeds each have a creature (flute 4, violin 9, cello 10)");
ok(A5.songs.find((s) => s.no === 9).title === "Wild Bow", "Wild Bow keeps its name");
for (const s of A5.songs) {
  const r = Pm.packChecks({ album: "pristine", prompt: s.prompt, lyrics: "" }, P);
  ok(r.ok && r.score >= 90, `#${s.no} ${s.title}: passes the Prompter critic (${r.score}${r.checks.filter((c) => !c.ok).map((c) => ` ${c.id}`).join("")})`);
  ok(s.prompt.split(/\s+/).length <= Pm.PROMPT_BUDGET, `#${s.no}: within ${Pm.PROMPT_BUDGET} words`);
  ok(/Christmas Eve/.test(s.prompt), `#${s.no}: set on Christmas Eve`);
  ok(/seed motif|three rising notes|three notes/i.test(s.prompt), `#${s.no}: carries the seed motif`);
  ok(!/\b(no|not|without|never|don't|avoid)\b/i.test(s.prompt), `#${s.no}: no negative words`);
  const prev = A5.songs.find((x) => x.no === s.no - 1);
  ok(s.no === 1 ? /\bIt begins\b/.test(s.prompt) : s.prompt.includes(`It continues “${prev.title}”`), `#${s.no}: names what it continues`);
  ok(s.prompt.toLowerCase().includes(s.instrument.toLowerCase()), `#${s.no}: names its instrument (${s.instrument})`);
}
ok(XM.reconcile.length >= 6 && XM.reconcile.every((r) => r.id && r.decision), "the nature direction is reconciled point by point");
ok(XM.reconcile.filter((r) => r.askEd).length >= 5, "conflicts become questions for Ed");
ok(XM.gates.some((g) => g.id === "credits") && XM.gates.some((g) => g.id === "desktop") && XM.gates.every((g) => g.who === "Ed"), "every permission gate is Ed's");

// ---------- applying the lane to the seeded tracker ----------
const tr = await Pm.seedTracker(P, json("data/prompter-seeds.json"));
const violin0 = tr.tracks.find((t) => t.id === "wild-violin").versions.length;
const rep = await X.applyChristmas(tr, XM, P);
ok(XM.albums.every((a) => tr.albumNames[a.lane] === a.title), "album titles are set on the five lanes");
const violin = tr.tracks.find((t) => t.id === "wild-violin");
ok(violin.slot === 9 && violin.xmas?.no === 9 && violin.title === "Wild Bow", "Wild Bow moves to track 9");
ok(violin.versions.length === violin0 + 1 && (await Pm.verifyTrack(violin)), "its earlier version is kept and the chain still checks");
ok(tr.tracks.find((t) => t.id === "wild-cello").slot === 10 && tr.tracks.find((t) => t.id === "wild-flute").slot === 4, "the cello is track 10, the flute track 4");
ok(rep.moved.some((m) => m.title === "Seed of Potentiality" && m.from === 1 && m.to === 16), "the rebuilt Seed of Potentiality seed steps out to slot 16 (kept)");
ok(tr.tracks.length >= 6 + 15 + 1 - 3, "nothing was deleted");
const lt = tr.tracks.find((t) => t.xmas?.album === 1 && t.xmas.no === 2);
ok(lt && lt.title === "Lanterns on the Treeline" && lt.status === "kept" && lt.doNotRegenerate && !tr.queue.includes(lt.id), "Lanterns sits at Album 1 #2, kept (Ed's decision), out of every queue");
ok(lt.decided?.by === "Ed" && lt.decided.on === "2026-12-19" && lt.decided.keep.join() === "1,2" && lt.keptAt.startsWith("2026-12-19"), "Ed's chat decision is recorded on the song: both takes kept, 2026-12-19");
ok(X.chatDecisions(tr, 1).get(2)?.keep.join() === "1,2" && !X.chatDecisions(tr, 5).size, "chatDecisions hands Review & file what Ed decided");
ok(X.xmasTracks(tr, 5).length === 15 && X.xmasTracks(tr, 5).every((t) => t.versions.length && t.status === "prompted"), "Album 5's 15 songs are in place with prompts");
const n0 = tr.tracks.reduce((s, t) => s + t.versions.length, 0);
const rep2 = await X.applyChristmas(tr, XM, P);
ok(!rep2.versions.length && !rep2.placed.length && tr.tracks.reduce((s, t) => s + t.versions.length, 0) === n0, "applying again changes nothing");

// ---------- order ----------
const s1 = X.laneStatus(tr, XM, 1), s5 = X.laneStatus(tr, XM, 5);
ok(s1.blockedBy === 1 && !s1.next && s1.made === 1, "Album 1 waits for track 1's prompt (its pack isn't in FLOWSMITH yet)");
ok(s5.next?.slot === 1 && s5.ready.length === 15, "Album 5 is ready from track 1");
ok(X.nextAlbumNo(tr, XM) === 5, "Album 5 is next while Album 1 waits for its pack (Ed, 2026-12-20: start Album 5 now)");

// ---------- a pasted pack ----------
const paste = `Album 1 pack

1. Christmas Eve Road
Gentle front-porch folk, warm and hopeful, fingerpicked guitar and fiddle, 84 BPM in G major. Sound-first, hear the sounds themselves: strings and wood.
Lyrics:
[Verse 1]
1, 2, 3, the bells ring out
[Chorus]
Home, home on Christmas Eve

**Track 2 — Lanterns on the Treeline**
Folk, warm, banjo and fiddle, 92 BPM in D major.
Lyrics:
[Verse 1]
Lanterns on the treeline glow

### 3 - 174 Hz - 'Snow on the Porch' (quiet)
Quiet folk, tender and calm, nylon guitar and harmonica, 70 BPM in C major.
[Verse 1]
Snow on the porch, a candle low
`;
const pk = X.parsePack(paste);
ok(pk.tracks.map((t) => `${t.no}:${t.title}`).join("|") === "1:Christmas Eve Road|2:Lanterns on the Treeline|3:Snow on the Porch", `three tracks read (${pk.tracks.map((t) => `${t.no}:${t.title}`).join("|")})`);
ok(pk.tracks[0].lyrics.startsWith("Lyrics:") && pk.tracks[0].lyrics.includes("1, 2, 3, the bells ring out"), "a lyric line that starts with numbers stays a lyric");
ok(!pk.tracks[0].prompt.includes("[Verse"), "the prompt and the lyrics are split");
ok(pk.tracks[2].lyrics.startsWith("[Verse 1]"), "lyrics without a Lyrics: line are found by their tags");
ok(!pk.warnings.length, `no warnings (${pk.warnings.join(" ")})`);
ok(X.parsePack("just some words").warnings.length === 1, "a paste with no numbered tracks says so");
const prep = await X.placePack(tr, XM, P, 1, pk.tracks);
ok(lt.status === "kept" && lt.versions.length === 1, "Lanterns stays kept; its prompt is only recorded");
const t1 = X.xmasTracks(tr, 1).find((t) => t.slot === 1);
ok(t1?.title === "Christmas Eve Road" && t1.versions[0].lyrics.startsWith("Lyrics:") && t1.versions[0].source === "original", "track 1 holds Ed's words as written");
const t3 = X.xmasTracks(tr, 1).find((t) => t.slot === 3);
ok(t3?.versions[0].lyrics.startsWith("Lyrics:\n[Verse 1]"), "lyrics get their Lyrics: line if it was missing");
ok(prep.placed.length === 2 && prep.versions.length === 3, "two songs placed, three prompts recorded");
const s1b = X.laneStatus(tr, XM, 1);
ok(s1b.next?.slot === 1 && s1b.ready.map((t) => t.slot).join() === "1,3" && s1b.blockedBy === null, "in order: 1, then 3 (2 is made); it stops before the missing track 4");
ok(s1b.missing.join() === Array.from({ length: 12 }, (_, i) => i + 4).join(), "tracks 4-15 still need their prompts");
ok(X.nextAlbumNo(tr, XM) === 1, "once Album 1's pack is in, Album 1 comes first again");

// ---------- the job ----------
const jb = X.albumJob(tr, XM, 1);
ok(jb.confirmEach && jb.album.folder === XM.byNo.get(1).folder && jb.album.tracks.map((t) => t.no).join() === "1,3", "the job: tracks 1 and 3, one album folder, ask before each");
const job = C.buildJob(jb.album, { confirmEach: true, project: jb.project });
const v = L.validateJob(job);
ok(v.ok && v.job.confirmEach && v.job.songs.map((s) => s.folder).join("|") === "01 - Christmas Eve Road|03 - Snow on the Porch", `the Conductor accepts it, folders by track number (${v.errors.join(" ")})`);
ok(v.job.album.folder === "Seed of Potentiality A Christmas Eve Journey" && v.job.album.no === 1 && v.job.project === "Five Christmas albums", "album folder, number and project ride along");
ok(v.job.songs[0].prompt.includes("Lyrics:\n[Verse 1]"), "the lyrics ride in the same box after the prompt");
ok(X.albumJob(tr, XM, 1, { only: "next" }).album.tracks.length === 1, "“Make the next song” is a one-song job");
ok(!X.albumJob(tr, XM, 1).album.tracks.some((t) => t.trackId === lt.id), "Lanterns is never in a job");

// ---------- handoff + manifest ----------
const ho = X.handoffText(tr, XM, 1);
ok(/UNVERIFIED/.test(ho) && ho.includes("02. Lanterns on the Treeline") && /Do not make it again/.test(ho), "the handoff says what is unverified and protects track 2");
ok(ho.includes("Kept by Ed on 2026-12-19 (in chat)") && ho.includes("take 1 4:02 (kept), take 2 3:31 (kept)") && ho.includes("Not filed on the Desktop yet"), "the handoff says Lanterns is kept, both takes, not filed yet");
ok(ho.includes("Desktop/Flow Music Albums/Seed of Potentiality A Christmas Eve Journey/01 - Christmas Eve Road/"), "the handoff names each song's Desktop folder");
ok(/04\. \(not in FLOWSMITH yet\)/.test(ho), "missing tracks are named, not invented");
const ho5 = X.handoffText(tr, XM, 5);
ok(A5.songs.every((s) => ho5.includes(s.prompt)), "Album 5's handoff carries all 15 prompts in order");
const pm = X.plannedManifest(tr, XM, 1);
ok(pm.format === L.MANIFEST_FORMAT && pm.verified === false && pm.stage === "planned" && pm.tracks.length === 15, "the planned manifest claims nothing verified");
ok(pm.tracks[1].status === "kept" && pm.tracks[1].takes.map((k) => k.review).join() === "keep,keep" && pm.tracks[1].decided?.on === "2026-12-19" && pm.tracks[3].status === "needs prompt", "it shows track 2 kept (both takes, Ed's decision) and track 4 waiting for a prompt");

// ---------- a decision made in chat never overrides a later one made in the app ----------
{
  const tr2 = await Pm.seedTracker(P, json("data/prompter-seeds.json"));
  await X.applyChristmas(tr2, XM, P);
  const l2 = X.xmasTracks(tr2, 1).find((t) => t.slot === 2);
  X.applyReview(tr2, XM, 1, 2, "disposed", new Date("2026-12-20T09:00:00Z"));
  ok(l2.status !== "kept" && !l2.doNotRegenerate, "Ed can still dispose it in the app later");
  await X.applyChristmas(tr2, XM, P);
  ok(l2.status !== "kept" && !l2.doNotRegenerate, "applying the albums again keeps his later dispose");
}

// ---------- CHRISTMAS.md (the handoff) ----------
const cmd = await christmasMarkdown(json("data/christmas-albums.json"), json("data/prompter.json"), json("data/prompter-seeds.json"));
let cOnDisk = ""; try { cOnDisk = readFileSync(join(root, "CHRISTMAS.md"), "utf8"); } catch {}
ok(cOnDisk === cmd, "CHRISTMAS.md matches the data (run node scripts/christmas-md.mjs)");
ok(A5.songs.every((s) => cmd.includes(s.prompt)) && cmd.includes("UNVERIFIED") && XM.gates.every((g) => cmd.includes(`**${g.id}:**`)), "CHRISTMAS.md has every Album 5 prompt, the gates and the unverified label");
ok(!/DESKTOP-[A-Z0-9]{5,}/.test(cmd + JSON.stringify(json("data/christmas-albums.json"))), "no computer names in the repo");

console.log(`christmas: ${pass} passed, ${fail} failed`);
process.exit(fail ? 1 : 0);
