/**
 * Runtime puzzle delivery: pick a pre-generated, pre-graded base puzzle and
 * apply a random validity-preserving transform. No search at runtime beyond
 * one cached solve() per base puzzle.
 *
 * The pools (src/data/puzzle-pool.json, built by tools/gen-puzzles.mjs) are
 * sorted easiest first within each band.
 */
import POOL from '../data/puzzle-pool.json' with { type: 'json' };
import { parseGrid, solve } from './sudoku.js';
import { createRng, seedToUint32 } from './rng.js';
import { randomTransform, applyTransform } from './transform.js';

/** The difficulties the menus list (easiest first). */
export const DIFFICULTIES = ['easy', 'medium', 'hard', 'alien'];

/**
 * Every difficulty with a pool, easiest first: the menu four plus ULTRA and
 * Quantum Entanglements (logic.js has the rules). getPuzzle, ids and the
 * cache work for all of them; daily and campaign use only the first four.
 */
export const ALL_DIFFICULTIES = [...DIFFICULTIES, 'ultra', 'quantum'];

/** Display names, written like the screens' DIFF_LABEL maps (ULTRA is all capitals by design). */
export const DIFFICULTY_LABELS = {
  easy: 'Easy',
  medium: 'Medium',
  hard: 'Hard',
  alien: 'Alien',
  ultra: 'ULTRA',
  quantum: 'Quantum Entanglements',
};
/** The same names where space is tight (chips, tabs, the Duel picker). */
export const DIFFICULTY_SHORT = { ...DIFFICULTY_LABELS, quantum: 'Quantum' };

/** Number of base puzzles per difficulty. */
export const POOL_SIZES = Object.fromEntries(ALL_DIFFICULTIES.map((d) => [d, POOL[d].length]));

const cache = Object.fromEntries(ALL_DIFFICULTIES.map((d) => [d, new Map()]));

function base(difficulty, index) {
  let entry = cache[difficulty].get(index);
  if (!entry) {
    const puzzle = parseGrid(POOL[difficulty][index]);
    entry = { puzzle, solution: solve(puzzle) };
    cache[difficulty].set(index, entry);
  }
  return entry;
}

function checkDifficulty(difficulty) {
  if (!ALL_DIFFICULTIES.includes(difficulty)) throw new Error(`Unknown difficulty: ${difficulty}`);
}

function build(difficulty, index, seedHash) {
  const b = base(difficulty, index);
  const t = randomTransform(createRng((seedHash ^ 0x9e3779b9) >>> 0));
  const puzzle = applyTransform(b.puzzle, t);
  let clues = 0;
  for (let i = 0; i < 81; i++) if (puzzle[i]) clues++;
  return {
    id: `${difficulty}:${index}:${seedHash.toString(36)}`,
    difficulty,
    puzzle,
    solution: applyTransform(b.solution, t),
    clues,
  };
}

/**
 * Deterministic puzzle for a seed (string or number): the seed picks the base
 * puzzle and the transform. Pass `index` to force the base puzzle.
 * @returns {{ id: string, difficulty: string, puzzle: number[], solution: number[], clues: number }}
 */
export function getPuzzle({ difficulty, seed = 0, index } = {}) {
  checkDifficulty(difficulty);
  const seedHash = seedToUint32(typeof seed === 'number' ? seed : String(seed));
  const n = POOL[difficulty].length;
  const idx = index == null ? createRng(seedHash).int(n) : ((index % n) + n) % n;
  return build(difficulty, idx, seedHash);
}

/**
 * Split a puzzle id ("quantum:12:abc12") into { difficulty, index, seedHash }.
 * Throws on a malformed id, an unknown difficulty or an index past the pool.
 */
export function parsePuzzleId(id) {
  const m = /^(\w+):(\d+):([0-9a-z]+)$/.exec(String(id));
  if (!m) throw new Error(`Bad puzzle id: ${id}`);
  const [, difficulty, index, hash] = m;
  checkDifficulty(difficulty);
  const idx = Number(index);
  if (idx >= POOL[difficulty].length) throw new Error(`Puzzle id out of range: ${id}`);
  return { difficulty, index: idx, seedHash: parseInt(hash, 36) >>> 0 };
}

