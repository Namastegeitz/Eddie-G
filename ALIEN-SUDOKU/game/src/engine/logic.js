/**
 * Human-style logical solver: used for grading puzzles and for in-game hints.
 *
 * findNextStep() always returns the SIMPLEST applicable step, in this order:
 *   tier 1  full-house, hidden-single (boxes, then rows, then cols), naked-single
 *   tier 2  locked-candidates-pointing, locked-candidates-claiming
 *   tier 3  naked-pair, hidden-pair, naked-triple, hidden-triple
 *   tier 4  x-wing, swordfish, xy-wing, naked-quad, hidden-quad
 *   tier 5  "entanglements", tried only when tiers 1-4 find nothing (so every
 *           puzzle tiers 1-4 can solve grades exactly as before tier 5 existed):
 *           skyscraper, two-string-kite, xyz-wing, jellyfish, simple-coloring,
 *           x-chain (up to 11 links), xy-chain (up to 10 cells); shortest chain first
 * Unit-based techniques scan boxes 0-8, then rows 0-8, then columns 0-8.
 *
 * Step fields (hint UI): technique, tier, placement {idx, value} | null,
 * eliminations [{idx, value}], cells (the cells to highlight), unit | null,
 * value. Extra fields by technique: targetUnit (locked candidates, skyscraper,
 * kite), values (subsets, wings), baseUnits/coverUnits (fish), chain (cells in
 * chain order: skyscraper, kite, x-chain, xy-chain) with links [{from, to,
 * value, strong, unit}], forced (xy-chain), colors/rule/clash/seen (coloring).
 *
 * DIFFICULTY RULES (gradePuzzle). c = clue count, T = highest tier used,
 * S = stallEmpties, the empty cells left when tiers 1-3 first run out.
 *   The logic must solve the puzzle completely, otherwise difficulty = null
 *   (never pooled). Classification is total and invariant under the
 *   validity-preserving transforms in transform.js (T and S are properties of
 *   the tier closures, not of the order the solver happens to scan in):
 *     easy    T = 1, no naked single needed (full houses + hidden singles
 *             suffice) and c >= 36
 *     medium  T = 1 otherwise, or T = 2 with c >= 30
 *     hard    T = 2 with c <= 29, or T = 3 with c >= 26
 *     alien   T = 4 with S < 50, or T = 3 with c <= 25
 *     ultra   T = 4 with S >= 50: tiers 1-3 stall almost at once (the four
 *             older pools never get there: Alien peaks at S = 48)
 *     quantum T = 5: at least one tier-5 entanglement is needed
 *   Pool acceptance (tools/gen-puzzles.mjs) additionally restricts clues:
 *     easy   c 36-40 (and at least 75% of the steps are full houses or
 *            hidden singles in boxes, so the solve feels easy)
 *     medium c 30-34, and T = 2, or T = 1 with c <= 32 (the generator
 *            fills 40% of the medium pool with T = 2 puzzles by default)
 *     hard   c 25-29 (T is then 2 or 3, i.e. at least one tier-2/3 step)
 *     alien  c 22-26 (T = 4, or T = 3 with c <= 25)
 *     ultra   c 22-26 and grade score 150-185 (POOL_SCORE; Alien averages 134)
 *     quantum c 22-26 and grade score 280-410 (every one scores above any
 *             Alien puzzle; the band averages about 2.5 x Alien)
 * Every pooled puzzle is therefore fully solvable by findNextStep, so hints
 * never run dry.
 */

import {
  ALL,
  UNITS,
  ROWS,
  COLS,
  BOXES,
  PEERS,
  rowOf,
  colOf,
  boxOf,
  computeCandidates,
  popcount,
  maskToValues,
  isConsistent,
} from './sudoku.js';

const BIT = (v) => 1 << (v - 1);

/** Technique metadata in search order (simplest first). `weight` feeds the grade score. */
export const TECHNIQUES = {
  'full-house': { tier: 1, label: 'Full House', weight: 1 },
  'hidden-single': { tier: 1, label: 'Hidden Single', weight: 1 },
  'naked-single': { tier: 1, label: 'Naked Single', weight: 3 },
  'locked-candidates-pointing': { tier: 2, label: 'Pointing', weight: 8 },
  'locked-candidates-claiming': { tier: 2, label: 'Claiming', weight: 9 },
  'naked-pair': { tier: 3, label: 'Naked Pair', weight: 14 },
  'hidden-pair': { tier: 3, label: 'Hidden Pair', weight: 18 },
  'naked-triple': { tier: 3, label: 'Naked Triple', weight: 22 },
  'hidden-triple': { tier: 3, label: 'Hidden Triple', weight: 26 },
  'x-wing': { tier: 4, label: 'X-Wing', weight: 32 },
  swordfish: { tier: 4, label: 'Swordfish', weight: 42 },
  'xy-wing': { tier: 4, label: 'XY-Wing', weight: 38 },
  'naked-quad': { tier: 4, label: 'Naked Quad', weight: 44 },
  'hidden-quad': { tier: 4, label: 'Hidden Quad', weight: 50 },
  // Tier 5, "entanglements": strong links (a unit where a value fits exactly two cells, or a
  // cell with exactly two values) chained together. Tried only when tiers 1-4 find nothing.
  // Weights on the same scale as above: the two short one-value chains just past Swordfish,
  // XYZ-Wing a step past XY-Wing, Jellyfish past Hidden Quad, coloring and open-ended chains
  // last. Common human ratings put X-/XY-Chains near twice an X-Wing; these sit below that.
  skyscraper: { tier: 5, label: 'Skyscraper', weight: 44 },
  'two-string-kite': { tier: 5, label: 'Two-String Kite', weight: 46 },
  'xyz-wing': { tier: 5, label: 'XYZ-Wing', weight: 48 },
  jellyfish: { tier: 5, label: 'Jellyfish', weight: 54 },
  'simple-coloring': { tier: 5, label: 'Simple Coloring', weight: 56 },
  'x-chain': { tier: 5, label: 'X-Chain', weight: 62 },
  'xy-chain': { tier: 5, label: 'XY-Chain', weight: 66 },
};

