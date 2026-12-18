import { describe, it, expect, afterEach } from 'vitest';
import { createHash } from 'node:crypto';
import POOL from '../../src/data/puzzle-pool.json' with { type: 'json' };
import ORIGINAL from './pool-grades.json' with { type: 'json' };
import {
  DIFFICULTIES,
  ALL_DIFFICULTIES,
  DIFFICULTY_LABELS,
  POOL_SIZES,
  parsePuzzleId,
  getPuzzle,
  getPuzzleById,
  randomPuzzle,
  getDailyPuzzle,
  weekdayOf,
  getCampaignPuzzle,
  campaignDifficulty,
  CAMPAIGN,
} from '../../src/engine/pool.js';
import { parseGrid, countSolutions, isSolved, solve, computeCandidates } from '../../src/engine/sudoku.js';
import {
  gradePuzzle,
  poolBand,
  findNextStep,
  applyStep,
  TECHNIQUES,
  ULTRA_STALL_EMPTIES,
} from '../../src/engine/logic.js';

const avg = (a) => a.reduce((s, x) => s + x, 0) / a.length;

function expectConsistent(p) {
  expect(p.puzzle).toHaveLength(81);
  expect(p.solution).toHaveLength(81);
  expect(isSolved(p.solution)).toBe(true);
  p.puzzle.forEach((v, i) => {
    if (v) expect(v).toBe(p.solution[i]);
  });
  expect(p.clues).toBe(p.puzzle.filter(Boolean).length);
}

describe('pool file', () => {
  it('has the expected shape and no duplicates', () => {
    expect(POOL.version).toBe(1);
    expect(DIFFICULTIES).toEqual(['easy', 'medium', 'hard', 'alien']);
    expect(ALL_DIFFICULTIES).toEqual(['easy', 'medium', 'hard', 'alien', 'ultra', 'quantum']);
    expect(DIFFICULTY_LABELS.ultra).toBe('ULTRA');
    expect(DIFFICULTY_LABELS.quantum).toBe('Quantum Entanglements');
    expect(Object.keys(POOL).filter((k) => Array.isArray(POOL[k]))).toEqual(ALL_DIFFICULTIES);
    const all = new Set();
    for (const d of ALL_DIFFICULTIES) {
      expect(POOL[d].length).toBeGreaterThanOrEqual(100);
      expect(POOL_SIZES[d]).toBe(POOL[d].length);
      for (const s of POOL[d]) {
        expect(s).toMatch(/^[0-9]{81}$/);
        all.add(s);
      }
    }
    expect(all.size).toBe(ALL_DIFFICULTIES.reduce((n, d) => n + POOL[d].length, 0));
  });

  it('the four original pools are unchanged: same puzzles, bands and scores', () => {
    for (const d of DIFFICULTIES) {
      expect(createHash('sha256').update(POOL[d].join('\n')).digest('hex'), d).toBe(ORIGINAL.sha256[d]);
      expect(POOL[d]).toHaveLength(ORIGINAL[d].length);
      POOL[d].forEach((s, k) => {
        const g = gradePuzzle(parseGrid(s));
        expect(g.difficulty, s).toBe(d);
        expect(poolBand(g), s).toBe(d);
        expect(g.score, s).toBe(ORIGINAL[d][k]);
        expect(g.maxTier, s).toBeLessThanOrEqual(4);
      });
    }
  });

  // Full check of every pooled puzzle (~3s).
  it('every puzzle is unique and graded to its own band', () => {
    const clueRange = {
      easy: [36, 40],
      medium: [30, 34],
      hard: [25, 29],
      alien: [22, 26],
      ultra: [22, 26],
      quantum: [22, 26],
    };
    for (const d of ALL_DIFFICULTIES) {
      for (const s of POOL[d]) {
        const grid = parseGrid(s);
        expect(countSolutions(grid), s).toBe(1);
        const g = gradePuzzle(grid);
        expect(g.solved, s).toBe(true);
        expect(g.difficulty, s).toBe(d);
        expect(poolBand(g), s).toBe(d);
        expect(g.clues).toBeGreaterThanOrEqual(clueRange[d][0]);
        expect(g.clues).toBeLessThanOrEqual(clueRange[d][1]);
      }
    }
  });
});

