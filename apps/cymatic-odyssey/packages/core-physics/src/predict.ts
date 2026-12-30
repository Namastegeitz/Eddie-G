import { wavelengthMm } from "./dispersion";

/** What the water might show for one or two drive tones. Always "Estimated": the model lists candidates;
 * which pattern actually wins depends on amplitude, bowl shape, meniscus, fill level, temperature and how the
 * driver couples to the bowl. Calibration on the real bowl gives the truth (spec 5.3, 5.5). */
export interface PatternPrediction {
  look: string;
  /** rotational order to expect in the pattern's Fourier spectrum, when known */
  fold: number | null;
  waterHz: number;
  wavelengthMm: number;
  /** approximate ring count across the dish, k·R/π */
  ringsAcross: number;
  experimental: boolean;
  basis: string;
  label: "Estimated";
}

export const PREDICTION_NOTE =
  "Candidates, not a promise: which pattern wins depends on amplitude, bowl shape, meniscus, fill level, temperature and how the driver couples to the bowl. Calibrating your own bowl gives the truth.";

const near = (a: number, b: number, tol = 0.012) => Math.abs(a - b) <= tol * b;

export function predictDrivePattern(driveHz: number[], opts: { depthMm?: number; diameterMm?: number } = {}): PatternPrediction | null {
  const tones = driveHz.filter((f) => f > 0).sort((a, b) => a - b);
  if (tones.length === 0) return null;
  const depth = opts.depthMm ?? 5;
  const dia = opts.diameterMm ?? 150;
  const f0 = tones[0]!;
  const lam = wavelengthMm(f0, depth);
  const base = { waterHz: f0 / 2, wavelengthMm: lam, ringsAcross: dia / lam, label: "Estimated" as const };
  if (tones.length === 1) return { ...base, look: "squares or stripes (single frequency)", fold: 4, experimental: false, basis: "single-frequency Faraday waves in a low-viscosity layer usually form squares" };
  const r = tones[tones.length - 1]! / f0;
  if (near(r, 5 / 4)) return { ...base, look: "12-fold quasipattern", fold: 12, experimental: true, basis: "4:5 two-frequency forcing (Edwards & Fauve 1994); needs a viscous, shallow layer" };
  if (near(r, 7 / 6)) return { ...base, look: "superlattice (hexagons within hexagons)", fold: 6, experimental: true, basis: "6:7 two-frequency forcing (superlattice patterns reported by Kudrolli, Pier & Gollub 1998)" };
  if (near(r, 9 / 8)) return { ...base, look: "quasipattern possible (8-, 10- or 12-fold reported)", fold: null, experimental: true, basis: "8:9 forcing, spec 5.5" };
  if (near(r, 3 / 2) || near(r, 2)) return { ...base, look: "hexagons or triangles", fold: 6, experimental: false, basis: "1:2 and 2:3 forcing favour hexagonal patterns" };
  if (near(r, 5 / 3)) return { ...base, look: "rhombic or mixed", fold: 4, experimental: true, basis: "3:5 forcing, no single dominant pattern" };
  return { ...base, look: "quasi-periodic, drifting", fold: null, experimental: true, basis: "no known locking ratio" };
}
