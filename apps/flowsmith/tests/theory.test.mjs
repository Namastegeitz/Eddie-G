// Unit checks for assets/js/theory.js (Maestro + solfeggio) and how engine.js uses it. Run: node tests/theory.test.mjs
import { readFileSync } from "node:fs";
import * as T from "../assets/js/theory.js";
import * as E from "../assets/js/engine.js";
import { buildRequest, runAgent } from "../assets/js/ai.js";

let pass = 0, fail = 0;
const ok = (cond, name) => { if (cond) pass++; else { fail++; console.log("  FAIL", name); } };
const eq = (a, b, name) => ok(JSON.stringify(a) === JSON.stringify(b), `${name}: got ${JSON.stringify(a)} want ${JSON.stringify(b)}`);
const near = (a, b, tol, name) => ok(Math.abs(a - b) <= tol, `${name}: got ${a} want ${b} ±${tol}`);

const data = (f) => JSON.parse(readFileSync(new URL(`../data/${f}`, import.meta.url)));
const C = E.makeCatalog(["chips-sound.json", "chips-instruments.json", "chips-voice-mix.json"].map(data));
const B = data("transitions.json");
const NEG = /\b(no|not|without|avoid|don't|dont|never|exclude|minus|less of)\b/i;

// ---------- pitch and spelling ----------
eq([T.pcOf("C"), T.pcOf("F#"), T.pcOf("Bb"), T.pcOf("E#"), T.pcOf("Cb"), T.pcOf("x")], [0, 6, 10, 5, 11, null], "pitch classes");
eq([T.spell("Eb", 2, 3), T.spell("E", 2, 4), T.spell("F", 3, 5), T.spell("C#", 2, 4)], ["Gb", "G#", "Bb", "E#"], "letter-true spelling");
eq(T.keyOf("f# minor"), { root: "F#", minor: true, pc: 6, name: "F# minor" }, "keyOf");
eq([T.keyName(8, true), T.keyName(1, false), T.keyName(3, true)], ["G# minor", "Db major", "Eb minor"], "readable key names");
eq(T.scaleNotes("D", "dorian"), ["D", "E", "F", "G", "A", "B", "C"], "D Dorian");
eq(T.scaleNotes("Eb", "minor"), ["Eb", "F", "Gb", "Ab", "Bb", "Cb", "Db"], "Eb natural minor spelled with flats");

// ---------- chords ----------
eq(T.chord("C", "maj7").notes, ["C", "E", "G", "B"], "Cmaj7");
eq(T.chord("Bb", "m7b5").notes, ["Bb", "Db", "Fb", "Ab"], "Bbm7b5 keeps its letters");
eq(T.chord("F", "m9").notes, ["F", "Ab", "C", "Eb", "G"], "Fm9");
for (const sym of ["C", "Am", "F#m7b5", "Bbmaj9", "Eb6/9", "Dm(add9)", "G13", "E7#9", "Absus4", "C#dim7", "G/B", "Db9sus4"]) eq(T.parseChord(sym)?.name, sym, `parse ${sym}`);
ok(T.parseChord("H7") === null && T.parseChord("Cxyz") === null, "bad symbols are rejected");
const cM = T.keyOf("C major"), aM = T.keyOf("A minor"), cm = T.keyOf("C minor");
eq(["I", "ii", "V:7", "bVII", "vi", "IV:maj7"].map((t) => T.chordAt(cM, t, "triad").name), ["C", "Dm", "G7", "Bb", "Am", "Fmaj7"], "numerals in C major");
eq(["i", "bVI", "bIII", "bVII", "V"].map((t) => T.chordAt(cm, t, "triad").name), ["Cm", "Ab", "Eb", "Bb", "G"], "numerals in C minor");
eq(T.chordAt(aM, "ii:dim", "seventh").name, "Bm7b5", "half-diminished ii in minor");
eq(T.chordAt(cM, "V/3", "triad").name, "G/B", "first inversion keeps its bass");
eq(T.chordAt(T.keyOf("Eb minor"), "bVI", "triad").name, "B", "Cb is written as B");
eq(["ii", "V", "I"].map((t) => T.chordAt(cM, t, "lush").name), ["Dm9", "G13", "Cmaj9"], "lush ii-V-I");
eq(T.chordAt(cm, "V", "lush").name, "G7b9", "minor-key dominant gets a b9");
eq(T.chordAt(cM, "I", "power").name, "C5", "power chords");

// ---------- solfeggio maths ----------
eq(T.SOLFEGGIO_HZ, [174, 285, 396, 417, 528, 639, 741, 852, 963], "the nine frequencies");
for (const s of T.SOLFEGGIO) {
  const t = T.tuneFor(s.hz);
  ok(Math.abs(t.cents) <= 50, `${s.hz} Hz is within half a semitone of ${t.name}`);
  near(T.hzOf(t.midi, t.aRef), s.hz, 1e-9, `${s.hz} Hz rings exactly on ${t.name}${t.octave}`);
  ok(t.aRef > 425 && t.aRef < 455, `${s.hz} Hz needs a sane concert pitch (${t.aRef.toFixed(2)})`);
}
const t528 = T.tuneFor(528);
eq([t528.name, t528.octave], ["C", 5], "528 Hz is C5");
near(t528.aRef, 443.99, 0.01, "528 Hz needs A4 = 444");
near(T.tuneFor(174).aRef, 438.45, 0.01, "174 Hz is F3 at A4 = 438.45");
const m1 = T.matchSolfeggio("C major"), m2 = T.matchSolfeggio("A minor"), m3 = T.matchSolfeggio("E major"), m4 = T.matchSolfeggio("F minor");
eq([m1.sol.hz, m1.degree, m1.name], [528, "home note", "C"], "C major takes 528 Hz on the home note");
eq([m2.sol.hz, m2.degree, m2.name], [528, "third", "C"], "A minor takes 528 Hz on its third");
eq([m3.sol.hz, m3.degree, m3.name], [417, "third", "G#"], "E major takes 417 Hz on G#");
eq([m4.sol.hz, m4.degree], [174, "home note"], "F minor takes 174 Hz");
for (const k of E.ALL_KEYS) { const m = T.matchSolfeggio(k); ok(m && Math.abs(m.cents) <= 60, `every key finds a frequency (${k})`); }
eq(T.solfeggioLadder(6), [396, 417, 528, 639, 741, 852], "6-song ladder centred on 528");
eq(T.solfeggioLadder(1), [528], "1-song ladder is 528");
ok(T.solfeggioLadder(14).length === 14 && T.solfeggioLadder(14).every((h) => T.SOLFEGGIO_HZ.includes(h)), "long ladders bounce back down");
eq([T.hzForMood(["mo-peaceful", "us-sleep"]), T.hzForMood(["mo-romantic"]), T.hzForMood([])], [174, 528, 528], "use case first, then mood, else 528");

// ---------- families ----------
const genres = C.chips.filter((c) => c.cat === "genre");
ok(genres.every((g) => T.familyOf([g.id]) !== "pop" || /pop|ballad|synth-pop|electropop|hyperpop|indie-pop|dance-pop/.test(g.id)), "every genre button has a harmonic family");
eq([T.familyOf(["g-trap"]), T.familyOf([], "acoustic folk ballad"), T.familyOf([]), T.familyOf(["mo-meditative"])], ["trap", "folk", "pop", "ambient"], "family lookup");
for (const [f, F] of Object.entries(T.FAMILIES)) {
  for (const mode of ["major", "minor"]) {
    ok(F[mode].length >= 3, `${f} has 3+ ${mode} progressions`);
    for (const [tokens, name] of F[mode]) {
      const key = mode === "minor" ? aM : cM;
      ok(tokens.split(/\s+/).every((t) => T.chordAt(key, t, F.level)), `${f}: ${name} parses`);
      ok(src().includes(`"${name}": "`), `${name} has a why`);
    }
  }
  ok(F.colors.every((c) => T.COLORS[c]), `${f}: colour moves exist`);
  for (const k of ["groove", "bass", "voicing", "mix"]) ok(!NEG.test(F[k]), `${f}.${k} has no negative words`);
}
function src() { return src.s || (src.s = readFileSync(new URL("../assets/js/theory.js", import.meta.url), "utf8")); }
for (const [id, c] of Object.entries(T.COLORS)) ok(!NEG.test(c.prompt) && c.why, `colour ${id} is positive and explained`);

// ---------- orchestration ----------
eq([T.inSentence("Lush strings"), T.inSentence("Rhodes"), T.inSentence("TR-808"), T.inSentence("808 sub bass"), T.inSentence("French horns")], ["lush strings", "Rhodes", "TR-808", "808 sub bass", "French horns"], "labels read well mid-sentence");
eq([T.isPlural("Lush strings"), T.isPlural("Rhodes"), T.isPlural("808 sub bass"), T.isPlural("Congas"), T.isPlural("CS-80 brass")], [true, false, false, true, false], "plural labels");
const orch = T.orchestrate(["ba-808-sub", "or-strings-lush", "kb-rhodes", "dr-tr808", "or-muted-trumpet"], C, { vocals: "instrumental", family: "lofi" });
eq(orch.map((p) => p.role), ["low", "chords", "chords", "lead", "rhythm"], "roles: low end, chords, lead, rhythm");
ok(orch.find((p) => p.id === "or-strings-lush").does.startsWith("carry"), "plural parts get a plural verb");
const sung = T.orchestrate(["kb-rhodes", "or-muted-trumpet"], C, { vocals: "vocals", family: "soul" });
ok(sung.find((p) => p.id === "or-muted-trumpet").role === "counter", "with a singer, the lead instrument answers instead");

// ---------- blueprint ----------
const st = (o) => ({ ...E.blankState(), ...o });
const bp1 = T.blueprint(st({ chips: ["g-lofi-hiphop", "kb-rhodes", "mo-melancholic"] }), C);
eq([bp1.family, bp1.minor, bp1.sol.hz, bp1.sol.degree, bp1.key], ["lofi", true, 396, "home note", "G minor"], "auto solfeggio picks the key from the mood's frequency");
ok(bp1.keySet && bp1.tuning.drone, "the key is set by the frequency and the tone is on");
const bp2 = T.blueprint(st({ chips: ["g-synthwave"], key: "A minor" }), C);
eq([bp2.sol.hz, bp2.sol.note, bp2.sol.degree, bp2.key], [528, "C", "third", "A minor"], "a chosen key keeps the key; the frequency fits it");
ok(T.blueprint(st({ chips: ["g-house"], solfeggio: "off" }), C).sol === null, "solfeggio off");
const bp432 = T.blueprint(st({ chips: ["g-house", "tu-a432"] }), C);
ok(bp432.sol === null && bp432.tuning.aRef === 432, "a concert-pitch button turns auto solfeggio off");
const bp741 = T.blueprint(st({ chips: ["g-house"], solfeggio: "741" }), C);
eq([bp741.sol.hz, bp741.key.split(" ")[0]], [741, "F#"], "a chosen frequency sets the home note");
const bpKeyChip = T.blueprint(st({ chips: ["g-pop" in {} ? "" : "g-dance-pop", "ke-d-minor"] }), C);
eq(bpKeyChip.key, "D minor", "a key button counts as the key");
ok(T.blueprint(st({ chips: ["g-trap"], progPick: 1 }), C).progression.name !== T.blueprint(st({ chips: ["g-trap"], progPick: 0 }), C).progression.name, "Try another progression changes the chords");
const bpFusion = T.blueprint(st({ chips: ["g-trap", "g-bossa-nova"] }), C, { genreRoles: { lead: "g-trap", harmony: "g-bossa-nova" } });
eq([bpFusion.family, bpFusion.progression.family], ["trap", "bossa"], "in a fusion, the chords genre sets the harmony");
const line = T.harmonySentence(bp1);
ok(/^The chords (move|vamp between) /.test(line) && T.chordsInPrompt(line + ".").length >= 2, "harmony sentence reads back as chords");
const ts = T.tuningSentence(bp1);
eq(T.solfeggioFromPrompt(`Lo-fi. ${ts}. Instrumental.`), { hz: 396, aRef: +T.fmtHz(bp1.sol.aRef), note: "G", degree: "home note", tone: true }, "tuning sentence reads back");
ok(!/Hz.*heal|cure|DNA|therap/i.test(ts) && /exactly 396 Hz/.test(ts), "the tuning sentence states a fact, no health claim");

// voicing: smooth voice leading within range
const v = T.voiceProgression(bp1.progression.chords);
ok(v.every((c) => c.notes.every((n) => n >= 52 && n <= 76) && c.bass >= 36 && c.bass < 48), "voicings stay in range");
ok(v.slice(1).every((c, i) => c.notes.reduce((s, n) => s + Math.min(...v[i].notes.map((p) => Math.abs(p - n))), 0) <= 3 * c.notes.length), "voice leading moves by small steps");

// every family x major/minor x a few moods: positive, sane sentences
for (const g of genres) for (const mood of ["mo-joyful", "mo-melancholic"]) {
  const s = st({ chips: [g.id, "kb-rhodes", "ba-fingerstyle", mood], bpm: 100 });
  const bp = T.blueprint(s, C);
  const L = T.maestroLines(bp, s, C);
  const text = Object.values(L).join(" ");
  if (NEG.test(text)) ok(false, `${g.id}/${mood}: negative word in "${text.match(NEG)[0]}"`);
  if (/\bundefined\b|\bnull\b|NaN/.test(text)) ok(false, `${g.id}/${mood}: broken text`);
}
ok(true, "every genre writes positive Maestro lines");

// ---------- engine wiring ----------
const P = (o) => E.buildPrompt(st(o), C, B);
const p1 = P({ chips: ["g-lofi-hiphop", "kb-rhodes", "ba-upright", "dr-mpc", "mo-melancholic"], bpm: 80 });
ok(/The chords (move|vamp)/.test(p1.prompt) && /Solfeggio tuning: A4 = [\d.]+ Hz/.test(p1.prompt), "Maestro prompt has chords and solfeggio");
ok(/owns the low end/.test(p1.prompt) && /carries the chords/.test(p1.prompt), "Maestro prompt says who plays what");
ok(p1.prompt.split(/\s+/).length <= E.PROMPT_WORDS.single, "Maestro prompt stays inside the word budget");
ok(E.critique(p1.prompt, "", st({ chips: ["g-lofi-hiphop"], bpm: 80 }), C).score >= 90, "Maestro prompt scores 90+");
eq((p1.prompt.match(/\bin [A-G](?:#|b)? (?:major|minor)\b/g) || []).length, 1, "one key is named");
const order = ["Lo-fi", "Featuring", "owns the low end", "80 BPM", "The chords", "Solfeggio tuning"].map((w) => p1.prompt.indexOf(w));
ok(order.every((x, i) => x >= 0 && (i === 0 || x > order[i - 1])), "Google's order: genre, instruments, roles, tempo/key, chords, tuning");
const basic = P({ chips: ["g-lofi-hiphop", "kb-rhodes"], depth: "basic" });
ok(!/The chords/.test(basic.prompt) && /Solfeggio tuning/.test(basic.prompt), "basic depth keeps the solfeggio tuning only");
const off = P({ chips: ["g-lofi-hiphop", "kb-rhodes"], depth: "basic", solfeggio: "off" });
ok(!/The chords|Solfeggio/.test(off.prompt) && !/\bin [A-G]/.test(off.prompt), "basic + off is the plain prompt");
const lab = P({ chips: ["g-lofi-hiphop", "kb-rhodes", "ba-upright"], format: "labeled" });
ok(/^Harmony: The chords/m.test(lab.prompt) && /^Solfeggio tuning:/m.test(lab.prompt) && /^Roles: /m.test(lab.prompt), "labeled layout gets Roles, Harmony and Solfeggio lines");
const conc = P({ chips: ["g-house", "tu-a432"] });
ok(/A=432/.test(conc.prompt) && !/Solfeggio/.test(conc.prompt), "A=432 button: no solfeggio line");
const conc2 = P({ chips: ["g-house", "tu-a432"], solfeggio: "528" });
ok(!/A=432/.test(conc2.prompt) && /exactly 528 Hz/.test(conc2.prompt), "a chosen frequency replaces the concert-pitch button text");
const kc = P({ chips: ["g-house", "ke-d-minor"] });
eq((kc.prompt.match(/\bin [A-G](?:-flat|-sharp)?(?:#|b)? (?:major|minor)\b/gi) || []).length, 1, "a key button is not doubled by the Maestro key");
ok(/The chords move Dm/.test(kc.prompt), "the key button's key drives the chords");
const jr = P({ chips: ["g-lofi-hiphop", "g-trap"], mode: "journey", journey: [{ id: "g-lofi-hiphop" }, { id: "g-trap" }] });
ok(/Solfeggio tuning/.test(jr.prompt) && !/The chords/.test(jr.prompt), "journeys get the tuning, not one genre's chords");
const long = P({ chips: ["g-film-score", "g-epic-trailer", "or-strings-lush", "or-french-horns", "or-choir", "dr-taiko", "or-timpani", "kb-grand-piano", "or-harp", "mo-triumphant", "mo-cinematic-awe", "en-slow-build", "vo-choir", "pr-hall-reverb"], lyricTheme: "a kingdom rising from the sea after a thousand years of silence under the waves", notes: "Make the final section enormous with every instrument playing the main theme together in unison and harmony.", bpm: 90 });
ok(/Solfeggio tuning/.test(long.prompt) && ["arc", "roles", "harmony"].every((k) => long.maestro.dropped.includes(k)), "a very long prompt drops the Maestro lines but keeps the tuning");
const mid = P({ chips: ["g-film-score", "or-strings-lush", "or-french-horns", "kb-grand-piano", "mo-triumphant", "vo-choir"], bpm: 90, lyricTheme: "a kingdom rising from the sea" });
ok(mid.prompt.split(/\s+/).length <= E.PROMPT_WORDS.single && /Solfeggio tuning/.test(mid.prompt), "a full prompt fits the budget with its tuning");

// withTuning
const sent = "Solfeggio tuning: A4 = 444 Hz, so the home note C rings at exactly 528 Hz";
eq(E.withTuning("House, 124 BPM, in C major. The chords move C – F. Vocals.", sent), "House, 124 BPM, in C major. The chords move C – F. Solfeggio tuning: A4 = 444 Hz, so the home note C rings at exactly 528 Hz. Vocals.", "tuning goes after the chords");
eq(E.withTuning("House at 124 BPM, in C major. Female vocal.", sent), "House at 124 BPM, in C major. Solfeggio tuning: A4 = 444 Hz, so the home note C rings at exactly 528 Hz. Female vocal.", "else after the tempo and key");
eq(E.withTuning("House. Solfeggio tuning: A4 = 450 Hz, so C rings at exactly 999 Hz. Vocals.", sent), "House. Solfeggio tuning: A4 = 444 Hz, so the home note C rings at exactly 528 Hz. Vocals.", "a wrong tuning sentence is replaced");
eq(E.withTuning("House. Solfeggio tuning: A4 = 444 Hz, so C rings at exactly 528 Hz. Vocals.", ""), "House. Vocals.", "an empty sentence removes it");
ok(/^Tempo & rhythm: 90 BPM\.\nSolfeggio tuning/m.test(E.withTuning("Genre & style: House.\nTempo & rhythm: 90 BPM.\nVocals: Female.", sent)), "labeled prompts get their own line");
ok(E.withTuning("Ambient.\nTimeline:\n[00:00 - 00:30] Pads.", sent).indexOf("Solfeggio") < E.withTuning("Ambient.\nTimeline:\n[00:00 - 00:30] Pads.", sent).indexOf("Timeline"), "tuning stays above a timeline");

// albums
for (const sol of ["auto", "528", "ladder", "off"]) {
  const a = E.planAlbum(st({ chips: ["g-lofi-hiphop", "kb-rhodes", "mo-melancholic"], solfeggio: sol }), C, B, 8);
  const ch = E.albumChecks(a, C);
  ok(ch.ok, `8-song album with solfeggio ${sol} passes its checks (${ch.checks.filter((c) => !c.ok).map((c) => c.id + ":" + c.detail).join(", ")})`);
  if (sol === "528") ok(a.tracks.every((t) => t.hz === 528 && Math.abs(T.matchSolfeggio(t.key, 528).cents) <= 50), "fixed 528 Hz: every key keeps C as a chord tone");
  if (sol === "ladder") eq(a.tracks.map((t) => t.hz), [285, 396, 417, 528, 639, 741, 852, 963], "ladder: one frequency per song, rising");
  if (sol === "off") ok(a.tracks.every((t) => !t.hz && !/Solfeggio/.test(t.prompt)), "off: no tuning anywhere");
  if (sol === "auto") ok(a.tracks.every((t) => t.hz && t.prompt.includes(t.tuning)), "auto: every song carries its own tuning sentence");
}
eq(E.nearestKeyFor("D major", 528), "C major", "nearest key (circle of fifths) that holds C as a chord tone");
eq(E.nearestKeyFor("A minor", 528), "A minor", "a key that already fits is kept");

// Claude gets the playbook and the blueprint, and its answer gets the app's exact tuning sentence
{
  const state = st({ query: "lofi rainy night", chips: ["g-lofi-hiphop", "kb-rhodes", "mo-melancholic"], bpm: 80 });
  const req = buildRequest("composer", { state, draft: "x", catalog: C, lessons: [], blend: B });
  ok(req.full.includes("Maestro playbook") && req.full.includes("Musical blueprint") && /Include this sentence word for word: "Solfeggio tuning: A4 = 444\.5 Hz/.test(req.full), "composer request carries the Maestro playbook and blueprint");
  ok(!buildRequest("composer", { state: { ...state, depth: "basic", solfeggio: "off" }, draft: "x", catalog: C, lessons: [] }).full.includes("Musical blueprint"), "basic + off sends no blueprint");
  const answer = (key, extra = "") => JSON.stringify({ title: "Rain", prompt: `Lo-fi hip-hop with Rhodes and dusty drums, 80 BPM, in ${key}. The chords move Dmaj9 – Bm9.${extra} Instrumental.`, lyrics: "", bpm: 80, key, length: "2m", vocals: "instrumental", chips: ["g-lofi-hiphop"], why: "w", variations: [{ label: "v", prompt: `Same in ${key}, 80 BPM.` }] });
  const got = await runAgent("composer", { state, draft: "x", catalog: C, lessons: [] }, { backend: "bridge", bridge: async () => answer("D major"), settings: {} });
  ok(/The chords move Dmaj9 – Bm9\. Solfeggio tuning: A4 = 440\.6 Hz, so F#, the third, rings at exactly 741 Hz/.test(got.prompt), "Claude's key gets the matching tuning, right after the chords");
  ok(/Solfeggio tuning/.test(got.variations[0].prompt), "variations get the tuning too");
  const wrong = await runAgent("composer", { state, draft: "x", catalog: C, lessons: [] }, { backend: "bridge", bridge: async () => answer("G minor", " Solfeggio tuning: A4 = 432 Hz, so G rings at exactly 999 Hz."), settings: {} });
  ok(/A4 = 444\.5 Hz, so the home note G rings at exactly 396 Hz/.test(wrong.prompt) && !/999/.test(wrong.prompt), "a wrong tuning from the model is corrected");
  const offAns = await runAgent("composer", { state: { ...state, solfeggio: "off" }, draft: "x", catalog: C, lessons: [] }, { backend: "bridge", bridge: async () => answer("G minor", " Solfeggio tuning: A4 = 444.5 Hz, so G rings at exactly 396 Hz."), settings: {} });
  ok(!/Solfeggio/.test(offAns.prompt), "with solfeggio off, a stray tuning sentence is removed");
}

// ---------- 1.8 helpers: insight, musicianship, harmony swap, tempo, aliases ----------
{
  const state = st({ chips: ["g-lofi-hiphop", "kb-rhodes", "ba-upright"] });
  const out = E.buildPrompt(state, C);
  const I = E.songInsight(out.prompt, state, C);
  ok(I.planMatch && I.chordsFromPrompt && I.chords.length === out.bp.progression.chords.length, "insight: the engine's own chords are recognised as the plan (even when a held chord is folded)");
  ok(I.sol && I.sol.hz === out.bp.sol.hz && Math.abs(I.aRef - out.bp.sol.aRef) < 0.01, "insight: the tuning is read back from the prompt");
  ok(I.colorInPrompt === !!out.bp.color, "insight: the colour move is found in the prompt");
  ok(/around \d{2,3} BPM/i.test(out.prompt) && out.bp.tempoAuto >= 70 && out.bp.tempoAuto <= 90, `auto BPM: the genre's typical tempo is named (${out.bp.tempoAuto})`);
  ok(!/around \d+ BPM/i.test(E.buildPrompt({ ...state, bpm: 84 }, C).prompt) && /84 BPM/.test(E.buildPrompt({ ...state, bpm: 84 }, C).prompt), "your BPM wins over the typical tempo");
  ok(!/BPM/.test(E.buildPrompt({ ...state, depth: "basic", solfeggio: "off" }, C).prompt), "Basic producer leaves the tempo to you");
  const slow = T.blueprint(st({ chips: ["g-deep-house"], query: "slow deep house" }), C), fast = T.blueprint(st({ chips: ["g-deep-house"], query: "fast deep house" }), C);
  ok(slow.tempoAuto < fast.tempoAuto, `"slow" and "fast" move the typical tempo (${slow.tempoAuto} < ${fast.tempoAuto})`);
  ok(out.bp.sections.every((x) => x.start != null && x.end > x.start), "sections get times from the typical tempo");
  eq(E.musicianship(out.prompt).map((m) => m.ok), [true, true, true, true, true], "musicianship: a Maestro prompt ticks every box");
  eq(E.musicianship("Dreamy pop, 100 BPM.").map((m) => m.ok), [false, false, false, false, false], "musicianship: a bare prompt ticks none");
  const claude = "Lo-fi hip-hop, 80 BPM, in D major. The chords move Dmaj9 – Bm9 – Em9 – A13, with a pedal bass under the intro. Solfeggio tuning: A4 = 440.6 Hz, so F#, the third, rings at exactly 741 Hz. Instrumental.";
  const J = E.songInsight(claude, state, C);
  eq([J.key, J.chords.map((c) => `${c.name} ${c.roman}`).join(", "), J.sol.hz, J.sol.degree, J.planMatch], ["D major", "Dmaj9 Imaj9, Bm9 vi9, Em9 ii9, A13 V13", 741, "third", false], "insight reads Claude's key, chords (with numerals), tuning");
  eq(E.withHarmony(claude, "The chords move D – A – Bm – G"), claude.replace("The chords move Dmaj9 – Bm9 – Em9 – A13, with a pedal bass under the intro.", "The chords move D – A – Bm – G."), "withHarmony swaps only the chords sentence");
  eq(E.withHarmony("Synthwave, 100 BPM, in A minor. Male vocals.", "The chords move Am – F – C – G"), "Synthwave, 100 BPM, in A minor. The chords move Am – F – C – G. Male vocals.", "withHarmony adds it after the tempo and key");
  eq([T.romanOf(T.parseChord("Ab"), "C minor").roman, T.romanOf(T.parseChord("G7"), "C minor").roman, T.romanOf(T.parseChord("Bm7b5"), "A minor").roman, T.romanOf(T.parseChord("F#m"), "D major").fn], ["♭VI", "V7", "iiø7", T.romanOf(T.parseChord("F#m"), "D major").fn], "romanOf");
  for (const q of ["lo-fi hip hop", "lofi hip hop", "lo fi hip hop beats"]) { const p = E.parseQuery(q, C); eq([p.chipIds, p.rest], [["g-lofi-hiphop"], ""], `"${q}" is the lo-fi hip-hop pad with nothing left over`); }
  const other = E.songInsight(E.buildPrompt({ ...state, progPick: 1 }, C).prompt, { ...state, progPick: 1 }, C);
  ok(other.planMatch && other.chords.map((c) => c.name).join() !== I.chords.map((c) => c.name).join(), "Another progression: progPick moves to a different progression");
}

// ---------- 1.8 pads: drones, bowls, world, orchestral colours, ambiences ----------
{
  const NEW = ["wo-tanpura", "wo-shruti-box", "wo-singing-bowls", "wo-crystal-bowls", "wo-gong", "wo-temple-bells", "wo-wind-chimes", "wo-rainstick", "wo-ocean-drum", "wo-tongue-drum",
    "wo-sarangi", "wo-sarod", "wo-veena", "wo-mridangam", "wo-dhol", "wo-guqin", "wo-dizi", "wo-gayageum", "wo-morin-khuur", "wo-riq", "wo-kamancheh", "wo-udu", "wo-shekere", "wo-ngoni",
    "wo-bombo", "wo-quena", "wo-nyckelharpa", "wo-hardanger-fiddle", "wo-celtic-harp", "wo-cimbalom", "wo-lute", "wo-kantele", "wo-native-flute", "or-string-harmonics", "or-sul-ponticello",
    "or-col-legno", "or-alto-flute", "or-cor-anglais", "or-bass-clarinet", "or-contrabassoon", "or-euphonium", "or-flugelhorn", "or-crotales", "or-church-bells", "kb-glass-harmonica",
    "kb-prepared-piano", "sy-ondes-martenot", "sy-shepard"];
  ok(NEW.every((id) => C.byId.has(id)), "every new instrument pad is in the catalog");
  const roleOf = (id, vocals = "instrumental") => T.orchestrate([id], C, { vocals, family: "ambient" })[0]?.role;
  ok(NEW.every((id) => roleOf(id, "vocals") !== "chords"), `every new instrument has its own role (${NEW.filter((id) => roleOf(id, "vocals") === "chords").join(", ")})`);
  eq(["wo-tanpura", "wo-singing-bowls", "wo-rainstick", "wo-mridangam", "or-contrabassoon", "sy-shepard", "wo-sarangi", "or-church-bells"].map((id) => roleOf(id)),
    ["drone", "air", "texture", "rhythm", "low", "fx", "lead", "counter"], "roles: drone, air, texture, rhythm, low, fx, lead, counter");
  const parts = T.orchestrate(["wo-sarangi", "wo-rainstick", "or-cor-anglais"], C, { vocals: "instrumental", family: "ambient" });
  eq(parts.map((p) => `${p.name} ${p.does}`), ["sarangi sings the lead melody", "cor anglais answers with counter-melodies", "rainstick weaves texture in the background"], "bowed and blown leads sing; one lead only");
  eq(["Shepard tone", "Ondes Martenot", "Hardanger fiddle", "Native American flute", "Singing bowls"].map(T.inSentence), ["Shepard tone", "ondes Martenot", "Hardanger fiddle", "Native American flute", "singing bowls"], "names keep their capitals mid-sentence");
  eq(["mo-grounded", "mo-grateful", "mo-majestic", "mo-reverent"].map((id) => T.hzForMood([id])), [174, 639, 417, 963], "new moods pick a frequency with a matching intention");
  eq(["g-sound-bath", "g-new-age", "g-dark-ambient", "g-celtic-folk", "us-yoga"].map((id) => T.familyOf([id])), ["ambient", "ambient", "ambient", "folk", "ambient"], "new styles have a harmonic family");
  ok(T.autoMinor(["g-dark-ambient"], "ambient") && !T.autoMinor(["mo-reverent"], "ambient"), "dark ambient leans minor; reverent leans major");
  // typed words
  eq(E.parseQuery("meditation with singing bowls", C).vocals, null, "singing bowls do not switch vocals on");
  eq(E.parseQuery("a choir singing softly", C).vocals, "vocals", "singing still means vocals");
  eq([E.parseQuery("sound bath at 528 Hz", C).solfeggio, E.parseQuery("solfeggio 963 drone", C).solfeggio, E.parseQuery("432 hz piano", C).solfeggio], [528, 963, null], "typed solfeggio frequencies");
  ok(E.parseQuery("432 hz piano", C).chipIds.includes("ke-432hz"), "432 Hz is the concert-pitch pad");
  eq(E.parseQuery("celtic folk with nyckelharpa and bodhran", C).chipIds.sort(), ["g-celtic-folk", "wo-bodhran", "wo-nyckelharpa"], "accented labels match plain typing (bodhrán)");
  eq(E.parseQuery("dark ambient with sul ponticello strings", C).rest.trim(), "", "a technique plus its section leaves nothing over");
  // prompts
  const bath = st({ chips: ["g-sound-bath", "wo-singing-bowls", "wo-tanpura"], solfeggio: "528" });
  const p = E.buildPrompt(bath, C).prompt;
  ok(!/\bBPM\b/.test(p), "a beatless sound bath gets no BPM");
  ok(/528 Hz/.test(p) && /singing bowls/.test(p) && /tanpura/.test(p), "the sound bath names its bowls, drone and frequency");
  ok(E.critique(p, "", bath, C).checks.find((c) => c.id === "instruments").ok, "the checker counts bowls and tanpura as instruments");
  ok(!NEG.test(p), "the sound bath prompt has no negative words");
}

console.log(`theory: ${pass} passed, ${fail} failed`);
process.exit(fail ? 1 : 0);
