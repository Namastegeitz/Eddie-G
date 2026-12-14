// FLOWSMITH Solfeggio tuner. Measures a song's tuning (where its notes sit against A4 = 440 Hz), its key and
// tempo, then retunes it by varispeed (like nudging a tape's speed) so the solfeggio note rings at exactly its
// frequency. Pure functions on Float32Array samples, so they run in the page and in Node tests alike.
// Everything happens on the device: no audio is uploaded anywhere.
import { A440, PC_NAMES, keyName, keyOf, tuneAs, midiOfHz, solfeggio, spell } from "./theory.js";

// ---------- FFT (radix-2, in place) ----------
const TW = new Map();
function twiddles(n) {
  if (!TW.has(n)) {
    const c = new Float64Array(n / 2), s = new Float64Array(n / 2);
    for (let i = 0; i < n / 2; i++) { c[i] = Math.cos((2 * Math.PI * i) / n); s[i] = -Math.sin((2 * Math.PI * i) / n); }
    TW.set(n, { c, s });
  }
  return TW.get(n);
}
export function fft(re, im) {
  const n = re.length;
  for (let i = 1, j = 0; i < n; i++) {
    let bit = n >> 1;
    for (; j & bit; bit >>= 1) j ^= bit;
    j ^= bit;
    if (i < j) { [re[i], re[j]] = [re[j], re[i]]; [im[i], im[j]] = [im[j], im[i]]; }
  }
  const { c, s } = twiddles(n);
  for (let len = 2; len <= n; len <<= 1) {
    const half = len >> 1, step = n / len;
    for (let i = 0; i < n; i += len) {
      for (let k = 0; k < half; k++) {
        const wr = c[k * step], wi = s[k * step];
        const a = i + k, b = a + half;
        const xr = re[b] * wr - im[b] * wi, xi = re[b] * wi + im[b] * wr;
        re[b] = re[a] - xr; im[b] = im[a] - xi; re[a] += xr; im[a] += xi;
      }
    }
  }
}
const HANN = new Map();
const hann = (n) => { if (!HANN.has(n)) { const w = new Float64Array(n); for (let i = 0; i < n; i++) w[i] = 0.5 - 0.5 * Math.cos((2 * Math.PI * i) / (n - 1)); HANN.set(n, w); } return HANN.get(n); };

/** Magnitude spectrum (first half) of n samples starting at `at`. */
export function spectrum(x, at, n) {
  const re = new Float64Array(n), im = new Float64Array(n), w = hann(n);
  for (let i = 0; i < n; i++) re[i] = (x[at + i] || 0) * w[i];
  fft(re, im);
  const mag = new Float64Array(n / 2);
  for (let i = 0; i < n / 2; i++) mag[i] = Math.hypot(re[i], im[i]);
  return mag;
}

/** One channel from many. */
export function mono(channels) {
  if (channels.length === 1) return channels[0];
  const len = channels[0].length, out = new Float32Array(len);
  for (const ch of channels) for (let i = 0; i < len; i++) out[i] += ch[i] / channels.length;
  return out;
}

// ---------- spectral peaks ----------
/** Sharp spectral peaks (frequency, weight) from frames spread across the song. */
export function spectralPeaks(x, sr, { size = 16384, maxFrames = 120, lo = 100, hi = 2400 } = {}) {
  const peaks = [];
  if (x.length < size) return peaks;
  const count = Math.min(maxFrames, Math.max(1, Math.floor((x.length - size) / (size / 2)) + 1));
  const span = x.length - size;
  const kLo = Math.max(3, Math.floor((lo * size) / sr)), kHi = Math.min(size / 2 - 3, Math.ceil((hi * size) / sr));
  for (let f = 0; f < count; f++) {
    const at = count === 1 ? 0 : Math.round((span * f) / (count - 1));
    const mag = spectrum(x, at, size);
    let max = 0;
    for (let k = kLo; k <= kHi; k++) if (mag[k] > max) max = mag[k];
    if (max < 1e-4) continue; // silence
    const floor = max * 0.02;
    for (let k = kLo; k <= kHi; k++) {
      const m = mag[k];
      if (m < floor || m <= mag[k - 1] || m < mag[k + 1] || m <= mag[k - 2] || m < mag[k + 2]) continue;
      const a = Math.log(mag[k - 1] + 1e-12), b = Math.log(m + 1e-12), c = Math.log(mag[k + 1] + 1e-12);
      const d = a - 2 * b + c;
      const delta = d < 0 ? (0.5 * (a - c)) / d : 0;
      if (Math.abs(delta) > 0.6) continue;
      peaks.push((k + delta) * sr / size, m / max);
    }
  }
  return peaks; // flat [f0, w0, f1, w1, ...]
}

