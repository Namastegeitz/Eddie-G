import { AUDIO, FlickerGuard, type RGB } from "@clc/core-safety";
import type { LightScene } from "@clc/core-protocol";

/**
 * @clc/core-light - the light engine (spec 7). Scenes become per-pixel colours; every pixel then passes
 * through its own flicker guard (≤3 transitions per second, fades ≥333 ms, stricter for red) before it
 * reaches any fixture. The chamber firmware runs the same scenes and the same guard (defence in depth).
 */
export const OCTAVE_LABEL = "artistic metaphor, not a physical equivalence";
const C_NM_THZ = 299792.458; // speed of light in nm·THz

/** Transpose a tone up by octaves into visible light (about 400-790 THz) and colour it. An artistic metaphor. */
export function octaveColour(hz: number): { thz: number; nm: number; octaves: number; rgb: [number, number, number] } {
  let f = Math.max(1e-6, hz) / 1e12; // THz
  let octaves = 0;
  while (f < 400) { f *= 2; octaves++; }
  const thz = Math.min(790, f); // 790-800 THz has no octave of its own: held at the violet edge
  const nm = C_NM_THZ / thz;
  return { thz, nm, octaves, rgb: wavelengthToRgb(nm) };
}

/** Visible wavelength (nm) to sRGB 0..1, the classic piecewise approximation with edge fall-off. */
export function wavelengthToRgb(nm: number): [number, number, number] {
  let r = 0, g = 0, b = 0;
  if (nm >= 380 && nm < 440) { r = -(nm - 440) / 60; b = 1; }
  else if (nm < 490) { g = (nm - 440) / 50; b = 1; }
  else if (nm < 510) { g = 1; b = -(nm - 510) / 20; }
  else if (nm < 580) { r = (nm - 510) / 70; g = 1; }
  else if (nm < 645) { r = 1; g = -(nm - 645) / 65; }
  else if (nm <= 780) { r = 1; }
  const edge = nm < 420 ? 0.3 + (0.7 * (nm - 380)) / 40 : nm > 700 ? 0.3 + (0.7 * (780 - nm)) / 80 : 1;
  const k = Math.max(0, Math.min(1, edge));
  const gam = (c: number) => (c <= 0 ? 0 : Math.pow(c * k, 0.8));
  return [gam(r), gam(g), gam(b)];
}

/** Drive frequency to hue (degrees): log map over the drive range (5-1440 Hz), red at the bottom to violet at the top. */
export function frequencyHue(hz: number): number {
  const [lo, hi] = AUDIO.driveHz;
  const u = (Math.log(Math.min(hi, Math.max(lo, hz))) - Math.log(lo)) / (Math.log(hi) - Math.log(lo));
  return 280 * u;
}

export function hsvToRgb(h: number, s: number, v: number): [number, number, number] {
  const c = v * s, hp = ((h % 360) + 360) % 360 / 60, x = c * (1 - Math.abs((hp % 2) - 1)), m = v - c;
  const [r, g, b] = hp < 1 ? [c, x, 0] : hp < 2 ? [x, c, 0] : hp < 3 ? [0, c, x] : hp < 4 ? [0, x, c] : hp < 5 ? [x, 0, c] : [c, 0, x];
  return [r + m, g + m, b + m];
}

export const hexRgb = (h: string): [number, number, number] => [parseInt(h.slice(1, 3), 16) / 255, parseInt(h.slice(3, 5), 16) / 255, parseInt(h.slice(5, 7), 16) / 255];
const DEFAULT_PALETTE = ["#ffd9a8", "#7fd4ff", "#b48cff"];
/** slow drift of palette scenes, in turns per second (a pixel's colour changes over many seconds) */
export const PALETTE_DRIFT = 0.02;

