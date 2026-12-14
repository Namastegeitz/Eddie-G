// Checks for assets/js/tuner.js with synthetic songs whose tuning, key and tempo are known.
// Run: node tests/tuner.test.mjs
import { readFileSync } from "node:fs";
import * as U from "../assets/js/tuner.js";
import * as T from "../assets/js/theory.js";
import * as E from "../assets/js/engine.js";
import { toSongBrief } from "../assets/js/resonara.js";

let pass = 0, fail = 0;
const ok = (c, name) => { if (c) pass++; else { fail++; console.log("  FAIL", name); } };
const near = (a, b, tol, name) => ok(Math.abs(a - b) <= tol, `${name}: got ${a} want ${b} ±${tol}`);
const eq = (a, b, name) => ok(JSON.stringify(a) === JSON.stringify(b), `${name}: got ${JSON.stringify(a)} want ${JSON.stringify(b)}`);

const SR = 44100;
/** A harmonic note (6 partials, gentle decay) added into x. */
function note(x, f, t0, dur, amp) {
  const a = Math.floor(t0 * SR), n = Math.floor(dur * SR);
  for (let h = 1; h <= 6; h++) {
    const w = (2 * Math.PI * f * h) / SR, g = amp / h;
    for (let i = 0; i < n && a + i < x.length; i++) x[a + i] += Math.sin(w * i) * g * Math.exp(-i / (SR * 1.6)) * Math.min(1, i / 200);
  }
}
/** A song: chords as MIDI note lists at a given A4 (2 s each, or one per bar with a tempo), plus a drum part. */
function song({ aRef = 440, chords, seconds = 16, bpm = 0, noise = 0.002 }) {
  const x = new Float32Array(seconds * SR);
  let s = 12345;
  const rnd = () => { s = (s * 1103515245 + 12345) & 0x7fffffff; return s / 0x7fffffff - 0.5; };
  for (let i = 0; i < x.length; i++) x[i] = rnd() * noise;
  const len = bpm ? (60 / bpm) * 4 : 2;
  for (let t = 0, i = 0; t < seconds - 0.5; t += len, i++) for (const m of chords[i % chords.length]) note(x, T.hzOf(m, aRef), t, len, m < 52 ? 0.16 : 0.09);
  if (bpm) {
    for (let b = 0, t = 0.05; t < seconds; t += 60 / bpm, b++) {
      const a = Math.floor(t * SR);
      // kick on 1 and 3, snare (noise) on 2 and 4, hats on every 8th
      if (b % 2 === 0) for (let i = 0; i < 4000 && a + i < x.length; i++) x[a + i] += Math.sin((2 * Math.PI * (55 + 60 * Math.exp(-i / 300)) * i) / SR) * 0.6 * Math.exp(-i / 1500);
      else for (let i = 0; i < 3000 && a + i < x.length; i++) x[a + i] += rnd() * 0.5 * Math.exp(-i / 700);
      for (const off of [0, 30 / bpm]) { const h = Math.floor((t + off) * SR); for (let i = 0; i < 600 && h + i < x.length; i++) x[h + i] += rnd() * 0.12 * Math.exp(-i / 120); }
    }
  }
  return x;
}
const C_MAJOR = [[48, 60, 64, 67], [53, 60, 65, 69], [55, 59, 62, 67], [48, 60, 64, 67]]; // C F G C
const A_MINOR = [[45, 57, 60, 64], [50, 57, 62, 65], [52, 56, 59, 64], [45, 57, 60, 64]]; // Am Dm E Am
const rms = (x) => Math.sqrt(x.reduce((s, v) => s + v * v, 0) / x.length);

// ---------- FFT sanity ----------
{
  const n = 1024, re = new Float64Array(n), im = new Float64Array(n);
  for (let i = 0; i < n; i++) re[i] = Math.cos((2 * Math.PI * 37 * i) / n);
  U.fft(re, im);
  near(Math.hypot(re[37], im[37]), n / 2, 1e-6, "FFT puts a pure cosine in its bin");
  ok(Math.hypot(re[36], im[36]) < 1e-6 && Math.hypot(re[38], im[38]) < 1e-6, "FFT leaves the neighbouring bins empty");
}

// ---------- tuning ----------
for (const aRef of [432, 436, 440, 444, 451]) {
  const x = song({ aRef, chords: C_MAJOR });
  const t = U.estimateTuning(x, SR);
  near(t.aRef, aRef, 0.35, `tuning measured at A4 = ${aRef} Hz`);
  ok(t.confidence > 0.6, `tuning confidence high for clean chords (${t.confidence.toFixed(2)})`);
}

