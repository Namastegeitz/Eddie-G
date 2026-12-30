import { besselJ, besselJp, besselJpp, radialProfile } from "@clc/core-physics";

/**
 * Water-surface model for the simulator (spec 5.6), in units where the bowl radius is 1.
 * The GPU shader (shaders.ts) computes exactly these formulas; this CPU copy drives the fallback renderer,
 * the Learn thumbnails and the tests that check the analytic derivatives.
 *
 * Height is normalized so the surface slope is about `steep` whatever the frequency:
 *   N-wave: η = steep · ψ / (N·k),   ψ = Σ cos(k(x cosθ_j + y sinθ_j) + φ_j)
 *   bowl:   η = steep · Σ A_i J_n(j′ρ) cos(nθ + φ_i) / j′_i
 */
export interface BowlModeParam {
  n: number;
  jp: number;
  amp: number;
  phase: number;
}

export interface FieldParams {
  source: "bowl" | "nwave";
  N: number;
  k: number;
  phases: number[];
  modes: BowlModeParam[];
  steep: number;
}

export interface FieldSample {
  h: number;
  gx: number;
  gy: number;
  hxx: number;
  hyy: number;
  hxy: number;
}

const PROFILE_N = 1024;
const profiles = new Map<string, Float32Array>();
/** J, dJ/dρ, d²J/dρ² sampled over ρ in [0, 1] and linearly interpolated: the GPU's lookup table, on the CPU. */
function profileAt(n: number, jp: number, rho: number): [number, number, number] {
  const key = `${n}:${jp}`;
  let t = profiles.get(key);
  if (!t) {
    t = radialProfile(n, jp, PROFILE_N);
    profiles.set(key, t);
  }
  const u = Math.min(1, rho) * (PROFILE_N - 1), i = Math.min(PROFILE_N - 2, Math.floor(u)), f = u - i;
  const a = i * 4, b = a + 4;
  return [t[a]! + (t[b]! - t[a]!) * f, t[a + 1]! + (t[b + 1]! - t[a + 1]!) * f, t[a + 2]! + (t[b + 2]! - t[a + 2]!) * f];
}

/** Largest |J_n(j′ρ)| over the bowl: dividing by it gives every mode the same peak height. */
export function modePeak(n: number, jp: number): number {
  profileAt(n, jp, 0);
  const t = profiles.get(`${n}:${jp}`)!;
  let m = 1e-6;
  for (let i = 0; i < PROFILE_N; i++) m = Math.max(m, Math.abs(t[i * 4]!));
  return m;
}

/** Same as sampleField, with bowl modes read from the lookup table (fast; used by the CPU renderer). */
export function sampleFieldFast(p: FieldParams, x: number, y: number): FieldSample {
  if (p.source === "nwave") return sampleField(p, x, y);
  const out = { h: 0, gx: 0, gy: 0, hxx: 0, hyy: 0, hxy: 0 };
  const r = Math.max(Math.hypot(x, y), 1e-3), th = Math.atan2(y, x);
  const ct = Math.cos(th), st = Math.sin(th);
  for (const m of p.modes) {
    const [R, Rp, Rpp] = profileAt(m.n, m.jp, r);
    const c = Math.cos(m.n * th + m.phase), sn = Math.sin(m.n * th + m.phase);
    addPolar(out, (p.steep * m.amp) / m.jp, R, Rp, Rpp, m.n, c, sn, r, ct, st);
  }
  return out;
}

export function sampleField(p: FieldParams, x: number, y: number): FieldSample {
  const out = { h: 0, gx: 0, gy: 0, hxx: 0, hyy: 0, hxy: 0 };
  if (p.source === "nwave") {
    const N = p.N, k = p.k, s = p.steep / (N * k);
    for (let j = 0; j < N; j++) {
      const t = (2 * Math.PI * j) / N, dx = Math.cos(t), dy = Math.sin(t);
      const a = k * (x * dx + y * dy) + (p.phases[j] ?? 0);
      const c = Math.cos(a), sn = Math.sin(a);
      out.h += s * c;
      out.gx += -s * k * sn * dx;
      out.gy += -s * k * sn * dy;
      out.hxx += -s * k * k * c * dx * dx;
      out.hyy += -s * k * k * c * dy * dy;
      out.hxy += -s * k * k * c * dx * dy;
    }
    return out;
  }
  const r = Math.max(Math.hypot(x, y), 1e-3), th = Math.atan2(y, x);
  const ct = Math.cos(th), st = Math.sin(th);
  for (const m of p.modes) {
    const z = m.jp * Math.min(r, 1);
    const scale = (p.steep * m.amp) / m.jp;
    const R = besselJ(m.n, z), Rp = m.jp * besselJp(m.n, z), Rpp = m.jp * m.jp * besselJpp(m.n, z);
    const c = Math.cos(m.n * th + m.phase), sn = Math.sin(m.n * th + m.phase);
    addPolar(out, scale, R, Rp, Rpp, m.n, c, sn, r, ct, st);
  }
  return out;
}

