import { describe, expect, it } from "vitest";
import {
  besselJ, besselJp, besselJpZero, besselJZero, bowlCandidates, chladniFrequency, chladniSeries, circularPlate, fitChladniC, modeDriveHz,
  nWave, nWaveFold, nWaveLook, periodicLatticeAllowed, radialProfile, roseFor, roseRadius, squarePlate, starPolygons, symmetryMap, wavelengthMm,
} from "./index";

describe("Bessel functions", () => {
  it("matches reference values of J_n(x) to 1e-10", () => {
    // reference values from scipy.special.jv
    expect(besselJ(0, 1)).toBeCloseTo(0.7651976865579666, 10);
    expect(besselJ(1, 2.5)).toBeCloseTo(0.4970941024642741, 10);
    expect(besselJ(5, 10)).toBeCloseTo(-0.2340615281867936, 10);
    expect(besselJ(12, 30)).toBeCloseTo(0.14825335109966004, 10);
    expect(besselJ(0, 0)).toBe(1);
    expect(besselJ(-3, 2)).toBeCloseTo(-besselJ(3, 2), 14);
  });
  it("spec 5.3 fixtures: zeros of J_n′ exact to 3 decimals", () => {
    const fixtures: Array<[number, number]> = [[0, 3.832], [1, 1.841], [2, 3.054], [3, 4.201], [4, 5.318], [5, 6.416], [6, 7.501], [8, 9.647], [12, 13.879]];
    for (const [n, z] of fixtures) expect(besselJpZero(n, 1).toFixed(3), `j'_${n},1`).toBe(z.toFixed(3));
  });
  it("zeros really are zeros, in order", () => {
    for (const n of [0, 1, 3, 7]) {
      let prev = 0;
      for (let m = 1; m <= 6; m++) {
        const z = besselJpZero(n, m);
        expect(Math.abs(besselJp(n, z))).toBeLessThan(1e-12);
        expect(z).toBeGreaterThan(m === 1 ? Math.sqrt(n * (n + 2)) : prev + 2.5);
        prev = z;
      }
    }
    expect(besselJZero(0, 1)).toBeCloseTo(2.404825557695773, 10);
    expect(besselJZero(1, 1)).toBeCloseTo(3.831705970207512, 10);
  });
});

describe("bowl modes (spec 5.3)", () => {
  const bowl = { radiusMm: 75, depthMm: 5 };
  it("lists candidates whose k is within tolerance, closest first, with consistent resonant frequencies", () => {
    const { k, ringsAcross, candidates } = bowlCandidates(40, bowl);
    expect(candidates.length).toBeGreaterThan(3);
    for (let i = 0; i < candidates.length; i++) {
      const c = candidates[i]!;
      expect(c.relErr).toBeLessThanOrEqual(0.03);
      if (i) expect(c.relErr).toBeGreaterThanOrEqual(candidates[i - 1]!.relErr);
      // the resonant drive frequency of a candidate is close to the drive we asked for
      expect(Math.abs(c.driveHz - 40) / 40).toBeLessThan(0.08);
    }
    expect(ringsAcross).toBeCloseTo((k * 0.075) / Math.PI, 9);
    expect(ringsAcross).toBeCloseTo(150 / wavelengthMm(40, 5) / 2 * 2, 6);
  });
  it("finds candidates even for a large bowl at 200 Hz (rings near 80)", () => {
    const { candidates, ringsAcross } = bowlCandidates(200, { radiusMm: 150, depthMm: 5 });
    expect(ringsAcross).toBeGreaterThan(70);
    expect(candidates.length).toBeGreaterThan(10);
  });
  it("a mode is exactly resonant at its own drive frequency", () => {
    const f = modeDriveHz(6, 3, bowl);
    const { candidates } = bowlCandidates(f, bowl);
    expect(candidates[0]!.n).toBe(6);
    expect(candidates[0]!.m).toBe(3);
    expect(candidates[0]!.relErr).toBeLessThan(1e-6);
  });
  it("radial profile carries J, J′ and J″ for the simulator", () => {
    const jp = besselJpZero(4, 2);
    const t = radialProfile(4, jp, 257);
    expect(t[256 * 4 + 1]!).toBeCloseTo(0, 9); // no-flow wall: dJ/dρ = 0 at the rim
    expect(t[128 * 4]!).toBeCloseTo(besselJ(4, jp * 0.5), 6);
  });
});

