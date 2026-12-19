// Unit tests for Agent orchestration: FLOWSMITH's crew logic (assets/js/conductor.js) and the Resonara
// Conductor's pure helpers (conductor/lib.js). The browser parts are covered by tests/conductor.e2e.mjs.
import { readFileSync } from "node:fs";
import * as C from "../assets/js/conductor.js";
import * as L from "../conductor/lib.js";
import * as E from "../assets/js/engine.js";

let pass = 0, fail = 0;
const ok = (c, name) => { if (c) pass++; else { fail++; console.log("  FAIL", name); } };
const eq = (a, b, name) => ok(JSON.stringify(a) === JSON.stringify(b), `${name}: got ${JSON.stringify(a)}, want ${JSON.stringify(b)}`);

// ---------- names that are safe on Windows, identical on both sides ----------
const nasty = ["Night Bus: Test/One", "  ..hidden  ", "CON", "con.txt", "aux", "LPT1", "COM9 song", "a<b>c|d?e*f\"g", "trailing dots...", "tab\tand\nnewline",
  "", null, "x".repeat(120), "Émile’s café", "emoji 🎧 beats", "back\\slash", "zero\u200bwidth", "right\u202eleft", "   ", "..", "song. ", "Ünïcødé  spaces"];
for (const s of nasty) {
  const a = C.safeSegment(s), b = L.safeSegment(s);
  ok(a === b, `FLOWSMITH and the Conductor agree on ${JSON.stringify(s)} (${a} vs ${b})`);
  ok(!/[<>:"/\\|?*\u0000-\u001f]/.test(a), `no forbidden characters: ${JSON.stringify(a)}`);
  ok(!/[. ]$/.test(a) && !/^[. ]/.test(a) && a.length > 0 && a.length <= 50, `no leading/trailing dot or space, 1-50 long: ${JSON.stringify(a)}`);
  ok(!/^(con|prn|aux|nul|com\d|lpt\d)(\.|$)/i.test(a), `not a reserved Windows name: ${JSON.stringify(a)}`);
}
eq(C.safeSegment("Night Bus: Test/One"), "Night Bus Test One", "colon and slash become spaces");
eq(C.safeSegment("CON"), "_CON", "reserved name gets a prefix");
eq(C.songFolder(3, "Glass Harbor"), "03 - Glass Harbor", "song folder");
ok(C.songFolder(7, "x") === L.songFolder(7, "x"), "songFolder matches the Conductor's");
eq(L.takeFile(2, "Velvet: Static?"), "take 2 - Velvet Static.mp3", "take file name");
eq(L.takeFile(1, "", "WAV"), "take 1 - Flow song.wav", "take file falls back to a name and keeps the type");
eq(L.safeExt("exe/../x"), "mp3", "odd extensions fall back to mp3");
// Longest possible path stays inside Windows' 260-character limit with a long user name.
const longest = `C:\\Users\\${"u".repeat(20)}\\Downloads\\${L.ROOT}\\${"a".repeat(50)}\\${L.songFolder(20, "b".repeat(200))}\\${L.takeFile(2, "c".repeat(200))}`;
ok(longest.length < 260, `longest file path fits Windows (${longest.length} characters)`);

// ---------- song count from the search bar ----------
eq(C.parseCount("6 songs, dark lo-fi into trap"), 6, "6 songs");
eq(C.parseCount("a 12-track album"), 12, "12-track");
eq(C.parseCount("10 tracks of house"), 10, "10 tracks");
eq(C.parseCount("dark trap 140 bpm"), null, "BPM is not a song count");
eq(C.parseCount("25 songs"), null, "more than 20 is ignored (the bar caps at 20)");
eq(C.parseCount("1 song"), 1, "1 song");
eq(C.stripCount("6 songs, dark lo-fi into trap"), "dark lo-fi into trap", "the count comes out of the words");
eq(C.stripCount("dark lo-fi, 8 songs, rainy night"), "dark lo-fi, rainy night", "a count in the middle comes out cleanly");
eq(C.stripCount("dark trap 140 bpm"), "dark trap 140 bpm", "words without a count are untouched");

// ---------- folders: each album its own ----------
eq(C.freshFolder("Night Bus", []), "Night Bus", "first run uses the title");
eq(C.freshFolder("Night Bus", ["night bus"]), "Night Bus (2)", "second run gets (2)");
eq(C.freshFolder("Night Bus", ["Night Bus", "Night Bus (2)"]), "Night Bus (3)", "third run gets (3)");
eq(C.freshFolder("", []), "Untitled album", "no title");

// ---------- the job ----------
const cat = E.makeCatalog([JSON.parse(readFileSync(new URL("../data/chips-sound.json", import.meta.url))), JSON.parse(readFileSync(new URL("../data/chips-instruments.json", import.meta.url))), JSON.parse(readFileSync(new URL("../data/chips-voice-mix.json", import.meta.url)))]);
const st = { ...E.blankState(), chips: ["lofi", "trap"].filter((id) => cat.byId.has(id)), brief: "rainy night" };
if (!st.chips.length) st.chips = [cat.chips.find((c) => c.cat === "genre").id];
const plan = E.planAlbum(st, cat, null, 5, { title: "Night Bus" });
const album = { ...plan, title: "Night Bus", source: "engine" };
const job = C.buildJob(album, { brief: (t) => ({ title: t.title }), usedFolders: ["Night Bus"], now: new Date("2026-12-13T10:00:00Z"), rand: () => 0.5 });
eq(job.kind, C.JOB_KIND, "job kind");
ok(C.JOB_KIND === L.JOB_KIND && C.ROOT === L.ROOT, "both sides use the same job kind and root folder");
eq(job.album.folder, "Night Bus (2)", "job uses a fresh album folder");
eq(job.songs.length, 5, "one job song per track");
ok(job.songs.every((s, i) => s.prompt === plan.tracks[i].prompt.trim()), "job prompts are the track prompts");
ok(job.songs.every((s) => JSON.parse(s.files["brief.json"]).title), "each song carries a brief.json");
ok(/Night Bus/.test(job.albumText) && job.albumText.includes(plan.tracks[0].prompt), "album text lists every prompt");
eq(job.takes, 2, "two takes per prompt");
eq(C.albumPath(job), "Downloads › Flow Music Albums › Night Bus (2)", "where the files go");

// ---------- the Conductor checks every job ----------
const v = L.validateJob(job);
ok(v.ok, `a FLOWSMITH job passes the Conductor's check (${v.errors.join(" ")})`);
eq(v.job.songs.map((s) => s.folder), job.songs.map((s, i) => L.songFolder(i + 1, s.title)), "song folders are rebuilt from titles");
const evil = L.validateJob({ ...job, album: { title: "x", folder: "../../Windows/System32" }, songs: [{ title: "../../evil", prompt: "hi", files: { "../../autorun.inf": "x", "brief.json": "{}" } }] });
ok(evil.ok && !evil.job.album.folder.includes("..") && !evil.job.album.folder.includes("/"), `paths can't climb out of the album folder (${evil.job.album.folder})`);
ok(!evil.job.songs[0].folder.includes("/") && !evil.job.songs[0].folder.startsWith("."), `song folder is flat (${evil.job.songs[0].folder})`);
eq(Object.keys(evil.job.songs[0].files), ["brief.json"], "only known extra files are written");
ok(!L.validateJob({ kind: "other" }).ok, "wrong kind is refused");
ok(!L.validateJob({ ...job, songs: [] }).ok, "no songs is refused");
ok(!L.validateJob({ ...job, songs: Array.from({ length: 21 }, (_, i) => ({ title: `s${i}`, prompt: "p" })) }).ok, "more than 20 songs is refused");
ok(!L.validateJob({ ...job, songs: [{ title: "a", prompt: "" }] }).ok, "an empty prompt is refused");
ok(!L.validateJob({ ...job, songs: [{ title: "a", prompt: "x".repeat(4001) }] }).ok, "an over-long prompt is refused");
eq(L.validateJob({ ...job, takes: 99 }).job.takes, 4, "takes are capped");
const dup = L.validateJob({ ...job, songs: [{ title: "Same", prompt: "a" }, { title: "Same", prompt: "b" }] });
ok(dup.job.songs[0].folder !== dup.job.songs[1].folder, "two songs with one title get separate folders (numbers differ)");
ok(L.validateJob(null).ok === false && L.validateJob("text").ok === false, "junk is refused");

// ---------- what Flow says on screen ----------
eq(L.classifyBlocker("You're out of credits. Upgrade your plan to keep creating.")?.kind, "credits", "out of credits");
eq(L.classifyBlocker("You've reached your limit for today")?.kind, "credits", "daily limit");
eq(L.classifyBlocker("Please verify you're human")?.kind, "captcha", "captcha");
eq(L.classifyBlocker("Something went wrong. Try again.")?.kind, "error", "error");
eq(L.classifyBlocker("This prompt goes against our policies")?.kind, "error", "policy refusal");
eq(L.classifyBlocker("Generating your song… 45%"), null, "progress is not a blocker");
eq(L.classifyBlocker(""), null, "nothing");

// ---------- downloads that belong to Flow ----------
ok(L.isFlowAudio({ filename: "The Ancient Hunt.mp3", mime: "audio/mpeg", url: "blob:https://www.flowmusic.app/abc" }), "Flow MP3 from a blob");
ok(L.isFlowAudio({ filename: "download", mime: "", url: "https://www.flowmusic.app/api/dl?id=1" }), "Flow file without a name");
ok(!L.isFlowAudio({ filename: "report.pdf", mime: "application/pdf", url: "https://example.com/report.pdf" }), "someone else's PDF is left alone");
ok(!L.isFlowAudio({ filename: "cover.png", mime: "image/png", url: "https://www.flowmusic.app/cover.png" }), "Flow's cover image isn't an MP3 take");
eq(L.songIdFromUrl("https://www.flowmusic.app/song/cbe4002b-5a27-4a2b-b4a2-1dc1edb49d8f"), "cbe4002b-5a27-4a2b-b4a2-1dc1edb49d8f", "song id from the address (Eddie's screenshot)");
eq(L.songIdFromUrl("https://www.flowmusic.app/"), null, "home has no song id");
eq(L.newTakes(["a", "b"], [{ id: "a" }, { id: "c" }, { id: "d" }, { id: "e" }], 2).map((x) => x.id), ["c", "d"], "new takes are the first two new songs");
eq(L.newTakes([], [{ id: "x" }, { id: "x" }], 2).map((x) => x.id), ["x"], "no duplicates");
eq(L.extOf("take.MP3"), "mp3", "extension");

// ---------- receipts: hash chain ----------
let head = "", lines = [];
for (const action of ["run-start", "prompt-sent", "take-saved"]) { const r = await L.receipt(head, { action }); lines.push(r); head = r.hash; }
ok(await L.verifyReceipts(lines), "receipts chain verifies");
const tampered = lines.map((r, i) => (i === 1 ? { ...r, action: "something-else" } : r));
ok(!(await L.verifyReceipts(tampered)), "a changed receipt is caught");
ok(!(await L.verifyReceipts([lines[0], lines[2]])), "a removed receipt is caught");

// ---------- Critic ----------
const crit = C.criticPass(album, cat);
eq(crit.tracks.length, 5, "critic grades every song");
ok(crit.tracks.every((t) => typeof t.score === "number"), "every song has a score");
const weakAlbum = { ...album, source: "claude", tracks: album.tracks.map((t, i) => (i === 1 ? { ...t, prompt: "nice song" } : t)) };
const fixed = C.criticPass(weakAlbum, cat, { state: st });
ok(fixed.fixed.includes(2), `critic swaps a weak Claude prompt for a stronger one (fixed ${fixed.fixed})`);
ok(fixed.tracks[1].prompt !== "nice song" && fixed.tracks[1].score > 50, "the swapped-in prompt is the stronger one");
const weakEngine = C.criticPass({ ...album, tracks: album.tracks.map((t, i) => (i === 0 ? { ...t, prompt: "nice song", state: null } : t)) }, cat);
ok(weakEngine.weak.includes(1), "without a better version it flags the song instead");

// ---------- crew lights come from state, never set by hand ----------
eq(C.crewLights({}), { producer: "idle", songwriter: "idle", critic: "idle", operator: "idle", librarian: "idle" }, "all idle at first");
eq(C.crewLights({ phase: "writing" }).songwriter, "work", "songwriter working");
const ready = C.crewLights({ phase: "ready", album, critic: crit });
ok(ready.producer === "done" && ready.songwriter === "done", "plan done");
const runView = (status, cur, need = null) => ({ status, i: 0, total: 2, need, songs: [{ status: cur, takes: [] }, { status: "queued", takes: [] }] });
eq(C.crewLights({ album, critic: crit, run: runView("running", "generating") }).operator, "work", "operator working while Flow makes the song");
eq(C.crewLights({ album, critic: crit, run: runView("running", "pasting", { kind: "login" }) }).operator, "you", "operator needs you to log in");
eq(C.crewLights({ album, critic: crit, run: runView("running", "downloading") }).librarian, "work", "librarian downloading");
const doneRun = { status: "done", i: 2, total: 2, songs: [{ status: "filed", takes: [] }, { status: "filed", takes: [] }] };
ok(C.crewLights({ album, critic: crit, run: doneRun }).librarian === "done", "librarian done when everything is filed");
ok(C.crewLights({ album, critic: crit, run: { ...doneRun, songs: [{ status: "filed" }, { status: "failed" }] } }).librarian === "warn", "librarian warns when a song failed");
ok(/1 of 2 songs filed|2 of 2 songs filed/.test(C.crewNotes({ album, run: doneRun }).librarian), "librarian note counts filed songs");
eq(C.CREW.map((a) => a.id), ["producer", "songwriter", "critic", "operator", "librarian"], "five agents in hand-off order");

// ---------- public state for the UI ----------
const ps = L.publicState({ job: v.job, status: "running", i: 0, songs: v.job.songs.map((s) => ({ ...s, status: "queued", takes: [] })), startedAt: 1, updatedAt: 2 });
eq(ps.album.path, `${L.ROOT}/Night Bus (2)`, "public state shows the album path");
eq(L.publicState(null).status, "idle", "idle when nothing ran");

// ---------- the extension's manifest stays small ----------
const mf = JSON.parse(readFileSync(new URL("../conductor/manifest.json", import.meta.url)));
eq(mf.manifest_version, 3, "Manifest V3");
eq(mf.permissions.sort(), ["alarms", "downloads", "storage"], "only downloads, storage and alarms up front");
eq(mf.optional_permissions, ["debugger"], "debugger only if Real clicks is switched on");
ok(mf.host_permissions.every((h) => /flowmusic\.app/.test(h)), "it can only reach flowmusic.app");
ok(mf.content_scripts[1].matches.every((m) => m.startsWith("https://namastegeitz.github.io/Eddie-G/flowsmith/")), "the bridge only runs on FLOWSMITH");
ok(!/Flow/.test(mf.name), "the extension's name doesn't use “Flow” (trademark)");
eq(mf.version, L.VERSION, "manifest and lib versions match");

// ---------- one track at a time: own numbers, ask before each, the album manifest ----------
{
  const j = { kind: L.JOB_KIND, album: { title: "Wild Songs, No Words", folder: "Wild Songs, No Words", no: 5 }, confirmEach: true, project: "Five Christmas albums",
    songs: [{ no: 4, title: "Wren at First Light", prompt: "p4" }, { no: 9, title: "Wild Bow", prompt: "p9" }] };
  const v = L.validateJob(j);
  ok(v.ok, "a job with its own track numbers is valid");
  eq(v.job.songs.map((s) => s.folder), ["04 - Wren at First Light", "09 - Wild Bow"], "folders use the track's own number");
  eq([v.job.confirmEach, v.job.album.no, v.job.project], [true, 5, "Five Christmas albums"], "ask-each, album number and project are kept");
  eq(L.validateJob({ ...j, confirmEach: "yes" }).job.confirmEach, false, "only a real true turns ask-each on");
  ok(!L.validateJob({ ...j, songs: [{ no: 2, title: "A", prompt: "a" }, { no: 2, title: "B", prompt: "b" }] }).ok, "a track number twice is refused");
  eq(L.validateJob({ ...j, songs: [{ title: "A", prompt: "a" }, { title: "B", prompt: "b" }] }).job.songs.map((s) => s.no), [1, 2], "without numbers, songs count from 1");
  eq(L.validateJob({ ...j, songs: [{ no: 0, title: "A", prompt: "a" }] }).job.songs[0].no, 1, "a bad number falls back to the place in the run");
  const job = v.job;
  const filed = { no: 4, title: "Wren at First Light", folder: "04 - Wren at First Light", status: "filed", takes: [
    { k: 1, title: "Wren", url: "https://www.flowmusic.app/song/aaaaaaaa-1", ok: true, file: "Flow Music Albums/Wild Songs, No Words/04 - Wren at First Light/take 1 - Wren.mp3", bytes: 1234 },
    { k: 2, title: "Wren II", url: "https://www.flowmusic.app/song/aaaaaaaa-2", ok: false, error: "the download stopped" }] };
  let led = L.ledgerUpdate(null, job, filed, "2026-12-18T10:00:00.000Z");
  eq([led.format, led.album.no, led.verified, led.where], [L.MANIFEST_FORMAT, 5, false, "Downloads/Flow Music Albums/Wild Songs, No Words"], "a new ledger for the album");
  eq(led.tracks[0].takes.map((k) => [k.file, k.saved, k.review, k.plays]), [["take 1 - Wren.mp3", true, "pending", null], ["", false, "pending", null]], "takes: file name only, saved or not, review pending, nothing claimed as played");
  eq(led.tracks[0].flowLinks.length, 2, "both Flow links are kept");
  led = L.ledgerUpdate(led, job, { no: 9, title: "Wild Bow", folder: "09 - Wild Bow", status: "skipped", takes: [] });
  led = L.ledgerUpdate(led, job, { no: 4, title: "Wren at First Light", folder: "04 - Wren at First Light", status: "skipped", takes: [] });
  eq(led.tracks.map((t) => `${t.no}:${t.status}`), ["4:filed", "9:skipped"], "a skip never hides a song that was made");
  const again = L.ledgerUpdate(led, job, { ...filed, takes: [{ k: 1, title: "Wren 3", url: "https://www.flowmusic.app/song/bbbbbbbb-1", ok: true, file: "x/take 1 - Wren 3.mp3" }] });
  eq(again.tracks[0].earlier.map((k) => k.file), ["take 1 - Wren.mp3"], "making a song again keeps the earlier takes on record");
  ok(L.ledgerUpdate(led, { ...job, album: { ...job.album, folder: "Other" } }, filed).tracks.length === 1, "another album folder starts its own ledger");
  const txt = L.manifestText(again);
  ok(/Album 5/.test(txt) && /04\. Wren at First Light: filed/.test(txt) && /review: pending/.test(txt) && /checked by ear/.test(txt), "manifest.txt reads plainly and claims nothing heard");
  ok(L.SONG_STATUS.waiting && L.SONG_STATUS.skipped, "the waiting and skipped states have words");
  const run = { job, status: "running", need: { kind: "approve-song", no: 4, title: "Wren", prompt: "p4" }, songs: [{ no: 4, title: "Wren", folder: "04 - Wren", status: "waiting", takes: [] }], i: 0, receipts: [] };
  const pub = L.publicState(run);
  eq([pub.confirmEach, pub.need.kind, pub.need.prompt], [true, "approve-song", "p4"], "the run view carries the waiting prompt");
}
{
  const C = await import("../assets/js/conductor.js");
  const b = C.buildJob({ title: "Seed of Potentiality: A Christmas Eve Journey", folder: "Seed of Potentiality A Christmas Eve Journey", no: 1, tracks: [{ n: 3, no: 3, title: "Snow", prompt: "x" }] }, { usedFolders: ["Seed of Potentiality A Christmas Eve Journey"], confirmEach: true, project: "P" });
  eq([b.album.folder, b.album.no, b.confirmEach, b.project, b.songs[0].no], ["Seed of Potentiality A Christmas Eve Journey", 1, true, "P", 3], "FLOWSMITH's job keeps a fixed album folder (no “(2)”) and the track number");
  const plain = C.buildJob({ title: "Night", tracks: [{ n: 1, title: "A", prompt: "x" }] }, { usedFolders: ["Night"] });
  eq([plain.album.folder, "confirmEach" in plain, plain.songs[0].no], ["Night (2)", false, undefined], "ordinary jobs are unchanged");
}

console.log(`Conductor: ${pass} passed, ${fail} failed`);
process.exit(fail ? 1 : 0);