// ---------- tuning ----------
/** Where the song's notes sit against A4 = 440 Hz: cents (-50..50], the A4 it was played at, and how sure. */
export function tuningFromPeaks(peaks) {
  let C = 0, S = 0, W = 0;
  for (let i = 0; i < peaks.length; i += 2) {
    const f = peaks[i], w = peaks[i + 1];
    const d = 1200 * Math.log2(f / A440); // cents from A4
    const ang = (2 * Math.PI * d) / 100; // one turn per semitone
    C += w * Math.cos(ang); S += w * Math.sin(ang); W += w;
  }
  if (!W) return { cents: 0, aRef: A440, confidence: 0 };
  let cents = (100 * Math.atan2(S, C)) / (2 * Math.PI);
  if (cents <= -50) cents += 100;
  return { cents, aRef: A440 * 2 ** (cents / 1200), confidence: Math.hypot(C, S) / W };
}
export const estimateTuning = (x, sr, opts) => tuningFromPeaks(spectralPeaks(x, sr, opts));

// ---------- key (Krumhansl-Kessler profiles) ----------
const MAJOR = [6.35, 2.23, 3.48, 2.33, 4.38, 4.09, 2.52, 5.19, 2.39, 3.66, 2.29, 2.88];
const MINOR = [6.33, 2.68, 3.52, 5.38, 2.6, 3.53, 2.54, 4.75, 3.98, 2.69, 3.34, 3.17];
/** How much of each pitch class (C..B) is in the song, measured against its own tuning. */
export function chromaFromPeaks(peaks, aRef = A440) {
  const ch = new Float64Array(12);
  for (let i = 0; i < peaks.length; i += 2) {
    const m = midiOfHz(peaks[i], aRef);
    const r = Math.round(m), off = Math.abs(m - r);
    if (off > 0.35) continue;
    ch[((r % 12) + 12) % 12] += Math.sqrt(peaks[i + 1]) * (1 - off * 2);
  }
  return ch;
}
function corr(a, b) {
  const n = a.length, ma = a.reduce((s, v) => s + v, 0) / n, mb = b.reduce((s, v) => s + v, 0) / n;
  let num = 0, da = 0, db = 0;
  for (let i = 0; i < n; i++) { num += (a[i] - ma) * (b[i] - mb); da += (a[i] - ma) ** 2; db += (b[i] - mb) ** 2; }
  return da && db ? num / Math.sqrt(da * db) : 0;
}
/** The best-fitting key (and the runner-up) for a chroma vector. */
export function keyFromChroma(ch) {
  const all = [];
  for (let pc = 0; pc < 12; pc++) {
    for (const minor of [false, true]) {
      const prof = (minor ? MINOR : MAJOR).map((_, i) => (minor ? MINOR : MAJOR)[(i - pc + 12) % 12]);
      all.push({ key: keyName(pc, minor), pc, minor, score: corr(ch, prof) });
    }
  }
  all.sort((a, b) => b.score - a.score);
  return { ...all[0], second: all[1], ranked: all.slice(0, 5) };
}

// ---------- tempo ----------
/**
 * Tempo from the onset envelope's autocorrelation, 60-200 BPM.
 * Onsets are measured in log-spaced bands (so a kick's few low bins weigh as much as a hi-hat's hundreds),
 * as a rise in decibels averaged over the bands. A beat whose double is also a strong period wins over
 * its subdivisions, with a gentle lean towards 110 BPM. `hint`: a tempo the song was asked for (picks the octave).
 */
