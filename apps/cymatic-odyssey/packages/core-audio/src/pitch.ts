/**
 * Pitch detection for the Tuner: the YIN method (de Cheveigné & Kawahara, 2002), with the difference
 * function computed through an FFT so a phone can run it many times a second. Own code, no dependency.
 */

export interface Pitch {
  /** detected frequency (Hz) */
  hz: number;
  /** 0..1: how periodic the sound is (1 = a pure, steady tone) */
  clarity: number;
  /** loudness of the frame (RMS, full scale = 1) */
  rms: number;
  /** "periodic": a regular waveform (voice, strings, pure tones). "partials": read from the spectrum, for bowls
   * and bells whose overtones are not whole-number multiples of the fundamental. */
  method: "periodic" | "partials";
}

export interface Partial {
  hz: number;
  /** level relative to the strongest partial (dB, 0 = strongest) */
  db: number;
}

export interface PitchOptions {
  minHz?: number;
  maxHz?: number;
  /** YIN absolute threshold: lower is stricter */
  threshold?: number;
  /** quieter frames than this return null */
  minRms?: number;
}

export const TUNER_RANGE = [25, 2000] as const;

/** In-place iterative radix-2 FFT (re/im of length 2^k). inverse=true gives the unscaled inverse. */
function fft(re: Float64Array, im: Float64Array, inverse = false): void {
  const n = re.length;
  for (let i = 1, j = 0; i < n; i++) {
    let bit = n >> 1;
    for (; j & bit; bit >>= 1) j ^= bit;
    j ^= bit;
    if (i < j) {
      let t = re[i]!; re[i] = re[j]!; re[j] = t;
      t = im[i]!; im[i] = im[j]!; im[j] = t;
    }
  }
  for (let len = 2; len <= n; len <<= 1) {
    const ang = ((inverse ? 2 : -2) * Math.PI) / len;
    const wr = Math.cos(ang), wi = Math.sin(ang);
    const half = len >> 1;
    for (let i = 0; i < n; i += len) {
      let cr = 1, ci = 0;
      for (let k = 0; k < half; k++) {
        const a = i + k, b = a + half;
        const xr = re[b]! * cr - im[b]! * ci;
        const xi = re[b]! * ci + im[b]! * cr;
        re[b] = re[a]! - xr; im[b] = im[a]! - xi;
        re[a] = re[a]! + xr; im[a] = im[a]! + xi;
        const nr = cr * wr - ci * wi;
        ci = cr * wi + ci * wr;
        cr = nr;
      }
    }
  }
}

const pow2 = (n: number) => 1 << Math.ceil(Math.log2(Math.max(2, n)));

/** Frame length (a power of two, about 85 ms) that reaches the Tuner's lowest note at this sample rate. */
export const pitchFrameSize = (sampleRate: number) => Math.min(32768, pow2(sampleRate * 0.085));

/**
 * The pitch of one frame of sound, or null when it is too quiet or not a clear tone.
 * The frame should hold at least 2 × sampleRate / minHz samples.
 */
