/* Deep Field colors. Linear-ish RGB, 0..1.

   ASTRO is the "real astrophoto" base: hydrogen-alpha crimson-magenta in the dense gas,
   doubly ionized oxygen teal on the edges, a plum/violet body. Each campaign sector has
   its own palette; a scene mixes the base with one of them (SECTOR_MIX, more for the
   sector backdrops), so every sky still reads as a real nebula. */

export const ASTRO = {
  ha: [0.95, 0.16, 0.42],
  o3: [0.12, 0.62, 0.66],
  body: [0.32, 0.10, 0.36],
};

/** One per campaign sector, in sector order (data/sectors.js; chapter 2 from 'frost' on).
    planet: three band colors for the session's extra planet; atmo: its rim glow. */
export const SECTOR_PALETTES = [
  { id: 'lunar', ha: [0.58, 0.34, 0.86], o3: [0.30, 0.68, 0.98], body: [0.10, 0.13, 0.30], dust: 0.8,
    planet: [[0.82, 0.88, 0.96], [0.52, 0.64, 0.84], [0.26, 0.32, 0.52]], atmo: [0.55, 0.75, 1.0] },
  { id: 'rings', ha: [0.98, 0.46, 0.22], o3: [0.26, 0.56, 0.72], body: [0.30, 0.11, 0.20], dust: 0.9,
    planet: [[0.96, 0.84, 0.60], [0.80, 0.56, 0.34], [0.50, 0.28, 0.20]], atmo: [1.0, 0.78, 0.5] },
  { id: 'pink', ha: [0.98, 0.15, 0.48], o3: [0.10, 0.72, 0.70], body: [0.34, 0.07, 0.34], dust: 1.0,
    planet: [[0.98, 0.78, 0.90], [0.80, 0.40, 0.62], [0.42, 0.16, 0.40]], atmo: [1.0, 0.55, 0.8] },
  { id: 'emerald', ha: [0.22, 0.88, 0.46], o3: [0.14, 0.70, 0.78], body: [0.05, 0.22, 0.17], dust: 1.25,
    planet: [[0.78, 0.96, 0.82], [0.36, 0.70, 0.52], [0.14, 0.34, 0.30]], atmo: [0.5, 1.0, 0.7] },
  { id: 'spiral', ha: [0.70, 0.30, 0.96], o3: [0.36, 0.56, 1.0], body: [0.15, 0.08, 0.34], dust: 0.9,
    planet: [[0.86, 0.80, 1.0], [0.58, 0.46, 0.90], [0.28, 0.20, 0.52]], atmo: [0.75, 0.6, 1.0] },
  { id: 'cluster', ha: [1.0, 0.56, 0.18], o3: [0.96, 0.80, 0.46], body: [0.30, 0.12, 0.07], dust: 0.85,
    planet: [[1.0, 0.70, 0.52], [0.82, 0.38, 0.24], [0.44, 0.14, 0.12]], atmo: [1.0, 0.6, 0.4] },
  // Chapter 2
  { id: 'frost', ha: [0.16, 0.38, 0.82], o3: [0.20, 0.48, 0.86], body: [0.04, 0.08, 0.22], dust: 0.8,
    planet: [[0.90, 0.96, 1.0], [0.62, 0.78, 0.92], [0.30, 0.42, 0.60]], atmo: [0.6, 0.85, 1.0] },
  { id: 'ember', ha: [1.0, 0.40, 0.08], o3: [1.0, 0.74, 0.20], body: [0.30, 0.08, 0.03], dust: 1.1,
    planet: [[1.0, 0.62, 0.30], [0.60, 0.22, 0.10], [0.20, 0.06, 0.05]], atmo: [1.0, 0.55, 0.2] },
  { id: 'tidal', ha: [0.16, 0.58, 0.96], o3: [0.24, 0.94, 0.66], body: [0.04, 0.12, 0.24], dust: 0.8,
    planet: [[0.70, 0.90, 1.0], [0.20, 0.50, 0.80], [0.05, 0.20, 0.40]], atmo: [0.4, 0.8, 1.0] },
  { id: 'storm', ha: [0.94, 0.70, 0.42], o3: [0.52, 0.60, 0.96], body: [0.22, 0.14, 0.18], dust: 1.0,
    planet: [[0.96, 0.86, 0.66], [0.78, 0.56, 0.40], [0.45, 0.30, 0.32]], atmo: [1.0, 0.85, 0.6] },
  { id: 'crystal', ha: [0.82, 0.34, 1.0], o3: [0.30, 0.94, 0.92], body: [0.14, 0.06, 0.26], dust: 0.85,
    planet: [[0.95, 0.80, 1.0], [0.55, 0.70, 1.0], [0.30, 0.20, 0.50]], atmo: [0.8, 0.6, 1.0] },
  { id: 'gate', ha: [0.88, 0.14, 0.08], o3: [0.36, 0.12, 0.46], body: [0.12, 0.02, 0.04], dust: 1.2,
    planet: [[0.80, 0.50, 0.40], [0.50, 0.20, 0.20], [0.20, 0.06, 0.08]], atmo: [1.0, 0.35, 0.25] },
];

/** The ringed gas giant always keeps its own warm bands, like the reference art. */
export const GIANT = {
  bands: [[0.95, 0.83, 0.64], [0.80, 0.55, 0.38], [0.58, 0.28, 0.26]],
  ring: [0.88, 0.74, 0.52],
};

export const SECTOR_MIX = 0.4;

const mix3 = (a, b, t) => a.map((v, i) => v + (b[i] - v) * t);
const parseRgb = (s) => String(s).split(',').map((v) => Number(v) / 255);

/**
 * The nebula colors for a scene: the astrophoto base pulled toward a sector palette, and
 * optionally toward a tint (Alien Duel: the rival's colors, as 'r, g, b' strings).
 */
export function nebulaColors(sector, { mix = SECTOR_MIX, tint = null } = {}) {
  const n = SECTOR_PALETTES.length;
  const p = SECTOR_PALETTES[((sector % n) + n) % n];
  let ha = mix3(ASTRO.ha, p.ha, mix);
  let o3 = mix3(ASTRO.o3, p.o3, mix);
  let body = mix3(ASTRO.body, p.body, mix * 0.5);
  if (tint) {
    const [c1, c2] = [parseRgb(tint[0]), parseRgb(tint[1] || tint[0])];
    ha = mix3(ha, c1, 0.45);
    o3 = mix3(o3, c2, 0.4);
    body = mix3(body, c1.map((v) => v * 0.3), 0.4);
  }
  return { ha, o3, body, dust: p.dust };
}