export function estimateTempo(x, sr, { maxSeconds = 60, hint = null } = {}) {
  const n = 2048, hop = Math.round(sr / 100);
  const start = Math.max(0, Math.floor(x.length / 2 - (maxSeconds * sr) / 2));
  const end = Math.min(x.length - n, start + Math.floor(maxSeconds * sr));
  // bins → bands (about 6 per octave from 40 Hz to 16 kHz)
  const band = new Int16Array(n / 2).fill(-1);
  let nb = 0;
  { const ratio = 2 ** (1 / 6); let last = -1;
    for (let k = 1; k < n / 2; k++) { const f = (k * sr) / n; if (f < 40 || f > 16000) continue; const b = Math.floor(Math.log(f / 40) / Math.log(ratio)); if (b !== last) { nb++; last = b; } band[k] = nb - 1; } }
  const env = [];
  let prev = null;
  const E = new Float64Array(nb);
  for (let at = start; at < end; at += hop) {
    const mag = spectrum(x, at, n);
    E.fill(1e-10);
    for (let k = 1; k < n / 2; k++) if (band[k] >= 0) E[band[k]] += mag[k] * mag[k];
    const db = Array.from(E, (e) => 10 * Math.log10(e));
    const top = Math.max(...db);
    for (let b = 0; b < nb; b++) db[b] = Math.max(db[b], top - 80);
    if (prev) { let flux = 0; for (let b = 0; b < nb; b++) { const d = db[b] - prev[b]; if (d > 0) flux += Math.min(d, 12); } env.push(flux / nb); }
    prev = db;
  }
  if (env.length < 100) return { bpm: null, confidence: 0 };
  const fr = sr / hop;
  const w = Math.max(2, Math.round(fr * 0.15)); // subtract the local average (about 0.3 s), so swells don't count
  const o = env.map((v, i) => { let s = 0, c = 0; for (let j = Math.max(0, i - w); j <= Math.min(env.length - 1, i + w); j++) { s += env[j]; c++; } return Math.max(0, v - s / c); });
  const ac = (lag) => { let s = 0; for (let i = lag; i < o.length; i++) s += o[i] * o[i - lag]; return s / (o.length - lag); };
  const lagMin = Math.floor((60 * fr) / 200), lagMax = Math.ceil((60 * fr) / 60);
  const acs = [];
  for (let L = 1; L <= 2 * lagMax + 3; L++) acs[L] = ac(L);
  const peakAt = (L) => { const a = acs[L - 1] || 0, b = acs[L], c = acs[L + 1] || 0, d = a - 2 * b + c; return L + (d < 0 ? (0.5 * (a - c)) / d : 0); };
  const cands = [];
  for (let L = lagMin; L <= lagMax; L++) {
    if (!(acs[L] >= acs[L - 1] && acs[L] >= acs[L + 1])) continue; // local peaks only
    const bpm = (60 * fr) / peakAt(L);
    const L2 = Math.round(peakAt(L) * 2);
    const double = Math.max(acs[L2 - 1] || 0, acs[L2] || 0, acs[L2 + 1] || 0);
    const prior = Math.exp(-0.5 * Math.log2(bpm / 110) ** 2);
    cands.push({ L, bpm, score: (acs[L] + 0.5 * double) * prior });
  }
  if (!cands.length) return { bpm: null, confidence: 0 };
  // a real beat grid (beats and half-beats) covers nearly all the onset energy; a 3:2 or 2:3 mistake misses most of it
  const total = o.reduce((a, b) => a + b, 0) || 1;
  const cover = (Lf) => {
    const step = Lf / 2;
    let top = 0;
    for (let ph = 0; ph < step; ph += 1) {
      let s = 0;
      for (let t = ph; t < o.length; t += step) { const c = Math.round(t); s += (o[c - 1] || 0) + (o[c] || 0) + (o[c + 1] || 0); }
      if (s > top) top = s;
    }
    return top / total;
  };
  for (const c of cands) c.cover = cover(peakAt(c.L));
  const coverTop = Math.max(...cands.map((c) => c.cover));
  const fits = cands.filter((c) => c.cover >= coverTop * 0.75);
  fits.sort((a, b) => b.score - a.score);
  cands.sort((a, b) => b.score - a.score);
  let best = fits[0] || cands[0];
  if (hint) { // the asked-for tempo picks between half, same and double
    const near = cands.filter((c) => c.score >= best.score * 0.35).map((c) => ({ c, d: Math.min(...[0.5, 1, 2].map((m) => Math.abs(Math.log2((c.bpm * m) / hint)))), m: [0.5, 1, 2].reduce((a, m) => (Math.abs(Math.log2((c.bpm * m) / hint)) < Math.abs(Math.log2((c.bpm * a) / hint)) ? m : a), 1) }));
    const hit = near.filter((x) => x.d < 0.06).sort((a, b) => a.d - b.d)[0];
    if (hit) best = { ...hit.c, bpm: hit.c.bpm * hit.m };
  }
  const zero = ac(0) || 1;
  return { bpm: Math.round(best.bpm * 10) / 10, confidence: Math.max(0, Math.min(1, acs[best.L] / zero)) };
}

