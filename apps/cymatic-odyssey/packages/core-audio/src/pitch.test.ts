import { describe, expect, it } from "vitest";
import { centsBetween, detectPitch, partials, pitchFrameSize, PitchTracker } from "./pitch";

const SR = 48000;
const N = pitchFrameSize(SR);
// deterministic noise so the tests never flake
function rng(seed = 1) {
  let s = seed;
  return () => ((s = (s * 1664525 + 1013904223) >>> 0) / 4294967296) * 2 - 1;
}
function tone(partials: Array<[number, number]>, noise = 0, start = 0, n = N) {
  const r = rng(7);
  const x = new Float32Array(n);
  for (let i = 0; i < n; i++) {
    const t = (start + i) / SR;
    let v = 0;
    for (const [f, a] of partials) v += a * Math.sin(2 * Math.PI * f * t + f);
    x[i] = v + noise * r();
  }
  return x;
}

describe("pitch detection (YIN)", () => {
  it("frame is about 85 ms and reaches 25 Hz", () => {
    expect(N).toBe(4096);
    expect(pitchFrameSize(44100)).toBe(4096);
    expect(pitchFrameSize(96000)).toBe(8192);
  });
  it.each([30, 40, 55.5, 110.5, 136.1, 213.4, 440, 528, 963, 1440, 1900])("finds a pure %s Hz tone within 1.5 cents", (f) => {
    const p = detectPitch(tone([[f, 0.3]], 0.01), SR)!;
    expect(p).not.toBeNull();
    expect(Math.abs(centsBetween(p.hz, f))).toBeLessThan(1.5);
    expect(p.clarity).toBeGreaterThan(0.9);
    expect(p.method).toBe("periodic");
  });
  it("reports the fundamental of a rich tone, not an overtone", () => {
    const f = 98;
    const p = detectPitch(tone([[f, 0.2], [2 * f, 0.3], [3 * f, 0.2], [4 * f, 0.15], [5 * f, 0.1]], 0.01), SR)!;
    expect(Math.abs(centsBetween(p.hz, f))).toBeLessThan(2);
  });
  it("a bowl whose second partial is louder than its fundamental still reads the fundamental", () => {
    for (const f of [98.6, 213.4, 512]) {
      const p = detectPitch(tone([[f, 0.3], [2.71 * f, 0.5], [5.2 * f, 0.1]], 0.01), SR)!;
      expect(Math.abs(centsBetween(p.hz, f))).toBeLessThan(3);
    }
  });
  it("reads a singing-bowl-like tone (strong inharmonic partial at 2.7×) at its fundamental", () => {
    const f = 213.4;
    const x = tone([[f, 0.3], [2.71 * f, 0.18], [5.2 * f, 0.05]], 0.01);
    const p = detectPitch(x, SR)!;
    expect(p.method).toBe("partials");
    expect(Math.abs(centsBetween(p.hz, f))).toBeLessThan(3);
    // and its fingerprint: the three partials, strongest first in level
    const ps = partials(x, SR);
    expect(ps.length).toBe(3);
    ps.forEach((q, i) => expect(Math.abs(centsBetween(q.hz, [f, 2.71 * f, 5.2 * f][i]!))).toBeLessThan(3));
    expect(ps[0]!.db).toBe(0);
    expect(ps[1]!.db).toBeCloseTo(20 * Math.log10(0.18 / 0.3), 0);
  });
  it("returns nothing for silence or plain noise", () => {
    expect(detectPitch(new Float32Array(N), SR)).toBeNull();
    expect(detectPitch(tone([], 0.2), SR)).toBeNull();
  });
  it("ignores a steady offset (DC) from the microphone", () => {
    const x = tone([[220, 0.2]], 0.005);
    for (let i = 0; i < x.length; i++) x[i]! += 0.3;
    expect(Math.abs(centsBetween(detectPitch(x, SR)!.hz, 220))).toBeLessThan(1);
  });
  it("is fast enough for a phone: 30 frames well under a second here", () => {
    const x = tone([[213.4, 0.3]], 0.01);
    const t0 = performance.now();
    for (let i = 0; i < 30; i++) detectPitch(x, SR);
    expect(performance.now() - t0).toBeLessThan(1000);
  });
});

describe("pitch tracker", () => {
  it("steadies the reading and captures a bowl's pitch from the last 2 s", () => {
    const tr = new PitchTracker();
    let t = 0;
    for (; t < 2500; t += 50) tr.push({ hz: 213.4 * (1 + 0.0005 * Math.sin(t)), clarity: 0.95, rms: 0.1, method: "periodic" }, t);
    tr.push({ hz: 426.8, clarity: 0.9, rms: 0.1, method: "periodic" }, t); // one octave slip
    const r = tr.reading(t)!;
    expect(Math.abs(centsBetween(r.hz, 213.4))).toBeLessThan(1);
    expect(r.steady).toBe(true);
    const c = tr.capture(t)!;
    expect(Math.abs(centsBetween(c.hz, 213.4))).toBeLessThan(0.5);
    expect(c.frames).toBeGreaterThan(30);
  });
  it("needs enough clear sound before it captures, and drops old frames", () => {
    const tr = new PitchTracker();
    tr.push({ hz: 200, clarity: 0.5, rms: 0.1, method: "periodic" }, 0); // unclear: ignored
    tr.push({ hz: 200, clarity: 0.95, rms: 0.1, method: "periodic" }, 10);
    expect(tr.capture(20)).toBeNull();
    expect(tr.reading(5000)).toBeNull();
  });
});
