import { describe, it, expect } from 'vitest';
import { parseGrid, computeCandidates, solve, ALL } from '../../src/engine/sudoku.js';
import {
  findNextStep,
  findSingle,
  findStepByTechnique,
  applyStep,
  gradePuzzle,
  poolBand,
  describeStep,
  TECHNIQUES,
  ULTRA_STALL_EMPTIES,
} from '../../src/engine/logic.js';
import {
  INKALA_SOLUTION,
  ESCARGOT,
  EULER_1,
  TECHNIQUE_PUZZLES,
  TIER5_PUZZLES,
  ULTRA_STALL_50,
  ALIEN_STALL_49,
} from './fixtures.js';

const B = (v) => 1 << (v - 1);
const idx = (r, c) => r * 9 + c;
const emptyGrid = () => new Array(81).fill(0);
const fullCands = () => new Array(81).fill(ALL);
const elimSet = (step) => new Set(step.eliminations.map((e) => `${e.idx}:${e.value}`));
/** True if two cells share a row, column or box. */
const IS_LINKED = (a, b) =>
  a !== b &&
  (Math.floor(a / 9) === Math.floor(b / 9) ||
    a % 9 === b % 9 ||
    (Math.floor(a / 27) === Math.floor(b / 27) && Math.floor((a % 9) / 3) === Math.floor((b % 9) / 3)));

/** Run the logic solver, asserting every step agrees with the true solution. Returns the steps. */
function logicSolve(puzzleStr) {
  const grid = parseGrid(puzzleStr);
  const solution = solve(grid);
  const cand = computeCandidates(grid);
  const steps = [];
  for (;;) {
    const step = findNextStep(grid, cand);
    if (!step) break;
    if (step.placement) expect(step.placement.value).toBe(solution[step.placement.idx]);
    for (const e of step.eliminations) expect(e.value).not.toBe(solution[e.idx]);
    expect(step.tier).toBe(TECHNIQUES[step.technique].tier);
    applyStep(grid, cand, step);
    steps.push(step);
  }
  return { steps, grid, solution };
}

describe('tier 1: singles', () => {
  it('full house is preferred when one cell is missing', () => {
    const grid = parseGrid(INKALA_SOLUTION);
    grid[40] = 0;
    const step = findNextStep(grid);
    expect(step.technique).toBe('full-house');
    expect(step.placement).toEqual({ idx: 40, value: 4 });
    expect(step.unit).toEqual({ type: 'box', index: 4 });
    expect(step.eliminations).toEqual([]);
  });

  it('hidden single in a box', () => {
    // 1s at r2c5, r3c8, r5c2, r8c3 (1-based) leave r1c1 as the only spot for 1 in box 1.
    const grid = emptyGrid();
    grid[idx(1, 4)] = 1;
    grid[idx(2, 7)] = 1;
    grid[idx(4, 1)] = 1;
    grid[idx(7, 2)] = 1;
    const step = findNextStep(grid);
    expect(step).toMatchObject({
      technique: 'hidden-single',
      tier: 1,
      placement: { idx: 0, value: 1 },
      unit: { type: 'box', index: 0 },
      value: 1,
      cells: [0],
    });
    expect(findSingle(grid)).toEqual(step);
  });

  it('naked single', () => {
    const grid = emptyGrid();
    [1, 2, 3].forEach((v, c) => (grid[idx(4, c)] = v)); // row 5: 1 2 3
    [4, 5, 6].forEach((v, r) => (grid[idx(r, 4)] = v)); // column 5: 4 5 6
    grid[idx(3, 3)] = 7;
    grid[idx(5, 5)] = 8;
    const step = findStepByTechnique('naked-single', grid);
    expect(step).toMatchObject({ technique: 'naked-single', placement: { idx: 40, value: 9 }, unit: null });
  });

  it('findSingle returns null when only harder techniques apply', () => {
    const cand = fullCands();
    for (const r of [1, 2]) for (const c of [0, 1, 2]) cand[idx(r, c)] &= ~B(5);
    expect(findSingle(emptyGrid(), cand)).toBeNull();
    expect(findNextStep(emptyGrid(), cand).technique).toBe('locked-candidates-pointing');
  });
});