// ---------- the whole analysis ----------
/** Tuning, key and tempo of a decoded song (channels of Float32Array). */
export function analyse(channels, sr, { bpmHint = null } = {}) {
  const x = mono(channels);
  const peaks = spectralPeaks(x, sr);
  const tuning = tuningFromPeaks(peaks);
  const key = keyFromChroma(chromaFromPeaks(peaks, tuning.aRef));
  const tempo = estimateTempo(x, sr, { hint: bpmHint });
  let peak = 0;
  for (const ch of channels) for (let i = 0; i < ch.length; i++) { const v = Math.abs(ch[i]); if (v > peak) peak = v; }
  return { duration: x.length / sr, sampleRate: sr, tuning, key, tempo, peak };
}

// ---------- the retune plan ----------
const DEGREE_NAME = { 0: "home note", 1: "flat second", 2: "second", 3: "third", 4: "third", 5: "fourth", 6: "tritone", 7: "fifth", 8: "sixth", 9: "sixth", 10: "seventh", 11: "seventh" };
/**
 * How to retune a song so `hz` rings exactly. song: { aRef (measured), key (name) }.
 * Lands the frequency on the home note, fifth or third of the key when that takes at most a semitone's shift;
 * otherwise on the nearest note of the song's own tuning (a shift of under a quarter tone).
 * prefer: a pitch class to use first (from the song's brief), when it is close enough.
 */
export function retunePlan(song, hz, { prefer = null, maxShift = 100 } = {}) {
  const measured = 1200 * Math.log2((song.aRef || A440) / A440);
  const k = keyOf(song.key);
  const options = [];
  const add = (pc, pen) => {
    const t = tuneAs(hz, pc);
    const shift = t.cents - measured;
    if (Math.abs(shift) <= maxShift) options.push({ pc, t, shift, score: Math.abs(shift) + pen });
  };
  if (k) {
    if (prefer != null) add(((prefer % 12) + 12) % 12, -1000);
    add(k.pc, 0); add((k.pc + 7) % 12, 6); add((k.pc + (k.minor ? 3 : 4)) % 12, 10);
  }
  options.sort((a, b) => a.score - b.score);
  let pick = options[0], chordTone = !!pick;
  if (!pick) {
    const pc = ((Math.round(midiOfHz(hz, song.aRef || A440)) % 12) + 12) % 12;
    const t = tuneAs(hz, pc);
    pick = { pc, t, shift: t.cents - measured };
    chordTone = false;
  }
  const iv = k ? (pick.pc - k.pc + 12) % 12 : null;
  const degree = iv == null ? "" : DEGREE_NAME[iv];
  const STEPS = [0, 1, 1, 2, 2, 3, 3, 4, 5, 5, 6, 6];
  if (k && [0, 7, k.minor ? 3 : 4].includes(iv)) chordTone = true;
  const ratio = 2 ** (pick.shift / 1200);
  return {
    hz, info: solfeggio(hz), note: k ? spell(k.root, STEPS[iv], iv) : PC_NAMES[pick.pc], octave: pick.t.octave, degree, chordTone,
    shiftCents: pick.shift, ratio, aRefTarget: pick.t.aRef, measuredCents: measured,
    speedPercent: (ratio - 1) * 100,
  };
}

// ---------- varispeed resampling (windowed sinc) ----------
const TABLES = new Map();
function kernel(taps, phases, cutoff) {
  const id = `${taps}|${phases}|${cutoff.toFixed(5)}`;
  if (TABLES.has(id)) return TABLES.get(id);
  const W = 2 * taps, tab = new Float32Array((phases + 1) * W);
  for (let p = 0; p <= phases; p++) {
    const frac = p / phases;
    let sum = 0;
    for (let j = 0; j < W; j++) {
      const t = j - (taps - 1) - frac;
      const s = t === 0 ? 1 : Math.sin(Math.PI * cutoff * t) / (Math.PI * cutoff * t);
      const u = t / taps;
      const w = Math.abs(u) >= 1 ? 0 : 0.42 + 0.5 * Math.cos(Math.PI * u) + 0.08 * Math.cos(2 * Math.PI * u);
      tab[p * W + j] = s * w; sum += s * w;
    }
    for (let j = 0; j < W; j++) tab[p * W + j] /= sum;
  }
  TABLES.set(id, tab);
  return tab;
}
/** Length of the output for a varispeed ratio (ratio > 1 plays faster and higher). */
export const resampledLength = (len, ratio) => Math.max(0, Math.floor((len - 1) / ratio) + 1);

