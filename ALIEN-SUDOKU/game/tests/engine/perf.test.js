import { describe, it, expect } from 'vitest';
import POOL from '../../src/data/puzzle-pool.json' with { type: 'json' };
import { getPuzzle } from '../../src/engine/pool.js';
import { findNextStep, applyStep } from '../../src/engine/logic.js';
import { parseGrid, computeCandidates } from '../../src/engine/sudoku.js';

describe('performance', () => {
  it('200 getPuzzle() calls take < 1.5 s', () => {
    const t = performance.now();
    for (let k = 0; k < 200; k++) {
      const difficulty = ['easy', 'medium', 'hard', 'alien'][k % 4];
      getPuzzle({ difficulty, seed: `perf:${k}` });
    }
    expect(performance.now() - t).toBeLessThan(1500);
  });

  it('findNextStep on a fresh hard puzzle averages < 20 ms', () => {
    const puzzles = Array.from({ length: 50 }, (_, k) => getPuzzle({ difficulty: 'hard', seed: `perf-hint:${k}` }).puzzle);
    const t = performance.now();
    for (const p of puzzles) expect(findNextStep(p)).not.toBeNull();
    expect((performance.now() - t) / puzzles.length).toBeLessThan(20);
  });

  // Hints on the hardest band: every position along the logical solve of 25 quantum puzzles.
  // Each position is timed 3 times and the fastest run kept, so a busy machine's pauses do not
  // count (about 0.02 ms average and under 1 ms worst on a desktop CPU; generous limits for slow CI).
  it('findNextStep along quantum solves averages < 2 ms with no position over 50 ms', () => {
    const positions = [];
    for (const s of POOL.quantum.slice(-25)) {
      const grid = parseGrid(s);
      const cand = computeCandidates(grid);
      for (;;) {
        positions.push([grid.slice(), cand.slice()]);
        const step = findNextStep(grid, cand);
        if (!step) break;
        applyStep(grid, cand, step);
      }
    }
    const times = positions.map(([grid, cand]) => {
      let best = Infinity;
      for (let k = 0; k < 3; k++) {
        const t = performance.now();
        findNextStep(grid, cand);
        best = Math.min(best, performance.now() - t);
      }
      return best;
    });
    expect(times.reduce((a, b) => a + b, 0) / times.length).toBeLessThan(2);
    expect(Math.max(...times)).toBeLessThan(50);
  });
});
