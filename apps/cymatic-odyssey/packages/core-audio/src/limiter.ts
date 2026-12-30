import { AUDIO, dbToGain, HARD_CEILING_GAIN } from "@clc/core-safety";

/**
 * Stereo-linked look-ahead peak limiter followed by the -1 dBFS hard clip (spec 4.1: every bus ends in a
 * limiter and a hard-clip guard).
 *
 * Why it can't overshoot: for each input sample k the required gain is r[k] = min(1, T/|x[k]|).
 * m[j] = min(r[j-L .. j]) over the look-ahead window, then m' = min(m, previous m' + release step) (m' ≤ m).
 * The output at time n is x[n-L] · g[n] with g[n] = mean(m'[n-L .. n]). Every m'[j] in that average has
 * n-L inside its window, so each is ≤ r[n-L], hence g[n] ≤ r[n-L] and |y| ≤ T. The average also turns the
 * gain change into an L-sample ramp, so the limiter itself doesn't click.
 */
export class PeakLimiter {
  readonly latency: number;
  private readonly T: number;
  private readonly D: number;
  private readonly bufL: Float64Array;
  private readonly bufR: Float64Array;
  private readonly mBuf: Float64Array;
  private readonly dqIdx: Int32Array;
  private readonly dqVal: Float64Array;
  private dqHead = 0;
  private dqTail = 0;
  private sum: number;
  private mPrime = 1;
  private readonly releaseStep: number;
  private n = 0;
  /** smallest gain applied so far (for meters and tests) */
  minGain = 1;
  /** samples the hard clip had to touch (should stay 0 because the limiter runs first) */
  clipped = 0;

  constructor(sampleRate: number, opts: { thresholdDb?: number; lookaheadMs?: number; releaseMs?: number } = {}) {
    this.T = dbToGain(opts.thresholdDb ?? AUDIO.limiterThresholdDbfs);
    this.latency = Math.max(1, Math.round(((opts.lookaheadMs ?? 3) / 1000) * sampleRate));
    this.D = this.latency + 1;
    this.bufL = new Float64Array(this.latency);
    this.bufR = new Float64Array(this.latency);
    this.mBuf = new Float64Array(this.D).fill(1);
    this.sum = this.D;
    this.dqIdx = new Int32Array(this.D + 1);
    this.dqVal = new Float64Array(this.D + 1);
    this.releaseStep = 1 / (((opts.releaseMs ?? 150) / 1000) * sampleRate);
  }

  /** In place. R may be the same array as L for a mono bus. */
  process(L: Float32Array, R: Float32Array, frames = L.length): void {
    const D = this.D, cap = this.dqIdx.length;
    for (let i = 0; i < frames; i++) {
      const n = this.n++;
      const xl = L[i]!, xr = R[i]!;
      const pk = Math.max(Math.abs(xl), Math.abs(xr));
      const r = pk > this.T ? this.T / pk : 1;
      const slot = n % D;
      // sliding minimum of r over the last D samples (monotonic deque)
      while (this.dqTail !== this.dqHead && this.dqVal[(this.dqTail - 1 + cap) % cap]! >= r) this.dqTail = (this.dqTail - 1 + cap) % cap;
      this.dqIdx[this.dqTail] = n;
      this.dqVal[this.dqTail] = r;
      this.dqTail = (this.dqTail + 1) % cap;
      while (this.dqIdx[this.dqHead]! <= n - D) this.dqHead = (this.dqHead + 1) % cap;
      const m = this.dqVal[this.dqHead]!;
      this.mPrime = Math.min(m, this.mPrime + this.releaseStep);
      this.sum += this.mPrime - this.mBuf[slot]!;
      this.mBuf[slot] = this.mPrime;
      const g = Math.min(1, this.sum / D);
      if (g < this.minGain) this.minGain = g;
      // the delay line is exactly L long: the slot we are about to overwrite holds x[n - L]
      const ds = n % this.latency;
      const dl = this.bufL[ds]!, dr = this.bufR[ds]!;
      this.bufL[ds] = xl;
      this.bufR[ds] = xr;
      let yl = dl * g, yr = dr * g;
      if (yl > HARD_CEILING_GAIN) { yl = HARD_CEILING_GAIN; this.clipped++; } else if (yl < -HARD_CEILING_GAIN) { yl = -HARD_CEILING_GAIN; this.clipped++; }
      if (yr > HARD_CEILING_GAIN) { yr = HARD_CEILING_GAIN; this.clipped++; } else if (yr < -HARD_CEILING_GAIN) { yr = -HARD_CEILING_GAIN; this.clipped++; }
      L[i] = yl;
      if (R !== L) R[i] = yr;
    }
  }
}