// Unit scan order: boxes, rows, columns (indices into UNITS).
const UNIT_ORDER = [];
for (let b = 0; b < 9; b++) UNIT_ORDER.push(18 + b);
for (let r = 0; r < 9; r++) UNIT_ORDER.push(r);
for (let c = 0; c < 9; c++) UNIT_ORDER.push(9 + c);

const LINE_UNITS = [];
for (let u = 0; u < 18; u++) LINE_UNITS.push(u);

function unitRef(u) {
  if (u < 9) return { type: 'row', index: u };
  if (u < 18) return { type: 'col', index: u - 9 };
  return { type: 'box', index: u - 18 };
}

const IS_PEER = [];
for (let i = 0; i < 81; i++) {
  const a = new Uint8Array(81);
  for (const p of PEERS[i]) a[p] = 1;
  IS_PEER.push(a);
}

function makeStep(technique, fields) {
  return {
    technique,
    tier: TECHNIQUES[technique].tier,
    placement: null,
    eliminations: [],
    cells: [],
    unit: null,
    value: null,
    ...fields,
  };
}

/** All k-element combinations of arr (arr is small: at most 9 items). */
function combinations(arr, k) {
  const out = [];
  const cur = [];
  (function rec(start) {
    if (cur.length === k) {
      out.push(cur.slice());
      return;
    }
    for (let i = start; i <= arr.length - (k - cur.length); i++) {
      cur.push(arr[i]);
      rec(i + 1);
      cur.pop();
    }
  })(0);
  return out;
}

// ---------------------------------------------------------------- tier 1

function findFullHouse(grid, cand) {
  for (const u of UNIT_ORDER) {
    const unit = UNITS[u];
    let empty = -1;
    let emptyCount = 0;
    let used = 0;
    for (const i of unit) {
      if (grid[i]) used |= BIT(grid[i]);
      else {
        empty = i;
        emptyCount++;
      }
    }
    if (emptyCount !== 1) continue;
    const missing = ALL & ~used;
    if (popcount(missing) !== 1 || !(cand[empty] & missing)) continue;
    const value = maskToValues(missing)[0];
    return makeStep('full-house', {
      placement: { idx: empty, value },
      cells: [empty],
      unit: unitRef(u),
      value,
    });
  }
  return null;
}

function findHiddenSingle(grid, cand) {
  for (const u of UNIT_ORDER) {
    const unit = UNITS[u];
    let used = 0;
    for (const i of unit) if (grid[i]) used |= BIT(grid[i]);
    for (let v = 1; v <= 9; v++) {
      const bit = BIT(v);
      if (used & bit) continue;
      let pos = -1;
      let n = 0;
      for (const i of unit) {
        if (cand[i] & bit) {
          pos = i;
          if (++n > 1) break;
        }
      }
      if (n === 1) {
        return makeStep('hidden-single', {
          placement: { idx: pos, value: v },
          cells: [pos],
          unit: unitRef(u),
          value: v,
        });
      }
    }
  }
  return null;
}

function findNakedSingle(grid, cand) {
  for (let i = 0; i < 81; i++) {
    if (!grid[i] && popcount(cand[i]) === 1) {
      const value = maskToValues(cand[i])[0];
      return makeStep('naked-single', { placement: { idx: i, value }, cells: [i], value });
    }
  }
  return null;
}

// ---------------------------------------------------------------- tier 2

function findPointing(grid, cand) {
  for (let b = 0; b < 9; b++) {
    const box = BOXES[b];
    for (let v = 1; v <= 9; v++) {
      const bit = BIT(v);
      const cells = box.filter((i) => cand[i] & bit);
      if (cells.length < 2) continue;
      for (const [lineOf, lines, offset] of [
        [rowOf, ROWS, 0],
        [colOf, COLS, 9],
      ]) {
        const line = lineOf(cells[0]);
        if (!cells.every((i) => lineOf(i) === line)) continue;
        const eliminations = [];
        for (const i of lines[line]) {
          if (boxOf(i) !== b && cand[i] & bit) eliminations.push({ idx: i, value: v });
        }
        if (eliminations.length) {
          return makeStep('locked-candidates-pointing', {
            eliminations,
            cells,
            unit: { type: 'box', index: b },
            targetUnit: unitRef(offset + line),
            value: v,
          });
        }
      }
    }
  }
  return null;
}

function findClaiming(grid, cand) {
  for (const u of LINE_UNITS) {
    const unit = UNITS[u];
    for (let v = 1; v <= 9; v++) {
      const bit = BIT(v);
      const cells = unit.filter((i) => cand[i] & bit);
      if (cells.length < 2) continue;
      const b = boxOf(cells[0]);
      if (!cells.every((i) => boxOf(i) === b)) continue;
      const eliminations = [];
      for (const i of BOXES[b]) {
        if (!unit.includes(i) && cand[i] & bit) eliminations.push({ idx: i, value: v });
      }
      if (eliminations.length) {
        return makeStep('locked-candidates-claiming', {
          eliminations,
          cells,
          unit: unitRef(u),
          targetUnit: { type: 'box', index: b },
          value: v,
        });
      }
    }
  }
  return null;
}

// ------------------------------------------------------------ subsets (3/4)

const NAKED_NAMES = { 2: 'naked-pair', 3: 'naked-triple', 4: 'naked-quad' };
const HIDDEN_NAMES = { 2: 'hidden-pair', 3: 'hidden-triple', 4: 'hidden-quad' };