export function detectPitch(x: ArrayLike<number>, sampleRate: number, o: PitchOptions = {}): Pitch | null {
  const minHz = o.minHz ?? TUNER_RANGE[0], maxHz = o.maxHz ?? TUNER_RANGE[1];
  const thr = o.threshold ?? 0.15, minRms = o.minRms ?? 0.002;
  const N = x.length;
  let mean = 0;
  for (let i = 0; i < N; i++) mean += x[i]!;
  mean /= N;
  let ss = 0;
  for (let i = 0; i < N; i++) ss += (x[i]! - mean) ** 2;
  const rms = Math.sqrt(ss / N);
  if (!(rms >= minRms)) return null;

  const W = N >> 1; // integration window
  const tauMax = Math.min(W - 1, Math.floor(sampleRate / minHz));
  const tauMin = Math.max(2, Math.floor(sampleRate / maxHz));
  if (tauMax <= tauMin + 2) return null;

  // r(τ) = Σ_{i<W} x[i]·x[i+τ], by FFT cross-correlation
  const M = pow2(N + W);
  const ar = new Float64Array(M), ai = new Float64Array(M), br = new Float64Array(M), bi = new Float64Array(M);
  for (let i = 0; i < N; i++) ar[i] = x[i]! - mean;
  for (let i = 0; i < W; i++) br[i] = ar[i]!;
  fft(ar, ai);
  fft(br, bi);
  for (let k = 0; k < M; k++) {
    const r = ar[k]! * br[k]! + ai[k]! * bi[k]!; // A · conj(B)
    const im = ai[k]! * br[k]! - ar[k]! * bi[k]!;
    ar[k] = r;
    ai[k] = im;
  }
  fft(ar, ai, true);

  // d(τ) = Σ (x[i] − x[i+τ])² = e(0) + e(τ) − 2 r(τ), with e(τ) the energy of x[τ .. τ+W)
  const xs = (i: number) => x[i]! - mean;
  let e0 = 0;
  for (let i = 0; i < W; i++) e0 += xs(i) ** 2;
  let et = e0;
  const dp = new Float64Array(tauMax + 2); // cumulative-mean-normalized difference
  const draw = new Float64Array(tauMax + 2); // raw difference
  dp[0] = 1;
  let run = 0;
  for (let tau = 1; tau <= tauMax + 1; tau++) {
    et += xs(tau + W - 1) ** 2 - xs(tau - 1) ** 2;
    const d = Math.max(0, e0 + et - (2 * ar[tau]!) / M);
    draw[tau] = d;
    run += d;
    dp[tau] = run > 0 ? (d * tau) / run : 1;
  }

  // first dip under the threshold, then down to its bottom; else the deepest dip if it is still fairly clear
  let tau = -1;
  for (let t = tauMin; t <= tauMax; t++) {
    if (dp[t]! < thr) {
      while (t + 1 <= tauMax && dp[t + 1]! < dp[t]!) t++;
      tau = t;
      break;
    }
  }
  if (tau < 0) return fromPartials(x, sampleRate, minHz, maxHz, rms);
  // parabolic interpolation on the raw difference (less biased than on the normalized one)
  const a = draw[tau - 1]!, b = draw[tau]!, c = draw[tau + 1] ?? b;
  const den = a - 2 * b + c;
  const shift = den > 0 ? Math.max(-0.5, Math.min(0.5, (0.5 * (a - c)) / den)) : 0;
  const hz = sampleRate / (tau + shift);
  if (hz < minHz * 0.97 || hz > maxHz * 1.03) return null;
  // Cross-check: a bowl's inharmonic partials can line up into a "virtual" period with nothing actually
  // sounding at that pitch. If the spectrum has no partial there, read the bowl's real partials instead.
  const sp = spectrum(x, sampleRate);
  const peaks = pickPeaks(sp, minHz * 0.9, Math.max(maxHz, 3 * hz), 12);
  const top = Math.max(0, ...peaks.map((p) => p.power));
  const tol = Math.max(0.03 * hz, sp.binHz);
  const real = peaks.some((p) => p.power >= top * 0.001 && Math.abs(p.hz - hz) <= tol);
  if (!real) return fromPartials(x, sampleRate, minHz, maxHz, rms, sp);
  return { hz, clarity: Math.max(0, Math.min(1, 1 - dp[tau]!)), rms, method: "periodic" };
}

/** Not periodic (a bowl or bell): the lowest strong partial is the fundamental, if the sound is clearly tonal. */
function fromPartials(x: ArrayLike<number>, sampleRate: number, minHz: number, maxHz: number, rms: number, sp = spectrum(x, sampleRate)): Pitch | null {
  const peaks = pickPeaks(sp, minHz, maxHz, 8);
  if (!peaks.length) return null;
  const top = Math.max(...peaks.map((p) => p.power));
  const f0 = peaks.find((p) => p.power >= top * 0.063); // within 12 dB of the strongest
  if (!f0) return null;
  // tonality: the peak against the typical (median) level of the band
  const lo = Math.floor(minHz / sp.binHz), hi = Math.min(sp.power.length - 1, Math.ceil(maxHz / sp.binHz));
  const band = Array.from(sp.power.subarray(lo, hi + 1)).sort((p, q) => p - q);
  const med = band[band.length >> 1] || 1e-30;
  const tonalDb = 10 * Math.log10(f0.power / med);
  if (tonalDb < 30) return null;
  return { hz: f0.hz, clarity: Math.min(0.97, 0.8 + (tonalDb - 30) / 100), rms, method: "partials" };
}

interface Spectrum {
  power: Float64Array;
  binHz: number;
}

/** Hann-windowed power spectrum, zero-padded 2× for finer peak positions. */
function spectrum(x: ArrayLike<number>, sampleRate: number): Spectrum {
  const N = x.length, M = pow2(2 * N);
  const re = new Float64Array(M), im = new Float64Array(M);
  let mean = 0;
  for (let i = 0; i < N; i++) mean += x[i]!;
  mean /= N;
  for (let i = 0; i < N; i++) re[i] = (x[i]! - mean) * (0.5 - 0.5 * Math.cos((2 * Math.PI * i) / (N - 1)));
  fft(re, im);
  const power = new Float64Array(M >> 1);
  for (let k = 0; k < power.length; k++) power[k] = re[k]! * re[k]! + im[k]! * im[k]!;
  return { power, binHz: sampleRate / M };
}

