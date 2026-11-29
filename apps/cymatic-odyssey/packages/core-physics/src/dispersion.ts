/** Capillary-gravity dispersion for water (spec 5.2):  ω² = (g·k + (σ/ρ)·k³) · tanh(k·h).
 * The primary Faraday response is subharmonic: the water answers at half the drive frequency. */
export const G = 9.81;
export const RHO_WATER = 1000;

/** Surface tension of clean water, N/m: σ(T) ≈ (75.6 − 0.14·T) mN/m, good to about 1 % for 0-40 °C. */
export const sigmaWater = (tempC = 20): number => (75.6 - 0.14 * tempC) / 1000;

export function omegaOf(k: number, depthM: number, sigma = sigmaWater()): number {
  return Math.sqrt((G * k + (sigma / RHO_WATER) * k ** 3) * Math.tanh(k * depthM));
}

/** Wavenumber k (1/m) for a wave frequency in Hz: bracketed bisection on log k (robust), then Newton polish. */
export function waveNumber(fWaveHz: number, depthM: number, sigma = sigmaWater()): number {
  if (!(fWaveHz > 0) || !(depthM > 0)) throw new RangeError("frequency and depth must be positive");
  const w = 2 * Math.PI * fWaveHz;
  let lo = 1e-4, hi = 1e7;
  for (let i = 0; i < 120; i++) {
    const m = Math.sqrt(lo * hi);
    if (omegaOf(m, depthM, sigma) < w) lo = m;
    else hi = m;
  }
  let k = Math.sqrt(lo * hi);
  for (let i = 0; i < 4; i++) {
    const h = k * 1e-6;
    const d = (omegaOf(k + h, depthM, sigma) - omegaOf(k - h, depthM, sigma)) / (2 * h);
    if (d > 0) k -= (omegaOf(k, depthM, sigma) - w) / d;
  }
  return k;
}

export type FaradayResponse = "subharmonic" | "harmonic";

/** Wavelength on the water (mm) for a drive frequency (Hz) and depth (mm). Label: Estimated / Simulated. */
export function wavelengthMm(fDriveHz: number, depthMm: number, opts: { tempC?: number; response?: FaradayResponse } = {}): number {
  const fWave = opts.response === "harmonic" ? fDriveHz : fDriveHz / 2;
  return (2 * Math.PI / waveNumber(fWave, depthMm / 1000, sigmaWater(opts.tempC ?? 20))) * 1000;
}
