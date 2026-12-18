/* Deep Field scene recipes. Pure: no DOM, no GL, so the unit tests can check them.

   A recipe is everything random about one sky: the sector palette and nebula shape, the
   stars, the planets, and what the game contributes (beam cargo, the 3x3 box in the beam,
   the figure on the rock, the crater peekers, background traffic, glyph constellations).

   Seeds:
   - Home / Quick Play: a fresh seed every visit, and never the same beam set twice in a row
     (pass the last beamKey as `avoid`; createSequencer does that for you).
   - Daily Transmission: `daily:<date>`, so everyone shares that day's sky.
   - Alien Duel: tinted toward the rival's colors (`tint`). */

import { createRng, hashString } from '../../engine/rng.js';
import { LINEUPS, HOLIDAY_SETS } from '../../data/glyphs/index.js';
import { getPuzzle } from '../../engine/pool.js';
import { SECTOR_PALETTES, HOLIDAY_PALETTES, nebulaColors } from './palettes.js';

/** Lineups whose glyphs are characters (faces), for the figure, the center cell and peekers. */
export const CHARACTER_LINEUPS = ['creatures', 'cadets', 'softies', 'hostile', 'gnarly', 'encounters'];
export const PEEKER_LINEUPS = ['hostile', 'gnarly'];
/** The Alien Duel rivals' looks (game/rival.js RIVALS). */
export const RIVAL_REFS = [['encounters', 1], ['creatures', 2], ['hostile', 2], ['gnarly', 1]];
/** The Visitors' moods (ui/encounter.js SHIP_SVG). */
export const VISITORS = ['normal', 'soft', 'cadet', 'hostile', 'gnarly'];

// Holiday crews only fly in their own event's sky (makeRecipe `holiday`).
const ALL_LINEUPS = Object.keys(LINEUPS).filter((k) => !HOLIDAY_SETS.includes(k));
const glyph = (set, n) => ({ kind: 'glyph', set, n });
const visitor = (mood) => ({ kind: 'visitor', mood });

/** A sprite reference -> a stable string key ('glyph:creatures:3', 'visitor:soft', 'ship:hostile'). */
export const refKey = (r) => (r.kind === 'glyph' ? `glyph:${r.set}:${r.n}` : `${r.kind}:${r.mood || r.set + ':' + r.n}`);

/** Every sprite the beam may carry: all glyphs of every lineup, the rivals and the Visitors.
    Characters are listed twice, so they turn up more often than planets and runes. */
export function cargoPool() {
  const pool = [];
  for (const set of ALL_LINEUPS) {
    const weight = CHARACTER_LINEUPS.includes(set) ? 2 : 1;
    for (let w = 0; w < weight; w++) for (let n = 1; n <= 9; n++) pool.push(glyph(set, n));
  }
  for (const [set, n] of RIVAL_REFS) pool.push(glyph(set, n));
  for (const mood of VISITORS) pool.push(visitor(mood), visitor(mood));
  return pool;
}

function pickUnique(rng, pool, count) {
  const out = [];
  const seen = new Set();
  for (const r of rng.shuffle(pool)) {
    const k = refKey(r);
    if (seen.has(k)) continue;
    seen.add(k);
    out.push(r);
    if (out.length >= count) break;
  }
  return out;
}

const range = (rng, a, b) => a + (b - a) * rng.next();

/** The beam's cargo set and its key. */
function beamSet(rng, count) {
  const cargo = pickUnique(rng, cargoPool(), count);
  return { cargo, beamKey: cargo.map(refKey).sort().join('|') };
}

/** A real 3x3 box: one box of a puzzle from the game's generator (its solution, so the box
    holds all nine glyphs), each cell from a shuffled lineup, a character's face in the center. */
