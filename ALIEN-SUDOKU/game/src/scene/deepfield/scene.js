/* The Deep Field simulation: everything that moves, for both renderers.

   Two clocks: `motion` (scaled by the preset's speed, frozen under reduced motion) drives
   drift, rotation, flying stars and the game's characters; `real` drives only the gentle
   twinkle. Each frame the scene fills sprite batches (12 floats per sprite: center, a 2x2
   matrix for the quad's axes, kind, param, alpha, color) that the renderers draw.

   Sprite kinds (shaders.js FS_SPRITE): 0 glow, 1 near star, 2 streak, 3 tile, 4 lit glyph,
   5 line, 6 glint, 7 waving arm, 8 grid plate, 9 glyph clipped by the crater lip,
   10 plain glyph. */

import { createRng } from '../../engine/rng.js';
import { LINEUPS } from '../../data/glyphs/index.js';
import { skyWedge } from './layout.js';
import { constellationFrom } from './atlas.js';

export const K = { GLOW: 0, NEAR: 1, STREAK: 2, TILE: 3, GLYPH: 4, LINE: 5, GLINT: 6, ARM: 7, PLATE: 8, PEEK: 9, PLAIN: 10 };

/** Sky rotation: one turn in 30 minutes. */
export const SKY_SPIN = (Math.PI * 2) / 1800;
export const BEAM_GOLD = [1, 0.76, 0.36];
export const KEY_LIGHT = (() => { const v = [-0.62, 0.55, 0.56]; const l = Math.hypot(...v); return v.map((x) => x / l); })();
export const VIOLET = [0.16, 0.09, 0.24];

/* Star colors by temperature: [r, g, b, share]. */
const TEMPS = [
  [0.66, 0.77, 1.0, 0.12], [0.84, 0.9, 1.0, 0.2], [1.0, 1.0, 1.0, 0.22],
  [1.0, 0.95, 0.83, 0.2], [1.0, 0.82, 0.6, 0.18], [1.0, 0.62, 0.44, 0.08],
];
function tempColor(u) {
  let acc = 0;
  for (const t of TEMPS) { acc += t[3]; if (u <= acc) return t; }
  return TEMPS[2];
}

export class Batch {
  constructor(n = 256) { this.f = new Float32Array(n * 12); this.n = 0; }
  reset() { this.n = 0; }
  push(kind, x, y, m00, m01, m10, m11, param, a, r, g, b) {
    if ((this.n + 1) * 12 > this.f.length) { const f = new Float32Array(this.f.length * 2); f.set(this.f); this.f = f; }
    const f = this.f, i = this.n * 12;
    f[i] = x; f[i + 1] = y; f[i + 2] = m00; f[i + 3] = m01; f[i + 4] = m10; f[i + 5] = m11;
    f[i + 6] = kind; f[i + 7] = param; f[i + 8] = a; f[i + 9] = r; f[i + 10] = g; f[i + 11] = b;
    this.n++;
  }
  /** A rotated rectangle: half sizes hw, hh, angle rot (radians, clockwise on screen). */
  rect(kind, x, y, hw, hh, rot, param, a, c) {
    const cs = Math.cos(rot), sn = Math.sin(rot);
    this.push(kind, x, y, cs * hw, -sn * hh, sn * hw, cs * hh, param, a, c[0], c[1], c[2]);
  }
}

const smooth = (a, b, x) => { const t = Math.min(1, Math.max(0, (x - a) / (b - a))); return t * t * (3 - 2 * t); };
const lerp = (a, b, t) => a + (b - a) * t;

/** 3D rotation (x, then y, then z) as a 3x3 row-major array. */
function rot3(ax, ay, az) {
  const [cx, sx, cy, sy, cz, sz] = [Math.cos(ax), Math.sin(ax), Math.cos(ay), Math.sin(ay), Math.cos(az), Math.sin(az)];
  // R = Rz * Ry * Rx
  return [
    cz * cy, cz * sy * sx - sz * cx, cz * sy * cx + sz * sx,
    sz * cy, sz * sy * sx + cz * cx, sz * sy * cx - cz * sx,
    -sy, cy * sx, cy * cx,
  ];
}

