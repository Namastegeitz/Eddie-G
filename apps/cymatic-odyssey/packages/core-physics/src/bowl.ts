import { besselJ, besselJp, besselJpp, besselJpZero, besselJpZerosBelow } from "./bessel";
import { omegaOf, sigmaWater, waveNumber, type FaradayResponse } from "./dispersion";

/**
 * Bowl modes of a circular container (spec 5.3):
 *   η(r, θ, t) = Σ A_nm · J_n(k_nm·r) · cos(nθ + φ) · cos(ωt),  k_nm = j′_{n,m} / R  (no-flow wall).
 * The angular order n is the number of petals (an n-fold star); m counts the rings.
 */
export interface BowlMode {
  n: number;
  m: number;
  /** j′_{n,m} */
  jp: number;
  /** k_nm in 1/m */
  k: number;
  /** relative distance between this mode's k and the drive's k */
  relErr: number;
  /** drive frequency (Hz) at which this mode is exactly resonant */
  driveHz: number;
}

export interface BowlOptions {
  radiusMm: number;
  depthMm: number;
  tempC?: number;
  response?: FaradayResponse;
  maxN?: number;
  maxM?: number;
  /** relative k tolerance for a candidate (default 3 %) */
  tolerance?: number;
}

/** Drive frequency (Hz) at which mode (n, m) is resonant in a bowl of this radius and depth. */
export function modeDriveHz(n: number, m: number, o: Pick<BowlOptions, "radiusMm" | "depthMm" | "tempC" | "response">): number {
  const k = besselJpZero(n, m) / (o.radiusMm / 1000);
  const fWave = omegaOf(k, o.depthMm / 1000, sigmaWater(o.tempC ?? 20)) / (2 * Math.PI);
  return o.response === "harmonic" ? fWave : 2 * fWave;
}

/** Candidate (n, m) patterns for a drive frequency, closest first. These are candidates, not a promise. */
export function bowlCandidates(driveHz: number, o: BowlOptions): { k: number; ringsAcross: number; candidates: BowlMode[] } {
  const R = o.radiusMm / 1000;
  const fWave = o.response === "harmonic" ? driveHz : driveHz / 2;
  const k = waveNumber(fWave, o.depthMm / 1000, sigmaWater(o.tempC ?? 20));
  const tol = o.tolerance ?? 0.03;
  const out: BowlMode[] = [];
  for (let n = 0; n <= (o.maxN ?? 12); n++) {
    const zs = besselJpZerosBelow(n, k * R * (1 + tol));
    zs.forEach((jp, i) => {
      const m = i + 1;
      if (o.maxM !== undefined && m > o.maxM) return;
      const km = jp / R;
      const relErr = Math.abs(km - k) / k;
      if (relErr <= tol) out.push({ n, m, jp, k: km, relErr, driveHz: modeDriveHz(n, m, o) });
    });
  }
  out.sort((a, b) => a.relErr - b.relErr);
  return { k, ringsAcross: (k * R) / Math.PI, candidates: out };
}

/** Normalized mode shape at radius ρ = r/R (0..1): J_n(j′·ρ)·cos(nθ + φ). */
export const modeShape = (n: number, jp: number, rho: number, theta: number, phase = 0): number =>
  besselJ(n, jp * rho) * Math.cos(n * theta + phase);

/** Radial profile and its first two derivatives (with respect to ρ) for the simulator's lookup table. */
export function radialProfile(n: number, jp: number, samples: number): Float32Array {
  const out = new Float32Array(samples * 4);
  for (let i = 0; i < samples; i++) {
    const rho = i / (samples - 1);
    const x = jp * rho;
    out[i * 4] = besselJ(n, x);
    out[i * 4 + 1] = jp * besselJp(n, x);
    out[i * 4 + 2] = jp * jp * besselJpp(n, x);
    out[i * 4 + 3] = 1;
  }
  return out;
}