function gridBox(rng, seed) {
  const puzzle = getPuzzle({ difficulty: rng.pick(['easy', 'medium', 'hard', 'alien']), seed: `deepfield:${seed}` });
  const box = rng.int(9);
  const r0 = Math.floor(box / 3) * 3, c0 = (box % 3) * 3;
  const digits = [];
  for (let r = 0; r < 3; r++) for (let c = 0; c < 3; c++) digits.push(puzzle.solution[(r0 + r) * 9 + c0 + c]);
  const lineups = rng.shuffle(ALL_LINEUPS);
  const cells = digits.map((d, i) => glyph(lineups[i % lineups.length], d));
  const faceSet = rng.pick(CHARACTER_LINEUPS);
  cells[4] = glyph(faceSet, digits[4]);
  return { puzzleId: puzzle.id, box, digits, cells, given: digits.map((_, i) => puzzle.puzzle[(r0 + Math.floor(i / 3)) * 9 + c0 + (i % 3)] !== 0) };
}

/**
 * The whole scene for a seed.
 * @param {string|number} seed
 * @param {{ avoid?: string, sector?: number, tint?: string[]|null, sectorMix?: number, cast?: object, holiday?: string|null }} opts
 *   cast: { giant, moon: {x, y, r} (x, y: share of the screen; r: share of its short side;
 *   r 0 hides it), extra: false hides the extra planet, swirl: {...} or false, feature: {...} }
 *   holiday: an alien holiday's key (data/holidays.js): its palette, its crew in the beam, on the
 *   rock and in the constellations, and star-snow for Frostlight. Without it the recipe is the
 *   same as it always was for that seed.
 */
export function makeRecipe(seed, { avoid = null, sector = null, tint = null, sectorMix, cast = null, holiday = null } = {}) {
  if (holiday && !HOLIDAY_PALETTES[holiday]) holiday = null;
  const rng = createRng(`df:${seed}`);
  // A random sky picks among chapter 1's palettes (as it always did); a sector asks for its own.
  const n = SECTOR_PALETTES.length;
  const sec = sector == null ? rng.int(6) : ((sector % n) + n) % n;
  const pal = SECTOR_PALETTES[sec];

  // Beam cargo, re-rolled (deterministically) until it differs from the last one shown.
  const cargoCount = 8 + rng.int(7); // 8..14
  let beam = beamSet(createRng(`df:${seed}:cargo`), cargoCount);
  for (let i = 1; avoid && beam.beamKey === avoid && i < 8; i++) beam = beamSet(createRng(`df:${seed}:cargo:${i}`), cargoCount);

  const chars = CHARACTER_LINEUPS.flatMap((set) => Array.from({ length: 9 }, (_, i) => glyph(set, i + 1)));
  const figure = rng.pick(chars);
  const peekers = pickUnique(rng, PEEKER_LINEUPS.flatMap((set) => Array.from({ length: 9 }, (_, i) => glyph(set, i + 1))), 3);
  const traffic = [
    ...pickUnique(rng, RIVAL_REFS.map(([set, n]) => ({ kind: 'ship', set, n })), 2),
    ...pickUnique(rng, VISITORS.map((mood) => ({ kind: 'ship', mood })), 2),
  ];
  const constellations = pickUnique(rng, ALL_LINEUPS.flatMap((set) => Array.from({ length: 9 }, (_, i) => glyph(set, i + 1))), 4);

  // The nebula's young stars: points inside the gas that light it from within.
  const glows = Array.from({ length: 6 }, () => ({
    x: range(rng, 0.05, 0.95), y: range(rng, 0.04, 0.6), r: range(rng, 0.05, 0.16), k: range(rng, 0.35, 1),
    warm: rng.next() < 0.35,
  }));

  const extraType = rng.pick(['ice', 'rocky', 'banded', 'ocean']);
  const swirl = { x: rng.next() < 0.5 ? range(rng, 0.1, 0.3) : range(rng, 0.7, 0.9), y: range(rng, 0.14, 0.34), size: range(rng, 0.07, 0.11), tilt: range(rng, 0.35, 0.6), angle: range(rng, -0.6, 0.6), dir: rng.next() < 0.5 ? -1 : 1 };
  if (cast?.swirl) Object.assign(swirl, cast.swirl);
  if (cast?.swirl === false) swirl.size = 1e-4; // no protoplanetary disk
  return {
    seed: String(seed),
    sector: sec,
    sectorId: pal.id,
    nebula: {
      ...nebulaColors(sec, { mix: sectorMix, tint, holiday }),
      offset: [range(rng, -40, 40), range(rng, -40, 40)],
      scale: range(rng, 1.4, 2.1),
      warp: range(rng, 1.9, 2.8),
      lanes: range(rng, 0.55, 0.95),
      glows,
    },
    swirl,
    starSeed: rng.int(0x7fffffff),
    poleX: range(rng, 0.35, 0.65),
    giant: { phase: rng.next(), tilt: range(rng, -0.42, -0.22), open: range(rng, 0.2, 0.34), storms: [range(rng, -0.5, 0.5), rng.next(), range(rng, -0.6, 0.6), rng.next()] },
    moon: { phase: rng.next(), craters: rng.int(1000) },
    extra: { type: extraType, palette: (HOLIDAY_PALETTES[holiday] || pal).planet, atmo: (HOLIDAY_PALETTES[holiday] || pal).atmo, side: rng.next() < 0.5 ? -1 : 1, phase: rng.next(), size: range(rng, 0.55, 1) },
    cargo: beam.cargo,
    beamKey: beam.beamKey,
    grid: gridBox(rng, seed),
    figure,
    peekers,
    traffic,
    constellations,
    crystals: rng.int(0x7fffffff),
    tint: tint || null,
    // Where the planets sit, when a still picture wants its own (tools/plates); else null.
    cast: cast ? { giant: cast.giant || null, moon: cast.moon || null, extra: cast.extra ?? null } : null,
    // A still picture's set piece (features.js), e.g. the chapter-2 backdrops; else null.
    feature: cast?.feature || null,
    holiday,
    snow: holiday === 'frostlight',
    ...(holiday ? holidayCast(seed, holiday, beam.cargo) : {}),
  };
}

