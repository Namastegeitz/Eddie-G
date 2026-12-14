import { describe, expect, it } from "vitest";
import { AUDIO, dbToGain, HARD_CEILING_GAIN, MASTER_DEFAULT_GAIN } from "@clc/core-safety";
import {
  beatRates, chordLayers, chordName, convergence, etFrequency, gateEdgeSeconds, headphoneTrials, layer, maxStep, measureFrequency,
  noteOf, normalizeStack, PeakLimiter, peakAbs, PRESETS, rms, scoreHeadphoneCheck, toDb,
} from "./index";
import { renderStack, seg } from "./testing";

const SR = 48000;
const TOL = 0.01; // spec 4.13: each channel within ±0.01 Hz

describe("frequency accuracy (spec 4.13)", () => {
  it("a pure tone is within ±0.01 Hz", () => {
    const r = renderStack([layer("A", { carrierHz: 440, gain: 0.8 })], 8);
    expect(Math.abs(measureFrequency(seg(r.L, SR, 3, 8), SR, 440) - 440)).toBeLessThan(TOL);
  });
  it("binaural: L = carrier − Δ/2 and R = carrier + Δ/2, each within ±0.01 Hz, Δ exact", () => {
    const r = renderStack([layer("B", { mode: "binaural", carrierHz: 200, beatHz: 6, gain: 0.8 })], 9);
    const fl = measureFrequency(seg(r.L, SR, 3, 9), SR, 197);
    const fr = measureFrequency(seg(r.R, SR, 3, 9), SR, 203);
    expect(Math.abs(fl - 197)).toBeLessThan(TOL);
    expect(Math.abs(fr - 203)).toBeLessThan(TOL);
    expect(Math.abs(fr - fl - 6)).toBeLessThan(1e-3);
  });
  it("stacked binaural layers keep their own beats (6 Hz on 200, 10 Hz on 400)", () => {
    const r = renderStack([
      layer("a", { mode: "binaural", carrierHz: 200, beatHz: 6, gain: 0.5 }),
      layer("b", { mode: "binaural", carrierHz: 400, beatHz: 10, gain: 0.4 }),
    ], 8);
    expect(Math.abs(measureFrequency(seg(r.L, SR, 3, 8), SR, 395, 1) - 395)).toBeLessThan(TOL);
    expect(Math.abs(measureFrequency(seg(r.R, SR, 3, 8), SR, 405, 1) - 405)).toBeLessThan(TOL);
  });
  it("monaural: both tones in both channels", () => {
    const r = renderStack([layer("M", { mode: "monaural", carrierHz: 200, beatHz: 6, gain: 0.8 })], 8);
    for (const ch of [r.L, r.R]) {
      expect(Math.abs(measureFrequency(seg(ch, SR, 3, 8), SR, 197, 1) - 197)).toBeLessThan(TOL);
      expect(Math.abs(measureFrequency(seg(ch, SR, 3, 8), SR, 203, 1) - 203)).toBeLessThan(TOL);
    }
  });
  it("a drive tone on the DRIVE bus is within ±0.01 Hz", () => {
    const r = renderStack([layer("D", { bus: "drive", carrierHz: 36, gain: 0.8 })], 10);
    expect(Math.abs(measureFrequency(seg(r.D, SR, 3, 10), SR, 36, 1) - 36)).toBeLessThan(TOL);
    expect(peakAbs(r.L)).toBe(0); // drive-only layer stays off the listen bus
  });
});