describe('tier 2: locked candidates', () => {
  it('pointing: 5 confined to row 1 inside box 1', () => {
    const cand = fullCands();
    for (let r = 1; r < 3; r++) for (let c = 0; c < 3; c++) cand[idx(r, c)] &= ~B(5);
    const step = findNextStep(emptyGrid(), cand);
    expect(step).toMatchObject({
      technique: 'locked-candidates-pointing',
      tier: 2,
      placement: null,
      cells: [0, 1, 2],
      unit: { type: 'box', index: 0 },
      targetUnit: { type: 'row', index: 0 },
      value: 5,
    });
    expect(elimSet(step)).toEqual(new Set([3, 4, 5, 6, 7, 8].map((c) => `${c}:5`)));
  });

  it('claiming: 5 in row 1 confined to box 1', () => {
    const cand = fullCands();
    for (let c = 3; c < 9; c++) cand[idx(0, c)] &= ~B(5);
    const step = findNextStep(emptyGrid(), cand);
    expect(step).toMatchObject({
      technique: 'locked-candidates-claiming',
      unit: { type: 'row', index: 0 },
      targetUnit: { type: 'box', index: 0 },
      value: 5,
    });
    expect(elimSet(step)).toEqual(new Set([9, 10, 11, 18, 19, 20].map((i) => `${i}:5`)));
  });

  it('does not mutate the candidates passed in', () => {
    const cand = fullCands();
    for (let c = 3; c < 9; c++) cand[idx(0, c)] &= ~B(5);
    const copy = cand.slice();
    findNextStep(emptyGrid(), cand);
    expect(cand).toEqual(copy);
  });
});

describe('tier 3: subsets', () => {
  it('naked pair in a row', () => {
    const cand = fullCands();
    cand[idx(0, 0)] = B(1) | B(2);
    cand[idx(0, 4)] = B(1) | B(2);
    const step = findNextStep(emptyGrid(), cand);
    expect(step).toMatchObject({
      technique: 'naked-pair',
      tier: 3,
      cells: [0, 4],
      unit: { type: 'row', index: 0 },
      values: [1, 2],
    });
    const expected = [];
    for (const c of [1, 2, 3, 5, 6, 7, 8]) expected.push(`${c}:1`, `${c}:2`);
    expect(elimSet(step)).toEqual(new Set(expected));
  });

  it('hidden pair in a row', () => {
    const cand = fullCands();
    for (let c = 0; c < 9; c++) if (c !== 0 && c !== 4) cand[idx(0, c)] &= ~(B(1) | B(2));
    const step = findNextStep(emptyGrid(), cand);
    expect(step).toMatchObject({ technique: 'hidden-pair', cells: [0, 4], values: [1, 2] });
    const expected = [];
    for (const i of [0, 4]) for (let v = 3; v <= 9; v++) expected.push(`${i}:${v}`);
    expect(elimSet(step)).toEqual(new Set(expected));
  });
});