/** Polar derivatives of R(r)·cos(nθ+φ) → Cartesian gradient and Hessian (shared with the shader). */
function addPolar(o: FieldSample, A: number, R: number, Rp: number, Rpp: number, n: number, c: number, s: number, r: number, ct: number, st: number) {
  const h = R * c, hr = Rp * c, ht = -n * R * s, hrr = Rpp * c, hrt = -n * Rp * s, htt = -n * n * R * c;
  const gx = ct * hr - (st / r) * ht, gy = st * hr + (ct / r) * ht;
  const a = hr / r + htt / (r * r), b = hrt / r - ht / (r * r);
  o.h += A * h;
  o.gx += A * gx;
  o.gy += A * gy;
  o.hxx += A * (ct * ct * hrr + st * st * a - 2 * st * ct * b);
  o.hyy += A * (st * st * hrr + ct * ct * a + 2 * st * ct * b);
  o.hxy += A * (st * ct * (hrr - a) + (ct * ct - st * st) * b);
}

export interface ShadeParams {
  view: "reflect" | "project";
  /** LED ring angle from vertical, radians */
  ringAngle: number;
  ringWidth: number;
  /** projection: focal factor (0.3-1.5) */
  focus: number;
  /** k of the pattern, for the focal distance */
  kEff: number;
  steep: number;
  palette: [number, number, number][];
  contrast: number;
  exposure: number;
}

const mix3 = (a: number[], b: number[], t: number) => [a[0]! + (b[0]! - a[0]!) * t, a[1]! + (b[1]! - a[1]!) * t, a[2]! + (b[2]! - a[2]!) * t];

/** Colour of one point of the water (0..1 RGB). The same model as the fragment shader. */
export function shade(f: FieldSample, s: ShadeParams): [number, number, number] {
  let col: number[];
  if (s.view === "reflect") {
    // camera straight above; the LED ring sits at ringAngle from vertical, all around the bowl
    const nx = -f.gx, ny = -f.gy, nz = 1, inv = 1 / Math.hypot(nx, ny, nz);
    const ux = nx * inv, uy = ny * inv, uz = nz * inv;
    const rz = 2 * uz * uz - 1, rx = 2 * uz * ux, ry = 2 * uz * uy;
    const ang = Math.acos(Math.max(-1, Math.min(1, rz)));
    const ring = Math.exp(-(((ang - s.ringAngle) / s.ringWidth) ** 2));
    const az = (Math.atan2(ry, rx) / (2 * Math.PI) + 1) % 1;
    const seg = az * 3, i = Math.floor(seg) % 3, t = seg - Math.floor(seg);
    const ringCol = mix3(s.palette[i]!, s.palette[(i + 1) % 3]!, t * t * (3 - 2 * t));
    col = [0.015 + ringCol[0]! * ring, 0.02 + ringCol[1]! * ring, 0.035 + ringCol[2]! * ring];
  } else {
    // light through the water onto a wall: intensity 1/|det(I + D·H)| (caustics)
    const D = s.focus / Math.max(1e-6, s.steep * s.kEff);
    const det = (1 + D * f.hxx) * (1 + D * f.hyy) - D * D * f.hxy * f.hxy;
    const I = 1 / Math.max(Math.abs(det), 0.06);
    // flat water stays dim, focused light becomes bright lines with a white-hot core (like a real caustic)
    const v = (I * I) / (I * I + 6);
    const core = Math.max(0, v - 0.65) * 0.8;
    const tint = mix3(s.palette[0]!, s.palette[1]!, Math.min(1, Math.max(0, 0.5 + f.h * 4)));
    col = [tint[0]! * v * 1.35 + core, tint[1]! * v * 1.35 + core, tint[2]! * v * 1.35 + core];
  }
  const m = 0.2;
  return [
    Math.min(1, (m + (col[0]! - m) * s.contrast) * s.exposure),
    Math.min(1, (m + (col[1]! - m) * s.contrast) * s.exposure),
    Math.min(1, (m + (col[2]! - m) * s.contrast) * s.exposure),
  ];
}

export const hexToRgb = (h: string): [number, number, number] => [parseInt(h.slice(1, 3), 16) / 255, parseInt(h.slice(3, 5), 16) / 255, parseInt(h.slice(5, 7), 16) / 255];

/** CPU render into RGBA bytes (fallback renderer and thumbnails). `osc` is the standing-wave factor cos(ωt). */
export function renderCPU(w: number, h: number, fp: FieldParams, sp: ShadeParams, osc = 1, zoom = 1): Uint8ClampedArray {
  const px = new Uint8ClampedArray(w * h * 4);
  const f2: FieldParams = { ...fp, steep: fp.steep * osc };
  const sh: ShadeParams = { ...sp, steep: Math.abs(sp.steep) };
  for (let j = 0; j < h; j++)
    for (let i = 0; i < w; i++) {
      const x = ((i + 0.5) / w * 2 - 1) / zoom, y = (1 - (j + 0.5) / h * 2) / zoom;
      const o = (j * w + i) * 4;
      if (x * x + y * y > 1) {
        px[o] = 8; px[o + 1] = 9; px[o + 2] = 22; px[o + 3] = 255;
        continue;
      }
      const c = shade(sampleFieldFast(f2, x, y), sh);
      px[o] = c[0] * 255; px[o + 1] = c[1] * 255; px[o + 2] = c[2] * 255; px[o + 3] = 255;
    }
  return px;
}