describe("no clicks (spec 4.13)", () => {
  const slopeBound = (peak: number, fmax: number) => peak * ((2 * Math.PI * fmax) / SR) * 1.05 + 1e-6;

  it("a glide from 100 to 400 Hz is phase-continuous", () => {
    const r = renderStack([layer("G", { carrierHz: 100, gain: 0.8, glide: { targetHz: 400, durationS: 2, curve: "exponential" } })], 5);
    const pk = peakAbs(r.L, 3 * SR, 5 * SR);
    expect(maxStep(r.L)).toBeLessThan(slopeBound(pk, 400));
    expect(Math.abs(measureFrequency(seg(r.L, SR, 2.5, 5), SR, 400, 1) - 400)).toBeLessThan(TOL);
  });
  it("frequency, gain, pan, mute and mode changes mid-stream don't click", () => {
    let l = layer("X", { carrierHz: 300, gain: 0.7 });
    const upd = (over: object) => (b: import("./dsp").ToneBank) => {
      l = { ...l, ...over };
      b.setStack(normalizeStack([l], { headphonesOk: true }).layers);
    };
    const r = renderStack([l], 6, {
      events: [
        { at: 2.5, run: upd({ carrierHz: 420 }) },
        { at: 3.0, run: upd({ gain: 0.2 }) },
        { at: 3.3, run: upd({ pan: -1 }) },
        { at: 3.6, run: upd({ mute: true }) },
        { at: 3.9, run: upd({ mute: false }) },
        { at: 4.2, run: upd({ mode: "monaural", beatHz: 5 }) },
        { at: 4.8, run: upd({ waveform: "triangle" }) },
      ],
    });
    const pk = Math.max(peakAbs(r.L, 2 * SR, 2.4 * SR), peakAbs(r.R, 2 * SR, 2.4 * SR));
    expect(maxStep(r.L, 2.4 * SR)).toBeLessThan(slopeBound(pk, 430));
    expect(maxStep(r.R, 2.4 * SR)).toBeLessThan(slopeBound(pk, 430));
  });
  it("isochronic gates have edges of at least 5 ms and don't click", () => {
    for (let rate = AUDIO.isochronicRateHz[0]; rate <= AUDIO.isochronicRateHz[1]; rate += 0.5)
      for (const duty of [0.4, 0.5, 0.6]) {
        const e = gateEdgeSeconds(rate, duty);
        expect(e).toBeGreaterThanOrEqual(AUDIO.minGateEdgeS - 1e-12);
        expect(2 * e).toBeLessThanOrEqual(duty / rate + 1e-12);
      }
    const r = renderStack([layer("I", { mode: "isochronic", carrierHz: 300, beatHz: 10, duty: 0.5, gain: 0.8 })], 5);
    const pk = peakAbs(r.L, 3 * SR, 5 * SR);
    const edge = gateEdgeSeconds(10, 0.5);
    const bound = pk * ((2 * Math.PI * 300) / SR + Math.PI / (2 * edge * SR)) * 1.05;
    expect(maxStep(r.L)).toBeLessThan(bound);
    // about half of each cycle is silent (duty 0.5)
    const x = seg(r.L, SR, 3, 5);
    let quiet = 0;
    const W = 48; // 1 ms windows
    for (let i = 0; i + W <= x.length; i += W) if (rms(x, i, i + W) < 0.02 * pk) quiet++;
    expect(quiet / Math.floor(x.length / W)).toBeGreaterThan(0.4);
    expect(quiet / Math.floor(x.length / W)).toBeLessThan(0.6);
  });
});

describe("limiter and ceiling (spec 4.13)", () => {
  it("8 hot soft-square layers at the loudest master never pass -1 dBFS, and the limiter catches them first", () => {
    const hot = [40, 55, 70, 85, 100, 130, 160, 190].map((f, i) => layer(`H${i}`, { carrierHz: f, waveform: "soft-square", gain: 1, bus: "both" }));
    const r = renderStack(hot, 4, { master: 1 });
    for (const ch of [r.L, r.R, r.D]) expect(peakAbs(ch)).toBeLessThanOrEqual(HARD_CEILING_GAIN);
    expect(peakAbs(r.L)).toBeLessThanOrEqual(dbToGain(AUDIO.limiterThresholdDbfs) + 1e-6);
    expect(r.bank.status().clipped).toBe(0);
    expect(r.bank.status().listenMinGain).toBeLessThan(1);
  });
  it("property: random spiky signals never come out above the threshold (400 sequences)", () => {
    let seed = 7;
    const rand = () => ((seed = (seed * 1664525 + 1013904223) >>> 0) / 2 ** 32);
    const T = dbToGain(AUDIO.limiterThresholdDbfs);
    for (let k = 0; k < 400; k++) {
      const lim = new PeakLimiter(SR);
      const N = 2048;
      const L = new Float32Array(N), R = new Float32Array(N);
      for (let i = 0; i < N; i++) {
        L[i] = (rand() * 2 - 1) * (rand() < 0.02 ? 20 * rand() : rand());
        R[i] = (rand() * 2 - 1) * (rand() < 0.02 ? 20 * rand() : rand());
      }
      for (let i = 0; i < N; i += 128) lim.process(L.subarray(i, i + 128), R.subarray(i, i + 128), 128);
      expect(Math.max(peakAbs(L), peakAbs(R))).toBeLessThanOrEqual(T + 1e-6);
      expect(lim.clipped).toBe(0);
    }
  });
});