function findNakedSubset(grid, cand, k) {
  for (const u of UNIT_ORDER) {
    const unit = UNITS[u];
    const empties = unit.filter((i) => !grid[i]);
    if (empties.length <= k) continue;
    const pool = empties.filter((i) => popcount(cand[i]) >= 2 && popcount(cand[i]) <= k);
    if (pool.length < k) continue;
    for (const combo of combinations(pool, k)) {
      let union = 0;
      for (const i of combo) union |= cand[i];
      if (popcount(union) !== k) continue;
      const eliminations = [];
      for (const i of empties) {
        if (combo.includes(i)) continue;
        const hit = cand[i] & union;
        if (hit) for (const v of maskToValues(hit)) eliminations.push({ idx: i, value: v });
      }
      if (eliminations.length) {
        return makeStep(NAKED_NAMES[k], {
          eliminations,
          cells: combo,
          unit: unitRef(u),
          values: maskToValues(union),
        });
      }
    }
  }
  return null;
}

function findHiddenSubset(grid, cand, k) {
  for (const u of UNIT_ORDER) {
    const unit = UNITS[u];
    let used = 0;
    let emptyCount = 0;
    for (const i of unit) {
      if (grid[i]) used |= BIT(grid[i]);
      else emptyCount++;
    }
    if (emptyCount <= k) continue;
    // posMask[v]: 9-bit mask of positions (0..8 within the unit) where v is a candidate.
    const digits = [];
    const posMask = new Array(10).fill(0);
    for (let v = 1; v <= 9; v++) {
      if (used & BIT(v)) continue;
      let m = 0;
      for (let p = 0; p < 9; p++) if (cand[unit[p]] & BIT(v)) m |= 1 << p;
      posMask[v] = m;
      const n = popcount(m);
      if (n >= 2 && n <= k) digits.push(v);
    }
    if (digits.length < k) continue;
    for (const combo of combinations(digits, k)) {
      let union = 0;
      let subsetMask = 0;
      for (const v of combo) {
        union |= posMask[v];
        subsetMask |= BIT(v);
      }
      if (popcount(union) !== k) continue;
      const cells = [];
      const eliminations = [];
      for (let p = 0; p < 9; p++) {
        if (!(union & (1 << p))) continue;
        const i = unit[p];
        cells.push(i);
        const extra = cand[i] & ~subsetMask;
        if (extra) for (const v of maskToValues(extra)) eliminations.push({ idx: i, value: v });
      }
      if (eliminations.length) {
        return makeStep(HIDDEN_NAMES[k], {
          eliminations,
          cells,
          unit: unitRef(u),
          values: combo.slice(),
        });
      }
    }
  }
  return null;
}

// ---------------------------------------------------------------- tier 4

const FISH_NAMES = { 2: 'x-wing', 3: 'swordfish', 4: 'jellyfish' };

function findFish(grid, cand, n) {
  for (let v = 1; v <= 9; v++) {
    const bit = BIT(v);
    for (const baseIsRow of [true, false]) {
      // lineMask[l]: mask over the cross index (cols for row-based fish).
      const lines = [];
      const lineMask = new Array(9).fill(0);
      for (let l = 0; l < 9; l++) {
        let m = 0;
        for (let x = 0; x < 9; x++) {
          const i = baseIsRow ? l * 9 + x : x * 9 + l;
          if (cand[i] & bit) m |= 1 << x;
        }
        lineMask[l] = m;
        const pc = popcount(m);
        if (pc >= 2 && pc <= n) lines.push(l);
      }
      if (lines.length < n) continue;
      for (const combo of combinations(lines, n)) {
        let cover = 0;
        for (const l of combo) cover |= lineMask[l];
        if (popcount(cover) !== n) continue;
        const coverLines = [];
        for (let x = 0; x < 9; x++) if (cover & (1 << x)) coverLines.push(x);
        const eliminations = [];
        for (const x of coverLines) {
          for (let l = 0; l < 9; l++) {
            if (combo.includes(l)) continue;
            const i = baseIsRow ? l * 9 + x : x * 9 + l;
            if (cand[i] & bit) eliminations.push({ idx: i, value: v });
          }
        }
        if (!eliminations.length) continue;
        const cells = [];
        for (const l of combo) {
          for (const x of coverLines) {
            const i = baseIsRow ? l * 9 + x : x * 9 + l;
            if (cand[i] & bit) cells.push(i);
          }
        }
        cells.sort((a, b) => a - b);
        return makeStep(FISH_NAMES[n], {
          eliminations,
          cells,
          value: v,
          baseUnits: combo.map((l) => ({ type: baseIsRow ? 'row' : 'col', index: l })),
          coverUnits: coverLines.map((x) => ({ type: baseIsRow ? 'col' : 'row', index: x })),
        });
      }
    }
  }
  return null;
}

function findXYWing(grid, cand) {
  for (let pivot = 0; pivot < 81; pivot++) {
    const pm = cand[pivot];
    if (grid[pivot] || popcount(pm) !== 2) continue;
    const [x, y] = maskToValues(pm);
    const wings = PEERS[pivot].filter((i) => !grid[i] && popcount(cand[i]) === 2 && popcount(cand[i] & pm) === 1);
    for (const a of wings) {
      if (!(cand[a] & BIT(x))) continue; // a = {x, z}
      const zMask = cand[a] & ~pm;
      for (const b of wings) {
        if (b === a || cand[b] !== (BIT(y) | zMask)) continue; // b = {y, z}
        const z = maskToValues(zMask)[0];
        const eliminations = [];
        for (const i of PEERS[a]) {
          if (i !== b && i !== pivot && IS_PEER[b][i] && cand[i] & zMask) {
            eliminations.push({ idx: i, value: z });
          }
        }
        if (eliminations.length) {
          return makeStep('xy-wing', {
            eliminations,
            cells: [pivot, a, b],
            value: z,
            values: [x, y, z],
          });
        }
      }
    }
  }
  return null;
}

// ------------------------------------------------- tier 5: entanglements
//
// A strong link on value v: a unit where v fits exactly two cells (one of the
// two must be v). A weak link: two cells that see each other (they cannot both
// be v). Chains alternate the two; the cells at the two ends of a chain that
// starts and ends with a strong link are "entangled": at least one is v.