/** Rebuild a puzzle from its id ("medium:123:abc12"). Ids are stable while the pool file is unchanged. */
export function getPuzzleById(id) {
  const { difficulty, index, seedHash } = parsePuzzleId(id);
  return build(difficulty, index, seedHash);
}

/** A fresh random puzzle (Math.random seed). */
export function randomPuzzle(difficulty) {
  return getPuzzle({ difficulty, seed: Math.floor(Math.random() * 0x100000000) });
}

// ------------------------------------------------------------------ daily

/** Difficulty by UTC weekday (0 = Sunday). */
export const DAILY_DIFFICULTY = ['hard', 'easy', 'medium', 'medium', 'hard', 'hard', 'alien'];

function parseDate(dateStr) {
  const m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(String(dateStr));
  if (!m) throw new Error(`Expected YYYY-MM-DD, got ${dateStr}`);
  return [Number(m[1]), Number(m[2]), Number(m[3])];
}

/** Day of week (0 = Sunday) of a 'YYYY-MM-DD' calendar date, independent of the local timezone. */
export function weekdayOf(dateStr) {
  const [y, mo, d] = parseDate(dateStr);
  return new Date(Date.UTC(y, mo - 1, d)).getUTCDay();
}

/** The local calendar date as 'YYYY-MM-DD' (what "today" means to the player). */
export function localDateKey(date = new Date()) {
  const p = (n) => String(n).padStart(2, '0');
  return `${date.getFullYear()}-${p(date.getMonth() + 1)}-${p(date.getDate())}`;
}

/** The daily puzzle for a calendar date: Mon easy, Tue/Wed medium, Thu/Fri/Sun hard, Sat alien. */
export function getDailyPuzzle(dateStr) {
  const difficulty = DAILY_DIFFICULTY[weekdayOf(dateStr)];
  return { ...getPuzzle({ difficulty, seed: `daily:${dateStr}` }), date: dateStr };
}

// --------------------------------------------------------------- campaign

/** Sectors per chapter, in play order: chapter 1 is sectors 0-5, chapter 2 sectors 6-11. */
const CHAPTER_SIZES = [6, 6];
export const CAMPAIGN = { sectors: CHAPTER_SIZES.reduce((a, b) => a + b, 0), levelsPerSector: 9, chapters: CHAPTER_SIZES };

const E = 'easy', M = 'medium', H = 'hard', A = 'alien', U = 'ultra', Q = 'quantum';
/** Difficulty of every campaign level: one row per sector, one column per transmission. */
export const CAMPAIGN_RAMP = [
  // transmission:         1  2  3  4  5  6  7  8  9
  // Chapter 1 (never change these rows: saves keep their stars on these puzzles)
  /*  0 Lunar Outpost     */ [E, E, E, E, E, E, E, E, E],
  /*  1 Ring Belt         */ [E, E, E, E, M, M, M, M, M],
  /*  2 Pink Nebula       */ [M, M, M, M, M, M, M, M, M],
  /*  3 Emerald Pillars   */ [M, M, M, M, H, H, H, H, H],
  /*  4 Spiral Arm        */ [H, H, H, H, H, H, H, H, H],
  /*  5 Cluster Core      */ [H, H, H, A, A, A, A, A, A],
  // Chapter 2
  /*  6 Frost Comet Field */ [M, M, M, M, H, H, H, H, H],
  /*  7 Ember Moon        */ [H, H, H, H, H, H, H, H, H],
  /*  8 Tidal Ocean World */ [H, H, H, H, A, A, A, A, A],
  /*  9 Storm Giant       */ [A, A, A, A, A, A, A, A, A],
  /* 10 Crystal Belt      */ [A, A, U, U, U, U, U, U, U],
  /* 11 The Dark Gate     */ [U, U, U, Q, Q, Q, Q, Q, Q],
];

