/** Bessel functions of the first kind for integer order, and the zeros of J_n and J_n′ (spec 5.3). */

/**
 * J_n(x) from the integral form J_n(x) = (1/π)∫₀^π cos(nτ − x·sinτ) dτ, by the trapezoid rule. The integrand
 * is smooth and periodic, so the rule converges exponentially: M > |x| + |n| + 25 points give ~1e-15.
 */
export function besselJ(n: number, x: number): number {
  if (n < 0) return (n % 2 === 0 ? 1 : -1) * besselJ(-n, x);
  const M = Math.ceil(Math.abs(x) + n + 30);
  const h = Math.PI / M;
  let s = 0.5 * (Math.cos(0) + Math.cos(n * Math.PI)); // τ = 0 and τ = π (sin τ = 0)
  for (let k = 1; k < M; k++) {
    const t = k * h;
    s += Math.cos(n * t - x * Math.sin(t));
  }
  return s / M;
}

/** J_n′(x) = (J_{n−1}(x) − J_{n+1}(x)) / 2 */
export const besselJp = (n: number, x: number): number => 0.5 * (besselJ(n - 1, x) - besselJ(n + 1, x));

/** J_n″(x) from Bessel's equation x²y″ + xy′ + (x² − n²)y = 0 (x > 0). */
export function besselJpp(n: number, x: number): number {
  if (Math.abs(x) < 1e-9) return n === 0 ? -0.5 : n === 2 ? 0.25 : 0;
  return -besselJp(n, x) / x - (1 - (n * n) / (x * x)) * besselJ(n, x);
}

/** Incremental root scanner: keeps the zeros found so far and where it stopped, and only scans further when asked. */
class ZeroScanner {
  readonly zeros: number[] = [];
  private a: number;
  private fa: number;
  constructor(private readonly f: (x: number) => number, private readonly df: (x: number) => number, start = 0.1) {
    this.a = start;
    this.fa = f(start);
  }
  /** zeros until there are at least `count`, or until x passes `xMax` */
  extend(count: number, xMax = Infinity): number[] {
    // consecutive zeros of J_n and J_n′ are always more than 2.5 apart, so a 0.3 step can't skip one
    const step = 0.3;
    while (this.zeros.length < count && this.a < xMax) {
      const a = this.a, b = a + step, fa = this.fa, fb = this.f(b);
      if (fa * fb < 0) this.zeros.push(this.refine(a, b, fa));
      else if (fb === 0) this.zeros.push(b);
      this.a = b;
      this.fa = fb;
    }
    return this.zeros;
  }
  private refine(lo: number, hi: number, flo: number): number {
    let x = 0.5 * (lo + hi);
    for (let i = 0; i < 80; i++) {
      const fx = this.f(x);
      if (fx === 0) return x;
      if (flo * fx < 0) hi = x;
      else { lo = x; flo = fx; }
      const d = this.df(x);
      let nx = d !== 0 ? x - fx / d : NaN;
      if (!(nx > lo && nx < hi)) nx = 0.5 * (lo + hi);
      if (Math.abs(nx - x) < 1e-13) return nx;
      x = nx;
    }
    return x;
  }
}

const scP = new Map<number, ZeroScanner>();
const scJ = new Map<number, ZeroScanner>();
const scannerP = (n: number) => {
  let s = scP.get(n);
  // j′_{n,1} > √(n(n+2)): start just below it, so the tiny values near 0 (rounding noise for large n) are never scanned
  if (!s) scP.set(n, (s = new ZeroScanner((x) => besselJp(n, x), (x) => besselJpp(n, x), n === 0 ? 0.1 : 0.99 * Math.sqrt(n * (n + 2)))));
  return s;
};
const scannerJ = (n: number) => {
  let s = scJ.get(n);
  // j_{n,1} > n
  if (!s) scJ.set(n, (s = new ZeroScanner((x) => besselJ(n, x), (x) => besselJp(n, x), Math.max(0.1, 0.99 * n))));
  return s;
};

/** m-th positive zero of J_n′ (m ≥ 1), the no-flow wall condition for bowl modes: j′₀,₁ = 3.832, j′₁,₁ = 1.841, ... */
export const besselJpZero = (n: number, m: number): number => scannerP(n).extend(m)[m - 1]!;

/** Every positive zero of J_n′ below xMax. */
export const besselJpZerosBelow = (n: number, xMax: number): number[] => scannerP(n).extend(Infinity, xMax).filter((z) => z <= xMax);

/** m-th positive zero of J_n (m ≥ 1): j₀,₁ = 2.405, j₁,₁ = 3.832, ... (clamped-membrane / plate illustrations). */
export const besselJZero = (n: number, m: number): number => scannerJ(n).extend(m)[m - 1]!;
