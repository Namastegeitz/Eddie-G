/* The sprite atlas: the game's own glyph and character SVGs (and the Visitors' ship),
   rasterized at load into one 1024x1024 canvas of 128 px cells. Nothing is redrawn by
   hand: every picture comes from data/glyphs and data/ship-svg.js.

   code(ref) gives the number the sprite shader reads: cell index + 256 x span
   (span 2 = a 2x2 block, for the large figure). */

import { LINEUPS } from '../../data/glyphs/index.js';
import { SHIP_SVG } from '../../data/ship-svg.js';
import { refKey } from './seed.js';

export const CELL = 128;
export const GRID = 8;
const NS = 'xmlns="http://www.w3.org/2000/svg"';

let ship = null;
function shipParts() {
  if (ship) return ship;
  const defs = /<defs>([\s\S]*?)<\/defs>/.exec(SHIP_SVG)[1];
  const groups = {};
  const re = /<g class="enc-visitor v v-(\w+)"[^>]*>[\s\S]*?<\/g>/g;
  let m;
  while ((m = re.exec(SHIP_SVG))) groups[m[1]] = m[0];
  const inner = SHIP_SVG.replace(/^<svg[^>]*>/, '').replace(/<\/svg>\s*$/, '').replace(/<defs>[\s\S]*?<\/defs>/, '');
  const firstGroup = inner.search(/<g class="enc-visitor/);
  const body = inner.replace(re, '');
  ship = { defs, groups, before: body.slice(0, firstGroup), after: body.slice(firstGroup) };
  return ship;
}

/** The standalone SVG document for a sprite reference. */
export function svgFor(ref, size) {
  if (ref.kind === 'glyph') {
    const L = LINEUPS[ref.set];
    return `<svg ${NS} width="${size}" height="${size}" viewBox="0 0 64 64"><defs>${L.defs}</defs>${L.symbols[ref.n - 1]}</svg>`;
  }
  const s = shipParts();
  if (ref.kind === 'visitor') {
    return `<svg ${NS} width="${size}" height="${size}" viewBox="184 40 112 112"><defs>${s.defs}</defs>${s.groups[ref.mood] || ''}</svg>`;
  }
  // A small saucer carrying a Visitor (mood) or a Duel rival (set + n) under its dome.
  let pilot = '';
  let defs = s.defs;
  if (ref.mood) pilot = s.groups[ref.mood] || '';
  else if (ref.set) {
    const L = LINEUPS[ref.set];
    defs += L.defs;
    pilot = `<svg x="196" y="54" width="88" height="88" viewBox="0 0 64 64">${L.symbols[ref.n - 1]}</svg>`;
  }
  return `<svg ${NS} width="${size}" height="${size}" viewBox="0 -90 480 480"><defs>${defs}</defs>${s.before}${pilot}${s.after}</svg>`;
}

const images = new Map();
function loadSvg(svg) {
  if (images.has(svg)) return images.get(svg);
  const p = new Promise((resolve, reject) => {
    const img = new Image();
    const timer = setTimeout(() => reject(new Error('svg timeout')), 5000);
    img.onload = () => { clearTimeout(timer); resolve(img); };
    img.onerror = () => { clearTimeout(timer); reject(new Error('svg load')); };
    img.src = `data:image/svg+xml;charset=utf-8,${encodeURIComponent(svg)}`;
  });
  images.set(svg, p);
  p.catch(() => images.delete(svg));
  return p;
}

/**
 * Rasterize the sprites a recipe needs.
 * @param {object[]} refs  sprite references (seed.js)
 * @param {Set<string>} big  keys drawn in a 2x2 block
 * @returns {Promise<{ canvas: HTMLCanvasElement, code(ref): number, mask(ref): Uint8Array|null }>}
 */
export async function buildAtlas(refs, big = new Set()) {
  const canvas = document.createElement('canvas');
  canvas.width = canvas.height = CELL * GRID;
  const ctx = canvas.getContext('2d', { willReadFrequently: true }); // CPU-side: uploaded to WebGL once, no GPU readback
  const used = new Uint8Array(GRID * GRID);
  const alloc = (span) => {
    for (let y = 0; y <= GRID - span; y++) {
      for (let x = 0; x <= GRID - span; x++) {
        let ok = true;
        for (let j = 0; j < span && ok; j++) for (let i = 0; i < span && ok; i++) if (used[(y + j) * GRID + x + i]) ok = false;
        if (!ok) continue;
        for (let j = 0; j < span; j++) for (let i = 0; i < span; i++) used[(y + j) * GRID + x + i] = 1;
        return { x, y };
      }
    }
    return null;
  };
  const unique = new Map();
  for (const r of refs) if (r && !unique.has(refKey(r))) unique.set(refKey(r), r);
  const order = [...unique.entries()].sort((a, b) => (big.has(b[0]) ? 1 : 0) - (big.has(a[0]) ? 1 : 0));
  const codes = new Map();
  const masks = new Map();
  const jobs = [];
  for (const [key, ref] of order) {
    const span = big.has(key) ? 2 : 1;
    const at = alloc(span);
    if (!at) break;
    const pad = 3;
    const size = span * CELL - pad * 2;
    jobs.push(loadSvg(svgFor(ref, size)).then((img) => {
      ctx.drawImage(img, at.x * CELL + pad, at.y * CELL + pad, size, size);
      codes.set(key, at.y * GRID + at.x + span * 256);
      masks.set(key, () => maskOf(img));
    }).catch(() => { /* a sprite that fails to load is simply left out */ }));
  }
  await Promise.all(jobs);
  return {
    canvas,
    code: (ref) => (ref && codes.has(refKey(ref)) ? codes.get(refKey(ref)) : -1),
    mask: (ref) => {
      const f = ref && masks.get(refKey(ref));
      try { return f ? f() : null; } catch { return null; }
    },
  };
}

/** A 32x32 coverage mask of a sprite (1 = opaque), for glyph constellations. */
function maskOf(img) {
  const c = document.createElement('canvas');
  c.width = c.height = 32;
  const x = c.getContext('2d', { willReadFrequently: true });
  x.drawImage(img, 0, 0, 32, 32);
  const d = x.getImageData(0, 0, 32, 32).data;
  const m = new Uint8Array(32 * 32);
  for (let i = 0; i < m.length; i++) m[i] = d[i * 4 + 3] > 140 ? 1 : 0;
  return m;
}

/**
 * Turn a coverage mask into a constellation: up to `n` well-spread points on the shape
 * (farthest-point sampling) joined by a minimum spanning tree. Points are 0..1.
 */
export function constellationFrom(mask, n = 8, size = 32) {
  const pts = [];
  for (let y = 0; y < size; y++) for (let x = 0; x < size; x++) if (mask[y * size + x]) pts.push([(x + 0.5) / size, (y + 0.5) / size]);
  if (pts.length < 3) return null;
  // Start from the top-most point, then always take the point farthest from those chosen.
  let first = 0;
  for (let i = 1; i < pts.length; i++) if (pts[i][1] < pts[first][1]) first = i;
  const chosen = [pts[first]];
  const dist = pts.map((p) => Math.hypot(p[0] - pts[first][0], p[1] - pts[first][1]));
  while (chosen.length < n) {
    let best = -1, bd = 0.06;
    for (let i = 0; i < pts.length; i++) if (dist[i] > bd) { bd = dist[i]; best = i; }
    if (best < 0) break;
    const p = pts[best];
    chosen.push(p);
    for (let i = 0; i < pts.length; i++) dist[i] = Math.min(dist[i], Math.hypot(pts[i][0] - p[0], pts[i][1] - p[1]));
  }
  // Prim's minimum spanning tree.
  const inTree = [0];
  const edges = [];
  const rest = new Set(chosen.map((_, i) => i).slice(1));
  while (rest.size) {
    let bi = -1, bj = -1, bd = Infinity;
    for (const i of inTree) for (const j of rest) {
      const d = Math.hypot(chosen[i][0] - chosen[j][0], chosen[i][1] - chosen[j][1]);
      if (d < bd) { bd = d; bi = i; bj = j; }
    }
    edges.push([bi, bj]);
    inTree.push(bj);
    rest.delete(bj);
  }
  return { points: chosen, edges };
}