// ---------- key ----------
{
  const peaks = U.spectralPeaks(song({ aRef: 436, chords: C_MAJOR }), SR);
  const tn = U.tuningFromPeaks(peaks);
  eq(U.keyFromChroma(U.chromaFromPeaks(peaks, tn.aRef)).key, "C major", "key: C F G C is C major (measured against its own tuning)");
  const p2 = U.spectralPeaks(song({ aRef: 445, chords: A_MINOR }), SR);
  eq(U.keyFromChroma(U.chromaFromPeaks(p2, U.tuningFromPeaks(p2).aRef)).key, "A minor", "key: Am Dm E Am is A minor");
  const up = C_MAJOR.map((c) => c.map((m) => m + 2));
  const p3 = U.spectralPeaks(song({ aRef: 440, chords: up }), SR);
  eq(U.keyFromChroma(U.chromaFromPeaks(p3, 440)).key, "D major", "key: the same song two semitones up is D major");
}

// ---------- tempo ----------
for (const bpm of [64, 72, 84, 100, 124, 140, 150, 172]) {
  const x = song({ aRef: 440, chords: C_MAJOR, bpm, seconds: 20 });
  const t = U.estimateTempo(x, SR);
  ok([0.5, 1, 2].some((m) => Math.abs(t.bpm * m - bpm) <= 1.5), `tempo ${bpm} BPM: found ${t.bpm}, the beat or exactly half/double time (never 3:2)`);
  near(U.estimateTempo(x, SR, { hint: bpm }).bpm, bpm, 1.5, `tempo ${bpm} BPM with the song's asked-for tempo as a hint`);
  near(U.estimateTempo(x, SR, { hint: bpm * 1.04 }).bpm, bpm, 1.5, `tempo ${bpm} BPM: a hint 4% off still picks the right octave`);
}
for (const bpm of [64, 90, 128]) {
  const x = new Float32Array(SR * 20);
  for (let t = 0.05; t < 20; t += 60 / bpm) { const a = Math.floor(t * SR); for (let i = 0; i < 3000 && a + i < x.length; i++) x[a + i] += Math.sin((2 * Math.PI * 80 * i) / SR) * 0.6 * Math.exp(-i / 800); }
  near(U.estimateTempo(x, SR).bpm, bpm, 1, `a plain beat at ${bpm} BPM`);
}

// ---------- analyse ----------
{
  const x = song({ aRef: 438, chords: C_MAJOR, bpm: 96, seconds: 20 });
  const A = U.analyse([x, x], SR, { bpmHint: 96 });
  near(A.tuning.aRef, 438, 0.35, "analyse: tuning"); eq(A.key.key, "C major", "analyse: key"); near(A.tempo.bpm, 96, 1.5, "analyse: tempo");
  near(A.duration, 20, 1e-9, "analyse: duration");
}

// ---------- retune plan ----------
{
  const p = U.retunePlan({ aRef: 436, key: "C major" }, 528);
  eq([p.note, p.degree, p.chordTone], ["C", "home note", true], "528 Hz in C major lands on the home note");
  near(p.shiftCents, 1200 * Math.log2(444 / 436), 0.1, "the shift takes the song from A4 = 436 to 444 Hz");
  near(p.aRefTarget, 444, 0.01, "target A4 for 528 Hz on C");
  const q = U.retunePlan({ aRef: 440, key: "E major" }, 417);
  eq([q.note, q.degree], ["G#", "third"], "417 Hz in E major rings on G#, the third");
  const r = U.retunePlan({ aRef: 441, key: "D major" }, 528);
  ok(!r.chordTone && Math.abs(r.shiftCents) <= 50 && r.note === "C", "528 Hz in D major: no chord tone within a semitone, so the nearest note (C) with a small shift");
  const pref = U.retunePlan({ aRef: 440, key: "A minor" }, 528, { prefer: T.pcOf("C") });
  eq([pref.note, pref.degree], ["C", "third"], "the brief's note is used when it fits");
  for (const hz of T.SOLFEGGIO_HZ) for (const key of ["C major", "A minor", "F# minor", "Bb major"]) {
    const x = U.retunePlan({ aRef: 437.2, key }, hz);
    ok(Math.abs(x.shiftCents) <= 100, `${hz} Hz in ${key}: shift within a semitone (${x.shiftCents.toFixed(1)}c)`);
    near(T.hzOf(T.pcOf(x.note) + 12 * (x.octave + 1), x.aRefTarget), hz, 1e-6, `${hz} Hz in ${key}: ${x.note}${x.octave} rings exactly`);
  }
}

