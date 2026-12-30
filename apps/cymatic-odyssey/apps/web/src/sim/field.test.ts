import { describe, expect, it } from "vitest";
import { besselJpZero } from "@clc/core-physics";
import { renderCPU, sampleField, sampleFieldFast, shade, type FieldParams, type ShadeParams } from "./field";
import { FRAG } from "./shaders";

const nwave: FieldParams = { source: "nwave", N: 5, k: 23, phases: [0.3, 1.1, 2.0, 0.4, 5.1], modes: [], steep: 0.2 };
const bowl: FieldParams = {
  source: "bowl", N: 0, k: 0, phases: [], steep: 0.2,
  modes: [{ n: 6, jp: besselJpZero(6, 3), amp: 1, phase: 0.2 }, { n: 3, jp: besselJpZero(3, 4), amp: 0.6, phase: 1.3 }],
};
const SP: ShadeParams = { view: "reflect", ringAngle: 0.21, ringWidth: 0.1, focus: 0.8, kEff: 23, steep: 0.2, palette: [[1, 0.8, 0.5], [0.4, 0.8, 1], [0.7, 0.5, 1]], contrast: 1, exposure: 1 };

describe("simulator field (the shader's model)", () => {
  for (const [name, p] of [["N-wave", nwave], ["bowl modes", bowl]] as const) {
    it(`${name}: analytic gradient and Hessian match finite differences`, () => {
      const e = 1e-5;
      for (const [x, y] of [[0.21, -0.33], [-0.6, 0.12], [0.05, 0.71], [0.4, 0.4]] as const) {
        const f = sampleField(p, x, y);
        const fx1 = sampleField(p, x + e, y), fx0 = sampleField(p, x - e, y), fy1 = sampleField(p, x, y + e), fy0 = sampleField(p, x, y - e);
        const tol = (v: number) => 1e-4 * Math.max(1, Math.abs(v));
        expect(Math.abs(f.gx - (fx1.h - fx0.h) / (2 * e))).toBeLessThan(tol(f.gx));
        expect(Math.abs(f.gy - (fy1.h - fy0.h) / (2 * e))).toBeLessThan(tol(f.gy));
        expect(Math.abs(f.hxx - (fx1.gx - fx0.gx) / (2 * e))).toBeLessThan(tol(f.hxx));
        expect(Math.abs(f.hyy - (fy1.gy - fy0.gy) / (2 * e))).toBeLessThan(tol(f.hyy));
        expect(Math.abs(f.hxy - (fy1.gx - fy0.gx) / (2 * e))).toBeLessThan(tol(f.hxy));
      }
    });
  }
  it("the lookup-table version (CPU renderer, same table as the GPU) matches the exact field", () => {
    for (const [x, y] of [[0.21, -0.33], [-0.6, 0.12], [0.05, 0.71], [0.4, 0.4], [0.9, -0.1]] as const) {
      const a = sampleField(bowl, x, y), b = sampleFieldFast(bowl, x, y);
      for (const k of ["h", "gx", "gy", "hxx", "hyy", "hxy"] as const) expect(Math.abs(a[k] - b[k])).toBeLessThan(2e-3 * Math.max(1, Math.abs(a[k])));
    }
  });
  it("slope stays near the chosen steepness whatever the frequency", () => {
    for (const k of [10, 40, 160]) {
      let m = 0;
      for (let i = 0; i < 400; i++) {
        const f = sampleField({ ...nwave, k }, Math.cos(i) * 0.7, Math.sin(i * 1.3) * 0.7);
        m = Math.max(m, Math.hypot(f.gx, f.gy));
      }
      expect(m).toBeGreaterThan(0.05);
      expect(m).toBeLessThan(0.25);
    }
  });
  it("shading stays in range in both views, and a flat surface is calm", () => {
    for (const view of ["reflect", "project"] as const) {
      for (let i = 0; i < 300; i++) {
        const c = shade(sampleField(bowl, Math.cos(i) * 0.8, Math.sin(i * 0.7) * 0.8), { ...SP, view, kEff: 20 });
        for (const v of c) expect(v >= 0 && v <= 1 && Number.isFinite(v)).toBe(true);
      }
    }
    const flat = sampleField({ ...nwave, steep: 0 }, 0.3, 0.2);
    const a = shade(flat, { ...SP, view: "project" }), b = shade(sampleField({ ...nwave, steep: 0 }, -0.5, 0.1), { ...SP, view: "project" });
    expect(a).toEqual(b); // no pattern when the water is flat
  });
  it("projection mode caps contrast", () => {
    const f = sampleField(nwave, 0.12, 0.31);
    const full = shade(f, { ...SP, view: "project" }), capped = shade(f, { ...SP, view: "project", contrast: 0.6 });
    const dev = (c: number[]) => Math.max(...c.map((v) => Math.abs(v - 0.2)));
    expect(dev(capped)).toBeLessThanOrEqual(dev(full) * 0.6 + 1e-9);
  });
  it("CPU renderer draws the dish and dark outside it", () => {
    const px = renderCPU(40, 40, bowl, SP);
    expect(px[0]).toBe(8); // corner: outside the bowl
    const mid = (20 * 40 + 20) * 4;
    expect(px[mid + 3]).toBe(255);
  });
  it("the shader keeps the same formulas (spot check of shared expressions)", () => {
    for (const expr of ["hr / r + htt / (r * r)", "hrt / r - ht / (r * r)", "1.0 / max(abs(det), 0.06)", "(I * I) / (I * I + 6.0)", "max(0.0, v - 0.65) * 0.8", "exp(-pow((ang - uRingA) / uRingW, 2.0))"]) expect(FRAG).toContain(expr);
  });
});