/** Chapter (0-based) of a sector. */
export function campaignChapter(sector) {
  let first = 0;
  for (let c = 0; c < CHAPTER_SIZES.length; c++) {
    first += CHAPTER_SIZES[c];
    if (sector < first) return c;
  }
  return CHAPTER_SIZES.length - 1;
}

/** Difficulty of a campaign level (sector 0..11, level 0..8). */
export function campaignDifficulty(sector, level) {
  return CAMPAIGN_RAMP[sector]?.[level] ?? CAMPAIGN_RAMP[CAMPAIGN_RAMP.length - 1][CAMPAIGN.levelsPerSector - 1];
}

function checkCampaign(sector, level) {
  const ok = (v, n) => Number.isInteger(v) && v >= 0 && v < n;
  if (!ok(sector, CAMPAIGN.sectors) || !ok(level, CAMPAIGN.levelsPerSector)) {
    throw new Error(`Campaign level out of range: ${sector}/${level}`);
  }
}

/* Where each chapter draws its levels in an (easiest-first) pool: the share of the entries no
   earlier chapter uses where it starts. Chapter 1 spreads over the whole band; chapter 2 takes
   the harder half of what is left. */
const CHAPTER_FROM = [0, 0.5];

/**
 * Base puzzle index of every campaign level ('sector:level' -> index), chapter by chapter.
 * Within a chapter, the k-th of its n levels of a difficulty draws from the k-th of n equal
 * slices of the pool entries no earlier chapter uses, so indices never repeat and difficulty
 * ramps up within the band. A new chapter only takes entries that are still free, so the
 * puzzles (ids, and the stars saved on them) of earlier chapters never move. Chapter 1's
 * picks are exactly the ones from before chapter 2 existed (tests/engine/pool.test.js pins them).
 */
const CAMPAIGN_INDEX = (() => {
  const picks = new Map();
  const used = {};
  let first = 0;
  CHAPTER_SIZES.forEach((count, c) => {
    // This chapter's levels of each difficulty, in play order.
    const slots = {};
    for (let s = first; s < first + count; s++) {
      for (let l = 0; l < CAMPAIGN.levelsPerSector; l++) (slots[campaignDifficulty(s, l)] ||= []).push(`${s}:${l}`);
    }
    for (const [difficulty, list] of Object.entries(slots)) {
      const taken = (used[difficulty] ||= new Set());
      const free = [];
      for (let i = 0; i < POOL[difficulty].length; i++) if (!taken.has(i)) free.push(i);
      const start = Math.floor(free.length * (CHAPTER_FROM[c] ?? 0.5));
      const size = free.length - start;
      const n = list.length;
      if (n > size) throw new Error(`Not enough ${difficulty} puzzles for campaign chapter ${c + 1}`);
      list.forEach((key, k) => {
        const lo = Math.floor((k * size) / n);
        const hi = Math.max(lo + 1, Math.floor(((k + 1) * size) / n));
        // Chapter 1 keeps its original seeds; later chapters get their own.
        const seed = c === 0 ? `campaign-pick:${difficulty}:${k}` : `campaign-pick:${c + 1}:${difficulty}:${k}`;
        picks.set(key, free[start + lo + createRng(seed).int(hi - lo)]);
      });
      for (const key of list) taken.add(picks.get(key));
    }
    first += count;
  });
  return picks;
})();

/** Base puzzle index of a campaign level in its difficulty's pool. */
export function campaignIndex(sector, level) {
  checkCampaign(sector, level);
  return CAMPAIGN_INDEX.get(`${sector}:${level}`);
}

/** Deterministic campaign puzzle (sector 0..11, level 0..8). */
export function getCampaignPuzzle(sector, level) {
  checkCampaign(sector, level);
  const difficulty = campaignDifficulty(sector, level);
  const index = CAMPAIGN_INDEX.get(`${sector}:${level}`);
  return { ...getPuzzle({ difficulty, seed: `campaign:${sector}:${level}`, index }), sector, level };
}