/** Cells (ascending) that hold candidate `bit` and see every cell in `ends`, excluding those cells. */
function seenByAll(cand, bit, ends) {
  const out = [];
  for (let i = 0; i < 81; i++) {
    if (!(cand[i] & bit)) continue;
    let ok = true;
    for (const e of ends) {
      if (!IS_PEER[e][i]) {
        ok = false;
        break;
      }
    }
    if (ok) out.push(i);
  }
  return out;
}

/** Lines (rows if byRow, else columns) where `bit` fits exactly two cells: [{ line, cells: [a, b] }]. */
function conjugateLines(cand, bit, byRow) {
  const out = [];
  for (let l = 0; l < 9; l++) {
    const cells = [];
    for (let x = 0; x < 9 && cells.length < 3; x++) {
      const i = byRow ? l * 9 + x : x * 9 + l;
      if (cand[i] & bit) cells.push(i);
    }
    if (cells.length === 2) out.push({ line: l, cells });
  }
  return out;
}

/** Strong-link partners per cell for value bit: partners[i] lists the cells conjugate to i (deduplicated). */
function strongPartners(cand, bit) {
  const partners = new Array(81);
  for (let i = 0; i < 81; i++) partners[i] = [];
  for (let u = 0; u < 27; u++) {
    let a = -1;
    let b = -1;
    let n = 0;
    for (const i of UNITS[u]) {
      if (cand[i] & bit) {
        if (++n === 1) a = i;
        else if (n === 2) b = i;
        else break;
      }
    }
    if (n !== 2) continue;
    if (!partners[a].includes(b)) partners[a].push(b);
    if (!partners[b].includes(a)) partners[b].push(a);
  }
  return partners;
}

/** The unit (row, then column, then box) holding both cells, or null. */
function sharedUnit(a, b) {
  if (rowOf(a) === rowOf(b)) return { type: 'row', index: rowOf(a) };
  if (colOf(a) === colOf(b)) return { type: 'col', index: colOf(a) };
  if (boxOf(a) === boxOf(b)) return { type: 'box', index: boxOf(a) };
  return null;
}

const strongLink = (from, to, value) => ({ from, to, value, strong: true, unit: sharedUnit(from, to) });
const weakLink = (from, to, value) => ({ from, to, value, strong: false, unit: sharedUnit(from, to) });

/**
 * Skyscraper: two parallel lines where v fits exactly two cells each, with one
 * end of each in a shared cross line. The two far ends ("tops") are entangled.
 */
function findSkyscraper(grid, cand) {
  for (let v = 1; v <= 9; v++) {
    const bit = BIT(v);
    for (const byRow of [true, false]) {
      const pairs = conjugateLines(cand, bit, byRow);
      const cross = byRow ? colOf : rowOf;
      for (let p = 0; p < pairs.length; p++) {
        for (let q = p + 1; q < pairs.length; q++) {
          const A = pairs[p].cells;
          const B = pairs[q].cells;
          for (let ka = 0; ka < 2; ka++) {
            for (let kb = 0; kb < 2; kb++) {
              const baseA = A[ka];
              const baseB = B[kb];
              const topA = A[1 - ka];
              const topB = B[1 - kb];
              if (cross(baseA) !== cross(baseB) || cross(topA) === cross(topB)) continue;
              const eliminations = seenByAll(cand, bit, [topA, topB]).map((idx) => ({ idx, value: v }));
              if (!eliminations.length) continue;
              const lineType = byRow ? 'row' : 'col';
              return makeStep('skyscraper', {
                eliminations,
                cells: [topA, baseA, baseB, topB],
                chain: [topA, baseA, baseB, topB],
                links: [strongLink(topA, baseA, v), weakLink(baseA, baseB, v), strongLink(baseB, topB, v)],
                value: v,
                baseUnits: [
                  { type: lineType, index: pairs[p].line },
                  { type: lineType, index: pairs[q].line },
                ],
                targetUnit: { type: byRow ? 'col' : 'row', index: cross(baseA) },
              });
            }
          }
        }
      }
    }
  }
  return null;
}

/**
 * Two-String Kite: a row and a column where v fits exactly two cells each; one
 * end of each sits in the same box. The two other ends are entangled.
 */
function findTwoStringKite(grid, cand) {
  for (let v = 1; v <= 9; v++) {
    const bit = BIT(v);
    const rowPairs = conjugateLines(cand, bit, true);
    if (!rowPairs.length) continue;
    const colPairs = conjugateLines(cand, bit, false);
    for (const R of rowPairs) {
      for (const C of colPairs) {
        for (let kr = 0; kr < 2; kr++) {
          for (let kc = 0; kc < 2; kc++) {
            const rowBase = R.cells[kr];
            const rowEnd = R.cells[1 - kr];
            const colBase = C.cells[kc];
            const colEnd = C.cells[1 - kc];
            if (boxOf(rowBase) !== boxOf(colBase)) continue;
            if (new Set([rowBase, rowEnd, colBase, colEnd]).size !== 4) continue;
            const eliminations = seenByAll(cand, bit, [rowEnd, colEnd]).map((idx) => ({ idx, value: v }));
            if (!eliminations.length) continue;
            return makeStep('two-string-kite', {
              eliminations,
              cells: [rowEnd, rowBase, colBase, colEnd],
              chain: [rowEnd, rowBase, colBase, colEnd],
              links: [strongLink(rowEnd, rowBase, v), weakLink(rowBase, colBase, v), strongLink(colBase, colEnd, v)],
              value: v,
              baseUnits: [
                { type: 'row', index: R.line },
                { type: 'col', index: C.line },
              ],
              targetUnit: { type: 'box', index: boxOf(rowBase) },
            });
          }
        }
      }
    }
  }
  return null;
}