describe("fades and master (spec 4.1, 9.2)", () => {
  const level = (x: Float32Array, t: number) => rms(x, Math.round((t - 0.05) * SR), Math.round((t + 0.05) * SR)) * Math.SQRT2;
  it("starts at -18 dBFS and fades in over 2 s", () => {
    const r = renderStack([layer("A", { carrierHz: 440, gain: 1, pan: -1 })], 4);
    const full = level(r.L, 3.5);
    expect(Math.abs(toDb(full) - toDb(MASTER_DEFAULT_GAIN))).toBeLessThan(0.2);
    expect(level(r.L, 1.0) / full).toBeGreaterThan(0.4);
    expect(level(r.L, 1.0) / full).toBeLessThan(0.6);
    expect(level(r.L, 0.3) / full).toBeLessThan(0.25);
  });
  it("Stop fades out over 3 s; FADE ALL over 2 s", () => {
    const stop = renderStack([layer("A", { carrierHz: 440, gain: 1, pan: -1 })], 7, { events: [{ at: 3, run: (b) => b.stop() }] });
    const full = level(stop.L, 2.8);
    expect(level(stop.L, 4.5) / full).toBeGreaterThan(0.4);
    expect(level(stop.L, 4.5) / full).toBeLessThan(0.6);
    expect(level(stop.L, 6.2)).toBeLessThan(1e-4);
    expect(stop.bank.status().running).toBe(false);
    const fa = renderStack([layer("A", { carrierHz: 440, gain: 1, pan: -1 })], 6, { events: [{ at: 3, run: (b) => b.fadeAll(2000) }] });
    expect(level(fa.L, 4.0) / full).toBeGreaterThan(0.4);
    expect(level(fa.L, 5.2)).toBeLessThan(1e-4);
  });
  it("a shorter requested fade is lengthened to the minimum", () => {
    const r = renderStack([layer("A", { carrierHz: 440, gain: 1, pan: -1 })], 3, { fadeS: 0.1 });
    expect(level(r.L, 1.0) / level(r.L, 2.8)).toBeLessThan(0.6);
  });
  it("the master can't be raised above -6 dBFS", () => {
    const r = renderStack([layer("A", { carrierHz: 440, gain: 1, pan: -1 })], 4, { master: 1 });
    expect(toDb(level(r.L, 3.5))).toBeLessThan(-5.8);
  });
});

describe("drive bus safety (spec 9.1, 9.2)", () => {
  const amp = (x: Float32Array, f: number) => {
    // amplitude of one tone from the DTFT at its frequency (Hann window, coherent gain 0.5)
    let re = 0, im = 0;
    const N = x.length;
    for (let n = 0; n < N; n++) {
      const w = 0.5 - 0.5 * Math.cos((2 * Math.PI * n) / (N - 1));
      re += w * x[n]! * Math.cos((2 * Math.PI * f * n) / SR);
      im += w * x[n]! * Math.sin((2 * Math.PI * f * n) / SR);
    }
    return (2 * Math.hypot(re, im)) / (N * 0.5);
  };
  it("two drive tones that beat in 3-60 Hz: the weaker one plays at 10 %", () => {
    const r = renderStack([layer("a", { bus: "drive", carrierHz: 40, gain: 0.6 }), layer("b", { bus: "drive", carrierHz: 50, gain: 0.5 })], 5);
    const x = seg(r.D, SR, 2.5, 5);
    expect(amp(x, 50) / amp(x, 40)).toBeCloseTo(0.1, 2);
    expect(r.bank.status().driveLimited).toBe(true);
  });
  it("Lab mode plays both at their set levels", () => {
    const r = renderStack([layer("a", { bus: "drive", carrierHz: 40, gain: 0.6 }), layer("b", { bus: "drive", carrierHz: 50, gain: 0.5 })], 5, { lab: true });
    const x = seg(r.D, SR, 2.5, 5);
    expect(amp(x, 50) / amp(x, 40)).toBeCloseTo(0.5 / 0.6, 2);
    expect(r.bank.status().driveLimited).toBe(false);
  });
  it("the guard follows a glide live: a beat that enters the band is turned down", () => {
    const r = renderStack([
      layer("a", { bus: "drive", carrierHz: 40, gain: 0.6 }),
      layer("b", { bus: "drive", carrierHz: 170, gain: 0.5, glide: { targetHz: 50, durationS: 1.5, curve: "linear" } }),
    ], 5);
    expect(r.bank.status().driveLimited).toBe(true);
    const x = seg(r.D, SR, 3, 5);
    expect(amp(x, 50) / amp(x, 40)).toBeLessThan(0.12);
  });
  it("low drive frequencies are capped (5 Hz plays at 25 %)", () => {
    const lo = renderStack([layer("a", { bus: "drive", carrierHz: 5, gain: 0.8 })], 6);
    const hi = renderStack([layer("a", { bus: "drive", carrierHz: 40, gain: 0.8 })], 6);
    expect(peakAbs(lo.D, 3 * SR) / peakAbs(hi.D, 3 * SR)).toBeCloseTo(0.25, 2);
  });
  it("isochronic pulses on the drive bus are slowed to 3 per second", () => {
    const { layers, warnings } = normalizeStack([layer("i", { bus: "drive", mode: "isochronic", carrierHz: 40, beatHz: 10 })], { headphonesOk: true });
    expect(layers[0]!.driveRateHz).toBe(3);
    expect(warnings.join(" ")).toMatch(/slowed to 3 Hz/);
  });
  it("binaural and bilateral layers never reach the drive bus", () => {
    const r = renderStack([layer("b", { bus: "drive", mode: "binaural", carrierHz: 200, beatHz: 6, gain: 0.8 })], 3);
    expect(peakAbs(r.D)).toBe(0);
    expect(r.warnings.join(" ")).toMatch(/listen bus/);
  });
});