describe('tier 4: fish and wings', () => {
  it('x-wing on 5 in rows 2 and 6, columns 3 and 7', () => {
    const cand = fullCands();
    for (const r of [1, 5]) for (let c = 0; c < 9; c++) if (c !== 2 && c !== 6) cand[idx(r, c)] &= ~B(5);
    const step = findNextStep(emptyGrid(), cand);
    expect(step).toMatchObject({
      technique: 'x-wing',
      tier: 4,
      value: 5,
      cells: [idx(1, 2), idx(1, 6), idx(5, 2), idx(5, 6)],
      baseUnits: [
        { type: 'row', index: 1 },
        { type: 'row', index: 5 },
      ],
      coverUnits: [
        { type: 'col', index: 2 },
        { type: 'col', index: 6 },
      ],
    });
    const expected = [];
    for (let r = 0; r < 9; r++) if (r !== 1 && r !== 5) expected.push(`${idx(r, 2)}:5`, `${idx(r, 6)}:5`);
    expect(elimSet(step)).toEqual(new Set(expected));
  });

  it('swordfish on 7 in rows 1, 5, 9', () => {
    const cand = fullCands();
    const allowed = { 0: [1, 4], 4: [4, 7], 8: [1, 7] };
    for (const [r, cols] of Object.entries(allowed)) {
      for (let c = 0; c < 9; c++) if (!cols.includes(c)) cand[idx(Number(r), c)] &= ~B(7);
    }
    expect(findStepByTechnique('x-wing', emptyGrid(), cand)).toBeNull();
    const step = findStepByTechnique('swordfish', emptyGrid(), cand);
    expect(step).toMatchObject({ technique: 'swordfish', value: 7 });
    expect(step.eliminations).toHaveLength(18);
    for (const e of step.eliminations) {
      expect([1, 4, 7]).toContain(e.idx % 9);
      expect([0, 4, 8]).not.toContain(Math.floor(e.idx / 9));
    }
    expect(findNextStep(emptyGrid(), cand).technique).toBe('swordfish');
  });

  it('xy-wing', () => {
    const cand = fullCands();
    cand[idx(0, 0)] = B(1) | B(2); // pivot
    cand[idx(0, 5)] = B(1) | B(3); // pincer x/z
    cand[idx(5, 0)] = B(2) | B(3); // pincer y/z
    const step = findStepByTechnique('xy-wing', emptyGrid(), cand);
    expect(step).toMatchObject({
      technique: 'xy-wing',
      cells: [idx(0, 0), idx(0, 5), idx(5, 0)],
      value: 3,
      values: [1, 2, 3],
      eliminations: [{ idx: idx(5, 5), value: 3 }],
    });
  });
});

/** Full candidates except value v, which is kept only in the listed cells of the listed lines. */
function restrict(v, keep) {
  const cand = fullCands();
  for (const [cells, line] of keep) for (const i of line) if (!cells.includes(i)) cand[i] &= ~B(v);
  return cand;
}
const rowCells = (r) => Array.from({ length: 9 }, (_, c) => idx(r, c));
const colCells = (c) => Array.from({ length: 9 }, (_, r) => idx(r, c));

