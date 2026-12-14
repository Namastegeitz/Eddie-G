/** Measurement helpers for the accuracy tests (spec 4.13) and the UI meters. */

/** Hann-windowed DTFT power at one frequency (complex phasor recurrence, O(N)). */
function dtftPower(wx: Float64Array, sr: number, f: number): number {
  const w = (2 * Math.PI * f) / sr;
  const cw = Math.cos(w), sw = Math.sin(w);
  let c = 1, s = 0, re = 0, im = 0;
  for (let n = 0; n < wx.length; n++) {
    re += wx[n]! * c;
    im -= wx[n]! * s;
    const c2 = c * cw - s * sw;
    s = s * cw + c * sw;
    c = c2;
    if ((n & 4095) === 4095) {
      const r = Math.hypot(c, s);
      c /= r;
      s /= r;
    }
  }
  return re * re + im * im;
}

/**
 * Frequency of the strongest tone near `approxHz`: Hann window, coarse scan of the DTFT, then golden-section
 * refinement. For a clean tone over a few seconds this is accurate to well under 0.001 Hz.
 */
export function measureFrequency(x: ArrayLike<number>, sr: number, approxHz: number, spanHz = 2): number {
  const N = x.length;
  const wx = new Float64Array(N);
  for (let n = 0; n < N; n++) wx[n] = x[n]! * (0.5 - 0.5 * Math.cos((2 * Math.PI * n) / (N - 1)));
  const bin = sr / N;
  let best = approxHz, bestP = -1;
  for (let f = Math.max(0.1, approxHz - spanHz); f <= approxHz + spanHz; f += bin / 4) {
    const p = dtftPower(wx, sr, f);
    if (p > bestP) { bestP = p; best = f; }
  }
  let a = best - bin / 2, b = best + bin / 2;
  const g = (Math.sqrt(5) - 1) / 2;
  let c = b - g * (b - a), d = a + g * (b - a);
  let fc = dtftPower(wx, sr, c), fd = dtftPower(wx, sr, d);
  while (b - a > 1e-6) {
    if (fc > fd) { b = d; d = c; fd = fc; c = b - g * (b - a); fc = dtftPower(wx, sr, c); }
    else { a = c; c = d; fc = fd; d = a + g * (b - a); fd = dtftPower(wx, sr, d); }
  }
  return (a + b) / 2;
}

/** Largest jump between neighbouring samples (a click shows up as a jump far above the waveform's slope). */
export function maxStep(x: ArrayLike<number>, from = 1, to = x.length): number {
  let m = 0;
  for (let i = Math.max(1, from); i < to; i++) m = Math.max(m, Math.abs(x[i]! - x[i - 1]!));
  return m;
}

export function peakAbs(x: ArrayLike<number>, from = 0, to = x.length): number {
  let m = 0;
  for (let i = from; i < to; i++) m = Math.max(m, Math.abs(x[i]!));
  return m;
}

export function rms(x: ArrayLike<number>, from = 0, to = x.length): number {
  let s = 0;
  for (let i = from; i < to; i++) s += x[i]! * x[i]!;
  return Math.sqrt(s / Math.max(1, to - from));
}

export const toDb = (g: number) => 20 * Math.log10(Math.max(g, 1e-12));