/** Target colour of every pixel for a scene at time t (seconds). Not yet guarded. */
export function renderScene(s: LightScene, pixels: number, t: number): RGB[] {
  const out: RGB[] = [];
  const pal = (s.colors.length ? s.colors : DEFAULT_PALETTE).map(hexRgb);
  const bri = Math.min(1, Math.max(0, s.brightness));
  for (let i = 0; i < pixels; i++) {
    const pos = i / pixels; // 0..1 around the ring, pixel 0 at the top, clockwise
    let c: [number, number, number] = [0, 0, 0];
    switch (s.mode) {
      case "off":
        break;
      case "palette": {
        const u = (((pos + PALETTE_DRIFT * t) % 1) + 1) % 1 * pal.length, k = Math.floor(u) % pal.length, f = u - Math.floor(u);
        const a = pal[k]!, b = pal[(k + 1) % pal.length]!, e = f * f * (3 - 2 * f);
        c = [a[0] + (b[0] - a[0]) * e, a[1] + (b[1] - a[1]) * e, a[2] + (b[2] - a[2]) * e];
        break;
      }
      case "hue":
        c = hsvToRgb(frequencyHue(s.hz), 0.85, 1);
        break;
      case "octave":
        c = octaveColour(s.hz).rgb;
        break;
      case "pattern": {
        // n lit groups, evenly spaced: the ring echoes an n-fold star in the water
        const lit = (pos * s.n) % 1 < 0.5;
        c = lit ? pal[0]! : [0, 0, 0];
        break;
      }
      case "bilateral":
        c = pos < 0.5 ? pal[0]! : pal[1] ?? pal[0]!;
        break;
    }
    out.push({ r: c[0] * bri, g: c[1] * bri, b: c[2] * bri });
  }
  return out;
}

/**
 * Light engine for one fixture: crossfades from the previous scene over the scene's fade time, then
 * sends every pixel through its own flicker guard.
 */
const toHex = (c: [number, number, number] | RGB): string => {
  const v = Array.isArray(c) ? c : [c.r, c.g, c.b];
  return "#" + v.map((x) => Math.round(Math.min(1, Math.max(0, x)) * 255).toString(16).padStart(2, "0")).join("");
};

/** Three representative colours of a scene (full brightness), e.g. to light the simulator's ring like the real one. */
export function sceneSwatch(s: LightScene): [string, string, string] {
  if (s.mode === "off") return ["#000000", "#000000", "#000000"];
  const px = renderScene({ ...s, brightness: 1 }, 12, 0);
  return [toHex(px[0]!), toHex(px[4]!), toHex(px[8]!)];
}

export class LightEngine {
  private guards: FlickerGuard[];
  private prev: RGB[];
  private scene: LightScene = { mode: "off", colors: [], fade_ms: 1500, brightness: 1, n: 6, hz: 40 };
  private sceneStart = 0;
  private t0: number | null = null;
  last: RGB[];

  constructor(readonly pixels: number) {
    this.guards = Array.from({ length: pixels }, () => new FlickerGuard());
    this.prev = Array.from({ length: pixels }, () => ({ r: 0, g: 0, b: 0 }));
    this.last = this.prev.map((p) => ({ ...p }));
  }

  setScene(scene: LightScene, nowMs: number) {
    this.prev = this.last.map((p) => ({ ...p }));
    this.scene = { ...scene, fade_ms: Math.max(333, scene.fade_ms) };
    this.sceneStart = nowMs;
  }

  get current(): LightScene {
    return this.scene;
  }

  /** Guarded colours for this moment. */
  frame(nowMs: number): RGB[] {
    if (this.t0 === null) this.t0 = nowMs;
    const target = renderScene(this.scene, this.pixels, (nowMs - this.t0) / 1000);
    const u = Math.min(1, (nowMs - this.sceneStart) / this.scene.fade_ms);
    const e = u * u * (3 - 2 * u);
    this.last = target.map((c, i) => {
      const p = this.prev[i]!;
      const mixed = { r: p.r + (c.r - p.r) * e, g: p.g + (c.g - p.g) * e, b: p.b + (c.b - p.b) * e };
      return this.guards[i]!.process(nowMs, mixed);
    });
    return this.last;
  }
}

/** Something that shows light: the chamber's LED ring (it renders scenes itself), a screen preview, WLED (desktop/native only). */
export interface Fixture {
  id: string;
  kind: "chamber-ring" | "screen" | "wled";
  pixels: number;
  setScene(scene: LightScene): void | Promise<void>;
}

export const STATUS = { phase: "P3", implemented: true } as const;
