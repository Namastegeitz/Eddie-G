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
  campaignChapter,
  campaignIndex,
  CAMPAIGN,
  CAMPAIGN_RAMP,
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
  const chapterOf = (s) => (s < 6 ? 0 : 1);

  it('has 12 sectors of 9 levels in two chapters, with the documented ramp', () => {
    expect(CAMPAIGN).toEqual({ sectors: 12, levelsPerSector: 9, chapters: [6, 6] });
    expect(CAMPAIGN_RAMP).toHaveLength(12);
    const ramp = levels.map(([s, l]) => campaignDifficulty(s, l)[0]).join('');
    expect(ramp).toBe(
      // Chapter 1: unchanged since launch.
      'eeeeeeeee' + 'eeeemmmmm' + 'mmmmmmmmm' + 'mmmmhhhhh' + 'hhhhhhhhh' + 'hhhaaaaaa' +
      // Chapter 2: Medium→Hard, Hard, Hard→Alien, Alien, Alien→ULTRA, ULTRA→Quantum.
      'mmmmhhhhh' + 'hhhhhhhhh' + 'hhhhaaaaa' + 'aaaaaaaaa' + 'aauuuuuuu' + 'uuuqqqqqq',
    );
    for (let s = 0; s < 12; s++) expect(campaignChapter(s)).toBe(chapterOf(s));
  });

  // Saves store stars by levelKey ('sector-level') for the puzzle that level always deals.
  // These are the chapter-1 puzzles as they were before chapter 2 existed: they must never move.
  const CHAPTER_1_IDS = [
    ['easy:3:7q9r4t', 'easy:37:vd3c1w', 'easy:51:svawih', 'easy:72:v8x3lj', 'easy:94:acbv8r', 'easy:116:1uxypjj', 'easy:145:1evtvyd', 'easy:172:mkyfzc', 'easy:206:8fmwuh'],
    ['easy:213:1x1cf6i', 'easy:251:10e4tpw', 'easy:262:1u3vapz', 'easy:278:1jjwufc', 'medium:1:vka47w', 'medium:24:3abs4k', 'medium:34:hljcc5', 'medium:59:1wxj11u', 'medium:68:3jjw45'],
    ['medium:94:op63l7', 'medium:114:1n1hog6', 'medium:116:7bg4gw', 'medium:141:rufsaf', 'medium:156:14oqu5k', 'medium:166:16ymq1z', 'medium:183:8pw2it', 'medium:208:pitdwq', 'medium:228:12b8l8'],
    ['medium:242:b2kl5n', 'medium:255:2xydmn', 'medium:275:1q8js39', 'medium:297:xl1q8e', 'hard:11:14d2qjg', 'hard:19:e929rm', 'hard:30:1a8godh', 'hard:51:13xv22u', 'hard:68:q4hjqq'],
    ['hard:84:1ysmatj', 'hard:100:y2awus', 'hard:105:5eac6j', 'hard:128:g1k97a', 'hard:142:cvk3zv', 'hard:157:m5pqhi', 'hard:167:1wwnxew', 'hard:189:s971eo', 'hard:201:inj8b7'],
    ['hard:219:3q21e2', 'hard:223:efppmd', 'hard:249:zjndq4', 'alien:9:4n9ws1', 'alien:42:tiwbx8', 'alien:57:1xqdc3', 'alien:96:lcf0ev', 'alien:124:uraagu', 'alien:139:v2hj80'],
  ];

  it('chapter 1 deals exactly the puzzles it always did (existing saves keep their stars)', () => {
    for (let s = 0; s < 6; s++) {
      for (let l = 0; l < 9; l++) {
        const p = getCampaignPuzzle(s, l);
        expect(p.id, `${s}-${l}`).toBe(CHAPTER_1_IDS[s][l]);
        expect(getPuzzleById(p.id).puzzle).toEqual(p.puzzle);
        expect(campaignIndex(s, l)).toBe(Number(p.id.split(':')[1]));
      }
    }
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
      // Within a chapter and a difficulty, later levels use later (harder-graded) pool entries.
      const band = `${chapterOf(s)}:${difficulty}`;
      if (band in lastIndex) expect(Number(index)).toBeGreaterThan(lastIndex[band]);
      lastIndex[band] = Number(index);
    }
    expect(used.size).toBe(108);
  });

  it('chapter 2 has its own indices: unique, in range, none shared with chapter 1', () => {
    const ch1 = new Set();
    for (let s = 0; s < 6; s++) for (let l = 0; l < 9; l++) ch1.add(`${campaignDifficulty(s, l)}:${campaignIndex(s, l)}`);
    const ch2 = new Set();
    for (let s = 6; s < 12; s++) {
      for (let l = 0; l < 9; l++) {
        const d = campaignDifficulty(s, l), i = campaignIndex(s, l);
        expect(Number.isInteger(i)).toBe(true);
        expect(i).toBeGreaterThanOrEqual(0);
        expect(i).toBeLessThan(POOL_SIZES[d]);
        expect(ch1.has(`${d}:${i}`), `${s}-${l} ${d}:${i}`).toBe(false);
        expect(ch2.has(`${d}:${i}`)).toBe(false);
        ch2.add(`${d}:${i}`);
      }
    }
    expect(ch2.size).toBe(54);
  });

  it('chapter 2 draws from the harder half of each band', () => {
    for (let s = 6; s < 12; s++) {
      for (let l = 0; l < 9; l++) {
        const d = campaignDifficulty(s, l);
        expect(campaignIndex(s, l)).toBeGreaterThanOrEqual(Math.floor(POOL_SIZES[d] * 0.45));
      }
    }
  });

  it('rejects out-of-range levels', () => {
    expect(() => getCampaignPuzzle(12, 0)).toThrow();
    expect(() => getCampaignPuzzle(0, 9)).toThrow();
    expect(() => getCampaignPuzzle(-1, 0)).toThrow();
    expect(() => campaignIndex(12, 0)).toThrow();
  });
});