describe('ultra and quantum pools', () => {
  const grades = Object.fromEntries(
    ['alien', 'ultra', 'quantum'].map((d) => [d, POOL[d].map((s) => gradePuzzle(parseGrid(s)))]),
  );
  const alienAvg = avg(grades.alien.map((g) => g.score));

  it('ULTRA averages 1.25 x Alien (within 4%) and every puzzle is well past a typical Alien one', () => {
    const scores = grades.ultra.map((g) => g.score);
    expect(avg(scores) / alienAvg).toBeGreaterThanOrEqual(1.25 * 0.96);
    expect(avg(scores) / alienAvg).toBeLessThanOrEqual(1.25 * 1.04);
    for (const g of grades.ultra) {
      expect(g.maxTier).toBe(4);
      expect(g.stallEmpties).toBeGreaterThanOrEqual(ULTRA_STALL_EMPTIES);
      expect(g.score).toBeGreaterThan(alienAvg);
    }
    // Alien never stalls that early.
    for (const g of grades.alien) expect(g.stallEmpties).toBeLessThan(ULTRA_STALL_EMPTIES);
  });

  it('Quantum Entanglements averages 2.5 x Alien (within 6%) and every puzzle needs tier 5', () => {
    const scores = grades.quantum.map((g) => g.score);
    expect(avg(scores) / alienAvg).toBeGreaterThanOrEqual(2.5 * 0.94);
    expect(avg(scores) / alienAvg).toBeLessThanOrEqual(2.5 * 1.06);
    const alienMax = Math.max(...grades.alien.map((g) => g.score));
    for (const g of grades.quantum) {
      expect(g.maxTier).toBe(5);
      expect(Object.keys(g.techniques).some((t) => TECHNIQUES[t].tier === 5)).toBe(true);
      expect(g.score).toBeGreaterThan(alienMax);
    }
  });

  it('is sorted easiest first', () => {
    for (const d of ['ultra', 'quantum']) {
      const scores = grades[d].map((g) => g.score);
      expect(scores).toEqual(scores.slice().sort((a, b) => a - b));
    }
  });

  it('every logic step agrees with the true solution', () => {
    for (const d of ['ultra', 'quantum']) {
      for (const s of POOL[d]) {
        const grid = parseGrid(s);
        const solution = solve(grid);
        const cand = computeCandidates(grid);
        for (;;) {
          const step = findNextStep(grid, cand);
          if (!step) break;
          if (step.placement) expect(step.placement.value, s).toBe(solution[step.placement.idx]);
          for (const e of step.eliminations) expect(e.value, s).not.toBe(solution[e.idx]);
          applyStep(grid, cand, step);
        }
        expect(grid, s).toEqual(solution);
      }
    }
  });
});

describe('getPuzzle', () => {
  it('returns a solution consistent with the puzzle', () => {
    for (const difficulty of ALL_DIFFICULTIES) {
      for (let k = 0; k < 10; k++) {
        const p = getPuzzle({ difficulty, seed: `consistency:${k}` });
        expect(p.difficulty).toBe(difficulty);
        expectConsistent(p);
        expect(countSolutions(p.puzzle)).toBe(1);
        expect(gradePuzzle(p.puzzle).difficulty).toBe(difficulty);
      }
    }
  });

  it('is deterministic per seed and varies across seeds', () => {
    const a = getPuzzle({ difficulty: 'hard', seed: 'abc' });
    expect(getPuzzle({ difficulty: 'hard', seed: 'abc' })).toEqual(a);
    expect(getPuzzle({ difficulty: 'hard', seed: 'abd' }).puzzle).not.toEqual(a.puzzle);
    expect(getPuzzle({ difficulty: 'hard', seed: 12345 })).toEqual(getPuzzle({ difficulty: 'hard', seed: 12345 }));
    expect(a.id).toMatch(/^hard:\d+:[0-9a-z]+$/);
  });

  it('honours index and round-trips through getPuzzleById', () => {
    const p = getPuzzle({ difficulty: 'medium', seed: 'x', index: 7 });
    expect(p.id.startsWith('medium:7:')).toBe(true);
    expect(getPuzzleById(p.id)).toEqual(p);
    const q = getPuzzle({ difficulty: 'alien', seed: 99 });
    expect(getPuzzleById(q.id)).toEqual(q);
  });

  it('serves ultra and quantum by seed, index and id', () => {
    for (const difficulty of ['ultra', 'quantum']) {
      const p = getPuzzle({ difficulty, seed: 'new-band' });
      expect(p.id).toMatch(new RegExp(`^${difficulty}:\\d+:[0-9a-z]+$`));
      expect(getPuzzleById(p.id)).toEqual(p);
      expect(getPuzzle({ difficulty, seed: 'new-band' })).toEqual(p);
      const q = getPuzzle({ difficulty, seed: 7, index: POOL[difficulty].length - 1 });
      expect(q.id.startsWith(`${difficulty}:${POOL[difficulty].length - 1}:`)).toBe(true);
      expect(parsePuzzleId(q.id)).toEqual({ difficulty, index: POOL[difficulty].length - 1, seedHash: expect.any(Number) });
      expect(getPuzzleById(q.id)).toEqual(q);
      expect(() => getPuzzleById(`${difficulty}:${POOL[difficulty].length}:abc`)).toThrow(/out of range/);
    }
  });

  it('parsePuzzleId splits ids and rejects bad ones', () => {
    expect(parsePuzzleId('medium:7:zz')).toEqual({ difficulty: 'medium', index: 7, seedHash: 35 * 36 + 35 });
    expect(() => parsePuzzleId('medium-7-zz')).toThrow(/Bad puzzle id/);
    expect(() => parsePuzzleId('impossible:1:a')).toThrow(/Unknown difficulty/);
  });

  it('rejects unknown difficulties', () => {
    expect(() => getPuzzle({ difficulty: 'impossible', seed: 1 })).toThrow();
  });

  it('randomPuzzle gives valid puzzles', () => {
    const p = randomPuzzle('easy');
    expect(p.difficulty).toBe('easy');
    expectConsistent(p);
  });
});