/** XYZ-Wing: pivot {x,y,z} with wings {x,z} and {y,z}; one of the three is z. */
function findXYZWing(grid, cand) {
  for (let pivot = 0; pivot < 81; pivot++) {
    const pm = cand[pivot];
    if (grid[pivot] || popcount(pm) !== 3) continue;
    const wings = PEERS[pivot].filter((i) => !grid[i] && popcount(cand[i]) === 2 && !(cand[i] & ~pm));
    for (let p = 0; p < wings.length; p++) {
      for (let q = p + 1; q < wings.length; q++) {
        const a = wings[p];
        const b = wings[q];
        if (cand[a] === cand[b]) continue;
        const zMask = cand[a] & cand[b];
        const z = maskToValues(zMask)[0];
        const eliminations = seenByAll(cand, zMask, [pivot, a, b]).map((idx) => ({ idx, value: z }));
        if (!eliminations.length) continue;
        const x = maskToValues(cand[a] & ~zMask)[0];
        const y = maskToValues(cand[b] & ~zMask)[0];
        return makeStep('xyz-wing', { eliminations, cells: [pivot, a, b], value: z, values: [x, y, z] });
      }
    }
  }
  return null;
}

/**
 * Simple Coloring on one value: cells joined by strong links split into two
 * colors, and exactly one color holds v.
 *   wrap: two cells of one color see each other, so that color is false.
 *   trap: a cell that sees both colors cannot be v.
 */
function findSimpleColoring(grid, cand) {
  const color = new Int8Array(81);
  const comp = new Int8Array(81); // first cell of the chain a colored cell belongs to
  for (let v = 1; v <= 9; v++) {
    const bit = BIT(v);
    const partners = strongPartners(cand, bit);
    color.fill(-1);
    comp.fill(-1);
    for (let start = 0; start < 81; start++) {
      if (color[start] >= 0 || !partners[start].length) continue;
      const colors = [[], []];
      const queue = [start];
      color[start] = 0;
      comp[start] = start;
      for (let k = 0; k < queue.length; k++) {
        const i = queue[k];
        colors[color[i]].push(i);
        for (const j of partners[i]) {
          if (color[j] < 0) {
            color[j] = 1 - color[i];
            comp[j] = start;
            queue.push(j);
          }
        }
      }
      if (queue.length < 3) continue;
      colors[0].sort((a, b) => a - b);
      colors[1].sort((a, b) => a - b);
      const cells = queue.slice().sort((a, b) => a - b);
      // Wrap: one color sees itself.
      for (let c = 0; c < 2; c++) {
        const group = colors[c];
        for (let p = 0; p < group.length; p++) {
          for (let q = p + 1; q < group.length; q++) {
            if (!IS_PEER[group[p]][group[q]]) continue;
            return makeStep('simple-coloring', {
              eliminations: group.map((idx) => ({ idx, value: v })),
              cells,
              value: v,
              colors,
              rule: 'wrap',
              falseColor: c,
              clash: [group[p], group[q]],
            });
          }
        }
      }
      // Trap: cells outside this chain that see both colors.
      const eliminations = [];
      const seen = [];
      for (let i = 0; i < 81; i++) {
        if (!(cand[i] & bit) || comp[i] === start) continue;
        const a = colors[0].find((x) => IS_PEER[i][x]);
        if (a === undefined) continue;
        const b = colors[1].find((x) => IS_PEER[i][x]);
        if (b === undefined) continue;
        eliminations.push({ idx: i, value: v });
        seen.push([a, b]);
      }
      if (eliminations.length) {
        return makeStep('simple-coloring', { eliminations, cells, value: v, colors, rule: 'trap', seen });
      }
    }
  }
  return null;
}

// Chains longer than this are not searched (hint text and phone speed stay reasonable).
const MAX_X_CHAIN_LINKS = 11;
const MAX_XY_CHAIN_CELLS = 10;

/**
 * X-Chain on one value: strong link, weak link, strong link, ... strong link.
 * If the first cell is not v the last one is, so cells seeing both ends lose v.
 * The shortest chain wins (then lowest value, then lowest start and end cell).
 */
function findXChain(grid, cand) {
  let best = null;
  const dist = [new Int16Array(81), new Int16Array(81)]; // [0]: reached by a weak link (or start), [1]: by a strong link
  const prev = [new Int16Array(81), new Int16Array(81)];
  const queue = new Int16Array(162);
  for (let v = 1; v <= 9; v++) {
    const bit = BIT(v);
    const partners = strongPartners(cand, bit);
    const cellsV = [];
    for (let i = 0; i < 81; i++) if (cand[i] & bit) cellsV.push(i);
    if (cellsV.length < 4) continue;
    const peersV = new Array(81);
    for (const i of cellsV) peersV[i] = cellsV.filter((j) => IS_PEER[i][j]);
    for (const s of cellsV) {
      if (!partners[s].length) continue;
      dist[0].fill(-1);
      dist[1].fill(-1);
      dist[0][s] = 0;
      let head = 0;
      let tail = 0;
      queue[tail++] = s; // state = parity * 81 + cell
      const limit = best ? Math.min(best.links - 1, MAX_X_CHAIN_LINKS) : MAX_X_CHAIN_LINKS;
      while (head < tail) {
        const st = queue[head++];
        const par = st >= 81 ? 1 : 0;
        const x = st - par * 81;
        const d = dist[par][x];
        if (d >= limit) continue;
        const next = par === 0 ? partners[x] : peersV[x];
        const np = 1 - par;
        for (const y of next) {
          if (dist[np][y] >= 0) continue;
          dist[np][y] = d + 1;
          prev[np][y] = x;
          queue[tail++] = np * 81 + y;
        }
      }
      for (const e of cellsV) {
        const links = dist[1][e];
        if (e === s || links < 3 || links > limit) continue;
        if (best && links >= best.links) continue;
        if (!seenByAll(cand, bit, [s, e]).length) continue;
        // Rebuild the chain; skip it if a cell repeats.
        const chain = [e];
        let par = 1;
        let x = e;
        while (!(x === s && par === 0)) {
          x = prev[par][x];
          par = 1 - par;
          chain.push(x);
        }
        chain.reverse();
        if (new Set(chain).size !== chain.length) continue;
        best = { links, v, chain };
      }
      if (best && best.links === 3) break;
    }
    if (best && best.links === 3) break;
  }
  if (!best) return null;
  const { v, chain } = best;
  const bit = BIT(v);
  const s = chain[0];
  const e = chain[chain.length - 1];
  const links = [];
  for (let k = 0; k + 1 < chain.length; k++) {
    links.push(k % 2 === 0 ? strongLink(chain[k], chain[k + 1], v) : weakLink(chain[k], chain[k + 1], v));
  }
  return makeStep('x-chain', {
    eliminations: seenByAll(cand, bit, [s, e]).map((idx) => ({ idx, value: v })),
    cells: chain.slice(),
    chain,
    links,
    value: v,
  });
}

