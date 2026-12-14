/**
 * N-wave superposition (spec 5.6b): ψ = Σ_j cos(k(x·cosθ_j + y·sinθ_j) + φ_j), θ_j = 2πj/N.
 * N = 2 stripes, 3 hexagons, 4 squares; 5, 7, 8, 10, 12 quasicrystals.
 */
export const nWaveAngles = (N: number): number[] => Array.from({ length: N }, (_, j) => (2 * Math.PI * j) / N);

export function nWave(x: number, y: number, k: number, N: number, phases?: ArrayLike<number>): number {
  let s = 0;
  for (let j = 0; j < N; j++) {
    const t = (2 * Math.PI * j) / N;
    s += Math.cos(k * (x * Math.cos(t) + y * Math.sin(t)) + (phases?.[j] ?? 0));
  }
  return s;
}

/**
 * Rotational order of an N-wave pattern. Standing waves contain ±k, so the spectrum is symmetric under 180°:
 * an even N gives N-fold, an odd N gives 2N-fold (3 → hexagons, 5 → 10-fold).
 */
export const nWaveFold = (N: number): number => (N % 2 === 0 ? N : 2 * N);

/** Crystallographic restriction: a periodic 2D lattice can only have 1-, 2-, 3-, 4- or 6-fold rotational symmetry. */
export const periodicLatticeAllowed = (n: number): boolean => [1, 2, 3, 4, 6].includes(n);

export function nWaveLook(N: number): string {
  const fold = nWaveFold(N);
  if (N === 2) return "stripes";
  if (fold === 4) return "squares";
  if (fold === 6) return "hexagons";
  return `${fold}-fold quasicrystal`;
}