describe('tier 5: entanglements', () => {
  it('tier-5 techniques come after every tier-4 technique', () => {
    const names = Object.keys(TECHNIQUES);
    const firstT5 = names.findIndex((t) => TECHNIQUES[t].tier === 5);
    expect(names.slice(0, firstT5).every((t) => TECHNIQUES[t].tier <= 4)).toBe(true);
    expect(names.slice(firstT5)).toEqual([
      'skyscraper',
      'two-string-kite',
      'xyz-wing',
      'jellyfish',
      'simple-coloring',
      'x-chain',
      'xy-chain',
    ]);
    for (const t of names.slice(firstT5)) {
      expect(TECHNIQUES[t].tier).toBe(5);
      expect(TECHNIQUES[t].weight).toBeGreaterThan(TECHNIQUES.swordfish.weight);
    }
  });

  it('skyscraper: 5 in rows 2 and 7 share column 1; the tops r2c5 and r7c6 are entangled', () => {
    const cand = restrict(5, [
      [[idx(1, 0), idx(1, 4)], rowCells(1)],
      [[idx(6, 0), idx(6, 5)], rowCells(6)],
    ]);
    const step = findNextStep(emptyGrid(), cand);
    expect(step).toMatchObject({
      technique: 'skyscraper',
      tier: 5,
      value: 5,
      placement: null,
      chain: [idx(1, 4), idx(1, 0), idx(6, 0), idx(6, 5)],
      baseUnits: [
        { type: 'row', index: 1 },
        { type: 'row', index: 6 },
      ],
      targetUnit: { type: 'col', index: 0 },
    });
    expect(step.cells).toEqual(step.chain);
    expect(step.links.map((l) => l.strong)).toEqual([true, false, true]);
    expect(elimSet(step)).toEqual(new Set([idx(0, 5), idx(2, 5), idx(7, 4), idx(8, 4)].map((i) => `${i}:5`)));
    const text = describeStep(step);
    expect(text).toContain('entangles r2c5 and r7c6');
    expect(text).toContain('r1c6, r3c6, r8c5 and r9c5 cannot be 5');
  });

  it('skyscraper: none when the tops line up (that is an X-Wing) or nothing sees both tops', () => {
    const xwing = restrict(5, [
      [[idx(1, 0), idx(1, 4)], rowCells(1)],
      [[idx(6, 0), idx(6, 4)], rowCells(6)],
    ]);
    expect(findStepByTechnique('skyscraper', emptyGrid(), xwing)).toBeNull();
    expect(findNextStep(emptyGrid(), xwing).technique).toBe('x-wing');
    // Tops in different bands and stacks: no cell sees both.
    const apart = restrict(5, [
      [[idx(0, 0), idx(0, 5)], rowCells(0)],
      [[idx(4, 0), idx(4, 7)], rowCells(4)],
    ]);
    expect(findStepByTechnique('skyscraper', emptyGrid(), apart)).toBeNull();
  });

  it('two-string kite: row 1 and column 8 meet in box 3; r1c2 and r6c8 are entangled', () => {
    const cand = restrict(3, [
      [[idx(0, 1), idx(0, 6)], rowCells(0)],
      [[idx(2, 7), idx(5, 7)], colCells(7)],
    ]);
    const step = findNextStep(emptyGrid(), cand);
    expect(step).toMatchObject({
      technique: 'two-string-kite',
      tier: 5,
      value: 3,
      chain: [idx(0, 1), idx(0, 6), idx(2, 7), idx(5, 7)],
      targetUnit: { type: 'box', index: 2 },
      eliminations: [{ idx: idx(5, 1), value: 3 }],
    });
    expect(describeStep(step)).toContain('r6c2 cannot be 3');
  });

  it('two-string kite: none when the inner ends are in different boxes', () => {
    const cand = restrict(3, [
      [[idx(0, 1), idx(0, 4)], rowCells(0)],
      [[idx(2, 7), idx(5, 7)], colCells(7)],
    ]);
    expect(findStepByTechnique('two-string-kite', emptyGrid(), cand)).toBeNull();
  });

  it('xyz-wing: pivot {1,2,3} with wings {1,3} and {2,3}', () => {
    const cand = fullCands();
    cand[idx(0, 0)] = B(1) | B(2) | B(3); // pivot
    cand[idx(0, 4)] = B(1) | B(3); // wing in the pivot's row
    cand[idx(1, 1)] = B(2) | B(3); // wing in the pivot's box
    const step = findNextStep(emptyGrid(), cand);
    expect(step).toMatchObject({
      technique: 'xyz-wing',
      tier: 5,
      cells: [idx(0, 0), idx(0, 4), idx(1, 1)],
      value: 3,
      values: [1, 2, 3],
      eliminations: [
        { idx: idx(0, 1), value: 3 },
        { idx: idx(0, 2), value: 3 },
      ],
    });
    expect(describeStep(step)).toContain('one of the three is 3');
    // Wings with the same pair: no XYZ-Wing.
    cand[idx(1, 1)] = B(1) | B(3);
    expect(findStepByTechnique('xyz-wing', emptyGrid(), cand)).toBeNull();
  });

  it('jellyfish on 7 in rows 4, 6, 7 and 9', () => {
    const allowed = { 3: [0, 4, 7, 8], 5: [0, 4, 7], 6: [0, 4, 8], 8: [0, 7, 8] };
    const cand = fullCands();
    for (const [r, cols] of Object.entries(allowed)) {
      for (let c = 0; c < 9; c++) if (!cols.includes(c)) cand[idx(Number(r), c)] &= ~B(7);
    }
    expect(findStepByTechnique('swordfish', emptyGrid(), cand)).toBeNull();
    const step = findNextStep(emptyGrid(), cand);
    expect(step).toMatchObject({
      technique: 'jellyfish',
      tier: 5,
      value: 7,
      baseUnits: [3, 5, 6, 8].map((index) => ({ type: 'row', index })),
      coverUnits: [0, 4, 7, 8].map((index) => ({ type: 'col', index })),
    });
    expect(step.eliminations).toHaveLength(20);
    for (const e of step.eliminations) {
      expect([0, 4, 7, 8]).toContain(e.idx % 9);
      expect([3, 5, 6, 8]).not.toContain(Math.floor(e.idx / 9));
    }
    expect(describeStep(step)).toBe(
      'In rows 4, 6, 7 and 9, 7 can only go in columns 1, 5, 8 and 9, so 7 can be removed from the rest of columns 1, 5, 8 and 9.',
    );
  });

  it('simple coloring trap: a chain of linked pairs on 4 (box 1, column 3, row 8)', () => {
    const cand = restrict(4, [
      [[idx(0, 0), idx(2, 2)], [0, 1, 2, 9, 10, 11, 18, 19, 20]],
      [[idx(2, 2), idx(7, 2)], colCells(2)],
      [[idx(7, 2), idx(7, 6)], rowCells(7)],
    ]);
    const step = findNextStep(emptyGrid(), cand);
    expect(step).toMatchObject({
      technique: 'simple-coloring',
      tier: 5,
      rule: 'trap',
      value: 4,
      colors: [
        [idx(0, 0), idx(7, 2)],
        [idx(2, 2), idx(7, 6)],
      ],
      eliminations: [{ idx: idx(0, 6), value: 4 }],
    });
    expect(step.cells).toEqual([idx(0, 0), idx(2, 2), idx(7, 2), idx(7, 6)]);
    expect(describeStep(step)).toContain('r1c7 sees a cell of each set, so cannot be 4');
  });

  it('simple coloring wrap: two cells of one color see each other', () => {
    const cand = restrict(4, [
      [[idx(0, 0), idx(0, 5)], rowCells(0)],
      [[idx(0, 5), idx(3, 5)], colCells(5)],
      [[idx(3, 5), idx(3, 1)], rowCells(3)],
      [[idx(3, 1), idx(1, 1)], colCells(1)],
    ]);
    const step = findStepByTechnique('simple-coloring', emptyGrid(), cand);
    expect(step).toMatchObject({ rule: 'wrap', value: 4, clash: [idx(0, 0), idx(1, 1)], falseColor: 0 });
    expect(elimSet(step)).toEqual(new Set([idx(0, 0), idx(1, 1), idx(3, 5)].map((i) => `${i}:4`)));
    expect(describeStep(step)).toContain('r1c1 and r2c2 are in the same set and see each other');
  });

  it('simple coloring: a single linked pair is not a chain', () => {
    const cand = restrict(4, [[[idx(0, 0), idx(0, 5)], rowCells(0)]]);
    expect(findStepByTechnique('simple-coloring', emptyGrid(), cand)).toBeNull();
  });

  it('x-chain of five links on 4: r1c1 and r5c8 are entangled', () => {
    const cand = restrict(4, [
      [[idx(0, 0), idx(0, 4)], rowCells(0)],
      [[idx(1, 3), idx(7, 3)], colCells(3)],
      [[idx(4, 7), idx(7, 7)], colCells(7)],
    ]);
    cand[idx(7, 0)] &= ~B(4); // otherwise a two-string kite (row 1, column 4) removes it first
    const step = findNextStep(emptyGrid(), cand);
    expect(step).toMatchObject({
      technique: 'x-chain',
      tier: 5,
      value: 4,
      eliminations: [{ idx: idx(4, 0), value: 4 }],
    });
    expect(step.chain).toHaveLength(6);
    expect(new Set([step.chain[0], step.chain[5]])).toEqual(new Set([idx(0, 0), idx(4, 7)]));
    expect(step.links.map((l) => l.strong)).toEqual([true, false, true, false, true]);
    for (const l of step.links) expect(IS_LINKED(l.from, l.to)).toBe(true);
    const text = describeStep(step);
    expect(text).toMatch(/^These two cells are entangled: r\d+c\d+ or r\d+c\d+ must be 4\./);
    expect(text).toContain('r5c1 cannot be 4');
    // Without the middle link there is no chain.
    const broken = cand.slice();
    broken[idx(4, 3)] |= B(4);
    expect(findStepByTechnique('x-chain', emptyGrid(), broken)).toBeNull();
  });

  it('xy-chain of four cells: r1c1 {1,2}, r1c6 {2,3}, r5c6 {3,4}, r5c9 {1,4}', () => {
    const cand = fullCands();
    cand[idx(0, 0)] = B(1) | B(2);
    cand[idx(0, 5)] = B(2) | B(3);
    cand[idx(4, 5)] = B(3) | B(4);
    cand[idx(4, 8)] = B(1) | B(4);
    expect(findStepByTechnique('xy-wing', emptyGrid(), cand)).toBeNull();
    const step = findNextStep(emptyGrid(), cand);
    expect(step).toMatchObject({
      technique: 'xy-chain',
      tier: 5,
      value: 1,
      chain: [idx(0, 0), idx(0, 5), idx(4, 5), idx(4, 8)],
      forced: [2, 3, 4, 1],
      eliminations: [
        { idx: idx(0, 8), value: 1 },
        { idx: idx(4, 0), value: 1 },
      ],
    });
    expect(describeStep(step)).toBe(
      'These two cells are entangled: r1c1 or r5c9 must be 1. Each cell in the chain holds only two values: ' +
        'if r1c1 is not 1 it is 2, so r1c6 is 3, so r5c6 is 4, so r5c9 is 1. So r1c9 and r5c1 cannot be 1.',
    );
    // Break the chain: r5c6 {3,5} no longer links to r5c9.
    cand[idx(4, 5)] = B(3) | B(5);
    expect(findStepByTechnique('xy-chain', emptyGrid(), cand)).toBeNull();
  });
});