/** Read `input` at speed `ratio` into out[from..to). Windowed-sinc interpolation, band-limited when speeding up. */
export function resampleInto(input, ratio, out, from = 0, to = out.length, { taps = 24, phases = 4096 } = {}) {
  const len = input.length, W = 2 * taps;
  const tab = kernel(taps, phases, Math.min(1, 1 / ratio) * 0.95);
  for (let n = from; n < to; n++) {
    const x = n * ratio, i = Math.floor(x);
    const row = Math.round((x - i) * phases) * W;
    const base = i - taps + 1;
    let acc = 0;
    if (base >= 0 && base + W <= len) for (let j = 0; j < W; j++) acc += input[base + j] * tab[row + j];
    else for (let j = 0; j < W; j++) { const k = base + j; if (k >= 0 && k < len) acc += input[k] * tab[row + j]; }
    out[n] = acc;
  }
  return out;
}
export function resample(input, ratio, opts) {
  return resampleInto(input, ratio, new Float32Array(resampledLength(input.length, ratio)), 0, undefined, opts);
}
/** The same, in slices, yielding to the page between them (progress 0..1). */
export async function resampleChannels(channels, ratio, onProgress = () => {}) {
  const len = resampledLength(channels[0].length, ratio), outs = channels.map(() => new Float32Array(len));
  const slice = 1 << 16, total = len * channels.length;
  let done = 0;
  for (let c = 0; c < channels.length; c++) {
    for (let a = 0; a < len; a += slice) {
      const b = Math.min(len, a + slice);
      resampleInto(channels[c], ratio, outs[c], a, b);
      done += b - a;
      onProgress(done / total);
      await new Promise((r) => setTimeout(r, 0));
    }
  }
  return outs;
}

// ---------- the soft tone ----------
/** Mix a soft sine at exactly `hz` under the song (fades in and out), then keep the peak under the ceiling. */
export function addTone(channels, sr, hz, { level = 0.035, fade = 3, ceiling = 0.98 } = {}) {
  const len = channels[0].length, fadeN = Math.min(Math.floor(fade * sr), Math.floor(len / 2));
  const w = (2 * Math.PI * hz) / sr;
  for (let i = 0; i < len; i++) {
    const env = i < fadeN ? i / fadeN : i > len - fadeN ? (len - i) / fadeN : 1;
    const v = Math.sin(w * i) * level * env;
    for (const ch of channels) ch[i] += v;
  }
  return limitPeak(channels, ceiling);
}
/** Scale down only if the loudest sample would clip. Returns the gain used. */
export function limitPeak(channels, ceiling = 0.98) {
  let peak = 0;
  for (const ch of channels) for (let i = 0; i < ch.length; i++) { const v = Math.abs(ch[i]); if (v > peak) peak = v; }
  if (peak <= ceiling) return 1;
  const g = ceiling / peak;
  for (const ch of channels) for (let i = 0; i < ch.length; i++) ch[i] *= g;
  return g;
}

/** The precise frequency of the strongest sine in a stretch of samples (for checks). */
export function strongestHz(x, sr, { size = 65536, at = null, lo = 20, hi = 4000 } = {}) {
  const start = at ?? Math.max(0, Math.floor(x.length / 2 - size / 2));
  const mag = spectrum(x, start, size);
  let k = Math.max(2, Math.floor((lo * size) / sr));
  let best = k;
  for (; k < Math.min(size / 2 - 2, (hi * size) / sr); k++) if (mag[k] > mag[best]) best = k;
  const a = Math.log(mag[best - 1] + 1e-12), b = Math.log(mag[best] + 1e-12), c = Math.log(mag[best + 1] + 1e-12);
  const d = a - 2 * b + c;
  return ((best + (d < 0 ? (0.5 * (a - c)) / d : 0)) * sr) / size;
}

/** Read the solfeggio target out of a brief.json (Resonara Song Brief with x_flowsmith) if it has one. */
export function targetFromBrief(brief) {
  const s = brief?.x_flowsmith?.solfeggio;
  if (!s || !s.hz) return null;
  return { hz: +s.hz, note: s.note || null, degree: s.degree || "", tone: !!s.tone, key: brief.key || null };
}