/** Local maxima, refined by a parabola through the log-power of the three bins; strongest first, then by Hz. */
function pickPeaks(sp: Spectrum, minHz: number, maxHz: number, max: number): Array<{ hz: number; power: number }> {
  const { power, binHz } = sp;
  const lo = Math.max(2, Math.floor(minHz / binHz)), hi = Math.min(power.length - 3, Math.ceil(maxHz / binHz));
  const found: Array<{ hz: number; power: number }> = [];
  for (let k = lo; k <= hi; k++) {
    const p = power[k]!;
    // a peak must top its neighbours two bins either side (the window's main lobe)
    if (p > power[k - 1]! && p >= power[k + 1]! && p > power[k - 2]! && p >= power[k + 2]!) {
      const a = Math.log(power[k - 1]! + 1e-30), b = Math.log(p + 1e-30), c = Math.log(power[k + 1]! + 1e-30);
      const den = a - 2 * b + c;
      const d = den < 0 ? Math.max(-0.5, Math.min(0.5, (0.5 * (a - c)) / den)) : 0;
      found.push({ hz: (k + d) * binHz, power: Math.exp(b - 0.25 * (a - c) * d) });
    }
  }
  found.sort((p, q) => q.power - p.power);
  return found.slice(0, max).sort((p, q) => p.hz - q.hz);
}

/** The strongest partials of a sound (for a bowl's fingerprint): up to `max`, low to high, within 30 dB of the top. */
export function partials(x: ArrayLike<number>, sampleRate: number, o: { minHz?: number; maxHz?: number; max?: number } = {}): Partial[] {
  const peaks = pickPeaks(spectrum(x, sampleRate), o.minHz ?? TUNER_RANGE[0], o.maxHz ?? 5000, 12);
  if (!peaks.length) return [];
  const top = Math.max(...peaks.map((p) => p.power));
  return peaks
    .map((p) => ({ hz: p.hz, db: 10 * Math.log10(p.power / top) }))
    .filter((p) => p.db >= -30)
    .sort((a, b) => b.db - a.db)
    .slice(0, o.max ?? 4)
    .sort((a, b) => a.hz - b.hz);
}

/** Cents from b up to a (positive = a is sharp of b). */
export const centsBetween = (a: number, b: number) => 1200 * Math.log2(a / b);

const median = (v: number[]) => {
  const s = [...v].sort((p, q) => p - q);
  const m = s.length >> 1;
  return s.length % 2 ? s[m]! : (s[m - 1]! + s[m]!) / 2;
};

/**
 * Steadies the reading over the last moments: a median of recent clear frames, a "steady" flag when they
 * agree within a few cents, and a capture of the last few seconds for "pick up my bowl".
 */
export class PitchTracker {
  private hist: Array<{ t: number; hz: number; clarity: number }> = [];
  constructor(private readonly opts: { holdMs?: number; minClarity?: number; keepMs?: number } = {}) {}

  push(p: Pitch | null, tMs: number): void {
    const keep = this.opts.keepMs ?? 4000;
    if (p && p.clarity >= (this.opts.minClarity ?? 0.8)) this.hist.push({ t: tMs, hz: p.hz, clarity: p.clarity });
    while (this.hist.length && this.hist[0]!.t < tMs - keep) this.hist.shift();
  }

  /** The current reading: median of the clear frames from the last holdMs (default 300 ms), or null. */
  reading(tMs: number): { hz: number; steady: boolean; spreadCents: number } | null {
    const recent = this.hist.filter((h) => h.t >= tMs - (this.opts.holdMs ?? 300));
    if (recent.length < 2) return null;
    const hz = median(recent.map((h) => h.hz));
    // ignore octave jumps etc. when judging steadiness
    const near = recent.filter((h) => Math.abs(centsBetween(h.hz, hz)) < 50);
    const spread = near.length ? Math.max(...near.map((h) => Math.abs(centsBetween(h.hz, hz)))) : 99;
    return { hz, steady: near.length >= Math.max(2, recent.length * 0.7) && spread <= 5, spreadCents: spread };
  }

  /** Median pitch of the last `ms` of clear frames, if there are enough (used to save a bowl). */
  capture(tMs: number, ms = 2000, minFrames = 6): { hz: number; frames: number; spreadCents: number } | null {
    const win = this.hist.filter((h) => h.t >= tMs - ms);
    if (win.length < minFrames) return null;
    const hz = median(win.map((h) => h.hz));
    const near = win.filter((h) => Math.abs(centsBetween(h.hz, hz)) < 50);
    if (near.length < minFrames) return null;
    const refined = median(near.map((h) => h.hz));
    return { hz: refined, frames: near.length, spreadCents: Math.max(...near.map((h) => Math.abs(centsBetween(h.hz, refined)))) };
  }

  clear(): void {
    this.hist = [];
  }
}