/**
 * XY-Chain: cells with exactly two candidates, each linked to the next by a
 * shared value. If the first cell is not z, the last one is z, so cells seeing
 * both ends lose z. The shortest chain wins.
 */
function findXYChain(grid, cand) {
  const biv = [];
  for (let i = 0; i < 81; i++) if (!grid[i] && popcount(cand[i]) === 2) biv.push(i);
  if (biv.length < 4) return null;
  const bivPeers = new Array(81);
  for (const i of biv) bivPeers[i] = biv.filter((j) => IS_PEER[i][j]);
  // State = cell * 10 + the value that cell is forced to be.
  const dist = new Int16Array(810);
  const prev = new Int16Array(810);
  const queue = new Int16Array(810);
  let best = null;
  for (const s of biv) {
    for (const z of maskToValues(cand[s])) {
      const zBit = BIT(z);
      const limit = best ? Math.min(best.cells - 1, MAX_XY_CHAIN_CELLS) : MAX_XY_CHAIN_CELLS;
      dist.fill(-1);
      const first = maskToValues(cand[s] & ~zBit)[0];
      const st0 = s * 10 + first;
      dist[st0] = 1; // number of cells in the chain so far
      let head = 0;
      let tail = 0;
      queue[tail++] = st0;
      let found = null;
      while (head < tail && !found) {
        const st = queue[head++];
        const x = (st / 10) | 0;
        const t = st % 10;
        const d = dist[st];
        if (d >= limit) continue;
        for (const y of bivPeers[x]) {
          if (!(cand[y] & BIT(t))) continue;
          const u = maskToValues(cand[y] & ~BIT(t))[0];
          const ns = y * 10 + u;
          if (dist[ns] >= 0) continue;
          dist[ns] = d + 1;
          prev[ns] = st;
          queue[tail++] = ns;
          if (u === z && y !== s && d + 1 >= 4 && seenByAll(cand, zBit, [s, y]).length) {
            found = ns;
            break;
          }
        }
      }
      if (!found) continue;
      const chain = [];
      const forced = [];
      for (let st = found; ; st = prev[st]) {
        chain.push((st / 10) | 0);
        forced.push(st % 10);
        if (st === st0) break;
      }
      chain.reverse();
      forced.reverse();
      if (new Set(chain).size !== chain.length) continue;
      if (best && chain.length >= best.cells) continue;
      best = { cells: chain.length, chain, forced, z };
      if (best.cells === 4) break;
    }
    if (best && best.cells === 4) break;
  }
  if (!best) return null;
  const { chain, forced, z } = best;
  const s = chain[0];
  const e = chain[chain.length - 1];
  const links = [];
  for (let k = 0; k + 1 < chain.length; k++) links.push(weakLink(chain[k], chain[k + 1], forced[k]));
  return makeStep('xy-chain', {
    eliminations: seenByAll(cand, BIT(z), [s, e]).map((idx) => ({ idx, value: z })),
    cells: chain.slice(),
    chain,
    links,
    value: z,
    // forced[k]: the value chain[k] takes if the first cell is not z (the last one is then z).
    forced,
  });
}

// ----------------------------------------------------------------- driver

const FINDER_BY_NAME = {
  'full-house': findFullHouse,
  'hidden-single': findHiddenSingle,
  'naked-single': findNakedSingle,
  'locked-candidates-pointing': findPointing,
  'locked-candidates-claiming': findClaiming,
  'naked-pair': (g, c) => findNakedSubset(g, c, 2),
  'hidden-pair': (g, c) => findHiddenSubset(g, c, 2),
  'naked-triple': (g, c) => findNakedSubset(g, c, 3),
  'hidden-triple': (g, c) => findHiddenSubset(g, c, 3),
  'x-wing': (g, c) => findFish(g, c, 2),
  swordfish: (g, c) => findFish(g, c, 3),
  'xy-wing': findXYWing,
  'naked-quad': (g, c) => findNakedSubset(g, c, 4),
  'hidden-quad': (g, c) => findHiddenSubset(g, c, 4),
  skyscraper: findSkyscraper,
  'two-string-kite': findTwoStringKite,
  'xyz-wing': findXYZWing,
  jellyfish: (g, c) => findFish(g, c, 4),
  'simple-coloring': findSimpleColoring,
  'x-chain': findXChain,
  'xy-chain': findXYChain,
};
// Simplest first: the key order of TECHNIQUES.
const FINDERS = Object.keys(TECHNIQUES).map((name) => FINDER_BY_NAME[name]);
const TECHNIQUE_TIERS = Object.keys(TECHNIQUES).map((name) => TECHNIQUES[name].tier);
const SINGLE_FINDERS = FINDERS.slice(0, 3);

/** Working candidates: caller's masks (if any) intersected with the grid's basic candidates. */
function workingCandidates(grid, candidates) {
  const basic = computeCandidates(grid);
  if (!candidates) return basic;
  for (let i = 0; i < 81; i++) basic[i] &= candidates[i];
  return basic;
}

function runFinders(finders, grid, cand) {
  for (const f of finders) {
    const step = f(grid, cand);
    if (step) return step;
  }
  return null;
}

/**
 * The simplest applicable logical step, or null if none of the techniques apply
 * (or the grid is already full).
 * @param {number[]} grid 81 ints
 * @param {number[]} [candidates] 81 masks to work from (eliminations carry over);
 *   always intersected with the grid's basic candidates, never mutated.
 */