// ---------- resampling ----------
{
  const f0 = T.hzOf(72, 438); // C5 at A4 = 438
  const x = new Float32Array(SR * 4);
  for (let i = 0; i < x.length; i++) x[i] = 0.5 * Math.sin((2 * Math.PI * f0 * i) / SR);
  const ratio = 528 / f0;
  const y = U.resample(x, ratio);
  eq(y.length, U.resampledLength(x.length, ratio), "output length");
  near(y.length, x.length / ratio, 1, "a faster read makes it shorter by the ratio");
  near(U.strongestHz(y, SR), 528, 0.02, "a 520.9 Hz sine read at the ratio rings at 528 Hz");
  near(rms(y.subarray(2000, y.length - 2000)) / rms(x.subarray(2000, x.length - 2000)), 1, 0.005, "level is kept");
  const hiTone = new Float32Array(SR * 2);
  for (let i = 0; i < hiTone.length; i++) hiTone[i] = 0.5 * Math.sin((2 * Math.PI * 12000 * i) / SR);
  const hy = U.resample(hiTone, 1.03);
  near(U.strongestHz(hy, SR, { lo: 5000, hi: 20000 }), 12000 * 1.03, 0.05, "12 kHz moves to 12.36 kHz");
  near(rms(hy.subarray(2000, hy.length - 2000)) / rms(hiTone.subarray(2000, hiTone.length - 2000)), 1, 0.02, "12 kHz keeps its level (treble is not dulled)");
  const song1 = song({ aRef: 436, chords: C_MAJOR });
  const plan = U.retunePlan({ aRef: U.estimateTuning(song1, SR).aRef, key: "C major" }, 528);
  const tuned = U.resample(song1, plan.ratio);
  near(U.estimateTuning(tuned, SR).aRef, 444, 0.4, "a whole song retuned for 528 Hz measures A4 = 444 Hz");
}

// ---------- async, tone, peak ----------
{
  const L = new Float32Array(SR), R = new Float32Array(SR);
  for (let i = 0; i < SR; i++) { L[i] = Math.sin(i / 10); R[i] = Math.cos(i / 10); }
  let last = 0;
  const outs = await U.resampleChannels([L, R], 1.01, (p) => { last = p; });
  ok(outs.length === 2 && outs[0].length === U.resampledLength(SR, 1.01) && last === 1, "resampleChannels does every channel and reports progress to 100%");
  const quiet = [new Float32Array(SR * 8), new Float32Array(SR * 8)];
  U.addTone(quiet, SR, 528);
  near(U.strongestHz(quiet[0], SR), 528, 0.02, "the soft tone is exactly 528 Hz");
  ok(Math.abs(quiet[0][10]) < 0.001 && Math.max(...quiet[1].subarray(SR * 4, SR * 4 + 2000)) > 0.03, "the tone fades in");
  const loud = [Float32Array.from({ length: 1000 }, (_, i) => (i === 500 ? 1.5 : 0.2))];
  near(U.limitPeak(loud), 0.98 / 1.5, 1e-9, "limitPeak scales down only when it would clip");
  near(Math.max(...loud[0]), 0.98, 1e-6, "…to the ceiling");
  eq(U.limitPeak([new Float32Array([0.1, -0.5])]), 1, "quiet audio is untouched");
}

// ---------- brief.json → target ----------
{
  const data = (f) => JSON.parse(readFileSync(new URL(`../data/${f}`, import.meta.url)));
  const C = E.makeCatalog(["chips-sound.json", "chips-instruments.json", "chips-voice-mix.json"].map(data));
  const state = { ...E.blankState(), chips: ["g-lofi-hiphop", "kb-rhodes", "mo-dreamy"] };
  const out = E.buildPrompt(state, C);
  const brief = toSongBrief({ title: "Night", prompt: out.prompt, lyrics: "", state, chips: state.chips }, C);
  const t = U.targetFromBrief(brief);
  eq([t.hz, t.note], [out.bp.sol.hz, out.bp.sol.note], "a FLOWSMITH brief.json tells the tuner the frequency and the note");
  eq(U.targetFromBrief({ key: "C major" }), null, "a brief without solfeggio gives no target");
}

console.log(`tuner: ${pass} passed, ${fail} failed`);
process.exit(fail ? 1 : 0);