describe("Headphone Check gating (spec 4.12)", () => {
  it("binaural and hemispheric layers are silent until the check passes", () => {
    const off = renderStack([layer("b", { mode: "binaural", carrierHz: 200, beatHz: 6, gain: 0.8 })], 3, { headphonesOk: false });
    expect(peakAbs(off.L) + peakAbs(off.R)).toBe(0);
    expect(off.warnings.join(" ")).toMatch(/Headphone Check/);
    const pure = renderStack([layer("p", { carrierHz: 300, gain: 0.8 })], 3, { headphonesOk: false });
    expect(peakAbs(pure.L)).toBeGreaterThan(0);
  });
  it("scores answers: pass, swapped, mono/speaker, missed", () => {
    const t = headphoneTrials(() => 0.2);
    expect(t).toEqual(["L", "R"]);
    expect(scoreHeadphoneCheck(t, ["L", "R"]).result).toBe("pass");
    expect(scoreHeadphoneCheck(t, ["R", "L"]).result).toBe("swapped");
    expect(scoreHeadphoneCheck(t, ["both", "R"]).result).toBe("same");
    expect(scoreHeadphoneCheck(t, ["L", "none"]).result).toBe("missed");
  });
  it("the cue plays on one side only, before Start", () => {
    const r = renderStack([], 1.2, { events: [{ at: 0.1, run: (b) => { b.stop(0); b.handle({ type: "cue", side: "R" }); } }] });
    expect(peakAbs(r.L)).toBe(0);
    expect(peakAbs(r.R)).toBeGreaterThan(0.05);
  });
});

describe("Hemispheric Alternation suite (spec 4.6)", () => {
  it("a. Ear Swap moves the offset to the other ear, with an equal-power crossfade", () => {
    const r = renderStack([layer("s", { mode: "binaural", carrierHz: 200, beatHz: 6, gain: 0.8, earSwap: { periodS: 4, crossfadeS: 1 } })], 8);
    expect(Math.abs(measureFrequency(seg(r.L, SR, 2.2, 3.9), SR, 197, 1) - 197)).toBeLessThan(0.05);
    expect(Math.abs(measureFrequency(seg(r.L, SR, 5.2, 7.9), SR, 203, 1) - 203)).toBeLessThan(0.05);
    // mid-crossfade each ear hears both tones, which beat at 6 Hz: measure power over whole beat periods
    const W = SR / 6;
    const levels: number[] = [];
    for (let a = 3.5 * SR; a + W <= 5.5 * SR; a += W) levels.push(toDb(rms(r.L, Math.round(a), Math.round(a + W))));
    expect(Math.max(...levels) - Math.min(...levels)).toBeLessThan(0.5);
  });
  it("b. Bilateral Pulse plays one side at a time, alternating, both sides equally", () => {
    const r = renderStack([layer("p", { mode: "bilateral", carrierHz: 330, beatHz: 1, gain: 0.8 })], 6);
    for (let i = 2 * SR; i < 6 * SR; i++) expect(Math.min(Math.abs(r.L[i]!), Math.abs(r.R[i]!))).toBe(0);
    expect(Math.abs(toDb(rms(r.L, 2 * SR, 6 * SR)) - toDb(rms(r.R, 2 * SR, 6 * SR)))).toBeLessThan(0.5);
  });
  it("c. Rotating Field keeps equal power while it moves (stereo fallback)", () => {
    const r = renderStack([layer("r", { carrierHz: 220, gain: 0.8, rotateHz: 0.2 })], 8);
    const pw: number[] = [];
    for (let t = 2.5; t < 7.5; t += 0.25) {
      const a = Math.round(t * SR), b = Math.round((t + 0.05) * SR);
      pw.push(toDb(rms(r.L, a, b) ** 2 + rms(r.R, a, b) ** 2));
    }
    expect(Math.max(...pw) - Math.min(...pw)).toBeLessThan(0.3);
    expect(Math.abs(toDb(rms(r.L, 2.5 * SR, 7.5 * SR)) - toDb(rms(r.R, 2.5 * SR, 7.5 * SR)))).toBeLessThan(1.5);
  });
  it("d. Split → Convergence glides both sides to unison", () => {
    const r = renderStack(convergence(220, 0.05), 7);
    // after the 3 s glide every layer is at 220 Hz
    expect(Math.abs(measureFrequency(seg(r.L, SR, 4, 7), SR, 220, 3) - 220)).toBeLessThan(TOL);
    expect(Math.abs(measureFrequency(seg(r.R, SR, 4, 7), SR, 220, 3) - 220)).toBeLessThan(TOL);
    expect(peakAbs(r.D)).toBe(0);
  });
});