export function createScene(recipe, L, tier, { random = Math.random } = {}) {
  const rng = createRng(`scene:${recipe.seed}`);
  const W = L.W, H = L.H, m = Math.min(W, H);

  // ---- far stars, in the wedge of sky the screen sees as it turns
  const wedge = skyWedge(L);
  const sectorArea = (wedge.width / 2) * (wedge.rmax ** 2 - wedge.rmin ** 2);
  const visible = Math.min(1, (W * H) / sectorArea);
  const count = Math.min(16000, Math.round(tier.stars / Math.max(0.2, visible)));
  const srng = createRng(`stars:${recipe.starSeed}`);
  const stars = new Float32Array(count * 9);
  for (let i = 0; i < count; i++) {
    const r = Math.sqrt(srng.next() * (wedge.rmax ** 2 - wedge.rmin ** 2) + wedge.rmin ** 2);
    const a = wedge.start + srng.next() * wedge.width;
    const b = Math.min(1, 0.055 * Math.pow(srng.next() + 1e-4, -0.62));
    const t = tempColor(srng.next());
    const o = i * 9;
    stars[o] = r; stars[o + 1] = a; stars[o + 2] = b; stars[o + 3] = 0;
    stars[o + 4] = t[0]; stars[o + 5] = t[1]; stars[o + 6] = t[2];
    stars[o + 7] = 0.2 + srng.next() * 2.0; // twinkle, Hz (under 3)
    stars[o + 8] = srng.next() * 6.2832;
  }

  // ---- near stars: big, bright, close; cross in 60-180 s
  const nearCount = tier.nearStars;
  const near = Array.from({ length: nearCount }, () => newNear(true));
  function newNear(anywhere) {
    const t = tempColor(rng.next() * 0.85);
    const cross = 60 + rng.next() * 120;
    return {
      x: anywhere ? rng.next() * W : -40, y: H * (0.03 + rng.next() * 0.55),
      vx: (W + 80) / cross, vy: (rng.next() - 0.5) * 2,
      size: (14 + rng.next() * 22) * (m / 700 + 0.5), b: 0.55 + rng.next() * 0.5,
      c: [t[0], t[1], t[2]], tw: 0.15 + rng.next() * 0.4, ph: rng.next() * 6.28,
    };
  }

  // ---- dim fliers
  const fliers = Array.from({ length: tier.fliers }, () => newFlier(true));
  function newFlier(anywhere) {
    const dir = rng.next() < 0.5 ? -1 : 1;
    const sp = 6 + rng.next() * 30;
    return { x: anywhere ? rng.next() * W : dir > 0 ? -10 : W + 10, y: H * (0.03 + rng.next() * 0.58), vx: dir * sp, vy: (rng.next() - 0.5) * sp * 0.3, b: 0.25 + rng.next() * 0.35 };
  }

  // ---- shooting stars and fireballs
  const shooters = [];
  let nextShoot = 1 + random() * 2;
  function spawnShooter() {
    const fire = random() < 0.07;
    const dir = random() < 0.5 ? -1 : 1;
    const ang = (0.25 + random() * 0.7) * (fire ? 0.8 : 1);
    const u = random();
    const col = fire ? [1, 0.8, 0.55] : u < 0.6 ? [0.95, 0.97, 1] : u < 0.82 ? [0.6, 1, 0.72] : [1, 0.72, 0.42];
    shooters.push({
      x: W * (0.08 + random() * 0.84), y: H * (0.02 + random() * 0.4),
      dx: Math.cos(ang) * dir, dy: Math.sin(ang),
      speed: fire ? 220 + random() * 230 : 380 + random() * 760,
      len: fire ? 240 + random() * 150 : 60 + random() * 180,
      width: fire ? 3.6 : 1.1 + random() * 1.1,
      life: fire ? 1.6 + random() * 0.8 : 0.45 + random() * 0.85,
      t: 0, c: col, fire,
    });
  }

  // ---- Frostlight star-snow: soft flakes drifting down the whole sky (recipe.snow). Its own
  // random stream; frozen with the rest of the motion under reduced motion.
  const flrng = createRng(`snow:${recipe.seed}`);
  const newFlake = (anywhere) => {
    const z = flrng.next();
    return {
      x: flrng.next() * W, y: anywhere ? flrng.next() * H : -12, z,
      size: (1.6 + z * 3.4) * (m / 800 + 0.55), vy: 10 + z * 26, sway: 6 + flrng.next() * 14,
      ph: flrng.next() * 6.28, f: 0.25 + flrng.next() * 0.35, b: 0.45 + z * 0.5,
    };
  };
  const flakes = recipe.snow ? Array.from({ length: Math.round(24 + tier.nearStars * 5) }, () => newFlake(true)) : [];

  // ---- the game's content
  const colorOf = (ref) => (ref.kind === 'glyph' ? hexRgb(LINEUPS[ref.set].colors[ref.n - 1]) : [0.6, 0.9, 0.7]);
  const cargo = recipe.cargo.slice(0, tier.cargo).map((ref, i, all) => ({
    ref, phase: i / all.length + rng.next() * 0.04, lat: (rng.next() * 2 - 1) * 0.72, z: rng.next() * 2 - 1,
    size: 0.15 + rng.next() * 0.08, rx: rng.next() * 6.28, ry: rng.next() * 6.28, rz: rng.next() * 6.28,
    wx: (0.25 + rng.next() * 0.6) * (rng.next() < 0.5 ? -1 : 1), wy: (0.2 + rng.next() * 0.5) * (rng.next() < 0.5 ? -1 : 1), wz: (rng.next() - 0.5) * 0.6,
    sway: rng.next() * 6.28,
  }));
  const figure = { ref: recipe.figure, color: colorOf(recipe.figure) };
  let peek = null, peekIndex = 0, nextPeek = 4 + random() * 6;
  let ship = null, shipIndex = 0, nextShip = 8 + random() * 14;
  let constel = null, constIndex = 0, nextConst = 6 + random() * 10;
  const glints = [];
  let nextGlint = 0.3;

  const state = {
    recipe, L, tier, stars, starCount: count, wedge,
    motion: 0, real: 0, rot: 0,
    ufo: { x: L.ufo.x, y: L.ufo.y, roll: 0 },
    batches: { sky: new Batch(64), mid: new Batch(32), fg: new Batch(64), back: new Batch(32), front: new Batch(48) },
    atlas: null,
  };

  /** Advance the clocks. dt: real seconds; speed: preset speed (0 = frozen motion). */
  state.update = (dt, { speed = 1, shooters: allowShoot = true, near: allowNear = true, traffic = true, fg = true, events = true } = {}) => {
    dt = Math.min(dt, 0.1);
    const md = dt * speed;
    state.real += dt;
    state.motion += md;
    state.rot = state.motion * SKY_SPIN;
    const t = state.motion;

    for (const s of near) { s.x += s.vx * md; s.y += s.vy * md; }
    for (let i = 0; i < near.length; i++) if (near[i].x > W + 60) near[i] = newNear(false);
    for (let i = 0; i < fliers.length; i++) {
      const f = fliers[i]; f.x += f.vx * md; f.y += f.vy * md;
      if (f.x < -20 || f.x > W + 20) fliers[i] = newFlier(false);
    }
    if (allowShoot && md > 0) {
      nextShoot -= md;
      if (nextShoot <= 0) { spawnShooter(); const [a, b] = tier.shootEvery; nextShoot = a + random() * (b - a); }
    }
    for (const s of shooters) s.t += md;
    for (let i = 0; i < flakes.length; i++) {
      const f = flakes[i]; f.y += f.vy * md; f.ph += f.f * md;
      if (f.y > H + 12) flakes[i] = newFlake(false);
    }
    for (let i = shooters.length - 1; i >= 0; i--) if (shooters[i].t > shooters[i].life) shooters.splice(i, 1);

    if (events && md > 0) {
      if (fg) {
        nextPeek -= md;
        if (!peek && nextPeek <= 0 && recipe.peekers.length) {
          peek = { ref: recipe.peekers[peekIndex++ % recipe.peekers.length], t: 0, dx: (random() - 0.5) * 0.4 };
        }
        if (peek) { peek.t += md; if (peek.t > 5.6) { peek = null; nextPeek = 20 + random() * 20; } }
        nextGlint -= md;
        if (nextGlint <= 0 && L.shards.length) {
          const s = L.shards[Math.floor(random() * L.shards.length)];
          const f = 0.55 + random() * 0.45;
          glints.push({ x: s.x + Math.sin(s.a) * s.len * f, y: s.y - Math.cos(s.a) * s.len * f, t: 0, life: 0.8 + random() * 0.6, size: 5 + random() * 6 });
          nextGlint = 0.35 + random() * 0.6;
        }
      }
      if (traffic) {
        nextShip -= md;
        if (!ship && nextShip <= 0 && recipe.traffic.length) {
          const dir = random() < 0.5 ? -1 : 1;
          ship = { ref: recipe.traffic[shipIndex++ % recipe.traffic.length], dir, t: 0, dur: 22 + random() * 18, y: H * (0.12 + random() * 0.26), size: (34 + random() * 22) * (m / 800 + 0.45) };
        }
        if (ship) { ship.t += md; if (ship.t > ship.dur) { ship = null; nextShip = 30 + random() * 40; } }
      }
      nextConst -= md;
      if (!constel && nextConst <= 0 && state.atlas && recipe.constellations.length) {
        const ref = recipe.constellations[constIndex++ % recipe.constellations.length];
        const mask = state.atlas.mask(ref);
        const shape = mask && constellationFrom(mask, 7 + Math.floor(random() * 3));
        if (shape) {
          const S = m * (0.22 + random() * 0.06);
          const side = random() < 0.5 ? -1 : 1;
          const cx = W * (0.5 + side * (0.22 + random() * 0.1)), cy = H * (0.26 + random() * 0.14);
          // Stored in sky coordinates so it turns with the stars.
          const pts = shape.points.map(([x, y]) => unrotate(state, cx + (x - 0.5) * S, cy + (y - 0.5) * S));
          constel = { pts, edges: shape.edges, t: 0 };
        }
        nextConst = 25 + random() * 25;
      }
      if (constel) { constel.t += md; if (constel.t > 9) constel = null; }
    }
    for (const g of glints) g.t += dt;
    for (let i = glints.length - 1; i >= 0; i--) if (glints[i].t > glints[i].life) glints.splice(i, 1);

    // UFO hover wobble.
    state.ufo.roll = 0.045 * Math.sin(t * 6.2832 * 0.21) + 0.018 * Math.sin(t * 6.2832 * 0.47);
    state.ufo.y = L.ufo.y + 3.5 * Math.sin(t * 6.2832 * 0.27);
    state.ufo.x = L.ufo.x + 2 * Math.sin(t * 6.2832 * 0.13);
  };

  /** Fill the sprite batches for this frame. */
  state.build = ({ fg = true, near: allowNear = true, twAmp = 1 } = {}) => {
    const B = state.batches;
    for (const k in B) B[k].reset();
    const t = state.motion, tr = state.real;
    const code = (ref) => (state.atlas ? state.atlas.code(ref) : -1);

    // Sky: constellations, young stars in the nebula, near stars, fliers.
    if (constel) {
      const e = smooth(0, 2.5, constel.t) * (1 - smooth(6.5, 9, constel.t));
      const P = constel.pts.map(([x, y]) => rotate(state, x, y));
      for (const [i, j] of constel.edges) {
        const [ax, ay] = P[i], [bx, by] = P[j];
        const dx = bx - ax, dy = by - ay, len = Math.hypot(dx, dy) || 1;
        B.sky.push(K.LINE, (ax + bx) / 2, (ay + by) / 2, dx / 2, (-dy / len) * 1.6, dy / 2, (dx / len) * 1.6, 0, e * 0.38, 0.7, 0.85, 1);
      }
      for (const [x, y] of P) {
        B.sky.rect(K.GLOW, x, y, 7, 7, 0, 0, e * 0.6, [0.8, 0.9, 1]);
        B.sky.rect(K.GLINT, x, y, 6, 6, 0, 0, e * 0.7, [1, 1, 1]);
      }
    }
    for (const g of recipe.nebula.glows) {
      const [x, y] = rotate(state, g.x * W, g.y * H);
      if (y > L.hor && fg) continue;
      const s = 10 + g.k * 12;
      B.sky.rect(K.NEAR, x, y, s, s, 0.12, 0, 0.55 + g.k * 0.4, g.warm ? [1, 0.82, 0.62] : [0.8, 0.88, 1]);
    }
    if (allowNear) {
      for (const s of near) {
        if (fg && s.y > L.hor - 10) continue;
        const tw = 1 + 0.08 * twAmp * Math.sin(tr * s.tw * 6.2832 + s.ph);
        B.sky.rect(K.NEAR, s.x, s.y, s.size, s.size, 0.12, 0, s.b * tw, s.c);
      }
    }
    for (const f of fliers) {
      if (fg && f.y > L.hor - 4) continue;
      B.sky.rect(K.GLOW, f.x, f.y, 3.5, 3.5, 0, 0, f.b, [0.9, 0.93, 1]);
    }

    // Middle: background traffic and shooting stars.
    if (ship) {
      const p = ship.t / ship.dur;
      const x = ship.dir > 0 ? lerp(-ship.size, W + ship.size, p) : lerp(W + ship.size, -ship.size, p);
      const y = ship.y + 3 * Math.sin(ship.t * 6.2832 * 0.25);
      const fade = smooth(0, 0.06, p) * (1 - smooth(0.94, 1, p));
      const c = code(ship.ref);
      B.mid.rect(K.GLOW, x, y + ship.size * 0.12, ship.size * 0.7, ship.size * 0.3, 0, 0, 0.25 * fade, [0.5, 0.95, 1]);
      if (c >= 0) B.mid.rect(K.PLAIN, x, y, ship.size / 2, ship.size / 2, ship.dir * -0.04, c, 0.85 * fade, [0.78, 0.76, 0.9]);
    }
    for (const s of shooters) {
      const p = s.t / s.life;
      const env = Math.pow(Math.sin(Math.PI * Math.min(1, p)), 0.7);
      const hx = s.x + s.dx * s.speed * s.t, hy = s.y + s.dy * s.speed * s.t;
      if (fg && hy > L.hor) continue;
      const len = s.len * (0.6 + 0.4 * Math.min(1, p * 3));
      const cx = hx - s.dx * len / 2, cy = hy - s.dy * len / 2;
      const w = s.width * 2.2;
      B.mid.push(K.STREAK, cx, cy, s.dx * len / 2, -s.dy * w, s.dy * len / 2, s.dx * w, 0, env * (s.fire ? 1 : 0.85), ...s.c);
      if (s.fire) B.mid.rect(K.GLOW, hx, hy, 60, 60, 0, 0, env * 0.3, [1, 0.7, 0.4]);
    }

    for (const f of flakes) {
      const x = f.x + f.sway * Math.sin(f.ph * 6.2832);
      B.mid.rect(K.GLOW, x, f.y, f.size * 2.4, f.size * 2.4, 0, 0, f.b * 0.3, [0.72, 0.88, 1]);
      B.mid.rect(K.GLOW, x, f.y, f.size * 0.9, f.size * 0.9, 0, 0, f.b, [0.96, 0.99, 1]);
      // The nearest flakes twinkle like little stars.
      if (f.z > 0.78) B.mid.rect(K.GLINT, x, f.y, f.size * 1.6, f.size * 1.6, f.ph * 0.6, 0, f.b * 0.7, [1, 1, 1]);
    }

    if (!fg) return;
    const ux = state.ufo.x, uy = state.ufo.y;
    const bm = L.beam;
    const topX = ux, topY = uy + L.ufo.r * L.ufo.beamDy;

    // Foreground: ground glows, crystal glints, crater peeker, the figure on the rock.
    B.fg.rect(K.GLOW, bm.botX, bm.botY, bm.botW * 1.35, bm.botW * 0.3, 0, 0, 0.42 + 0.04 * Math.sin(t * 1.3), BEAM_GOLD);
    for (const [x, y] of L.crystalCenters) B.fg.rect(K.GLOW, x, y - m * 0.04, m * 0.16, m * 0.1, 0, 0, 0.16 + 0.04 * Math.sin(t * 0.6 + x), [1, 0.78, 0.38]);
    for (const g of glints) {
      const e = Math.sin(Math.PI * g.t / g.life);
      B.fg.rect(K.GLINT, g.x, g.y, g.size, g.size, 0.3, 0, e * 0.9, [1, 0.95, 0.8]);
    }
    if (peek && code(peek.ref) >= 0) {
      const cr = L.crater, size = cr.rx * 0.95;
      const lip = cr.y + cr.ry;
      const rise = smooth(0, 1.4, peek.t) * (1 - smooth(4.5, 5.6, peek.t));
      const cy = lerp(lip + size * 0.58, lip + size * 0.04, rise);
      const cx = cr.x + cr.rx * peek.dx + Math.sin(peek.t * 6.2832 * 0.3) * size * 0.06 * rise;
      B.fg.rect(K.PEEK, cx, cy, size / 2, size / 2, 0, code(peek.ref), 1, [0.55, 0.5, 0.64]);
    }
    const fc = code(figure.ref);
    if (fc >= 0) {
      const f = L.figure, s = f.size;
      const bob = Math.sin(t * 6.2832 * 0.5) * 1.5;
      const cy = f.y - s * 0.46 + bob;
      // Wave for a few seconds, rest, wave again (1.1 Hz).
      const cyc = t % 7;
      const amp = smooth(0, 0.5, cyc) * (1 - smooth(3.6, 4.2, cyc));
      const ang = lerp(1.2, -0.95 + 0.45 * Math.sin(t * 6.2832 * 1.1), amp);
      const len = s * 0.52;
      const px = f.x + s * 0.3, py = cy - s * 0.02;
      const dx = Math.cos(ang), dy = Math.sin(ang);
      const ccx = px + dx * len * 0.475, ccy = py + dy * len * 0.475;
      B.fg.push(K.ARM, ccx, ccy, dx * len / 2, -dy * len / 2, dy * len / 2, dx * len / 2, 0, 1, ...figure.color.map((v) => v * 0.9));
      B.fg.rect(K.GLYPH, f.x, cy, s / 2, s / 2, 0, fc, 1, [0.93, 0.88, 0.94]);
    }

    // The beam's cargo and the 3x3 box from a real puzzle.
    const span = bm.botY - topY;
    const beamAt = (y) => { const k = (y - topY) / span; return [lerp(topX, bm.botX, k), lerp(bm.topW, bm.botW, k)]; };
    const toUfo = [0, 1, 0.3];
    for (const c of cargo) {
      const s = (c.phase + t / 15) % 1;
      const y = lerp(bm.botY - span * 0.02, topY + span * 0.08, s);
      const [bx, hw] = beamAt(y);
      const x = bx + hw * (c.lat + 0.08 * Math.sin(t * 0.5 + c.sway));
      const fade = smooth(0, 0.08, s) * (1 - smooth(0.86, 0.98, s));
      // Tumble: a slow spin in the picture plane with a gentle rock toward and away from us,
      // so the glyph face stays readable most of the time.
      const R = rot3(c.rx * 0.12 + 0.55 * Math.sin(t * c.wx + c.sway), c.ry * 0.12 + 0.6 * Math.sin(t * c.wy + c.rz), c.rz + t * c.wz * 0.8);
      const half = L.ufo.r * c.size * (1 + 0.12 * c.z) * lerp(1, 0.75, s);
      const nz = R[8];
      const lit = 0.55 + 0.8 * Math.exp(-2 * ((x - bx) / hw) ** 2);
      const catchL = Math.pow(Math.max(0, R[2] * toUfo[0] - R[5] * toUfo[1] + R[8] * toUfo[2]), 10) * 0.9;
      const k = (lit * (0.55 + 0.45 * Math.abs(nz)) + catchL);
      const batch = c.z < 0 ? B.back : B.front;
      batch.push(K.TILE, x, y, R[0] * half, R[1] * half, R[3] * half, R[4] * half, code(c.ref), fade, BEAM_GOLD[0] * k, BEAM_GOLD[1] * k, BEAM_GOLD[2] * k);
    }
    const g = L.grid;
    const gy = g.y + 4 * Math.sin(t * 6.2832 * 0.4);
    const yaw = 0.42 * Math.sin(t * 6.2832 / 22), pitch = 0.16 + 0.08 * Math.sin(t * 6.2832 / 31), roll = -0.06 + 0.08 * Math.sin(t * 6.2832 / 27);
    const R = rot3(pitch, yaw, roll);
    const f = g.size * 4;
    const cellHalf = g.size / 6 * 0.92;
    const nz = R[8];
    const glow = 0.75 + 0.5 * Math.pow(Math.max(0, -R[5] * 0.9 + R[8] * 0.4), 4);
    const kk = glow;
    const ps = 1;
    B.front.push(K.PLATE, g.x, gy, R[0] * g.size * 0.53 * ps, R[1] * g.size * 0.53 * ps, R[3] * g.size * 0.53 * ps, R[4] * g.size * 0.53 * ps, yaw * 2.6, 0.95, kk * 0.8, kk * 0.65, kk * 0.4);
    const cells = recipe.grid.cells;
    for (let i = 0; i < 9; i++) {
      const lx = ((i % 3) - 1) * g.size / 3, ly = (Math.floor(i / 3) - 1) * g.size / 3;
      const px = R[0] * lx + R[1] * ly, py = R[3] * lx + R[4] * ly, pz = R[6] * lx + R[7] * ly;
      const sc = f / (f - pz);
      const x = g.x + px * sc, y = gy + py * sc;
      const k2 = kk * (0.85 + 0.15 * Math.sin(i * 1.7 + t * 0.3));
      if (i === 4) {
        B.front.push(K.TILE, x, y, R[0] * cellHalf * sc, R[1] * cellHalf * sc, R[3] * cellHalf * sc, R[4] * cellHalf * sc, -1, 1, BEAM_GOLD[0] * k2, BEAM_GOLD[1] * k2, BEAM_GOLD[2] * k2);
        const fc2 = code(cells[4]);
        const s2 = cellHalf * sc * 0.82;
        if (fc2 >= 0) B.front.push(K.GLYPH, x, y, R[0] * s2, R[1] * s2, R[3] * s2, R[4] * s2, fc2, 1, 0.98, 0.94, 0.96);
      } else {
        B.front.push(K.TILE, x, y, R[0] * cellHalf * sc, R[1] * cellHalf * sc, R[3] * cellHalf * sc, R[4] * cellHalf * sc, nz >= 0 ? code(cells[i]) : -1, 1, BEAM_GOLD[0] * k2, BEAM_GOLD[1] * k2, BEAM_GOLD[2] * k2);
      }
    }
  };

  /** For tests and tools: make an event happen on the next update. */
  state.force = (what) => {
    if (what === 'peek') nextPeek = 0;
    if (what === 'ship') nextShip = 0;
    if (what === 'constellation') nextConst = 0;
    if (what === 'shoot') nextShoot = 0;
  };
  state.events = () => ({ peek: !!peek, ship: !!ship, constellation: !!constel, shooters: shooters.length });

  /** Every sprite the scene can show, for the atlas. */
  state.sprites = () => [
    ...recipe.cargo, ...recipe.grid.cells, recipe.figure, ...recipe.peekers, ...recipe.traffic, ...recipe.constellations,
  ];
  state.bigSprites = () => new Set([`glyph:${recipe.figure.set}:${recipe.figure.n}`]);
  return state;
}

/** Sky position (as placed at rotation 0) -> where it is on screen now. */
export function rotate(state, x, y) {
  const { pole } = state.L; const th = state.rot;
  const dx = x - pole.x, dy = y - pole.y, c = Math.cos(th), s = Math.sin(th);
  return [pole.x + c * dx + s * dy, pole.y - s * dx + c * dy];
}
function unrotate(state, x, y) {
  const { pole } = state.L; const th = -state.rot;
  const dx = x - pole.x, dy = y - pole.y, c = Math.cos(th), s = Math.sin(th);
  return [pole.x + c * dx + s * dy, pole.y - s * dx + c * dy];
}

export function hexRgb(hex) {
  const h = String(hex).replace('#', '');
  const n = parseInt(h.length === 3 ? h.replace(/./g, '$&$&') : h, 16);
  return [((n >> 16) & 255) / 255, ((n >> 8) & 255) / 255, (n & 255) / 255];
}
