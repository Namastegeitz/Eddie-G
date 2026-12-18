// Unit tests for the Genre Atlas, the Lyria 4 remix moves (assets/js/atlas.js) and Sparks (assets/js/sparks.js):
// every subgenre folder builds a prompt the critic passes, remix text is filled and checked (10+ second windows,
// languages, no negatives), songs are filed by pad and by prompt, the zip tree, the album remix, and the daily
// sparks (same three on every device, no repeat within a week, "Not for me", seen history). Run: node tests/atlas.test.mjs
import { readFileSync } from "node:fs";
import { execFileSync } from "node:child_process";
import * as E from "../assets/js/engine.js";
import * as A from "../assets/js/atlas.js";
import * as K from "../assets/js/sparks.js";

let pass = 0, fail = 0;
const ok = (c, name) => { if (c) pass++; else { fail++; console.log("  FAIL", name); } };
const eq = (a, b, name) => ok(JSON.stringify(a) === JSON.stringify(b), `${name}: got ${JSON.stringify(a)}, want ${JSON.stringify(b)}`);
const j = (f) => JSON.parse(readFileSync(new URL(`../data/${f}`, import.meta.url)));
const NEG = /\b(no|not|without|avoid|don't|dont|never|exclude|minus)\b/i;

const idx = A.indexAtlas(j("genres.json"));
const cat = E.makeCatalog([j("chips-sound.json"), j("chips-instruments.json"), j("chips-voice-mix.json")]);
const byLabel = (label) => [...idx.subs.values()].find((s) => s.label === label);

// ---------- the atlas ----------
eq([idx.genres.length, idx.count, idx.byPad.size, idx.moves.size], [33, 288, 115, 9], "33 genres, 288 subgenres, 115 pads, 9 moves");
ok([...idx.subs.values()].every((s) => s.genre && s.genreLabel && idx.genres.find((g) => g.id === s.genre)?.subs.includes(s)), "every subgenre knows its genre");
ok([...idx.byPad.keys()].every((id) => cat.byId.get(id)?.cat === "genre"), "every linked pad is a genre pad in the catalog");

const below = [];
let minScore = 100, words = [];
for (const s of idx.subs.values()) {
  const p = A.subPrompt(s), c = E.critique(p, "", null, null), bpm = A.midBpm(s);
  minScore = Math.min(minScore, c.score); words.push(p.split(/\s+/).length);
  if (c.score < 100) below.push(s.id);
  ok(!/[{}]/.test(p) && !NEG.test(p), `${s.id}: no placeholders or negative words`);
  ok(p.includes(`${bpm} BPM`) && bpm >= A.BPM_MIN && bpm <= A.BPM_MAX && (bpm >= s.bpm[0] || bpm === A.BPM_MIN) && (bpm <= s.bpm[1] || bpm === A.BPM_MAX), `${s.id}: one tempo inside its range and 50-200 (${bpm})`);
  ok(E.namesGenre(p.split(",")[0]), `${s.id}: the prompt opens on a genre name`);
  for (const t of [A.flipText(s, idx), A.flipInto(s, idx), A.coverInto(s, idx)]) ok(t && !/[{}]/.test(t) && !NEG.test(t), `${s.id}: remix lines are filled and positive`);
}
ok(minScore >= 80, `every subgenre prompt passes the critic (lowest ${minScore})`);
eq(below, ["barbershop"], "only the a cappella barbershop prompt misses a check (it has no instruments, on purpose)");
ok(Math.min(...words) >= 25 && Math.max(...words) <= 120, `prompt length ${Math.min(...words)}-${Math.max(...words)} words`);
eq([A.midBpm({ bpm: [30, 40] }), A.midBpm({ bpm: [190, 240] }), A.midBpm({ bpm: [84, 96] })], [50, 200, 90], "tempo clamps to Lyria 4's 50-200 BPM");

const boom = idx.subs.get("boom-bap");
ok(A.subPrompt(boom).startsWith("Boom bap, ") && A.subPrompt(boom).endsWith("a full song of about 3 minutes."), "boom bap: genre first, length last");
ok(A.subNotes(boom, "Boom bap").includes("Tempo: 84-96 BPM (the prompt uses 90)") && A.subNotes(boom, "Boom bap").includes("FLOWSMITH pad: Boom bap"), "notes.txt carries the range and the pad");

// ---------- remix moves ----------
const mv = (id) => idx.moves.get(id);
eq(A.remixText(null).problems, ["Pick a remix move."], "no move, one problem");
let r = A.remixText(mv("genre-flip"), { target: "bossa-nova" }, idx);
ok(r.text.startsWith("Turn the whole song into bossa nova: keep the melody, the lead vocal and the lyrics exactly as they are.") && /\d+ BPM\.$/.test(r.text) && !r.problems.length, "genre flip names the target, its sounds and one tempo");
r = A.remixText(mv("genre-flip"), {}, idx);
ok(r.problems.includes("Fill in: target") && r.text.includes("{target}"), "a missing target is named and left visible");
r = A.remixText(mv("section"), { start: "1:15", end: "1:45", section: "the bridge", change: "strip back the drums and add a solo cello" }, idx);
eq(r.text, "From 1:15 to 1:45 (the bridge), strip back the drums and add a solo cello. Keep the rest of the song exactly as it is.", "Google's own section edit example");
eq(r.problems, [], "a 30-second window is fine");
const sec = (start, end) => A.remixText(mv("section"), { start, end, section: "the bridge", change: "add a solo cello" }, idx).problems.join(" | ");
ok(sec("1:15", "1:20").includes("That window is 5 seconds"), "under 10 seconds is flagged");
ok(sec("1:45", "1:15").includes("The end comes before the start."), "end before start is flagged");
ok(sec("abc", "1:15").includes("Start time looks off"), "a bad time is flagged");
ok(sec("4:50", "5:30").includes("about 5:00"), "past Lyria 4's five minutes is flagged");
ok(sec("0:00", "0:10") === "", "exactly 10 seconds passes");
ok(A.remixText(mv("translate"), { language: "Klingon" }, idx).problems.some((p) => p.startsWith("Google lists English")), "an unlisted language is flagged");
ok(!A.remixText(mv("translate"), { language: "Japanese" }, idx).problems.length, "a listed language passes");
ok(A.remixText(mv("stem-swap"), { from: "drums", to: "a kit without cymbals" }, idx).problems.some((p) => p.startsWith("Lyria has no negative prompts")), "negative words in a field are flagged");
r = A.remixText(mv("build"), { stem: "hummed melody", target: "indie-folk" }, idx);
ok(r.text.startsWith("Use the uploaded hummed melody as the foundation, exactly as recorded, and build a full indie folk") && !r.problems.length, "build from a stem");
for (const m of idx.moves.values()) {
  const f = { target: "lofi-hiphop", from: "drums", to: "soft brushes", ensemble: "a string quartet", start: "0:30", end: "1:00", section: "the chorus", change: "add a choir", theme: "home", language: "Spanish", stem: "lead vocal" };
  const t = A.remixText(m, f, idx);
  ok(!t.problems.length && !/[{}]/.test(t.text) && !NEG.test(t.text), `${m.id}: fills completely and stays positive`);
}
eq([A.parseTime("1:15"), A.parseTime("75"), A.parseTime("10:00"), A.parseTime("1:5"), A.parseTime("x"), A.parseTime("")], [75, 75, 600, null, null, null], "m:ss and seconds");
ok(A.flipText(boom, idx).startsWith(`Genre flip into ${idx.subs.get(boom.flip.to).label.toLowerCase()}: keep the melody`), "a folder's own flip names where it goes");
ok(A.coverInto(boom, idx).startsWith("Keep the lead vocal take exactly as recorded and replace the whole backing with boom bap"), "cover keeps the vocal take");
const sheet = A.remixSheet(boom, idx);
ok(sheet.includes(A.flipInto(boom, idx)) && sheet.includes(A.coverInto(boom, idx)) && sheet.includes("10+ seconds"), "remix.txt has the flip, the cover and the 10-second rule");

// ---------- search and filing ----------
const cello = A.searchAtlas(idx, "cello");
ok(cello.length >= 3 && cello.every((s) => [s.label, s.genreLabel, s.feel, s.sounds, s.groove, s.vocals].join(" ").toLowerCase().includes("cello")), `search finds cello folders (${cello.length})`);
eq(A.searchAtlas(idx, "  "), [], "an empty search finds nothing");
const padLabel = cat.byId.get(boom.pad).label;
const drift = byLabel("Drift phonk"), phonk = byLabel("Phonk");
const songs = [
  { id: "s1", title: "Corner Store", tags: [padLabel], preview: "Something else entirely." },
  { id: "s2", title: "Rio Night", tags: [], preview: "Bossa nova, warm and intimate. Nylon guitar and soft brushes." },
  { id: "s3", title: "Neon Drift", tags: [], preview: "Drift phonk, aggressive and dark. Cowbell melodies." },
  { id: "s4", title: "Haze", tags: [], preview: "Phonk, hazy and slow. Memphis vocal chops." },
  { id: "s5", title: "Unfiled", tags: ["Happy"], preview: "A gentle song about my dog." },
  { id: "s6", title: "Electro Pop Test", tags: [], preview: "Electropop, glossy and bright." },
];
const filed = A.fileSongs(songs, idx, cat);
eq((filed.get("boom-bap") || []).map((s) => s.id), ["s1"], "a song goes where its genre pad points");
eq((filed.get("bossa-nova") || []).map((s) => s.id), ["s2"], "else where its first sentence names a subgenre");
ok(drift && phonk && (filed.get(drift.id) || []).some((s) => s.id === "s3") && !(filed.get(phonk.id) || []).some((s) => s.id === "s3"), "the longest name wins (drift phonk, not phonk)");
ok((filed.get(phonk.id) || []).some((s) => s.id === "s4"), "plain phonk files under phonk");
ok(![...filed.values()].flat().some((s) => s.id === "s5"), "a song naming no genre stays unfiled");
ok(!(filed.get(byLabel("Electro")?.id) || []).some((s) => s.id === "s6"), "whole words only (electropop is not electro)");
const hiphop = idx.genres.find((g) => g.id === "hip-hop");
ok(A.genreSongs(hiphop, filed).some((s) => s.id === "s1"), "a genre counts its subgenres' songs");

// ---------- the folder tree ----------
const files = A.atlasFiles(idx, { filed, songText: new Map([["s1", "Boom bap prompt text"], ["s2", "Bossa prompt"]]), padLabel: (id) => cat.byId.get(id)?.label || "" });
const names = files.map((f) => f.name);
eq(names.length, 1 + 33 + 288 * 3 + 2, "README + 33 about files + 3 files per subgenre + 2 of your songs");
eq(names[0], "FLOWSMITH Genres/README.txt", "README first");
ok(new Set(names).size === names.length, "no two files share a path");
ok(names.every((n) => n.startsWith("FLOWSMITH Genres/") && !/[\\:*?"<>|]/.test(n)), "every path is safe on Windows, macOS and phones");
ok(names.includes("FLOWSMITH Genres/01 - Hip-hop & rap/about.txt"), "genres are numbered folders");
ok(names.some((n) => /^FLOWSMITH Genres\/01 - Hip-hop & rap\/\d\d - Boom bap\/My songs\/Corner Store\.txt$/.test(n)), "your song sits in its subgenre's My songs folder");
ok(names.filter((n) => n.endsWith("/prompt.txt")).length === 288 && files.every((f) => f.text.endsWith("\n") && f.text.trim()), "288 prompt.txt files, none empty");
const twin = A.atlasFiles(idx, { filed: new Map([["boom-bap", [{ id: "a", title: "Same" }, { id: "b", title: "Same" }]]]), songText: new Map([["a", "x"], ["b", "y"]]) }).map((f) => f.name).filter((n) => n.includes("/My songs/"));
eq(twin.map((n) => n.split("/").pop()), ["Same.txt", "Same (2).txt"], "two songs with one title both get a file");

// ---------- album remix ----------
const album = A.albumRemix([{ title: "One" }, { title: "Two" }, { title: "Three" }], idx.subs.get("city-pop"), idx);
eq(album.map((x) => x.n), [1, 2, 3], "one line per song, in track order");
ok(album.every((x) => x.text === A.flipInto(idx.subs.get("city-pop"), idx)), "every song gets the same flip");
const albumText = A.albumRemixText("Night Bus", album, idx.subs.get("city-pop"));
ok(albumText.startsWith("Remix “Night Bus” into City pop with Lyria 4") && albumText.includes("\n03 Three\n"), "album remix text");

// ---------- engine fixes that came with the atlas ----------
const artistsOk = (p) => E.critique(p, "", null, null).checks.find((c) => c.id === "artists")?.ok;
ok(artistsOk("Future bass, euphoric and bright. Supersaw chords, vocal chops and a punchy kick, 150 BPM. Airy female vocal. Wide, glossy mix."), "future bass is a genre, not an artist");
ok(!artistsOk("Dark trap like Future, booming 808s and hi-hats, 140 BPM. Rap vocals."), "the rapper is still caught");
ok(E.namesGenre("Rage rap") && E.namesGenre("Bossa nova") && !E.namesGenre("Something else"), "namesGenre");

// ---------- Sparks ----------
const SD = j("sparks.json");
eq([SD.sparks.length, SD.lanes.map((l) => l.id).join(",")], [60, "add,remix,lyria4"], "60 sparks in three lanes");
const day0 = "2026-12-18";
const picks = K.sparksForDay(SD.sparks, day0);
eq(picks.map((p) => p.lane), K.LANES, "one spark per lane, in lane order");
eq(K.sparksForDay(SD.sparks, day0, JSON.parse(JSON.stringify(K.blankSparks()))).map((p) => p.id), picks.map((p) => p.id), "the same day gives the same three on every device");
eq(K.dayNumber("2026-12-18") - K.dayNumber("2026-12-01"), 17, "day numbers");
eq(K.dayFromNumber(K.dayNumber(day0)), day0, "day round trip");
let threw = false; try { K.dayNumber("12/18/2026"); } catch { threw = true; }
ok(threw, "a bad day throws");
const seq = [], seen = new Set();
const n0 = K.dayNumber("2026-12-01");
for (let n = n0; n < n0 + 400; n++) seq.push(K.sparksForDay(SD.sparks, K.dayFromNumber(n)).map((p) => p.id));
let repeats = 0;
for (let i = 0; i < seq.length; i++) for (let l = 0; l < 3; l++) { seen.add(seq[i][l]); for (let k = 1; k <= K.WINDOW && i - k >= 0; k++) if (seq[i - k][l] === seq[i][l]) repeats++; }
eq(repeats, 0, "no spark comes back within a week, over 400 days");
eq(seen.size, 60, "every spark shows up within 400 days");
const add0 = picks[0];
let st = K.sayNope(K.blankSparks(), add0, day0);
ok(st.nope[add0.id] === day0 && K.weightOf(add0, st) === 0, "Not for me hides it");
ok(K.sparksForDay(SD.sparks, day0, st)[0].id !== add0.id, "and today's slot gets another spark");
ok((add0.tags || []).every((t) => st.less[t] === 1), "its tags come up less");
const tagged = SD.sparks.find((s) => s.id !== add0.id && (s.tags || []).some((t) => (add0.tags || []).includes(t)));
ok(!tagged || K.weightOf(tagged, st) < 1, "a spark sharing a tag weighs less");
ok(K.weightOf({ id: "x", tags: ["t"] }, { less: { t: 9 } }) === 0.6 ** 3, "at most three steps down per tag");
st = K.undoNope(st, add0);
ok(!st.nope[add0.id] && !Object.keys(st.less).length && K.sparksForDay(SD.sparks, day0, st)[0].id === add0.id, "Undo brings it back exactly");
st = K.markSeen(K.blankSparks(), day0, picks.map((p) => p.id));
eq(K.unseen(st, day0, picks).length, 0, "seen sparks don't count as new");
eq(K.unseen(st, "2026-12-19", K.sparksForDay(SD.sparks, "2026-12-19", st)).length, 3, "tomorrow's three are new");
st = K.markSeen({ ...st, seen: { ...st.seen, "2026-11-01": ["a"], "2026-12-01": ["b"] } }, day0, []);
ok(!st.seen["2026-11-01"] && st.seen["2026-12-01"], "seen history keeps three weeks");
st = K.saveSpark(K.saveSpark(K.blankSparks(), add0.id), add0.id);
eq(st.saved, [add0.id], "saving twice keeps one");
eq(K.useSpark(K.blankSparks(), add0.id, day0).used, { [add0.id]: day0 }, "use is remembered with its day");
const text = K.sparksText(picks, SD.lanes, day0);
ok(text.startsWith(`⚡ Today's sparks (${day0})\n1. Add this: `) && text.split("\n   Paste: ").length === 4, "plain text for the daily report");
for (const p of SD.sparks) ok(!NEG.test(p.prompt), `${p.id}: the paste-ready line is positive`);
const cli = execFileSync(process.execPath, [new URL("../scripts/sparks.mjs", import.meta.url).pathname, day0]).toString();
eq(cli.trim(), text, "npm run sparks prints the same three");
const cliJson = JSON.parse(execFileSync(process.execPath, [new URL("../scripts/sparks.mjs", import.meta.url).pathname, day0, "--json"]).toString());
eq(cliJson.sparks.map((p) => p.id), picks.map((p) => p.id), "--json too");
for (const p of SD.sparks.filter((s) => s.move)) {
  ok(idx.moves.has(p.move) && (!p.to || idx.subs.has(p.to)), `${p.id}: its move and folder exist`);
  if (p.to && ["genre-flip", "cover"].includes(p.move)) eq(p.prompt, A.remixText(idx.moves.get(p.move), { target: p.to }, idx).text, `${p.id}: its paste line is exactly what the remix builder writes`);
}

console.log(`atlas: ${pass} passed, ${fail} failed`);
process.exit(fail ? 1 : 0);