describe("Ratio Composer and reference pitch (spec 4.7, 4.8)", () => {
  it("equal temperament from A4", () => {
    expect(etFrequency(69)).toBe(440);
    expect(etFrequency(60)).toBeCloseTo(261.6256, 3);
    expect(etFrequency(60, 432)).toBeCloseTo(256.8687, 3);
    expect(noteOf(261.63).name).toBe("C4");
  });
  it("names chords from just ratios", () => {
    expect(chordName([261.63, 261.63 * 1.25, 261.63 * 1.5])).toBe("C4 major triad");
    expect(chordName([220, 220 * 1.2, 330])).toBe("A3 minor triad");
    expect(chordName([200, 300])).toMatch(/perfect fifth/);
  });
  it("finds beats between near-unison partials", () => {
    const b = beatRates([200, 301]);
    expect(b.some((x) => x.n === 3 && x.m === 2 && Math.abs(x.hz - 2) < 1e-9)).toBe(true);
  });
  it("ratio-locked chord layers follow their root", () => {
    const ls = chordLayers(200, [{ p: 5, q: 4 }, { p: 3, q: 2 }], "listen");
    ls[0]!.carrierHz = 240;
    const { layers } = normalizeStack(ls, { headphonesOk: true });
    expect(layers.map((l) => Math.round(l.carrierHz))).toEqual([240, 300, 360]);
  });
});

describe("stack rules (spec 4.2)", () => {
  it("clamps ranges by bus and caps at 8 layers", () => {
    const many = Array.from({ length: 10 }, (_, i) => layer(`L${i}`, { carrierHz: 5000 }));
    const { layers, warnings } = normalizeStack(many, { headphonesOk: true });
    expect(layers).toHaveLength(8);
    expect(layers[0]!.carrierHz).toBe(AUDIO.listenHz[1]);
    expect(normalizeStack([layer("d", { bus: "drive", carrierHz: 3000 })], { headphonesOk: true }).layers[0]!.carrierHz).toBe(1440);
    expect(warnings.join(" ")).toMatch(/Only 8 layers/);
  });
  it("binaural ranges: carrier 100-1000 Hz, beat 0.5-30 Hz", () => {
    const { layers } = normalizeStack([layer("b", { mode: "binaural", carrierHz: 2000, beatHz: 45 })], { headphonesOk: true });
    expect(layers[0]!.carrierHz).toBe(1000);
    expect(layers[0]!.beatHz).toBe(30);
  });
  it("ratio-lock loops are ignored with a warning", () => {
    const a = layer("a", { carrierHz: 200 }), b = layer("b", { carrierHz: 300 });
    a.ratioLock = { p: 3, q: 2, toLayer: b.id };
    b.ratioLock = { p: 2, q: 3, toLayer: a.id };
    expect(normalizeStack([a, b], { headphonesOk: true }).warnings.join(" ")).toMatch(/loop/);
  });
  it("every preset normalizes and plays", () => {
    for (const p of PRESETS) {
      const r = renderStack(p.layers(), 2.5, { lab: false });
      expect(peakAbs(r.L) + peakAbs(r.R) + peakAbs(r.D), p.id).toBeGreaterThan(0);
      expect(Math.max(peakAbs(r.L), peakAbs(r.R), peakAbs(r.D))).toBeLessThanOrEqual(HARD_CEILING_GAIN);
    }
  });
});