describe('logical solves of known puzzles', () => {
  for (const [technique, puzzle] of Object.entries({ ...TECHNIQUE_PUZZLES, ...TIER5_PUZZLES })) {
    it(`${technique}: every step is sound and the technique is used`, () => {
      const { steps, grid, solution } = logicSolve(puzzle);
      expect(grid).toEqual(solution);
      expect(steps.some((s) => s.technique === technique)).toBe(true);
      for (const s of steps) expect(describeStep(s).length).toBeGreaterThan(10);
    });
  }
});

describe('gradePuzzle', () => {
  it('grades a singles-only puzzle', () => {
    const g = gradePuzzle(parseGrid(EULER_1));
    expect(g.solved).toBe(true);
    expect(g.maxTier).toBe(1);
    expect(g.clues).toBe(32);
    expect(g.difficulty).toBe('medium');
    expect(g.steps).toBe(49);
    expect(g.score).toBeGreaterThan(0);
  });

  it('grades technique puzzles into the expected bands', () => {
    const cases = {
      'locked-candidates-pointing': ['medium', 2],
      'naked-pair': ['hard', 3],
      'x-wing': ['alien', 4],
    };
    for (const [technique, [difficulty, tier]] of Object.entries(cases)) {
      const g = gradePuzzle(parseGrid(TECHNIQUE_PUZZLES[technique]));
      expect(g).toMatchObject({ solved: true, difficulty, maxTier: tier });
      expect(g.techniques[technique]).toBeGreaterThan(0);
      expect(poolBand(g)).toBe(difficulty);
    }
  });

  it('stallEmpties: 0 when tiers 1-3 suffice, else the empty cells left when they run out', () => {
    expect(gradePuzzle(parseGrid(TECHNIQUE_PUZZLES['naked-pair'])).stallEmpties).toBe(0);
    const g = gradePuzzle(parseGrid(TECHNIQUE_PUZZLES['x-wing']));
    expect(g.stallEmpties).toBeGreaterThan(0);
    expect(g.stallEmpties).toBeLessThan(81 - g.clues);
  });

  it('ultra: tier 4 with tiers 1-3 stalling at 50+ empty cells; 49 is still alien', () => {
    expect(ULTRA_STALL_EMPTIES).toBe(50);
    const ultra = gradePuzzle(parseGrid(ULTRA_STALL_50));
    expect(ultra).toMatchObject({ solved: true, maxTier: 4, stallEmpties: 50, difficulty: 'ultra' });
    expect(poolBand(ultra)).toBe('ultra'); // score 152, clues 23
    const alien = gradePuzzle(parseGrid(ALIEN_STALL_49));
    expect(alien).toMatchObject({ solved: true, maxTier: 4, stallEmpties: 49, difficulty: 'alien' });
    expect(poolBand(alien)).toBe('alien');
  });

  it('quantum: every puzzle that needs a tier-5 step', () => {
    for (const [technique, puzzle] of Object.entries(TIER5_PUZZLES)) {
      const g = gradePuzzle(parseGrid(puzzle));
      expect(g, technique).toMatchObject({ solved: true, maxTier: 5, difficulty: 'quantum' });
      expect(g.techniques[technique]).toBeGreaterThan(0);
      // Pooled only inside the quantum score window.
      expect(poolBand(g)).toBe(g.score >= 280 && g.score <= 410 && g.clues >= 22 && g.clues <= 26 ? 'quantum' : null);
      // Without tier 5 it does not solve.
      const t4 = gradePuzzle(parseGrid(puzzle), { maxTier: 4 });
      expect(t4.solved).toBe(false);
      expect(t4.difficulty).toBeNull();
    }
  });

  it('the maxTier option leaves tier-4 puzzles unchanged', () => {
    const p = parseGrid(TECHNIQUE_PUZZLES['xy-wing']);
    expect(gradePuzzle(p, { maxTier: 4 })).toEqual(gradePuzzle(p));
    expect(gradePuzzle(p, { maxTier: 3 }).solved).toBe(false);
  });

  it('reports puzzles beyond the technique set as unsolved', () => {
    const g = gradePuzzle(parseGrid(ESCARGOT));
    expect(g.solved).toBe(false);
    expect(g.difficulty).toBeNull();
    expect(poolBand(g)).toBeNull();
  });
});