describe('getDailyPuzzle', () => {
  const realTZ = process.env.TZ;
  afterEach(() => {
    if (realTZ === undefined) delete process.env.TZ;
    else process.env.TZ = realTZ;
  });

  it('maps weekdays to difficulties', () => {
    const week = {
      '2026-11-02': 'easy', // Monday
      '2026-11-03': 'medium',
      '2026-11-04': 'medium',
      '2026-11-05': 'hard',
      '2026-11-06': 'hard',
      '2026-11-07': 'alien', // Saturday
      '2026-11-08': 'hard', // Sunday
    };
    for (const [date, difficulty] of Object.entries(week)) {
      const p = getDailyPuzzle(date);
      expect(p.difficulty).toBe(difficulty);
      expect(p.date).toBe(date);
      expectConsistent(p);
    }
    expect(weekdayOf('2024-02-29')).toBe(4);
    expect(weekdayOf('2000-01-01')).toBe(6);
  });

  it('is deterministic and independent of the local timezone', () => {
    const ref = getDailyPuzzle('2026-03-29');
    for (const tz of ['Pacific/Kiritimati', 'Pacific/Pago_Pago', 'UTC', 'America/Los_Angeles']) {
      process.env.TZ = tz;
      expect(weekdayOf('2026-03-29')).toBe(0);
      expect(getDailyPuzzle('2026-03-29')).toEqual(ref);
    }
    expect(getDailyPuzzle('2026-03-30').id).not.toBe(ref.id);
  });

  it('rejects malformed dates', () => {
    expect(() => getDailyPuzzle('11/03/2026')).toThrow();
  });
});

describe('campaign', () => {
  const levels = [];
  for (let s = 0; s < CAMPAIGN.sectors; s++) for (let l = 0; l < CAMPAIGN.levelsPerSector; l++) levels.push([s, l]);

  it('has 6 sectors of 9 levels with the documented ramp', () => {
    expect(CAMPAIGN).toEqual({ sectors: 6, levelsPerSector: 9 });
    const ramp = levels.map(([s, l]) => campaignDifficulty(s, l)[0]).join('');
    expect(ramp).toBe(
      'eeeeeeeee' + 'eeeemmmmm' + 'mmmmmmmmm' + 'mmmmhhhhh' + 'hhhhhhhhh' + 'hhhaaaaaa',
    );
  });

  it('is deterministic, valid and never reuses a base puzzle', () => {
    const used = new Set();
    const lastIndex = {};
    for (const [s, l] of levels) {
      const p = getCampaignPuzzle(s, l);
      expect(getCampaignPuzzle(s, l)).toEqual(p);
      expect(p).toMatchObject({ sector: s, level: l, difficulty: campaignDifficulty(s, l) });
      expectConsistent(p);
      const [difficulty, index] = p.id.split(':');
      const key = `${difficulty}:${index}`;
      expect(used.has(key)).toBe(false);
      used.add(key);
      // Within a difficulty, later levels use later (harder-graded) pool entries.
      if (difficulty in lastIndex) expect(Number(index)).toBeGreaterThan(lastIndex[difficulty]);
      lastIndex[difficulty] = Number(index);
    }
    expect(used.size).toBe(54);
  });

  it('rejects out-of-range levels', () => {
    expect(() => getCampaignPuzzle(6, 0)).toThrow();
    expect(() => getCampaignPuzzle(0, 9)).toThrow();
    expect(() => getCampaignPuzzle(-1, 0)).toThrow();
  });
});