export function findNextStep(grid, candidates) {
  return runFinders(FINDERS, grid, workingCandidates(grid, candidates));
}

/** Only tier-1 steps (full-house / hidden-single / naked-single). For "explain the next move" hints. */
export function findSingle(grid, candidates) {
  return runFinders(SINGLE_FINDERS, grid, workingCandidates(grid, candidates));
}

/** Look for one specific technique only (e.g. 'x-wing'); null if it does not apply. */
export function findStepByTechnique(technique, grid, candidates) {
  const finder = FINDER_BY_NAME[technique];
  if (!finder) throw new Error(`Unknown technique: ${technique}`);
  return finder(grid, workingCandidates(grid, candidates));
}

/**
 * Apply a step in place: placement sets the cell and removes the value from its
 * peers' candidates; eliminations clear candidate bits.
 */
export function applyStep(grid, candidates, step) {
  if (step.placement) {
    const { idx, value } = step.placement;
    grid[idx] = value;
    candidates[idx] = 0;
    const bit = BIT(value);
    for (const p of PEERS[idx]) candidates[p] &= ~bit;
  }
  for (const { idx, value } of step.eliminations) candidates[idx] &= ~BIT(value);
}

/**
 * Grade a puzzle by solving it with findNextStep on a working copy.
 * @param {number[]} grid
 * @param {{ maxTier?: number }} [opts] maxTier: use only techniques up to this tier (default: all).
 *   A puzzle that needs more is then reported unsolved; the generator uses this to skip
 *   tier-5 searches when it only wants tier-4 puzzles.
 * @returns {{ solved: boolean,
 *   difficulty: 'easy'|'medium'|'hard'|'alien'|'ultra'|'quantum'|null, maxTier: number,
 *   score: number, steps: number, clues: number, techniques: Record<string, number>,
 *   easyRatio: number, stallEmpties: number }}
 *   easyRatio = share of steps that are full houses or hidden singles in boxes.
 *   stallEmpties = empty cells left when tiers 1-3 first run out (0 if they never do).
 */
export function gradePuzzle(grid, opts = {}) {
  const finders = opts.maxTier ? FINDERS.filter((f, k) => TECHNIQUE_TIERS[k] <= opts.maxTier) : FINDERS;
  const g = Array.from(grid, (v) => v | 0);
  let clues = 0;
  for (let i = 0; i < 81; i++) if (g[i]) clues++;
  const cand = computeCandidates(g);
  const techniques = {};
  let maxTier = 0;
  let score = 0;
  let steps = 0;
  let easySteps = 0;
  let empties = 81 - clues;
  let stallEmpties = 0;
  const consistent = isConsistent(g);
  while (consistent && empties > 0) {
    const step = runFinders(finders, g, cand);
    if (!stallEmpties && (!step || step.tier >= 4)) stallEmpties = empties;
    if (!step) break;
    applyStep(g, cand, step);
    if (step.placement) empties--;
    steps++;
    techniques[step.technique] = (techniques[step.technique] || 0) + 1;
    score += TECHNIQUES[step.technique].weight;
    if (step.tier > maxTier) maxTier = step.tier;
    if (step.technique === 'full-house' || (step.technique === 'hidden-single' && step.unit.type === 'box')) {
      easySteps++;
    }
  }
  const solved = consistent && empties === 0 && isConsistent(g);
  return {
    solved,
    difficulty: solved ? classify(maxTier, clues, !techniques['naked-single'], stallEmpties) : null,
    maxTier,
    score,
    steps,
    clues,
    techniques,
    easyRatio: steps ? easySteps / steps : 1,
    stallEmpties,
  };
}

/** Ultra: tiers 1-3 run out with at least this many cells still empty (see the rules at the top). */
export const ULTRA_STALL_EMPTIES = 50;

/** Difficulty band from max tier, clue count and stall point (see rules at the top of this file). */
function classify(maxTier, clues, noNakedSingles, stallEmpties) {
  if (maxTier >= 5) return 'quantum';
  if (maxTier === 4) return stallEmpties >= ULTRA_STALL_EMPTIES ? 'ultra' : 'alien';
  if (maxTier === 3) return clues <= 25 ? 'alien' : 'hard';
  if (maxTier === 2) return clues <= 29 ? 'hard' : 'medium';
  return noNakedSingles && clues >= 36 ? 'easy' : 'medium';
}

/** Grade-score window for pool acceptance of the two hardest bands (see the rules at the top). */
export const POOL_SCORE = { ultra: [150, 185], quantum: [280, 410] };

/**
 * Pool acceptance test used by the generator: the difficulty band this puzzle
 * may be pooled under, or null. `grade` is a gradePuzzle() result.
 */
export function poolBand(grade) {
  if (!grade.solved) return null;
  const { difficulty, clues, maxTier, score } = grade;
  if (difficulty === 'easy') return clues <= 40 && grade.easyRatio >= 0.75 ? 'easy' : null;
  if (difficulty === 'medium') {
    if (clues < 30 || clues > 34) return null;
    return maxTier === 2 || clues <= 32 ? 'medium' : null;
  }
  if (difficulty === 'hard') return clues >= 25 && clues <= 29 ? 'hard' : null;
  if (difficulty === 'alien') return clues >= 22 && clues <= 26 ? 'alien' : null;
  if (difficulty === 'ultra' || difficulty === 'quantum') {
    const [lo, hi] = POOL_SCORE[difficulty];
    return clues >= 22 && clues <= 26 && score >= lo && score <= hi ? difficulty : null;
  }
  return null;
}

// ------------------------------------------------------------ explanations

const cellName = (i) => `r${rowOf(i) + 1}c${colOf(i) + 1}`;
const UNIT_WORD = { row: 'row', col: 'column', box: 'box' };
const unitName = (u) => `${UNIT_WORD[u.type]} ${u.index + 1}`;
const list = (items) =>
  items.length <= 1 ? items.join('') : `${items.slice(0, -1).join(', ')} and ${items[items.length - 1]}`;
