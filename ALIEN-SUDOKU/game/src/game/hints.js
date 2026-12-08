/* ============================================================
   Which cell a hint fills, and why. Pure logic, no DOM: the
   GameSession applies the result, play.js shows it.

   Target order (1.5.0):
     1. a filled cell whose glyph is wrong (the selected one first)
     2. the selected empty cell
     3. the easiest next cell: a naked single (a full house first,
        the most obvious kind), then a hidden single, else the
        empty cell with the fewest candidates.
   The value always comes from the stored solution, so a hint can
   never place a wrong glyph.
   ============================================================ */

import { computeCandidates, ROWS, COLS, BOXES } from '../engine/sudoku.js';

const rowOf = (i) => Math.floor(i / 9);
const colOf = (i) => i % 9;
const boxOf = (i) => Math.floor(rowOf(i) / 3) * 3 + Math.floor(colOf(i) / 3);
const bit = (v) => 1 << (v - 1);
const popcount = (m) => { let n = 0; while (m) { m &= m - 1; n++; } return n; };

/** The three units of cell i, row first (the reason line names the first that applies). */
const unitsOf = (i) => [
  { type: 'row', index: rowOf(i), cells: ROWS[rowOf(i)] },
  { type: 'col', index: colOf(i), cells: COLS[colOf(i)] },
  { type: 'box', index: boxOf(i), cells: BOXES[boxOf(i)] },
];

/**
 * Why `value` goes in empty cell i on this board.
 * Returns { technique: 'full-house'|'naked-single'|'hidden-single'|'reveal', unit: {type,index}|null }.
 */
export function explainCell(board, i, value, cands = computeCandidates(board)) {
  for (const u of unitsOf(i)) {
    if (u.cells.filter((c) => !board[c]).length === 1) return { technique: 'full-house', unit: { type: u.type, index: u.index } };
  }
  if (cands[i] === bit(value)) return { technique: 'naked-single', unit: null };
  for (const u of unitsOf(i)) {
    if (u.cells.every((c) => c === i || board[c] || !(cands[c] & bit(value)))) {
      return { technique: 'hidden-single', unit: { type: u.type, index: u.index } };
    }
  }
  return { technique: 'reveal', unit: null };
}

/**
 * Pick the hint target.
 * @param {object} s  { board, solution, fixed, selected }
 * @returns {{ i, value, kind: 'wrong'|'selected'|'easiest', technique, unit, wrongValue? } | null}
 */
export function pickHintTarget({ board, solution, fixed, selected = null }) {
  const wrong = (i) => i != null && board[i] && !fixed[i] && board[i] !== solution[i];

  // 1. A wrong glyph on the board: the selected one first, else the first one.
  let w = wrong(selected) ? selected : -1;
  if (w < 0) for (let i = 0; i < 81; i++) if (wrong(i)) { w = i; break; }
  if (w >= 0) return { i: w, value: solution[w], kind: 'wrong', technique: 'wrong', unit: null, wrongValue: board[w] };

  const cands = computeCandidates(board);

  // 2. The selected empty cell.
  if (selected != null && !fixed[selected] && !board[selected]) {
    const value = solution[selected];
    return { i: selected, value, kind: 'selected', ...explainCell(board, selected, value, cands) };
  }

  // 3. The easiest next cell.
  const empties = [];
  for (let i = 0; i < 81; i++) if (!board[i]) empties.push(i);
  if (!empties.length) return null;
  const take = (i, why) => ({ i, value: solution[i], kind: 'easiest', ...why });

  // Naked singles: a full house first (last empty cell of a unit), then any cell with one candidate.
  for (const i of empties) {
    const why = explainCell(board, i, solution[i], cands);
    if (why.technique === 'full-house') return take(i, why);
  }
  for (const i of empties) {
    if (cands[i] === bit(solution[i])) return take(i, { technique: 'naked-single', unit: null });
  }
  // Hidden singles: a glyph that fits only one cell of a row, column or box.
  for (const i of empties) {
    const why = explainCell(board, i, solution[i], cands);
    if (why.technique === 'hidden-single') return take(i, why);
  }
  // Nothing simple: the empty cell with the fewest candidates.
  let best = empties[0];
  for (const i of empties) if (popcount(cands[i]) < popcount(cands[best])) best = i;
  return take(best, { technique: 'reveal', unit: null });
}

const UNIT_WORD = { row: 'row', col: 'column', box: 'box' };

/** One short reason line. `name(v)` gives the lineup's glyph name. */
export function hintReason(target, name) {
  const n = name(target.value);
  const u = UNIT_WORD[target.unit?.type] || 'row';
  switch (target.technique) {
    case 'wrong': return `That ${name(target.wrongValue)} was wrong. The archive put back ${n}.`;
    case 'full-house': return `Last empty cell in this ${u}: only ${n} fits.`;
    case 'naked-single': return `Only ${n} fits this cell: its row, column and box hold every other glyph.`;
    case 'hidden-single': return `Only this cell in the ${u} can hold ${n}.`;
    default: return `The archive decoded this cell: ${n}.`;
  }
}
