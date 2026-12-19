import { besselJ, besselJZero } from "./bessel";

/**
 * Chladni's law (spec 5.4): f = C · (m + 2n)^p, m = nodal diameters, n = nodal circles.
 * p ≈ 2 for flat circular plates; bells and cymbals range about 1.4-2.4.
 */
export const chladniFrequency = (m: number, n: number, C: number, p = 2): number => C * Math.pow(m + 2 * n, p);

/** C from one mode you measured (frequency, its diameters and circles). */
export const fitChladniC = (fHz: number, m: number, n: number, p = 2): number => fHz / Math.pow(Math.max(1, m + 2 * n), p);

export interface ChladniMode {
  m: number;
  n: number;
  hz: number;
}

/** Every (m, n) up to the limits, lowest frequency first. */
export function chladniSeries(C: number, p = 2, maxM = 8, maxN = 4): ChladniMode[] {
  const out: ChladniMode[] = [];
  for (let m = 0; m <= maxM; m++) for (let n = 0; n <= maxN; n++) if (m + 2 * n > 0) out.push({ m, n, hz: chladniFrequency(m, n, C, p) });
  return out.sort((a, b) => a.hz - b.hz || a.m - b.m);
}

/** Square plate nodal approximation: cos(nπx/L)·cos(mπy/L) ± cos(mπx/L)·cos(nπy/L); x, y in units of L. Nodal lines where it is 0. */
export const squarePlate = (x: number, y: number, n: number, m: number, sign: 1 | -1 = 1): number =>
  Math.cos(n * Math.PI * x) * Math.cos(m * Math.PI * y) + sign * Math.cos(m * Math.PI * x) * Math.cos(n * Math.PI * y);

/** Circular-plate picture (membrane approximation, for illustration): m nodal diameters and n nodal circles inside the rim. */
export function circularPlate(rho: number, theta: number, m: number, n: number): number {
  if (rho > 1) return 0;
  return besselJ(m, besselJZero(m, n + 1) * rho) * Math.cos(m * theta);
}