describe('describeStep', () => {
  it('explains every tier-5 step of the fixture puzzles in plain words', () => {
    for (const puzzle of Object.values(TIER5_PUZZLES)) {
      const { steps } = logicSolve(puzzle);
      for (const s of steps.filter((x) => x.tier === 5)) {
        const text = describeStep(s, (v) => `glyph-${v}`);
        expect(text).toContain(`glyph-${s.value}`);
        expect(text).not.toMatch(/undefined|NaN|\[object/);
        if (s.technique !== 'jellyfish' && s.technique !== 'xyz-wing') expect(text).toMatch(/entangle/);
        // Every eliminated cell is named (a jellyfish names its rows and columns, like other fish).
        if (s.technique === 'jellyfish') continue;
        for (const e of s.eliminations) {
          const name = `r${Math.floor(e.idx / 9) + 1}c${(e.idx % 9) + 1}`;
          expect(text).toContain(name);
        }
      }
    }
  });

  it('tier-5 steps carry what the hint UI highlights', () => {
    for (const puzzle of Object.values(TIER5_PUZZLES)) {
      for (const s of logicSolve(puzzle).steps.filter((x) => x.tier === 5)) {
        expect(s).toHaveProperty('unit');
        expect(s.placement).toBeNull();
        expect(s.eliminations.length).toBeGreaterThan(0);
        expect(s.cells.length).toBeGreaterThanOrEqual(3);
        for (const i of s.cells) expect(i >= 0 && i < 81).toBe(true);
        if (s.chain) {
          expect(s.cells).toEqual(s.chain);
          expect(s.links).toHaveLength(s.chain.length - 1);
          s.links.forEach((l, k) => {
            expect([l.from, l.to]).toEqual([s.chain[k], s.chain[k + 1]]);
            expect(IS_LINKED(l.from, l.to)).toBe(true);
            expect(l.unit).not.toBeNull();
          });
        }
      }
    }
  });

  it('uses the value formatter', () => {
    const grid = parseGrid(INKALA_SOLUTION);
    grid[40] = 0;
    const text = describeStep(findNextStep(grid), (v) => `glyph-${v}`);
    expect(text).toContain('glyph-4');
    expect(text).toContain('r5c5');
    expect(text).toContain('box 5');
  });
});
