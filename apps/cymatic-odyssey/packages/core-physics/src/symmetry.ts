import { besselJpZero } from "./bessel";
import { nWaveFold, nWaveLook, periodicLatticeAllowed } from "./nwave";

/** Symmetry Map (spec 6.2): the same n-fold (dihedral Dₙ) symmetry across shapes, water and plates. */
export interface StarPolygon {
  k: number;
  label: string;
  /** {n/k} with gcd > 1 draws as a compound of separate polygons */
  compound: number;
}
export interface SymmetryEntry {
  n: number;
  periodic: boolean;
  starPolygons: StarPolygon[];
  /** rose r = cos(kθ) (or |cos(kθ)|) with n petals */
  rose: { k: number; abs: boolean };
  bowlMode: { n: number; m: number; jp: number };
  /** N-wave settings that give this order, if any */
  nWave: Array<{ N: number; look: string }>;
  /** circular Chladni plate: d nodal diameters give 2d sectors (even n only) */
  chladniDiameters: number | null;
  ratios: string[];
  /** labels of the console's pattern atlas that mean this order */
  atlasLabels: string[];
}

const gcd = (a: number, b: number): number => (b ? gcd(b, a % b) : a);

export function starPolygons(n: number): StarPolygon[] {
  const out: StarPolygon[] = [];
  for (let k = 2; k < n / 2; k++) {
    const g = gcd(n, k);
    out.push({ k, compound: g, label: g > 1 ? `${g}{${n / g}/${k / g}}`.replace("/1}", "}") : `{${n}/${k}}` });
  }
  return out;
}

export function roseFor(n: number): { k: number; abs: boolean } {
  if (n % 2 === 1) return { k: n, abs: false }; // odd k: k petals
  if (n % 4 === 0) return { k: n / 2, abs: false }; // even k: 2k petals
  return { k: n / 2, abs: true }; // n = 2 (mod 4): |cos(kθ)| with k odd has 2k lobes
}

/** Visible radius of the rose in direction θ. A negative r is drawn on the opposite side: for even k that
 * gives |cos kθ| (2k petals), for odd k the petals overlap (k petals). */
export const roseRadius = (theta: number, r: { k: number; abs: boolean }): number => {
  const v = Math.cos(r.k * theta);
  return r.abs || r.k % 2 === 0 ? Math.abs(v) : Math.max(0, v);
};

const RATIOS: Record<number, string[]> = {
  4: ["single drive frequency (squares)"],
  6: ["1:2 and 2:3 two-frequency forcing (hexagons)", "6:7 forcing (superlattice)"],
  8: ["8:9 forcing (quasipattern possible)"],
  10: ["8:9 forcing (quasipattern possible)"],
  12: ["4:5 forcing (12-fold quasipattern, Edwards & Fauve 1994)"],
};
const ATLAS: Record<number, string[]> = {
  2: ["stripes"],
  3: ["hexagons/triangles"],
  4: ["squares"],
  6: ["hexagons/triangles"],
  8: ["8-fold quasipattern"],
  12: ["12-fold quasipattern"],
};

export function symmetryMap(n: number): SymmetryEntry {
  const nWave: SymmetryEntry["nWave"] = [];
  for (let N = 2; N <= 12; N++) if (nWaveFold(N) === n) nWave.push({ N, look: nWaveLook(N) });
  return {
    n,
    periodic: periodicLatticeAllowed(n),
    starPolygons: starPolygons(n),
    rose: roseFor(n),
    bowlMode: { n, m: 1, jp: besselJpZero(n, 1) },
    nWave,
    chladniDiameters: n % 2 === 0 ? n / 2 : null,
    ratios: RATIOS[n] ?? [],
    atlasLabels: ATLAS[n] ?? [],
  };
}
