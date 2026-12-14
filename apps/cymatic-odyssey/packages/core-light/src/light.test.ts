import { describe, expect, it } from "vitest";
import { LIGHT, luminance } from "@clc/core-safety";
import type { LightScene } from "@clc/core-protocol";
import { frequencyHue, LightEngine, OCTAVE_LABEL, octaveColour, renderScene, wavelengthToRgb, sceneSwatch } from "./index";

const scene = (o: Partial<LightScene>): LightScene => ({ mode: "palette", colors: [], fade_ms: 1500, brightness: 1, n: 6, hz: 40, ...o });

describe("light mapping (spec 7)", () => {
  it("Octave Colour transposes into visible light and says it's a metaphor", () => {
    const a = octaveColour(440);
    expect(a.octaves).toBe(40);
    expect(a.thz).toBeCloseTo(483.785, 2); // 440 Hz × 2^40
    expect(a.nm).toBeCloseTo(619.68, 1);
    expect(a.rgb[0]).toBeGreaterThan(a.rgb[2]); // orange-red
    for (const hz of [5, 36, 174, 432, 528, 963, 2000]) {
      const o = octaveColour(hz);
      expect(o.thz).toBeGreaterThanOrEqual(400);
      expect(o.thz).toBeLessThanOrEqual(790);
    }
    expect(OCTAVE_LABEL).toMatch(/metaphor/);
    expect(wavelengthToRgb(1000)).toEqual([0, 0, 0]);
  });
  it("frequency → hue rises with frequency", () => {
    let prev = -1;
    for (let f = 5; f <= 1440; f += 5) { const h = frequencyHue(f); expect(h).toBeGreaterThan(prev); prev = h; }
  });
  it("pattern-sync lights n symmetric groups", () => {
    for (const n of [3, 4, 6, 8, 12]) {
      const N = 48, px = renderScene(scene({ mode: "pattern", n, colors: ["#ffffff"] }), N, 0);
      const shift = N / n;
      for (let i = 0; i < N; i++) expect(px[i]).toEqual(px[(i + shift) % N]);
      expect(px.filter((p) => p.r > 0).length).toBe(N / 2);
    }
  });
  it("bilateral halves and brightness", () => {
    const px = renderScene(scene({ mode: "bilateral", colors: ["#ff0000", "#0000ff"], brightness: 0.5 }), 20, 0);
    expect(px[2]).toEqual({ r: 0.5, g: 0, b: 0 });
    expect(px[15]).toEqual({ r: 0, g: 0, b: 0.5 });
  });
});

describe("light engine guard (spec 9.1)", () => {
  it("property: random scene changes every 50 ms never make more than 3 transitions per second on any pixel", () => {
    let seed = 3;
    const rand = () => ((seed = (seed * 1664525 + 1013904223) >>> 0) / 2 ** 32);
    const modes: LightScene["mode"][] = ["off", "palette", "hue", "octave", "pattern", "bilateral"];
    const N = 24, eng = new LightEngine(N);
    const series: number[][] = Array.from({ length: N }, () => []);
    for (let t = 0; t <= 20000; t += 16) {
      if (t % 50 === 0) eng.setScene(scene({ mode: modes[Math.floor(rand() * modes.length)]!, n: 2 + Math.floor(rand() * 10), hz: 5 + rand() * 1000, colors: ["#ff0000", "#00ff00", "#0000ff"].slice(0, 1 + Math.floor(rand() * 3)), fade_ms: 0 }), t);
      eng.frame(t).forEach((c, i) => series[i]!.push(luminance(c)));
    }
    for (const ys of series) {
      // count reversals of ≥10 % swings per 1 s window (same definition as the guard)
      const marks: number[] = [];
      let dir = 0, ext = ys[0]!;
      ys.forEach((y, k) => {
        if (dir >= 0) { if (y > ext) ext = y; else if (ext - y >= LIGHT.transitionThreshold) { marks.push(k * 16); dir = -1; ext = y; } }
        if (dir <= 0) { if (y < ext) ext = y; else if (y - ext >= LIGHT.transitionThreshold) { marks.push(k * 16); dir = 1; ext = y; } }
      });
      let worst = 0;
      for (const m of marks) worst = Math.max(worst, marks.filter((x) => x >= m && x < m + 1000).length);
      expect(worst).toBeLessThanOrEqual(LIGHT.maxTransitionsPerWindow);
    }
  });
  it("a scene change fades over at least 333 ms", () => {
    const eng = new LightEngine(4);
    eng.setScene(scene({ mode: "off" }), 0);
    for (let t = 0; t < 3000; t += 16) eng.frame(t);
    eng.setScene(scene({ mode: "palette", colors: ["#ffffff"], fade_ms: 0 }), 3000);
    expect(luminance(eng.frame(3016)[0]!)).toBeLessThan(0.1);
    expect(luminance(eng.frame(3000 + 340)[0]!)).toBeGreaterThan(0.5);
  });
});

describe("sceneSwatch", () => {
  it("gives the simulator three colours that match the scene", () => {
    expect(sceneSwatch({ mode: "palette", colors: ["#ff0000", "#00ff00", "#0000ff"], fade_ms: 1000, brightness: 0.3, n: 6, hz: 40 }).every((c) => /^#[0-9a-f]{6}$/.test(c))).toBe(true);
    const oct = sceneSwatch({ mode: "octave", colors: [], fade_ms: 1000, brightness: 1, n: 6, hz: 440 });
    expect(oct[0]).toBe(oct[1]); // one colour all round
    const r = parseInt(oct[0].slice(1, 3), 16), b = parseInt(oct[0].slice(5, 7), 16);
    expect(r).toBeGreaterThan(200); // 619.7 nm is orange-red
    expect(b).toBe(0);
    expect(sceneSwatch({ mode: "off", colors: [], fade_ms: 1000, brightness: 1, n: 6, hz: 40 })).toEqual(["#000000", "#000000", "#000000"]);
  });
});