describe("Chladni (spec 5.4)", () => {
  it("f = C·(m + 2n)^p, C fitted from one mode", () => {
    const C = fitChladniC(400, 2, 1); // (2 + 2)² = 16 → C = 25
    expect(C).toBe(25);
    expect(chladniFrequency(4, 1, C)).toBe(25 * 36);
    const s = chladniSeries(C, 2, 4, 2);
    for (let i = 1; i < s.length; i++) expect(s[i]!.hz).toBeGreaterThanOrEqual(s[i - 1]!.hz);
  });
  it("square-plate nodal lines are symmetric under swapping x and y", () => {
    for (const [x, y] of [[0.1, 0.7], [0.33, 0.2]] as const) {
      expect(squarePlate(x, y, 3, 1, 1)).toBeCloseTo(squarePlate(y, x, 3, 1, 1), 12);
      expect(squarePlate(x, y, 3, 1, -1)).toBeCloseTo(-squarePlate(y, x, 3, 1, -1), 12);
    }
  });
  it("circular plate picture has m nodal diameters (2m sign changes around a circle)", () => {
    let changes = 0, prev = circularPlate(0.5, 0.001, 3, 1);
    for (let i = 1; i <= 720; i++) {
      const v = circularPlate(0.5, 0.001 + (i * 2 * Math.PI) / 720, 3, 1);
      if (v * prev < 0) changes++;
      prev = v;
    }
    expect(changes).toBe(6);
  });
});

describe("N-wave superposition and symmetry (spec 5.6, 6.2)", () => {
  const rot = (x: number, y: number, a: number) => [x * Math.cos(a) - y * Math.sin(a), x * Math.sin(a) + y * Math.cos(a)] as const;
  it("an N-wave pattern repeats every 360°/fold", () => {
    for (const N of [2, 3, 4, 5, 6, 7, 8, 10, 12]) {
      const fold = nWaveFold(N);
      for (const [x, y] of [[0.31, 0.12], [-0.5, 0.77], [1.3, -0.2]] as const) {
        const [xr, yr] = rot(x, y, (2 * Math.PI) / fold);
        expect(nWave(xr, yr, 9, N), `N=${N}`).toBeCloseTo(nWave(x, y, 9, N), 9);
      }
    }
    expect(nWaveLook(2)).toBe("stripes");
    expect(nWaveLook(3)).toBe("hexagons");
    expect(nWaveLook(4)).toBe("squares");
    expect(nWaveLook(5)).toBe("10-fold quasicrystal");
    expect(nWaveLook(12)).toBe("12-fold quasicrystal");
  });
  it("crystallographic restriction: only 1, 2, 3, 4, 6 tile periodically", () => {
    expect([1, 2, 3, 4, 5, 6, 7, 8, 10, 12].filter(periodicLatticeAllowed)).toEqual([1, 2, 3, 4, 6]);
  });
  it("star polygons and roses for each order", () => {
    expect(starPolygons(5).map((s) => s.label)).toEqual(["{5/2}"]);
    expect(starPolygons(6).map((s) => s.label)).toEqual(["2{3}"]);
    expect(starPolygons(8).map((s) => s.label)).toEqual(["2{4}", "{8/3}"]);
    expect(starPolygons(4)).toEqual([]);
    for (let n = 2; n <= 12; n++) {
      // count petals: maxima of the rose radius around the circle
      const r = roseFor(n);
      let petals = 0;
      const M = 3600;
      for (let i = 0; i < M; i++) {
        const a = roseRadius((2 * Math.PI * (i - 1)) / M, r), b = roseRadius((2 * Math.PI * i) / M, r), c = roseRadius((2 * Math.PI * (i + 1)) / M, r);
        if (b > a && b >= c && b > 0.5) petals++;
      }
      expect(petals, `rose for n=${n}`).toBe(n);
    }
  });
  it("Symmetry Map entries", () => {
    const s12 = symmetryMap(12);
    expect(s12.periodic).toBe(false);
    expect(s12.nWave.map((x) => x.N)).toEqual([6, 12].filter((N) => nWaveFold(N) === 12));
    expect(s12.chladniDiameters).toBe(6);
    expect(s12.bowlMode.jp.toFixed(3)).toBe("13.879");
    expect(symmetryMap(5).chladniDiameters).toBeNull();
    expect(symmetryMap(6).atlasLabels).toContain("hexagons/triangles");
  });
});