/** The cells a step removes candidates from, as text. */
const seenList = (step) => list([...new Set(step.eliminations.map((e) => e.idx))].map(cellName));

/**
 * Plain-English explanation of a step. `fmt` renders a value (e.g. as a glyph name).
 * Cells are written r{row}c{col}, units 1-based ("row 3", "column 5", "box 9").
 */
export function describeStep(step, fmt = (v) => String(v)) {
  if (!step) return '';
  const v = step.value != null ? fmt(step.value) : '';
  const vals = (step.values || []).map(fmt);
  const cells = list(step.cells.map(cellName));
  switch (step.technique) {
    case 'full-house':
      return `${cellName(step.placement.idx)} is the last empty cell in ${unitName(step.unit)}, so it must be ${v}.`;
    case 'hidden-single':
      return `In ${unitName(step.unit)}, ${v} fits in only one cell: ${cellName(step.placement.idx)}.`;
    case 'naked-single':
      return `${cellName(step.placement.idx)} sees every other value, so only ${v} fits there.`;
    case 'locked-candidates-pointing':
      return `In ${unitName(step.unit)}, ${v} can only go in ${unitName(step.targetUnit)}, so ${v} can be removed from the rest of ${unitName(step.targetUnit)}.`;
    case 'locked-candidates-claiming':
      return `In ${unitName(step.unit)}, ${v} can only go inside ${unitName(step.targetUnit)}, so ${v} can be removed from the rest of ${unitName(step.targetUnit)}.`;
    case 'naked-pair':
    case 'naked-triple':
    case 'naked-quad':
      return `${cells} in ${unitName(step.unit)} can only hold ${list(vals)}, so those values can be removed from the other cells of ${unitName(step.unit)}.`;
    case 'hidden-pair':
    case 'hidden-triple':
    case 'hidden-quad':
      return `In ${unitName(step.unit)}, ${list(vals)} can only go in ${cells}, so all other candidates can be removed from those cells.`;
    case 'x-wing':
    case 'swordfish':
    case 'jellyfish': {
      const base = step.baseUnits[0].type === 'row' ? 'rows' : 'columns';
      const cover = step.coverUnits[0].type === 'row' ? 'rows' : 'columns';
      const b = list(step.baseUnits.map((u) => String(u.index + 1)));
      const c = list(step.coverUnits.map((u) => String(u.index + 1)));
      return `In ${base} ${b}, ${v} can only go in ${cover} ${c}, so ${v} can be removed from the rest of ${cover} ${c}.`;
    }
    case 'xy-wing': {
      const [pivot, a, b] = step.cells;
      const [x, y, z] = vals;
      return `${cellName(pivot)} is ${x} or ${y}. If ${x}, ${cellName(a)} is ${z}; if ${y}, ${cellName(b)} is ${z}. Either way, cells seeing both ${cellName(a)} and ${cellName(b)} cannot be ${z}.`;
    }
    case 'skyscraper':
    case 'two-string-kite': {
      const [endA, baseA, baseB, endB] = step.chain.map(cellName);
      const [lineA, lineB] = step.baseUnits.map(unitName);
      return (
        `In ${lineA}, ${v} can only be in ${endA} or ${baseA}; in ${lineB}, only in ${endB} or ${baseB}. ` +
        `${baseA} and ${baseB} share ${unitName(step.targetUnit)}, so they cannot both be ${v}. ` +
        `That entangles ${endA} and ${endB}: one of them must be ${v}, so ${seenList(step)} cannot be ${v}.`
      );
    }
    case 'xyz-wing': {
      const [pivot, a, b] = step.cells.map(cellName);
      const [x, y, z] = vals;
      return `${pivot} is ${x}, ${y} or ${z}. If ${x}, ${a} is ${z}; if ${y}, ${b} is ${z}. Either way one of the three is ${z}, so ${seenList(step)} (seeing all three) cannot be ${z}.`;
    }
    case 'simple-coloring': {
      const [A, B] = step.colors.map((g) => list(g.map(cellName)));
      const intro =
        `${v} is entangled across linked pairs (units where ${v} fits exactly two cells). ` +
        `Follow the links and the cells split into two sets, one ${A}, the other ${B}: one whole set holds ${v}, the other none.`;
      if (step.rule === 'wrap') {
        const [p, q] = step.clash.map(cellName);
        return `${intro} ${p} and ${q} are in the same set and see each other, so that set cannot hold ${v}: remove ${v} from all of it.`;
      }
      return `${intro} ${seenList(step)} ${step.eliminations.length > 1 ? 'see' : 'sees'} a cell of each set, so cannot be ${v}.`;
    }
    case 'x-chain': {
      const ch = step.chain.map(cellName);
      const walk = [];
      for (let k = 1; k < ch.length; k++) walk.push(k % 2 ? `${ch[k]} is` : `${ch[k]} is not`);
      return (
        `These two cells are entangled: ${ch[0]} or ${ch[ch.length - 1]} must be ${v}. ` +
        `If ${ch[0]} is not ${v}, then ${walk.join(', so ')} (each link is a pair that must hold one ${v}, or two cells that see each other). ` +
        `So ${seenList(step)} cannot be ${v}.`
      );
    }
    case 'xy-chain': {
      const ch = step.chain.map(cellName);
      const f = step.forced.map(fmt);
      const walk = [];
      for (let k = 1; k < ch.length; k++) walk.push(`${ch[k]} is ${f[k]}`);
      return (
        `These two cells are entangled: ${ch[0]} or ${ch[ch.length - 1]} must be ${v}. ` +
        `Each cell in the chain holds only two values: if ${ch[0]} is not ${v} it is ${f[0]}, so ${walk.join(', so ')}. ` +
        `So ${seenList(step)} cannot be ${v}.`
      );
    }
    default:
      return TECHNIQUES[step.technique] ? TECHNIQUES[step.technique].label : step.technique;
  }
}