/** An event sky's crew: the beam carries mostly holiday glyphs, one stands on the rock and two
    are drawn in the stars. Its own random stream, so the rest of the sky stays the same. */
function holidayCast(seed, holiday, cargo) {
  const rng = createRng(`df:${seed}:${holiday}`);
  const crew = rng.shuffle(Array.from({ length: 9 }, (_, i) => glyph(holiday, i + 1)));
  const keep = Math.max(2, Math.round(cargo.length / 3));
  const mixed = [...crew.slice(0, cargo.length - keep), ...cargo.slice(0, keep)];
  const out = rng.shuffle(mixed);
  return {
    cargo: out,
    beamKey: out.map(refKey).sort().join('|'),
    figure: crew[0],
    constellations: [crew[1], crew[2], ...rng.shuffle(cargo).filter((r) => r.kind === 'glyph').slice(0, 2)],
  };
}

/** Today's date as the Daily Transmission writes it (local time, YYYY-MM-DD). */
export function dateKey(d = new Date()) {
  const p = (n) => String(n).padStart(2, '0');
  return `${d.getFullYear()}-${p(d.getMonth() + 1)}-${p(d.getDate())}`;
}

/**
 * Seeds for a run of visits. `next()` gives a fresh recipe whose beam set differs from the
 * one before it. `remember` / `recall` keep the last beamKey across launches.
 */
export function createSequencer({ random = Math.random, recall = () => null, remember = () => {} } = {}) {
  let last = recall();
  return {
    next(opts = {}) {
      const seed = `v:${Math.floor(random() * 0x7fffffff).toString(36)}`;
      const recipe = makeRecipe(seed, { ...opts, avoid: last });
      last = recipe.beamKey;
      remember(last);
      return recipe;
    },
    last: () => last,
  };
}

/** A small stable number from a recipe, for things that vary per scene but not per frame. */
export const recipeHash = (r) => hashString(r.seed);
